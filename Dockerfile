# SparkyFitness web frontend, tuned for Railway.
#
# The published image is used unchanged — the built SPA, the CSP/HSTS headers
# and the route map are all upstream's. Only nginx's Railway-specific edges are
# replaced:
#
#   * upstream's `proxy_pass http://<literal host>` is resolved once at startup,
#     which pins the API container's private IP and 502s after every backend
#     redeploy; ours goes through a variable plus Railway's private resolver, so
#     it re-resolves per request.
#   * upstream forwards `$proxy_add_x_forwarded_for`, which appends Railway's
#     rotating edge address — the API's `trust proxy` then reads the edge rather
#     than the user, and the login rate limiter keys on a value that changes per
#     request. Ours forwards the leftmost entry, which Railway's edge overwrites
#     and a client therefore cannot forge.
#   * `worker_processes auto` reads the host's 48 cores, not the container quota.
#   * upstream's server-level security headers are silently dropped by nginx in
#     every location that declares an add_header of its own, which is all of the
#     ones that matter — the SPA's HTML shipped with no CSP, no HSTS and no
#     X-Frame-Options. Ours includes them explicitly.
FROM codewithcj/sparkyfitness:v1.6.2

COPY nginx.conf.template /etc/nginx/templates/railway.conf.template
COPY security-headers.conf /etc/nginx/railway-security-headers.conf
COPY docker-entrypoint.sh /railway-entrypoint.sh
RUN chmod +x /railway-entrypoint.sh

# Railway defaults, so a deployed template needs no host or port variables.
ENV SPARKY_FITNESS_SERVER_HOST=sparkyfitness-server.railway.internal \
    SPARKY_FITNESS_SERVER_PORT=3010 \
    NGINX_WORKER_PROCESSES=2

ENTRYPOINT ["/railway-entrypoint.sh"]
CMD []
