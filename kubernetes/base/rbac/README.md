# kubernetes/base/rbac/

| File | Scope | Wired into base kustomization? |
|---|---|---|
| `serviceaccounts.yaml` | namespaced | yes |
| `role-rolebinding.yaml` | namespaced | yes |
| `clusterrole-clusterrolebinding.yaml` | cluster-scoped | **no — apply separately** (see file header) |

## Apply
```bash
kubectl apply -k .                                          # serviceaccounts + role/rolebinding
kubectl apply -f clusterrole-clusterrolebinding.yaml         # cluster-scoped, separate
```

## Design principles applied throughout
1. **One ServiceAccount per workload** — never share `default`.
2. **`automountServiceAccountToken: false`** for any pod that doesn't call
   the Kubernetes API (backend/frontend/mysql all get this).
3. **Verb-by-verb least privilege** for the CI/CD deployer Role — no
   `delete`, no secret writes, explicitly NOT the built-in `edit`
   ClusterRole.
4. **Human access via Group binding** (`namespace-viewer`), not individual
   named users — scales with your IdP/SSO group membership instead of
   hand-editing RoleBindings per employee.

## Verify a binding actually works before trusting it
```bash
kubectl auth can-i create deployments \
  --as=system:serviceaccount:webapp-prod:cicd-deployer-sa -n webapp-prod
kubectl auth can-i delete secrets \
  --as=system:serviceaccount:webapp-prod:cicd-deployer-sa -n webapp-prod   # should be "no"
```

## Interview questions
- Role vs ClusterRole — when is each appropriate?
- Why disable automountServiceAccountToken by default?
- Why not just grant the built-in `edit` ClusterRole to a CI/CD pipeline?
- How would you audit "who can read Secrets in this namespace" across a
  real cluster?
