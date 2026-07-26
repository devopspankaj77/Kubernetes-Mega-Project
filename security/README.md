# security/

Four independent security layers, each solving a different problem.
Understanding WHICH layer catches WHAT is the single most-asked interview
theme for this folder.

```
security/
├── cert-manager-clusterissuer.yaml   Automated TLS cert issuance (referenced by kubernetes/base/ingress/)
├── kyverno/                           Admission-time policy (YAML-native)
├── opa-gatekeeper/                    Admission-time policy (Rego-based) — alternative to Kyverno
└── falco/                             Runtime threat detection (eBPF syscall monitoring)
```

## The layered model
| Layer | Question it answers | When it acts | Example in this repo |
|---|---|---|---|
| Pod Security Standards (`Namespace/namespace.yaml`) | Does this pod's securityContext meet a baseline? | Admission | Blocks a container missing `runAsNonRoot` |
| Kyverno / OPA Gatekeeper (this folder) | Does this resource meet OUR org-specific rules? | Admission | Blocks an image not from our registry |
| NetworkPolicy (`kubernetes/base/networkpolicy/`) | Can this pod talk to that pod? | Runtime, every packet | Blocks anything but backend reaching MySQL |
| Falco (this folder) | Is a RUNNING container doing something it shouldn't? | Runtime, every syscall | Alerts on an unexpected shell in the backend container |

None of these four substitute for another — a fully compliant, correctly
network-restricted pod can still be compromised via an application-layer
vulnerability (a dependency RCE), which is exactly the gap Falco closes;
none of the admission-time tools can see it because the manifest itself
was never the problem.

## Kyverno vs OPA Gatekeeper — pick one for a real deployment
Both are included here to demonstrate the patterns (per the spec), but
running both simultaneously in a real cluster means double the policy
maintenance burden and two separate audit surfaces for overlapping rules.
See `opa-gatekeeper/require-labels-constrainttemplate.yaml`'s interview
question section for the actual decision criteria.

## Install order
```bash
# 1. cert-manager (independent of the policy engines)
helm repo add jetstack https://charts.jetstack.io
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true
kubectl apply -f security/cert-manager-clusterissuer.yaml

# 2. Kyverno (pick this OR Gatekeeper, not both, for a real cluster)
helm repo add kyverno https://kyverno.github.io/kyverno/
helm install kyverno kyverno/kyverno -n kyverno --create-namespace
kubectl apply -f security/kyverno/

# 2 (alt). OPA Gatekeeper
helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
helm install gatekeeper gatekeeper/gatekeeper -n gatekeeper-system --create-namespace
kubectl apply -f security/opa-gatekeeper/
# wait for CRDs before applying Constraints — see file header comments

# 3. Falco
helm repo add falcosecurity https://falcosecurity.github.io/charts
kubectl create namespace falco
kubectl apply -f security/falco/webapp-custom-rules.yaml
helm install falco falcosecurity/falco -n falco -f security/falco/falco-values.yaml \
  --set falcosidekick.config.slack.webhookurl="$SLACK_WEBHOOK"
```

## Golden rule for every policy in this folder
**New admission policies deploy in Audit/dryrun mode first.** Every
Kyverno/Gatekeeper file in this folder documents its own rollout risk
level in its header comments — some (host namespace blocking) are safe to
hard-enforce immediately; others (label requirements) need a real audit
pass against existing resources first. Don't flip the switch without
reading the specific file's guidance.

## Troubleshooting / interview questions
See each file's own header comments — failure modes differ meaningfully
between Kyverno, Gatekeeper, and Falco (different CRDs, different places
to look for violations/alerts).
