# cicd/gitops/

ArgoCD manifests implementing GitOps continuous delivery: the cluster's
actual state is continuously reconciled to match what's declared in Git,
rather than being pushed to imperatively by a CI pipeline's `kubectl
apply`.

## Files (apply order)
1. `argocd-appproject.yaml` — security boundary (repos/clusters/namespaces/kinds this project may touch)
2. `argocd-application.yaml` — single-environment pattern (prod), shown as the foundational concept
3. `argocd-applicationset.yaml` — generates all 5 environments from one template (the real production mechanism)

## Install ArgoCD first
```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl apply -f cicd/gitops/argocd-appproject.yaml
kubectl apply -f cicd/gitops/argocd-applicationset.yaml
```

## How this fits with the CI/CD pipelines (`../github-actions/`, `../azure-devops/`, `../jenkins/`)
This repo uses the **"CI builds/tests/scans, CD is GitOps-driven"**
split, not "CI pipeline directly kubectl-applies to the cluster":

1. CI pipeline (GitHub Actions/Azure DevOps/Jenkins) builds, tests, scans,
   signs, and pushes an image, then **updates the image tag** in the
   relevant `kubernetes/overlays/<env>/kustomization.yaml` (or, for the
   `release-candidate` Git ref environments, moves that tag forward) and
   commits/pushes that change to Git.
2. ArgoCD (already watching Git) detects the change and syncs it —
   automatically for dev/qa, requiring `argocd app sync` triggered by the
   pipeline's own "Deploy Stage"/"Deploy Production" stage (after manual
   approval) for uat/stage/prod.

This means the CI pipeline's Kubernetes credentials only ever need to be
**Git write access**, never live cluster credentials — a meaningfully
smaller blast radius if a CI runner is ever compromised, since it
literally cannot reach the cluster at all, only propose a Git change that
ArgoCD (running IN the cluster, pulling rather than being pushed to) then
applies.

## Sync waves and health checks
See `argocd-application.yaml`'s inline comments for the sync-wave pattern
and why this repo doesn't currently need custom Lua health checks (every
resource kind used is one ArgoCD assesses health for natively).

## Troubleshooting / interview questions
See each file's own header comments.
