# Release Reliability Platform - workload image
#
# The workload is deliberately boring: nginx serving one static status page.
# This project is about the delivery platform around it (CI, Kubernetes,
# monitoring, rollback, Terraform), not about application code.
#
# Hardening choices:
#   - pinned base image tag (no floating `latest`)
#   - runs as the unprivileged `nginx` user (uid 101), never root
#   - listens on 8080 (unprivileged port), so no NET_BIND_SERVICE needed
#   - all writable paths live under /tmp, so the container works with a
#     read-only root filesystem in Kubernetes (emptyDir mounted at /tmp)
#   - HEALTHCHECK hits the same /healthz endpoint Kubernetes probes use

FROM nginx:1.27-alpine

# curl is not in the alpine image; wget (busybox) is enough for the healthcheck.
COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/index.html

# nginx master process runs as uid 101; it only needs /tmp (pid + temp paths,
# configured in nginx.conf) and read access to the config/content above.
USER 101

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
