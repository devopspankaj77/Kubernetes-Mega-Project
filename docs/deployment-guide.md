# Deployment Guide: Minikube → AKS → EKS → GKE

Deploy locally first (Minikube) to validate the whole stack cheaply and
fast, THEN move to a real cloud. Don't skip Minikube — it catches most
manifest-level bugs in minutes instead of after a 10-minute AKS/EKS/GKE
cluster provision.

---

## Part 1: Minikube (local validation)

### 1.1 Prerequisites
```bash
minikube version   # v1.33+
kubectl version --client
helm version
```

### 1.2 Start the cluster
```bash
minikube start --cpus=4 --memory=8192 --driver=docker \
  --kubernetes-version=v1.30.0

# Required addons
minikube addons enable metrics-server     # HPA needs this — see scripts/verify.sh
minikube addons enable ingress            # nginx Ingress controller
minikube addons enable storage-provisioner
```

### 1.3 Point Docker at Minikube's daemon (build images directly into the cluster, skip a registry)
```bash
eval $(minikube docker-env)
./scripts/build.sh --tag local     # builds frontend/backend/mysql-app:local INTO Minikube's Docker
```

### 1.4 Adjust image references for local, registry-less use
Minikube doesn't have `your-registry.example.com` — for local testing,
patch the dev overlay's `images:` transformer to point at the untagged
local images and set `imagePullPolicy: Never` (already the case via
`IfNotPresent`, but `Never` is more explicit for a fully offline loop):
```bash
# quick one-off local override, don't commit this:
cd kubernetes/overlays/dev
kustomize edit set image \
  your-registry.example.com/frontend=frontend:local \
  your-registry.example.com/backend=backend:local \
  your-registry.example.com/mysql-app=mysql-app:local
```

### 1.5 Pre-flight and deploy
```bash
cd ../../..   # repo root
./scripts/verify.sh          # expect warnings for cert-manager/Prometheus/ArgoCD CRDs — not installed yet, that's fine for a first pass
kubectl apply -f Namespace/priorityclass.yaml
./scripts/deploy.sh dev
./scripts/healthcheck.sh dev
```

### 1.6 Access the app
```bash
minikube tunnel   # in a separate terminal — exposes LoadBalancer/Ingress on localhost
# or:
kubectl port-forward -n webapp-dev svc/frontend 8080:8080 &
kubectl port-forward -n webapp-dev svc/backend 3000:3000 &
curl http://localhost:8080/healthz
curl http://localhost:3000/api/health
```

### 1.7 (Optional) install the full stack locally too
```bash
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace -f monitoring/prometheus/kube-prometheus-stack-values.yaml
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true
# Minikube has no real DNS/public IP — cert-manager's HTTP-01 challenge
# won't succeed here; skip TLS validation locally, it's a cloud-only concern.
```

### Minikube-specific troubleshooting
- **`ImagePullBackOff` despite building locally**: you forgot `eval $(minikube docker-env)` before `./scripts/build.sh`, or ran it in a different terminal that doesn't have that env var set.
- **PVC stuck Pending**: `minikube addons enable storage-provisioner` wasn't enabled, or the StorageClass name in `kubernetes/base/storage/storageclass.yaml` (`webapp-fast-ssd`) doesn't match Minikube's default (`standard`) — for local use, patch the StatefulSet's `storageClassName` to `standard` via a dev-overlay patch.
- **HPA shows `<unknown>`**: metrics-server addon not enabled.

---

## Part 2: Azure Kubernetes Service (AKS)

### 2.1 Create the cluster
```bash
az group create --name webapp-platform-rg --location eastus

az aks create \
  --resource-group webapp-platform-rg \
  --name webapp-platform-aks \
  --node-count 3 \
  --node-vm-size Standard_D4s_v5 \
  --kubernetes-version 1.30 \
  --network-plugin azure \
  --network-policy calico \
  --enable-managed-identity \
  --generate-ssh-keys

az aks get-credentials --resource-group webapp-platform-rg --name webapp-platform-aks
```
`--network-policy calico` is not optional — see
`kubernetes/base/networkpolicy/README.md`'s prerequisite note; AKS's
default `kubenet`/Azure CNI without this flag does NOT enforce
NetworkPolicy at all (the objects apply successfully but do nothing).

### 2.2 Container registry (ACR) — attach so no imagePullSecret is needed
```bash
az acr create --resource-group webapp-platform-rg --name webapplatformacr --sku Standard
az aks update --resource-group webapp-platform-rg --name webapp-platform-aks \
  --attach-acr webapplatformacr

# Build and push (update REGISTRY in scripts/build.sh's default or override):
REGISTRY=webapplatformacr.azurecr.io ./scripts/build.sh --push
```

### 2.3 StorageClass
Base's `storageclass.yaml` targets AWS EBS by default — patch for Azure
Disk per its own header comment:
```yaml
provisioner: disk.csi.azure.com
parameters:
  skuName: Premium_LRS
```
Apply this as an overlay-level patch (or edit `kubernetes/base/storage/
storageclass.yaml` directly if this cluster is AKS-only).

