#!/bin/bash
set -e

# Railway injects PORT; nginx reads NGINX_LISTEN_PORT.
export NGINX_LISTEN_PORT="${NGINX_LISTEN_PORT:-${PORT:-8080}}"
export NGINX_ACCESS_LOG="${NGINX_ACCESS_LOG:-/dev/stdout}"
export NGINX_ERROR_LOG="${NGINX_ERROR_LOG:-/dev/stderr}"
export NGINX_RATE_LIMIT="${NGINX_RATE_LIMIT:-5r/s}"
export SPARKY_FITNESS_SERVER_HOST="${SPARKY_FITNESS_SERVER_HOST:-sparkyfitness-server.railway.internal}"
export SPARKY_FITNESS_SERVER_PORT="${SPARKY_FITNESS_SERVER_PORT:-3010}"

# Only used to echo an Access-Control-Allow-Origin on manifest.json and the
# locale files. Defaults to this service's own domain, so a template needs no
# variable for it.
if [ -z "${SPARKY_FITNESS_FRONTEND_URL}" ] && [ -n "${RAILWAY_PUBLIC_DOMAIN}" ]; then
  SPARKY_FITNESS_FRONTEND_URL="https://${RAILWAY_PUBLIC_DOMAIN}"
fi
export SPARKY_FITNESS_FRONTEND_URL

# nginx re-resolves the API host per request, so it needs Railway's private
# resolver by address. It is IPv6, and nginx refuses it unbracketed.
NS="$(awk '/^nameserver/ { print $2; exit }' /etc/resolv.conf 2>/dev/null || true)"
case "$NS" in
  '')  NS='[fd12::10]' ;;
  *:*) NS="[$NS]" ;;
esac
export NGINX_RESOLVER="$NS"

# worker_processes auto reads the *host's* core count (48 on Railway), not the
# container's CPU quota.
sed -i "s/^worker_processes.*/worker_processes ${NGINX_WORKER_PROCESSES:-2};/" /etc/nginx/nginx.conf

mkdir -p /var/run/nginx /var/cache/nginx /etc/nginx/conf.d 2>/dev/null || true

echo "boot: listen=${NGINX_LISTEN_PORT} upstream=${SPARKY_FITNESS_SERVER_HOST}:${SPARKY_FITNESS_SERVER_PORT} resolver=${NGINX_RESOLVER} workers=${NGINX_WORKER_PROCESSES:-2} frontend_url=${SPARKY_FITNESS_FRONTEND_URL}"

envsubst '$SPARKY_FITNESS_SERVER_HOST $SPARKY_FITNESS_SERVER_PORT $SPARKY_FITNESS_FRONTEND_URL $NGINX_RATE_LIMIT $NGINX_LISTEN_PORT $NGINX_ACCESS_LOG $NGINX_ERROR_LOG $NGINX_RESOLVER' \
  < /etc/nginx/templates/railway.conf.template > /etc/nginx/conf.d/default.conf

if ! grep -q "${SPARKY_FITNESS_SERVER_HOST}:${SPARKY_FITNESS_SERVER_PORT}" /etc/nginx/conf.d/default.conf; then
  echo "ERROR: nginx template substitution failed" >&2
  head -n 30 /etc/nginx/conf.d/default.conf >&2
  exit 1
fi

if [ "${NGINX_DUMP_CONFIG}" = "true" ]; then
  nginx -T
else
  nginx -t
fi

exec nginx -g "daemon off;"
