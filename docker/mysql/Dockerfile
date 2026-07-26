# =============================================================================
# FILE: docker/mysql/Dockerfile
# PURPOSE: Thin, hardened layer on top of the official MySQL image that bakes
#          in our custom my.cnf and init SQL. We do NOT rebuild MySQL itself
#          — reinventing a database image is high-risk/low-value; we only
#          layer configuration and initialization on the vendor image, which
#          receives upstream CVE patches.
# =============================================================================
FROM mysql:8.4.2

LABEL org.opencontainers.image.title="mysql-app" \
      org.opencontainers.image.description="MySQL 8.4 with hardened configuration" \
      org.opencontainers.image.vendor="Platform Engineering"

# Custom hardened config: disables remote root, enforces TLS, sets
# conservative resource/connection limits appropriate for a container with
# k8s-managed CPU/memory limits (see kubernetes/base/deployment notes).
COPY my.cnf /etc/mysql/conf.d/hardening.cnf

# Idempotent init scripts run ONLY on first startup against an empty
# datadir (official entrypoint behavior) — safe to re-deploy without
# re-running against existing data.
COPY init/ /docker-entrypoint-initdb.d/

# The official image already creates and runs as the `mysql` user; we do not
# override USER here because MySQL's entrypoint needs to start as root
# briefly to fix datadir permissions on a fresh volume, then it drops
# privileges to `mysql` itself (gosu) before starting mysqld. Overriding
# USER here would break that official, well-tested privilege-drop logic.
EXPOSE 3306

HEALTHCHECK --interval=15s --timeout=5s --start-period=30s --retries=5 \
  CMD mysqladmin ping -h 127.0.0.1 -u root --password="$MYSQL_ROOT_PASSWORD" || exit 1

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. init/ scripts don't run on redeploy:
#      -> Expected. They only run against an EMPTY data directory. If you
#         need to re-run migrations, use a Kubernetes Job, not initdb
#         scripts, once the DB already has data.
#
# 2. HEALTHCHECK fails with "Access denied":
#      -> $MYSQL_ROOT_PASSWORD env var not present in this container (e.g.
#         you're using a different user). Update the healthcheck or read
#         the password from a mounted secret file instead of an env var
#         in real production (see kubernetes/base/secret/README.md).
#
# INTERVIEW QUESTIONS
# -----------------------------------------------------------------------------
# Q: Why not run MySQL as a non-root USER in the Dockerfile like the other
#    services?
# A: The official entrypoint needs root momentarily to chown/chmod a
#    freshly-mounted, possibly-empty PVC before it execs into the `mysql`
#    user via gosu. Forcing USER mysql at the Dockerfile level breaks that
#    startup sequence. Non-root enforcement instead happens at the
#    Kubernetes securityContext / PodSecurity level with runAsNonRoot
#    verified post-entrypoint by the container runtime, PLUS
#    fsGroup so the PVC is group-writable by mysql's gid on first mount.
# =============================================================================
