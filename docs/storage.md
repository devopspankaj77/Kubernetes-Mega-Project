# Storage

## MySQL StatefulSet volume lifecycle

```mermaid
flowchart TD
    Start([Pod mysql-0 scheduled]) --> Init[initContainer: fix-permissions<br/>chown 999:999 /var/lib/mysql]
    Init --> PVCCheck{PVC mysql-data-mysql-0<br/>already exists?}
    PVCCheck -->|No — first deploy| Provision[StorageClass webapp-fast-ssd<br/>dynamically provisions a new<br/>cloud disk, WaitForFirstConsumer]
    PVCCheck -->|Yes — pod rescheduled| Reattach[Existing PVC reattaches<br/>to wherever mysql-0 lands]
    Provision --> Mount[Volume mounted at /var/lib/mysql]
    Reattach --> Mount
    Mount --> InitDB{/var/lib/mysql<br/>empty?}
    InitDB -->|Yes| RunInit[Run docker-entrypoint-initdb.d/<br/>*.sql scripts]
    InitDB -->|No — existing data| SkipInit[Skip init scripts,<br/>start mysqld directly]
    RunInit --> Ready([mysqld ready,<br/>startupProbe passes])
    SkipInit --> Ready

    style Provision fill:#d5e8f9
    style Ready fill:#d5f9d8
```

## What happens on deletion (reclaimPolicy: Retain)

```mermaid
flowchart LR
    Delete["kubectl delete pvc<br/>mysql-data-mysql-0"] --> PVCGone[PVC object deleted]
    PVCGone --> PVStatus[Underlying PV status:<br/>Released, NOT Deleted]
    PVStatus --> Orphan[Cloud disk still exists,<br/>orphaned — billed, recoverable]
    Orphan --> Manual[Requires manual operator action<br/>to either recover data or<br/>truly delete the disk]

    style Orphan fill:#fff3cd
```

This is a deliberate tradeoff — see `kubernetes/base/storage/
storageclass.yaml`'s interview question: `reclaimPolicy: Retain` trades a
small ongoing storage cost (an orphaned disk until manually cleaned up)
for "an accidental `kubectl delete` doesn't permanently destroy customer
data with zero recovery path."

## Cross-cloud storage mapping

| Repo's generic StorageClass field | AWS (EBS CSI) | Azure (Disk CSI) | GCP (PD CSI) |
|---|---|---|---|
| `provisioner` | `ebs.csi.aws.com` | `disk.csi.azure.com` | `pd.csi.storage.gke.io` |
| `parameters.type`/`skuName` | `gp3` | `Premium_LRS` | `pd-ssd` |

See `kubernetes/base/storage/storageclass.yaml`'s header comment for the
full per-cloud parameter blocks, and `deployment-guide.md` for the
end-to-end per-cloud setup.

## Why WaitForFirstConsumer

```mermaid
sequenceDiagram
    participant PVC as PVC (WaitForFirstConsumer)
    participant Sched as Scheduler
    participant Pod as mysql-0 Pod
    participant CSI as CSI Driver

    Note over PVC: PVC created, binding DEFERRED
    Sched->>Pod: schedule to Node in us-east-1b
    Pod->>PVC: pod now exists, triggers binding
    PVC->>CSI: provision volume — in us-east-1b,<br/>matching the pod's actual AZ
    CSI-->>Pod: volume attached successfully
```
Without `WaitForFirstConsumer` (i.e. the default `Immediate` mode), the
volume could provision in a different AZ than wherever the scheduler
later places the pod — an EBS/Azure Disk/PD volume can't attach
cross-AZ, producing the classic "volume node affinity conflict" error.
