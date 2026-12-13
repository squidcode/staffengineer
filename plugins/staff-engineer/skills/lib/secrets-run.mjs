#!/usr/bin/env node
// Infisical secrets runner for a squidapp: the app's images, its CI jobs and the developer's
// machine read secrets through this one file (installed into the app as .squid/secrets.mjs by
// the squid skills). Plain Node 18+, no dependencies, no Infisical CLI.
//
//   node .squid/secrets.mjs run [--preserve-env=A,B] -- <command…>   run with the secrets in its env
//   node .squid/secrets.mjs get <KEY>                                print one value
//   node .squid/secrets.mjs download --format env|json               print all of them
//
// Credential: $INFISICAL_TOKEN, else INFISICAL_TOKEN in .squid/local/credentials.env (the local
// dev credential squidapp writes, gitignored). Format (one line):
//   inf1;<api-url>;<client-id>;<client-secret>;<project-id>:<env>[,<project-id>:<env>…]
// a read-only machine identity (universal auth) plus what it reads, in order: later projects
// override earlier ones (a branch config after its root), as Doppler does.
// The same semantics as `doppler run`: secrets override the environment, except the names in
// --preserve-env. INFISICAL_TOKEN itself is not passed on. Nothing here prints a secret value
// except `get` / `download`, which exist to do exactly that for the caller.
import { spawn, spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";

const die = (msg, code = 1) => {
  process.stderr.write(JSON.stringify({ event: "secrets_error", message: msg }) + "\n");
  process.exit(code);
};

function credential() {
  let raw = process.env.INFISICAL_TOKEN || "";
  if (!raw) {
    const file = process.env.SQUID_SECRETS_FILE || ".squid/local/credentials.env";
    try {
      const line = readFileSync(file, "utf8").split("\n").find((l) => l.startsWith("INFISICAL_TOKEN="));
      raw = line ? line.slice("INFISICAL_TOKEN=".length).trim() : "";
    } catch { /* no local file */ }
  }
  if (!raw) die("no INFISICAL_TOKEN in the environment or .squid/local/credentials.env");
  const [v, api, clientId, clientSecret, scopes] = raw.split(";");
  if (v !== "inf1" || !api || !clientId || !clientSecret || !scopes) die("INFISICAL_TOKEN is not an inf1 credential");
  const reads = scopes.split(",").map((s) => {
    const i = s.indexOf(":");
    return { projectId: s.slice(0, i), environment: s.slice(i + 1) };
  });
  return { api: resolve(api), clientId, clientSecret, reads };
}

// `local` = the app's own compose service `secrets` on its loopback-only published port (never the
// .local name: mDNS could let another host on the LAN answer and receive the credential). Anything
// else must be https, or plain http to a loopback address.
function resolve(api) {
  if (api === "local") {
    const port = () => spawnSync("docker", ["compose", "port", "secrets", "8080"], { encoding: "utf8" }).stdout?.trim().split("\n").pop() || "";
    let hp = port();
    if (!/^127\.0\.0\.1:[0-9]{1,5}$/.test(hp)) {
      process.stderr.write(JSON.stringify({ event: "secrets_local_start", detail: "docker compose up -d --wait secrets" }) + "\n");
      spawnSync("docker", ["compose", "up", "-d", "--wait", "secrets"], { stdio: ["ignore", "ignore", "inherit"] });
      hp = port();
    }
    if (!/^127\.0\.0\.1:[0-9]{1,5}$/.test(hp)) die("the local Infisical (compose service secrets) is not running on 127.0.0.1: run from the app root");
    return `http://${hp}`;
  }
  // The issuer embedded in the credential is the only approved origin.
  if (!/^https?:\/\/(?:[a-zA-Z0-9.-]+|\[::1\])(?::[0-9]{1,5})?\/?$/.test(api))
    die("Expected an Infisical origin without user info, path, query or fragment");
  let u;
  try { u = new URL(api); } catch { die("Invalid Infisical origin"); }
  if (u.protocol !== "https:" && !["127.0.0.1", "localhost", "[::1]"].includes(u.hostname))
    die("Infisical requires HTTPS outside loopback");
  return u.origin;
}

async function call(url, init) {
  for (let attempt = 1; ; attempt++) {
    try {
      const r = await fetch(url, { ...init, redirect: "manual", signal: AbortSignal.timeout(20000) });
      if (r.status >= 300 && r.status < 400) die("Infisical redirects are not accepted");
      const body = await r.json().catch(() => ({}));
      if (!r.ok) die(`${init?.method || "GET"} ${new URL(url).pathname} → HTTP ${r.status}: ${body.message || ""}`);
      return body;
    } catch (e) {
      if (attempt < 3) { await new Promise((res) => setTimeout(res, 2000 * attempt)); continue; }
      die(`cannot reach ${new URL(url).origin}: ${e.cause?.code || e.message}`);
    }
  }
}

async function secrets() {
  const c = credential();
  const login = await call(`${c.api}/api/v1/auth/universal-auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ clientId: c.clientId, clientSecret: c.clientSecret }),
  });
  const auth = { Authorization: `Bearer ${login.accessToken}` };
  const all = {};
  for (const { projectId, environment } of c.reads) {
    const q = new URLSearchParams({ projectId, environment, secretPath: "/", expandSecretReferences: "true", include_imports: "true" });
    const r = await call(`${c.api}/api/v4/secrets?${q}`, { headers: auth });
    for (const imp of r.imports || []) for (const s of imp.secrets || []) all[s.secretKey] ??= s.secretValue;
    for (const s of r.secrets || []) all[s.secretKey] = s.secretValue;
  }
  return all;
}

const [cmd, ...rest] = process.argv.slice(2);
if (cmd === "get") {
  const key = rest[0] || die("usage: secrets.mjs get <KEY>", 2);
  const all = await secrets();
  if (!(key in all)) die(`${key} is not set`);
  process.stdout.write(all[key] + "\n");
} else if (cmd === "download") {
  const fmt = rest[rest.indexOf("--format") + 1] || "json";
  const all = await secrets();
  if (fmt === "json") process.stdout.write(JSON.stringify(all) + "\n");
  else process.stdout.write(Object.entries(all).map(([k, v]) => `${k}=${JSON.stringify(v)}`).join("\n") + "\n");
} else if (cmd === "run") {
  const sep = rest.indexOf("--");
  const opts = sep < 0 ? [] : rest.slice(0, sep);
  const argv = sep < 0 ? rest : rest.slice(sep + 1);
  if (!argv.length) die("usage: secrets.mjs run [--preserve-env=A,B] -- <command…>", 2);
  const keep = new Set((opts.find((o) => o.startsWith("--preserve-env="))?.split("=")[1] || "").split(",").filter(Boolean));
  const env = { ...process.env };
  for (const [k, v] of Object.entries(await secrets())) if (!(keep.has(k) && k in process.env)) env[k] = v;
  delete env.INFISICAL_TOKEN;
  const child = spawn(argv[0], argv.slice(1), { stdio: "inherit", env });
  for (const sig of ["SIGTERM", "SIGINT", "SIGHUP"]) process.on(sig, () => child.kill(sig));
  child.on("error", (e) => die(`cannot start ${argv[0]}: ${e.message}`, 127));
  child.on("exit", (code, sig) => process.exit(code ?? (sig ? 128 : 1)));
} else {
  die("usage: secrets.mjs run [--preserve-env=A,B] -- <command…> | get <KEY> | download --format env|json", 2);
}
