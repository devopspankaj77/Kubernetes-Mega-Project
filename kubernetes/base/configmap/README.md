# kubernetes/base/configmap/

Non-secret configuration for all three services.

| File | Consumed by | How |
|---|---|---|
| `backend-configmap.yaml` | backend Deployment | `envFrom.configMapRef` (env vars) |
| `frontend-configmap.yaml` | frontend Deployment | volume mount (`runtime-config.json`) |
| `mysql-configmap.yaml` | mysql StatefulSet | volume mount (`/etc/mysql/conf.d/overrides.cnf`) |

## Rule of thumb: ConfigMap vs Secret
If you'd be comfortable with this value appearing in a `git diff` on a
public GitHub repo, it's a ConfigMap. If not (passwords, API keys, TLS
private keys, connection strings with embedded credentials), it's a
Secret — see `../secret/README.md`.

## Why env vars for backend but volume mounts for frontend/mysql
- **Backend**: a Node process reads `process.env.X` once at startup — env
  vars are simplest and match how 12-Factor apps expect config.
- **Frontend**: static SPA can't have "env vars" injected post-build; it
  fetches a mounted JSON file instead (see file header comments for why).
- **MySQL**: config is a `.cnf` file format, not env vars; mysqld reads
  `/etc/mysql/conf.d/*.cnf` natively.

## Troubleshooting
See per-file header comments — each documents its own propagation/restart
behavior, which differs meaningfully between env-var and volume-mount
consumption (this trips up almost everyone the first time).
