# kubernetes/

Raw Kubernetes manifests, managed via Kustomize. The Helm-based
alternative to this entire folder lives in `../helm/` — see
`../helm/README.md` for when to reach for which.

## Structure
```
kubernetes/
├── base/           Production-shaped foundation — see base/README.md
└── overlays/
    ├── dev/         Minimal, mutable tags, fast iteration
    ├── qa/          Pinned RC tags, auto-deployed after dev
    ├── uat/         Business sign-off, real TLS
    ├── stage/       Near-prod scale, operational readiness validation
    └── prod/        Thinnest overlay — base already IS prod shape
```

## The core idea
`base/` is written to production standard throughout — every probe,
security context, resource request, and NetworkPolicy rule targets what
production actually needs. Every overlay other than `prod/` is a
DOWNWARD delta (smaller resources, relaxed constraints, mutable tags) —
see `overlays/prod/README.md`'s interview question for why that
direction of patching (start strict, relax for lower environments) beats
the reverse (start loose, harden for prod).

## Quick reference
```bash
kubectl kustomize kubernetes/base/                  # inspect the foundation
kubectl kustomize kubernetes/overlays/dev/            # inspect one environment, fully rendered
kubectl apply -k kubernetes/overlays/dev/              # actually deploy it
```

See `base/README.md` and each `overlays/<env>/README.md` for full detail.
