# kubernetes/base/secret/

## Files
| File | Purpose | Committed to git with real values? |
|---|---|---|
| `mysql-secret.yaml` | Plain Kubernetes Secret template | **NO** — placeholders only, for local/Minikube use with generated values |
| `registry-credentials.yaml` | Private registry auth (`imagePullSecrets`) | **NO** — placeholder, generate via `kubectl create secret docker-registry` |
| `external-secrets/external-secrets.yaml` | Syncs real secrets FROM AWS/Azure/GCP/Vault | Yes — contains no actual secret material, only references (key paths) |
| `sealed-secret/sealed-secret.yaml` | Asymmetrically encrypted, git-safe secret | Yes — ciphertext only, decryptable only by the in-cluster controller |

`external-secrets/` and `sealed-secret/` are each their own directory
with a one-file `kustomization.yaml` wrapper — required so an overlay
outside `kubernetes/base/` (like `kubernetes/overlays/prod/`) can
reference them as a directory root; Kustomize's security sandboxing
rejects a raw cross-directory file reference. See either
`kustomization.yaml`'s header comment for the full explanation.

## Decision guide
- **Local dev / Minikube**: use `mysql-secret.yaml`, generate values with
  the `kubectl create secret ... --dry-run=client -o yaml` command in its
  header comment. Never commit the generated file with real values.
- **QA/UAT/Stage/Prod, org already has AWS/Azure/GCP/Vault**: use
  `external-secrets.yaml`. This is the pattern wired into
  `kubernetes/overlays/prod/kustomization.yaml`.
- **QA/UAT/Stage/Prod, no cloud secrets manager / on-prem / air-gapped**:
  use `sealed-secret.yaml`.

## The one rule that matters
**Never let a Secret object with real production credentials exist as a
plain, unencrypted YAML file in git history — not even briefly, not even
in a private repo.** Git history is forever; a single accidental commit
means the credential must be rotated, full stop, even after the commit is
"removed."

## Troubleshooting
See each file's header comments — failure modes differ significantly
between the plain/ESO/Sealed patterns (auth errors look different for each).

## Interview questions
- Why is a Kubernetes Secret not "secure" by default, and what closes the gap?
- Sealed Secrets vs External Secrets Operator — tradeoffs?
- How do you rotate a database password with zero downtime across a
  StatefulSet + a Deployment that both consume it?
