# helm/

A complete, parameterized Helm chart deploying the same application as
`kubernetes/base` + `kubernetes/overlays/` — two different distribution
mechanisms for the identical underlying platform.

## Structure
```
helm/webapp-platform/
├── Chart.yaml
├── values.yaml              defaults = prod shape (mirrors kubernetes/base)
├── values-dev.yaml           mirrors kubernetes/overlays/dev
├── values-qa.yaml            mirrors kubernetes/overlays/qa
├── values-uat.yaml           mirrors kubernetes/overlays/uat
├── values-stage.yaml         mirrors kubernetes/overlays/stage
├── values-prod.yaml          mirrors kubernetes/overlays/prod (thin, on purpose)
└── templates/
    ├── _helpers.tpl
    ├── NOTES.txt
    ├── frontend-*.yaml        Deployment, ConfigMap, Service, HPA, PDB
    ├── backend-*.yaml         Deployment, ConfigMap, Service, HPA, PDB
    ├── mysql-*.yaml           StatefulSet (+ exporter sidecar), Services, ConfigMap
    ├── ingress.yaml
    ├── networkpolicy.yaml
    ├── serviceaccounts.yaml
    └── servicemonitor.yaml    opt-in, requires Prometheus Operator CRDs
```

## Helm vs. Kustomize — why both exist in this repo
| | Kustomize (`kubernetes/`) | Helm (this folder) |
|---|---|---|
| Customization model | Patches on top of a shared base | Parameters (values.yaml) fed into templates |
| Templating language | None — pure YAML + JSON/strategic-merge patches | Go templates (`{{ }}`) |
| Packaging/versioning | No native concept of a "chart version" | `Chart.yaml` version + appVersion, distributable as a `.tgz` |
| Best fit | Teams that want to stay in pure YAML, GitOps tools (ArgoCD/Flux) with native Kustomize support | Distributing this app to OTHER teams/clusters as an installable package, or orgs standardized on Helm |

Neither is "better" — they solve overlapping but distinct problems. This
repo includes both because the spec asked for both, and because knowing
when to reach for which is a genuinely common real interview topic. A
real organization should pick ONE as its primary mechanism for a given
application to avoid maintaining two parallel customization systems for
the same manifests indefinitely.

## Install
```bash
# Dev
helm install webapp-dev . -f values.yaml -f values-dev.yaml -n webapp-dev --create-namespace

# Prod
helm install webapp-prod . -f values.yaml -f values-prod.yaml -n webapp-prod --create-namespace
```

## Secrets and Helm
This chart **never creates Secret objects with real credential material**
— every template references `.Values.mysql.auth.existingSecret` (a Secret
that must already exist, created via the same `kubectl create secret
--dry-run=client -o yaml` pattern documented in
`kubernetes/base/secret/README.md`, or via External Secrets Operator for
a real prod install). This mirrors the exact same discipline used
throughout the Kustomize path — Helm doesn't get an exception just
because `--set` makes it tempting to pass a password on the CLI (which
would land in your shell history AND Helm's own release history/Secret
storage backend, both worse than a proper secrets manager).

## Validate before installing
This repo's sandbox environment could not reach a `helm` binary (network
egress restricted to specific package registries; `get.helm.sh` isn't
allowlisted and the GitHub release asset mirror returned 404 for this
environment) — so unlike every other manifest in this repo, these
templates were NOT rendered/lint-verified by an actual `helm template`/
`helm lint` run before being handed to you. Run these yourself before
trusting the output in a real cluster:
```bash
helm lint helm/webapp-platform -f helm/webapp-platform/values.yaml
helm template webapp-test helm/webapp-platform \
  -f helm/webapp-platform/values.yaml \
  -f helm/webapp-platform/values-dev.yaml | less
helm install webapp-dev helm/webapp-platform \
  -f helm/webapp-platform/values.yaml \
  -f helm/webapp-platform/values-dev.yaml \
  -n webapp-dev --create-namespace --dry-run --debug
```
If `helm lint`/`helm template` surface an issue, it's most likely a
`nindent`/label-block indentation mismatch — the templates were
hand-verified for Go-template brace balance and structural consistency
against the already-verified `kubernetes/base` manifests, but that's a
weaker guarantee than an actual render.

## Troubleshooting
- **"execution error... nil pointer evaluating interface"** — almost
  always a `.Values.X.Y` path that doesn't exist in whichever `-f` files
  you combined; check `helm.Values.<Component>.enabled` defaults in
  `values.yaml` match what each template's `{{- if }}` guard expects.
- **Pods CrashLoopBackOff immediately after install** — see NOTES.txt's
  own printed warning about the `mysql.auth.existingSecret` prerequisite;
  this chart deliberately fails loud (via NOTES.txt) rather than silently
  templating in a placeholder password.

## Interview questions
- Helm vs. Kustomize — concrete tradeoffs, not just "Helm has templating"?
- Why does this chart never generate Secret objects with real values?
- What's the purpose of `checksum/config` annotations on the Deployment
  pod templates (see `frontend-deployment.yaml`/`backend-deployment.yaml`)?
  (Same rollout-triggering problem documented in
  `kubernetes/base/configmap/README.md` — Helm's answer to it.)