### 2.4 Ingress + cert-manager
```bash
helm install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true
kubectl apply -f security/cert-manager-clusterissuer.yaml
```
Point your DNS (`webapp.example.com`) at the Ingress controller's
`EXTERNAL-IP` (`kubectl get svc -n ingress-nginx`) before applying — the
ACME HTTP-01 challenge needs it resolvable first.

### 2.5 Secrets — Azure Key Vault instead of AWS Secrets Manager
`kubernetes/base/secret/external-secrets/external-secrets.yaml` is
written for AWS Secrets Manager; for AKS, swap the `SecretStore`
provider block to:
```yaml
provider:
  azurekv:
    vaultUrl: "https://webapp-platform-kv.vault.azure.net"
    authType: ManagedIdentity
```

### 2.6 Deploy
```bash
./scripts/verify.sh
kubectl apply -f Namespace/priorityclass.yaml
kubectl apply -f kubernetes/base/rbac/clusterrole-clusterrolebinding.yaml
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f monitoring/prometheus/kube-prometheus-stack-values.yaml
./scripts/deploy.sh prod
./scripts/healthcheck.sh prod
```

### AKS-specific troubleshooting
- **NetworkPolicy applies but has no effect**: cluster wasn't created with `--network-policy calico` (or Azure NPM) — this can't be added after cluster creation without recreating node pools.
- **ACR pull fails despite `--attach-acr`**: attachment can take a few minutes to propagate; retry, or check `az aks check-acr`.

---

## Part 3: Amazon EKS

### 3.1 Create the cluster (via eksctl)
```bash
eksctl create cluster \
  --name webapp-platform-eks \
  --region us-east-1 \
  --version 1.30 \
  --nodegroup-name standard-workers \
  --node-type m6i.xlarge \
  --nodes 3 --nodes-min 3 --nodes-max 6 \
  --with-oidc \
  --managed
```
`--with-oidc` is required — it's the prerequisite for IRSA (IAM Roles for
Service Accounts), used throughout this repo for ECR pulls, External
Secrets' AWS Secrets Manager access, and the ALB controller.

### 3.2 Install the VPC CNI's NetworkPolicy support
```bash
kubectl set env daemonset aws-node -n kube-system ENABLE_NETWORK_POLICY=true
```
Same prerequisite reasoning as AKS's `--network-policy calico` — without
this, `kubernetes/base/networkpolicy/` applies but doesn't enforce.

### 3.3 ECR + IRSA for image pulls
```bash
aws ecr create-repository --repository-name frontend
aws ecr create-repository --repository-name backend
aws ecr create-repository --repository-name mysql-app

REGISTRY="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com"
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "$REGISTRY"
REGISTRY="$REGISTRY" ./scripts/build.sh --push
```
EKS nodes' IAM role already has ECR pull permissions by default via the
managed node group — no `imagePullSecrets` needed, same benefit as AKS's
attached ACR.

### 3.4 StorageClass (EBS CSI — this repo's default, no patch needed)
```bash
eksctl create addon --cluster webapp-platform-eks --name aws-ebs-csi-driver \
  --service-account-role-arn "$(aws iam list-roles --query "Roles[?RoleName=='AmazonEKS_EBS_CSI_DriverRole'].Arn" --output text)"
```
`kubernetes/base/storage/storageclass.yaml` already targets
`ebs.csi.aws.com` by default — this is the repo's baseline cloud.

### 3.5 Ingress — AWS Load Balancer Controller
```bash
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system --set clusterName=webapp-platform-eks
```
For a real EKS deployment, swap `kubernetes/base/ingress/ingress.yaml`'s
`ingressClassName: nginx` for `alb`, and its annotations for ALB
equivalents — see that file's own header comment for the exact
`alb.ingress.kubernetes.io/*` annotation set (already documented there as
the cloud-native alternative to nginx-ingress).

### 3.6 IRSA for External Secrets → AWS Secrets Manager
```bash
eksctl create iamserviceaccount \
  --cluster webapp-platform-eks --namespace webapp-prod \
  --name external-secrets-sa \
  --attach-policy-arn arn:aws:iam::aws:policy/SecretsManagerReadWrite \
  --approve
```
This matches `kubernetes/base/secret/external-secrets/external-secrets.yaml`'s
`serviceAccountRef: external-secrets-sa` exactly — no manifest changes
needed for EKS, since this repo's ESO example was already written AWS-first.

### 3.7 Deploy
```bash
./scripts/verify.sh
kubectl apply -f Namespace/priorityclass.yaml
kubectl apply -f kubernetes/base/rbac/clusterrole-clusterrolebinding.yaml
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f monitoring/prometheus/kube-prometheus-stack-values.yaml
./scripts/deploy.sh prod
./scripts/healthcheck.sh prod
```

