// Run from the app root. Only Compose receives app secrets. Portless sees loopback ports.
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

function fail(message) {
  console.error(message);
  process.exit(1);
}
function run([program, ...args], { input, show = false, optional = false } = {}) {
  const result = spawnSync(program, args, {
    input, encoding: 'utf8', stdio: ['pipe', show ? 'inherit' : 'pipe', optional ? 'ignore' : 'inherit'],
  });
  if (result.status === 0) return result.stdout?.trim();
  if (optional) return '';
  fail(result.error?.message || program + ' ' + args[0] + ' failed.');
}

const mode = process.argv[2] || 'up';
if (process.argv.length > 3) fail('Usage: npm run local -- [up|prod|down]');
if (!['up', 'prod', 'down', 'check'].includes(mode)) fail('Usage: npm run local -- [up|prod|down]');
const docker = ['docker', 'compose'];
const engine = run(['docker', 'info', '--format', '{{.OSType}}:{{.OperatingSystem}}']);
if (!engine.startsWith('linux:'))
  fail('Start Docker with Linux containers. On Windows use Docker Desktop from WSL2.');
run([...docker, 'version']);
// The default Docker socket can also point to OrbStack. Ambient Portless settings
// belong to other projects and must never switch this project's router.
const orb = engine === 'linux:OrbStack' && process.env.SQUID_ROUTER !== 'portless';
if (!orb && mode !== 'down') {
  if (parseInt(process.versions.node) < 24 || !run(['portless', '--version'], { optional: true }))
    fail('For local HTTPS use Node 24+ and install Portless in this shell: npm install -g portless@0.19.0');
}
if (mode === 'check') {
  console.log(orb ? 'orbstack' : 'portless');
  process.exit(0);
}

const config = readFileSync('.squid/config.yml', 'utf8');
const app = config.match(/^app:\s*([a-z0-9-]+)\s*(?:#.*)?$/m)?.[1];
if (!app || !/^[a-z0-9][a-z0-9-]*$/.test(app)) fail('Check app in .squid/config.yml.');
const secrets = /^secrets:\s*infisical\s*(?:#.*)?$/m.test(config)
  ? [process.execPath, '.squid/secrets.mjs', 'run', '--'] : ['doppler', 'run', '--'];
const prod = mode === 'prod';
const compose = [...docker, '-f', prod ? 'docker-compose.prod.yml' : 'docker-compose.yml'];
const up = [...secrets, ...compose];
const start = ['up', '-d', ...(prod ? ['--build'] : [])];
if (orb) {
  run(mode === 'down' ? [...compose, 'down'] : [...up, ...start], { show: true });
  if (mode !== 'down') console.log('https://' + app + '.local  https://' + app + '-api.local/health');
  process.exit(0);
}

const port = process.env.PORTLESS_PORT || '443';
if (!/^[1-9]\d{0,4}$/.test(port) || Number(port) > 65535) fail('Invalid PORTLESS_PORT.');
const origin = suffix => 'https://' + app + suffix + '.localhost' + (port === '443' ? '' : ':' + port);
const services = run([...compose, 'config', '--no-interpolate', '--services']).split(/\s+/);
const routes = [
  ['frontend', '', 3000], ['backend', '-api', 3000], ['mailpit', '-mail', 8025],
  ['inngest', '-inngest', 8288], ['soketi', '-ws', 6001], ['minio', '-s3', 9000],
  ['secrets', '-secrets', 8080],
].filter(([service]) => services.includes(service));
const published = (service, target) => run([...compose, 'port', service, String(target)], { optional: true })
  .match(/^127\.0\.0\.1:(\d+)$/)?.[1];
const proxy = (...args) => run(['portless', ...args]);
process.env.PORTLESS_SYNC_HOSTS = '0';
if (mode !== 'down') proxy('proxy', 'start', '--https', '--skip-trust', '-p', port);

// A stopped container has no published port. Remember our exact registrations across restarts.
// A replacement alias (even another static alias on a reused port) belongs to its new owner.
const file = '.squid/local/routes.json';
const owned = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {};
const list = () => JSON.parse(proxy('list', '--json')).routes;
const existing = list();
for (const [, suffix] of routes) {
  const route = existing.find(r => r.hostname === app + suffix + '.localhost');
  if (!route) continue;
  const previous = owned[route.hostname];
  if (route.pid !== 0 || !previous || route.port !== previous.port || route.registeredAt !== previous.registeredAt) {
    if (mode === 'down') continue;
    fail(route.hostname + ' already registered. Stop its owner or choose a unique app name.');
  }
  if (mode === 'down') proxy('alias', '--remove', app + suffix, '--tld', 'localhost');
}
if (mode === 'down') {
  run([...compose, 'down'], { show: true });
  rmSync(file, { force: true });
  process.exit(0);
}

// A transient override keeps the same checkout usable with OrbStack. No resolved secrets on disk.
const overlay = {};
for (const [service, , target] of routes) {
  // A Portless project on the OrbStack engine must not claim the same .local names.
  overlay[service] = { labels: { 'dev.orbstack.domains': '' } };
  if (service !== 'secrets') overlay[service].ports = ['127.0.0.1::' + target];
}
const api = { NEXT_PUBLIC_API_URL: origin('-api') };
if (prod) overlay.frontend.build = { args: api };
else overlay.frontend.environment = api;
overlay.backend.environment = { CORS_ORIGINS: origin('') };
if (overlay.minio) overlay.backend.environment.S3_PUBLIC_ENDPOINT = origin('-s3');
if (overlay.soketi) Object.assign(overlay.frontend.environment, {
  NEXT_PUBLIC_PUSHER_HOST: app + '-ws.localhost', NEXT_PUBLIC_PUSHER_PORT: port,
});
if (overlay.secrets) overlay.secrets.environment = { SITE_URL: origin('-secrets') };
run([...up, '-f', '-', ...start], { show: true, input: JSON.stringify({ services: overlay }) });
mkdirSync('.squid/local', { recursive: true, mode: 0o700 });
for (const [service, suffix, target] of routes) {
  const hostPort = published(service, target);
  if (!hostPort) fail('Missing loopback port for ' + service + '. Check docker compose ps.');
  proxy('alias', app + suffix, hostPort, '--tld', 'localhost');
  const address = app + suffix + '.localhost';
  const route = list().find(r => r.hostname === address && r.pid === 0 && String(r.port) === hostPort);
  if (!route) fail('No Portless alias for ' + address);
  owned[address] = { port: route.port, registeredAt: route.registeredAt };
  writeFileSync(file, JSON.stringify(owned), { mode: 0o600 });
  if (route.url !== origin(suffix)) fail('Check the Portless HTTPS proxy port and localhost domain.');
  console.log(service + ' ' + origin(suffix) + (service === 'backend' ? '/health' : ''));
}
