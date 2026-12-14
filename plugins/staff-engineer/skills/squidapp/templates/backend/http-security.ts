// CORS and HSTS for the backend, used by main.ts. No dependency (no helmet).

type Env = Record<string, string | undefined>;

/**
 * Browser origins allowed to call this API: CORS_ORIGINS, comma-separated
 * (e.g. `https://myapp.local,https://admin.myapp.local`). Unset or empty = CORS stays off.
 *
 * Local dev needs it: the frontend (https://<app>.local) and the API (https://<app>-api.local)
 * are different origins, and the dev compose sets CORS_ORIGINS to the frontend's. Production
 * serves both on one domain (the API under /api), so there it is normally left unset.
 */
export function corsOrigins(env: Env = process.env): string[] {
  return (env.CORS_ORIGINS ?? '')
    .split(',')
    .map((o) => o.trim().replace(/\/+$/, ''))
    .filter(Boolean);
}

export const HSTS_VALUE = 'max-age=31536000; includeSubDomains';

// Hosts that never get HSTS: a browser would pin them to https for a year.
const LOCAL_HOST = /^(?:localhost|127\.0\.0\.1|\[::1\]|[^:]*\.local(?:host)?)(?::\d+)?$/i;

/** The Strict-Transport-Security value for a request to `host`, or undefined for none:
 *  production only (NODE_ENV=production), and never for localhost or a *.local domain
 *  (the production compose serves this same build on https://<app>-api.local). */
export function hstsFor(host: string | undefined, env: Env = process.env): string | undefined {
  if (env.NODE_ENV !== 'production') return undefined;
  if (!host || LOCAL_HOST.test(host)) return undefined;
  return HSTS_VALUE;
}

type Req = { headers: { host?: string } };
type Res = { setHeader(name: string, value: string): unknown };

/** Middleware: adds Strict-Transport-Security to every response when hstsFor() says so. */
export function hsts(req: Req, res: Res, next: () => void): void {
  const value = hstsFor(req.headers.host);
  if (value) res.setHeader('Strict-Transport-Security', value);
  next();
}