### EKS-specific troubleshooting
- **Pods stuck Pending with "0/3 nodes are available: insufficient cpu"**: the managed node group's instance type is undersized for this repo's `ResourceQuota`/HPA ceilings — resize or add a node group.
- **IRSA "not authorized" errors**: the ServiceAccount's `eks.amazonaws.com/role-arn` annotation (added automatically by `eksctl create iamserviceaccount`) must match exactly what `external-secrets.yaml`'s `serviceAccountRef` expects.

---

## Part 4: Google Kubernetes Engine (GKE)

### 4.1 Create the cluster
```bash
gcloud container clusters create webapp-platform-gke \
  --region us-central1 \
  --num-nodes 1 \
  --machine-type e2-standard-4 \
  --enable-dataplane-v2 \
  --workload-pool="$(gcloud config get-value project).svc.id.goog" \
  --cluster-version 1.30
```
`--enable-dataplane-v2` is GKE's Cilium-based dataplane — it's what makes
`kubernetes/base/networkpolicy/` actually enforce; GKE's older
non-Dataplane-V2 clusters need `--enable-network-policy` instead (Calico
add-on) if you're not on Dataplane V2.

### 4.2 Artifact Registry + Workload Identity for image pulls
```bash
gcloud artifacts repositories create webapp-platform \
  --repository-format=docker --location=us-central1

REGISTRY="us-central1-docker.pkg.dev/$(gcloud config get-value project)/webapp-platform"
gcloud auth configure-docker us-central1-docker.pkg.dev
REGISTRY="$REGISTRY" ./scripts/build.sh --push
```

### 4.3 StorageClass (GCE PD CSI)
```yaml
provisioner: pd.csi.storage.gke.io
parameters:
  type: pd-ssd
```
Patch `kubernetes/base/storage/storageclass.yaml` accordingly (or
overlay-patch it, same pattern as the AKS section above).

### 4.4 Ingress — GKE Ingress or nginx
GKE ships a native Ingress controller (GCLB-backed); this repo's
`ingressClassName: nginx` still works fine if you instead install
ingress-nginx via Helm (simpler parity with the other three clouds and
Minikube — recommended for consistency across this guide):
```bash
helm install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true
kubectl apply -f security/cert-manager-clusterissuer.yaml
```

### 4.5 Workload Identity for External Secrets → GCP Secret Manager
```bash
gcloud iam service-accounts create external-secrets-gsa

gcloud projects add-iam-policy-binding "$(gcloud config get-value project)" \
  --member="serviceAccount:external-secrets-gsa@$(gcloud config get-value project).iam.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"

gcloud iam service-accounts add-iam-policy-binding \
  "external-secrets-gsa@$(gcloud config get-value project).iam.gserviceaccount.com" \
  --role roles/iam.workloadIdentityUser \
  --member "serviceAccount:$(gcloud config get-value project).svc.id.goog[webapp-prod/external-secrets-sa]"

kubectl annotate serviceaccount external-secrets-sa -n webapp-prod \
  "iam.gke.io/gcp-service-account=external-secrets-gsa@$(gcloud config get-value project).iam.gserviceaccount.com"
```
Also swap `external-secrets.yaml`'s `SecretStore` provider block to
`gcpsm:` per External Secrets Operator's GCP provider docs.

### 4.6 Deploy
```bash
./scripts/verify.sh
kubectl apply -f Namespace/priorityclass.yaml
kubectl apply -f kubernetes/base/rbac/clusterrole-clusterrolebinding.yaml
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f monitoring/prometheus/kube-prometheus-stack-values.yaml
./scripts/deploy.sh prod
./scripts/healthcheck.sh prod
```

### GKE-specific troubleshooting
- **NetworkPolicy has no effect**: cluster wasn't created with `--enable-dataplane-v2` (or `--enable-network-policy` on older cluster versions) — same class of issue as AKS/EKS, check first before debugging the policy YAML itself.
- **Workload Identity "permission denied"**: the GSA↔KSA binding (step 4.5) is the most commonly missed step — verify with `gcloud iam service-accounts get-iam-policy`.

---

## Cross-cloud summary table

| Concern | Minikube | AKS | EKS | GKE |
|---|---|---|---|---|
| NetworkPolicy enforcement | built-in (Docker driver + Calico via ingress addon, verify) | requires `--network-policy calico` at creation | requires `ENABLE_NETWORK_POLICY=true` on aws-node | requires `--enable-dataplane-v2` |
| Image registry | local Docker daemon | ACR (`--attach-acr`) | ECR (node IAM role) | Artifact Registry |
| StorageClass provisioner | `k8s.io/minikube-hostpath` | `disk.csi.azure.com` | `ebs.csi.aws.com` (repo default) | `pd.csi.storage.gke.io` |
| Workload → cloud IAM | n/a | Managed Identity | IRSA | Workload Identity |
| Secrets manager | none (plain Secret) | Azure Key Vault | AWS Secrets Manager (repo default) | GCP Secret Manager |

This repo's manifests default to **AWS** conventions (EBS StorageClass,
AWS Secrets Manager `SecretStore`) since that's the most common baseline
— the Azure/GKE sections above are the deltas from that baseline, not a
full parallel manifest set, to avoid maintaining four drifting copies of
every file.
