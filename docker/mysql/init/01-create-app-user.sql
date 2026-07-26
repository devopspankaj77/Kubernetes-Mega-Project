-- =============================================================================
-- FILE: docker/mysql/init/01-create-app-user.sql
-- PURPOSE: Runs once on first container start against an empty datadir.
--          Creates a least-privilege application user instead of the app
--          ever connecting as root — principle of least privilege (CIS
--          MySQL Benchmark 2.x, NIST access control guidance).
-- =============================================================================
CREATE DATABASE IF NOT EXISTS appdb CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- Password is injected via the MYSQL_APP_PASSWORD environment variable,
-- which is sourced from a Kubernetes Secret — never hardcoded here.
CREATE USER IF NOT EXISTS 'app_user'@'%' IDENTIFIED BY '${MYSQL_APP_PASSWORD}';

-- Grant only what the application needs: DML on its own database.
-- No GRANT OPTION, no access to mysql.* system tables, no SUPER.
GRANT SELECT, INSERT, UPDATE, DELETE ON appdb.* TO 'app_user'@'%';

FLUSH PRIVILEGES;

-- =============================================================================
-- NOTE: MySQL's official entrypoint does NOT interpolate ${VARS} inside .sql
-- files automatically. In this repo, scripts/build.sh envsubst's this file
-- (or the equivalent is done via an init ConfigMap + command wrapper) before
-- it lands in /docker-entrypoint-initdb.d/. See scripts/build.sh comments.
-- =============================================================================
