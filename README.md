# sparkyfitness-railway

The [SparkyFitness](https://github.com/CodeWithCJ/SparkyFitness) web frontend,
packaged for [Railway](https://railway.com).

It is the published `codewithcj/sparkyfitness` image with a replacement nginx
configuration. The SPA, the security headers and the route map are upstream's,
unchanged. Three things about nginx's behaviour do not survive contact with
Railway, and this repo fixes them:

| Upstream | Why it breaks here | This repo |
|---|---|---|
| `proxy_pass http://<literal>` | nginx resolves the name once at startup, so the API's private IP is pinned and every backend redeploy leaves the site on 502 | proxies through a variable plus Railway's private resolver, re-resolved per request |
| `X-Forwarded-For $proxy_add_x_forwarded_for` | appends Railway's edge address, which rotates per request — the API's `trust proxy` reads the edge instead of the user, and the login rate limiter gets a new bucket every request | forwards the leftmost `X-Forwarded-For` entry, which Railway's edge overwrites and a client cannot forge |
| `worker_processes auto` | reads the host's core count (48), not the container's CPU quota | `NGINX_WORKER_PROCESSES`, default 2 |
| server-level `add_header` | nginx drops inherited headers in any block declaring one of its own, so the SPA's HTML shipped with no CSP, HSTS or `X-Frame-Options` | includes them explicitly in every such block |

It also adds a local `/healthz`, so the health check never depends on the API
service being up, and defaults the listen port to `$PORT`.

## Variables

Everything has a working default; none of these are required.

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `8080` | port nginx listens on |
| `SPARKY_FITNESS_SERVER_HOST` | `sparkyfitness-server.railway.internal` | the API service |
| `SPARKY_FITNESS_SERVER_PORT` | `3010` | the API's port |
| `SPARKY_FITNESS_FRONTEND_URL` | `https://$RAILWAY_PUBLIC_DOMAIN` | origin echoed in the CORS headers on `manifest.json` and `/locales/` |
| `NGINX_RATE_LIMIT` | `5r/s` | per-client limit on `/api/auth/` |
| `NGINX_WORKER_PROCESSES` | `2` | nginx worker count |
| `NGINX_DUMP_CONFIG` | `false` | `true` dumps the resolved config at boot |

## Licence

SparkyFitness is source-available under its own non-commercial licence; see
[upstream](https://github.com/CodeWithCJ/SparkyFitness/blob/main/LICENSE).
This packaging carries no additional restriction.
