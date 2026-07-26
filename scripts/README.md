# scripts/

Operational scripts for local/manual use. **None of these are what the
CI/CD pipelines actually run in production** — the pipelines
(`cicd/`) implement their own equivalent steps natively per-platform. These
scripts exist so a human can run the SAME checks/actions locally: for
debugging, for a break-glass emergency, or just to understand what the
pipeline does without reading three different CI YAML dialects.

## Files
| Script | Purpose | Risk level |
|---|---|---|
| `build.sh` | Build (and optionally push) Docker images | Low |
| `verify.sh` | Pre-flight: is the CLUSTER ready to deploy to? | Read-only |
| `deploy.sh` | Deploy an environment via Kustomize, with validation | Medium (prod requires typed confirmation) |
| `healthcheck.sh` | Is an ALREADY-DEPLOYED environment healthy right now? | Read-only |
| `rollback.sh` | Roll back to a previous version (prefers ArgoCD-native) | Medium |
| `cleanup.sh` | Routine housekeeping (completed Jobs, evicted pods) | Low — never touches live workloads |
| `delete.sh` | **Full environment teardown** | High — refuses `prod` outright, requires typed namespace confirmation for others |

## The verify → deploy → healthcheck flow
```bash
./scripts/verify.sh          # is the cluster ready?
./scripts/deploy.sh dev      # deploy (validates manifests first)
./scripts/healthcheck.sh dev # confirm it's actually healthy
```

## Why `cleanup.sh` and `delete.sh` are separate scripts
Routine housekeeping (removing completed Jobs, evicted pods) and actual
environment teardown are operations with wildly different blast radii —
keeping them as separate scripts with separate names means there's no
command-line typo path from "I meant to tidy up some old Jobs" to "I just
deleted the whole namespace." `delete.sh` additionally refuses to run
against `prod` at all, by design — see that file's header comment.

## Why `rollback.sh` prefers ArgoCD over raw `kubectl rollout undo`
GitOps drift — see `rollback.sh`'s own header comment and interview
question for the full reasoning. Short version: a `kubectl`-only rollback
is invisible to ArgoCD's reconciliation loop and gets silently reverted
on the next sync unless you also fix Git.

## Requirements
`bash`, `kubectl`, `kustomize`. Optional but recommended:
`kubeconform`, `conftest`, `jq`, `argocd` CLI — each script degrades
gracefully (warns, doesn't hard-fail) when an optional tool is missing,
except where that tool's check is the entire point of the script.
