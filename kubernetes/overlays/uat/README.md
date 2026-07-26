# kubernetes/overlays/uat/

User Acceptance Testing — often reviewed by real business
stakeholders/customers, not just engineers. TLS is real (production
cert-manager issuer), and scale/resource sizing closely resembles prod so
sign-off is meaningful, without literally running at prod cost.

| Setting | Base | UAT override |
|---|---|---|
| Namespace | (n/a) | `webapp-uat` |
| Replicas | 3 / 3 | 2 / 2 |
| Image tag | `1.4.2` (pinned) | `1.4.2-rc.3` (same pinned RC promoted from QA) |
| cert-manager issuer | `letsencrypt-prod` | `letsencrypt-prod` (real, browser-trusted — unlike dev/qa) |
| Ingress host | `webapp.example.com` | `uat.webapp.example.com` |

## Apply
```bash
kubectl apply -k kubernetes/overlays/uat
```

## Why UAT uses the production cert-manager issuer, unlike dev/qa
Dev and QA use `letsencrypt-staging` specifically to avoid burning
Let's Encrypt's production rate limits during high-frequency iteration
(every commit for dev, every RC for QA). UAT deploys far less frequently
— once per release candidate, reviewed by people OUTSIDE engineering who
shouldn't have to click through a browser TLS warning to evaluate a build.

## Promotion flow this implies
The image tag (`1.4.2-rc.3`) must be IDENTICAL between `qa/kustomization
.yaml` and this file at any given moment — UAT is meant to validate the
EXACT build QA already approved, not a newer one that snuck in. See
`cicd/README.md` for how the pipeline enforces this (the same
`newTag` value is propagated by the promotion job, never re-typed by hand
per environment).
