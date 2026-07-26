# kubernetes/base/storage/

## Files
| File | Purpose |
|---|---|
| `storageclass.yaml` | Dynamic provisioning definition (cloud disk type, binding mode, reclaim policy) |
| `mysql-headless-service.yaml` | Stable per-pod DNS identity, required by the StatefulSet |
| `mysql-statefulset.yaml` | MySQL itself — the actual database workload |
| `pv-pvc-static-example.yaml` | Reference pattern for static/RWX storage (NOT used by MySQL) |

## Apply order
```bash
kubectl apply -f storageclass.yaml
kubectl apply -f mysql-headless-service.yaml
kubectl apply -f mysql-statefulset.yaml
# or, via Kustomize (recommended, handles ordering automatically):
kubectl apply -k .
```

## Production reality check
This StatefulSet gives you a **single-instance MySQL** with durable
per-pod storage — appropriate for dev/qa/small production workloads. It is
**not** a highly-available MySQL cluster (see the StatefulSet's
troubleshooting section for why `replicas: 3` doesn't give you that for
free). For real production HA, choose one:

1. **Managed database** (RDS / Cloud SQL / Azure Database for MySQL) —
   recommended default for most teams; offload replication, backups,
   patching, and failover to the cloud provider. The Deployment/backend
   just points `DB_HOST` at the managed endpoint instead of
   `mysql.webapp-prod.svc.cluster.local`.
2. **A dedicated MySQL Kubernetes Operator** (Percona XtraDB Cluster
   Operator, Oracle MySQL Operator) if you have a hard requirement to run
   the database in-cluster — these operators handle Group Replication,
   automated failover, and backups correctly; hand-rolling that on top of
   a plain StatefulSet is a common and costly mistake.

## Troubleshooting
See header comments in each file — StatefulSet-specific failure modes
(ordinal/PVC binding, permission errors, scaling misconceptions) are
documented in detail in `mysql-statefulset.yaml`.

## Interview questions
- StatefulSet vs Deployment — what specifically does StatefulSet guarantee?
- WaitForFirstConsumer vs Immediate volume binding — why does it matter in
  multi-AZ clusters?
- Why Retain instead of Delete reclaim policy for a database's StorageClass?
- Does scaling a MySQL StatefulSet give you replication? Why or why not?
