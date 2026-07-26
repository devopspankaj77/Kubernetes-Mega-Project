# kubernetes/base/networkpolicy/

## The traffic matrix this implements
| From | To | Port | Allowed by |
|---|---|---|---|
| ingress-nginx namespace | frontend | 8080 | `allow-ingress-to-frontend-backend.yaml` |
| ingress-nginx namespace | backend | 3000 | `allow-ingress-to-frontend-backend.yaml` |
| backend | mysql | 3306 | `allow-backend-to-mysql.yaml` (ingress side) + `allow-egress.yaml` (egress side) |
| backend | internet | 443 | `allow-egress.yaml` |
| any pod | kube-dns | 53 | `allow-egress.yaml` |
| **everything else** | **everything else** | — | **denied** by `default-deny-all.yaml` |

Notably absent: frontend → backend, and anything → mysql except backend.
Neither is a gap — the browser calls `/api/*` directly through the
Ingress (path-routed straight to the backend Service), so the frontend
pod itself never needs to originate a connection to the backend.

## Apply as a unit
```bash
kubectl apply -k kubernetes/base/networkpolicy/
```
Never apply `default-deny-all.yaml` alone without the allow-* policies in
the same operation — see that file's own troubleshooting notes.

## Verify enforcement (don't just trust the YAML)
```bash
# From a temporary debug pod with no special labels, this should HANG/FAIL:
kubectl run netpol-test --rm -it --image=busybox:1.36.1 -n webapp-prod \
  -- wget -qO- --timeout=3 mysql.webapp-prod.svc.cluster.local:3306

# From an actual backend pod, this should succeed:
kubectl exec -n webapp-prod deploy/backend -- \
  node -e "require('net').connect(3306,'mysql.webapp-prod.svc.cluster.local').on('connect',()=>{console.log('OK');process.exit(0)})"
```

## Prerequisite
Your CNI must actually ENFORCE NetworkPolicy (Calico, Cilium, GKE
Dataplane V2, EKS with the VPC CNI's network policy add-on, AKS with
Azure CNI + Calico). Plain Flannel does not enforce these — the objects
apply successfully but have zero effect. Verify with the debug-pod test
above, don't assume from `kubectl apply` succeeding.

## Interview questions
- Why does a database need NetworkPolicy restriction if it already has
  password authentication?
- Why must both an ingress rule (destination) and egress rule (source)
  exist for one logical connection?
- What's the operational risk of applying `default-deny-all` without the
  matching allow policies in the same change?
