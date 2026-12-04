# GPU-IAC

Terraform examples and reusable modules for GPU Kubernetes infrastructure and
workload identity. GKE is the only complete cluster implementation currently
wired to an environment root. AWS and Azure contain reusable workload identity
modules, not complete EKS or AKS deployments.

> **Before applying:** this repository is a starting point, not a production
> security or availability blueprint. Review the plan, network exposure, IAM
> permissions, quotas, state backend, and cost for your account.

## What is implemented

| Cloud | Available code | Status |
|---|---|---|
| Google Cloud | GKE, custom VPC/subnet, Cloud NAT, system and GPU node pools, optional bucket, optional Workload Identity | Used by the `dev`, `pre`, `staging`, and `prd` roots |
| AWS | EKS IRSA role module | Identity module only; requires an existing EKS OIDC provider and cluster |
| Azure | AKS federated identity module | Identity module only; requires an existing AKS cluster with OIDC issuer and Workload Identity enabled |

The Compute Engine GPU VM code is present as a module but is not currently
called by the GCP provider root. The environment roots deploy GKE.

## Repository layout

```text
environments/
  dev/                  GKE development configuration and GPU smoke-test pod
  pre/                  GKE preproduction configuration
  staging/              GKE staging configuration
  prd/                  GKE production configuration
providers/
  gcp/                  Shared GCP provider and environment resources
  aws/                  AWS provider configuration
  azure/                AzureRM provider configuration
modules/
  gcp/
    gke/                GKE cluster and optional Google service account
    gpu-nodepool/       GKE GPU node pool
    network/            VPC, subnet, Cloud Router, and Cloud NAT
    compute_vm/         Optional Compute Engine GPU VM code (not wired in)
  aws/eks/workload-identity/   IRSA role and policy attachments
  azure/aks/workload-identity/ Federated credential and managed identity
```

Each environment is a standalone Terraform root. The GCP environment roots
call the shared `providers/gcp` module; environment-specific values belong in
that environment's local `terraform.tfvars`.

## Architecture

```mermaid
flowchart LR
  Env["Environment root<br/>dev / pre / staging / prd"] --> GCP["Shared GCP provider module"]
  GCP --> Net["Custom VPC and subnet<br/>Pod/service secondary ranges"]
  Net --> NAT["Cloud Router and NAT<br/>private-node egress"]
  GCP --> Cluster["GKE cluster<br/>private nodes"]
  Cluster --> System["System node pool<br/>COS Containerd"]
  Cluster --> GPU["GPU node pool<br/>COS Containerd, GPU taint"]
  Cluster -. "when Workload Identity is configured" .-> WI["GKE Workload Identity pool"]
  KSA["Kubernetes service account<br/>created in the cluster"] --> WI
  WI --> GSA["Google service account<br/>namespace-specific IAM binding"]
  GSA --> Bucket["Optional private model bucket<br/>objectViewer when configured"]
```

GKE nodes use private IP addresses and the subnet enables Private Google
Access. Cloud NAT provides outbound access for image pulls and other internet
egress. The GKE control-plane endpoint is currently configured as public
(`enable_private_endpoint = false`); production deployments should assess
private endpoint access or restrict the endpoint with authorized networks.

Workload Identity is enabled only when `workload_identity` is configured. The
GKE module enables the project workload pool, and the system and GPU node pools
use `GKE_METADATA`. Terraform creates the Google service account and grants
`roles/iam.workloadIdentityUser` for each configured namespace. If a bucket is
configured, that Google service account receives `roles/storage.objectViewer`.
Terraform does **not** create Kubernetes namespaces or Kubernetes service
accounts.

### Workload identity across clouds

```mermaid
flowchart LR
  subgraph GCP["GKE - implemented with environment roots"]
    GKSA["Kubernetes service account"] --> GKEOIDC["GKE metadata server / workload pool"]
    GKEOIDC --> GSA["Google service account"]
    GSA --> GCPResource["Google Cloud IAM resources"]
  end
  subgraph AWS["EKS - reusable identity module only"]
    AKSA["Kubernetes service account"] --> EKSOIDC["Existing EKS OIDC provider"]
    EKSOIDC --> IAMRole["Namespace-scoped IAM role"]
    IAMRole --> AWSPolicy["Attached AWS policies"]
  end
  subgraph Azure["AKS - reusable identity module only"]
    ZKSA["Kubernetes service account"] --> AKSOIDC["Existing AKS OIDC issuer"]
    AKSOIDC --> FIC["Federated identity credential"]
    FIC --> UAMI["User-assigned managed identity"]
    UAMI --> AzureRBAC["Azure role assignment"]
  end
```

## Prerequisites

- Terraform `>= 1.5`.
- A Google Cloud project with billing enabled and the required APIs enabled,
  including Compute Engine, Kubernetes Engine, IAM, and Cloud Storage when a
  bucket is used.
- Google Cloud credentials available to Terraform (for example, Application
  Default Credentials) and permissions to create the configured resources.
- Sufficient GPU quota and capacity in the selected region and zones. Quota
  availability does not guarantee that a GPU machine is available.
- `gcloud` and `kubectl` for cluster access and Kubernetes resource management.

For local development, authenticate Terraform with Application Default
Credentials:

```powershell
gcloud auth application-default login
```

AWS identity module consumers also need an EKS OIDC provider and permission to
create IAM roles and policy attachments. Azure identity module consumers need
an AKS OIDC issuer, an Azure resource group, and permission to create managed
identities, federated credentials, and role assignments.

## Configure and deploy GKE

Create a local `terraform.tfvars` in the environment directory you intend to
use. `.tfvars` files are ignored by Git; do not commit credentials, private
keys, or other sensitive values.

Example values (replace placeholders with your environment's values):

```hcl
context = {
  project_id    = "YOUR_GCP_PROJECT_ID"
  environment   = "dev"
  region        = "YOUR_GCP_REGION"
  zone          = "YOUR_GCP_ZONE"
  application   = "gpu"
  team_name     = "YOUR_TEAM"
  business_unit = "YOUR_BUSINESS_UNIT"
  owner         = "team@example.com"
  cost_center   = "YOUR_COST_CENTER"
}

metadata = {
  created_by   = "team@example.com"
  managed_by   = "terraform"
  repository   = "GPU-IAC"
  support_team = "YOUR_SUPPORT_TEAM"
  compliance   = "YOUR_COMPLIANCE_LABEL"
}

gpu = {
  node_count   = 1
  machine_type = "g2-standard-4"
  gpu_type     = "nvidia-l4"
  gpu_count    = 1
}

subnet_cidr     = "10.10.0.0/16"
pods_cidr       = "10.20.0.0/16"
services_cidr   = "10.30.0.0/16"
bucket_name     = "YOUR_GLOBALLY_UNIQUE_BUCKET_NAME"
bucket_location = "YOUR_GCP_REGION"

gke_deletion_protection = false

workload_identity = {
  service_account_id         = "svc-gpu-workload"
  namespaces                 = ["model-serving", "batch"]
  kubernetes_service_account = "gpu-workload"
}
```

`dev` currently requires `gke_deletion_protection` and `workload_identity`.
The `pre`, `staging`, and `prd` roots expose the same settings; Workload
Identity defaults to disabled there until configured. Choose deletion
protection deliberately, especially for production. The dev root also contains
a bucket when `bucket_name` is non-null; choose a globally unique bucket name
you control or set it to `null` to skip bucket creation. Each environment's
subnet and secondary-range CIDRs, bucket name, and bucket location are
configured through that environment's `terraform.tfvars`, not its `main.tf`.

From the selected environment directory:

```powershell
Set-Location environments\dev
terraform init
terraform fmt -check
terraform validate
terraform plan -out=tfplan
terraform show -no-color tfplan
```

Review the plan for unexpected deletions, replacements, or access changes.
Regenerate the plan after every configuration change; never apply a stale plan.
When the reviewed plan is correct:

```powershell
terraform apply tfplan
```

Do not commit Terraform state files or saved plans. For team or production use,
configure a secured remote state backend with access control, encryption, and
locking before applying. Terraform state can contain sensitive resource data.

## Use GKE Workload Identity

After applying Terraform, create the Kubernetes service account in every
configured namespace and annotate it with the Google service account email.
For example, replace the placeholders and repeat for each namespace:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: YOUR_KUBERNETES_SERVICE_ACCOUNT
  namespace: YOUR_NAMESPACE
  annotations:
    iam.gke.io/gcp-service-account: YOUR_GOOGLE_SERVICE_ACCOUNT@YOUR_PROJECT_ID.iam.gserviceaccount.com
```

Apply the manifest with `kubectl apply -f <manifest.yaml>`. The workload
Deployment or Pod must use the same Kubernetes service account:

```yaml
spec:
  serviceAccountName: YOUR_KUBERNETES_SERVICE_ACCOUNT
```

Verify the node pool metadata mode after applying:

```powershell
gcloud container node-pools describe YOUR_GPU_NODE_POOL `
  --cluster YOUR_CLUSTER_NAME `
  --location YOUR_GKE_LOCATION `
  --format="yaml(config.workloadMetadataConfig)"
```

When Workload Identity is enabled, expect `mode: GKE_METADATA`. Verify the
Kubernetes service account in the namespace used by the workload with
`kubectl get serviceaccount YOUR_KUBERNETES_SERVICE_ACCOUNT -n YOUR_NAMESPACE`.

## AWS and Azure identity modules

These are starting points for existing clusters; neither module provisions a
Kubernetes cluster or Kubernetes service account.

### AWS EKS IRSA

Use `modules/aws/eks/workload-identity`. Provide the existing cluster's OIDC
provider ARN and issuer URL, the namespace list and service account name, a
role-name prefix, and only the IAM policy ARNs the workload needs. The module
creates one IAM role per namespace and returns role ARNs and annotations in
`service_account_annotations`.

### Azure AKS Workload Identity

Use `modules/azure/aks/workload-identity`. Enable the AKS OIDC issuer and
Workload Identity features on the existing cluster first. Provide the issuer
URL, namespaces, service account name, managed identity location/resource
group, and the target Azure RBAC scope and role. The module returns the managed
identity client ID. Annotate each Kubernetes service account with
`azure.workload.identity/client-id` and label workload pods with
`azure.workload.identity/use: "true"`.

## GPU options at a glance

These are example Google Cloud machine configurations, not defaults for every
environment. Prices are published USD references for `us-central1`, checked
2026-11-22. They are on-demand references, not the Spot price used by dev, and
exclude items such as boot disks, networking, taxes, and GKE management fees.
Prices and availability change; verify current rates before deployment. N1 GPU
prices are add-on costs, so include the N1 VM price as well.

| Tier | GPU and example GKE machine | vCPU/node | GPU memory | Interconnect | CUDA cores* | Published reference price* | Quick guidance |
|---|---|---:|---:|---|---:|---:|---|
| Low | NVIDIA T4; `n1-standard-4` + 1 T4 | 4 | 16 GB | PCIe Gen 3 | 2,560 | $0.35/GPU-hour **plus** N1 VM | Legacy option; verify support lifecycle before using. |
| Low | NVIDIA P4; `n1-standard-4` + 1 P4 | 4 | 8 GB | PCIe Gen 3 | 2,560 | $0.60/GPU-hour **plus** N1 VM | Legacy inference option; not recommended for a new cluster. |
| Low | NVIDIA L4; `g2-standard-4` | 4 | 24 GB | PCIe Gen 4 x16 | 7,424 | $0.7068/node-hour | Full L4 GPU; practical starting point for small inference workloads. |
| Low | NVIDIA RTX PRO 6000, 1/8 slice; `g4-standard-6` | 6 | 96 GB physical GPU; slice memory is fractional | PCIe Gen 5 | 24,064 physical | $0.6469/node-hour | Confirm the slice's memory and compute fit the model. |
| Mid | NVIDIA V100; `n1-standard-4` + 1 V100 | 4 | 16 GB | PCIe Gen 3; NVLink available | 5,120 | $2.48/GPU-hour **plus** N1 VM | Older architecture; compare newer options before selecting. |
| Mid | NVIDIA A100 40 GB; `a2-highgpu-1g` | 12 | 40 GB | PCIe Gen 4; NVLink | 6,912 | $3.6734/node-hour | More headroom for larger models or context; higher idle cost. |
| Mid | NVIDIA A100 80 GB; `a2-ultragpu-1g` | 12 | 80 GB | PCIe Gen 4; NVLink | 6,912 | $5.0688/node-hour | For workloads that need the extra memory. |
| Mid | NVIDIA RTX PRO 6000, full GPU; `g4-standard-48` | 48 | 96 GB | PCIe Gen 5 | 24,064 | $4.4999/node-hour | Modern high-memory option; more expensive than a fractional slice. |
| High | NVIDIA H100; `a3-highgpu-8g` | 208 | 80 GB per GPU; 8 GPUs/node | PCIe Gen 5; NVLink GPU fabric | 16,896 | $88.49/node-hour | Multi-GPU training or high-throughput serving. |
| High | NVIDIA H200; `a3-ultragpu-8g` | 224 | 141 GB per GPU; 8 GPUs/node | NVLink GPU fabric | 16,896 | $84.81/node-hour | Large-model memory and bandwidth; check regional availability. |
| High | NVIDIA B200; `a4-highgpu-8g` | 224 | 180 GB per GPU; 8 GPUs/node | NVLink GPU fabric | Not listed in cited spec | $64.44/node-hour Flex-start | Capacity-dependent Flex-start reference, not standard on-demand pricing. |

\* CUDA core counts describe the physical GPU. A fractional G4 node receives
only its configured share, not all physical GPU cores or memory.

Recommendations:

- Start with a full L4 (`g2-standard-4`) for small inference if its 24 GB fits
  the model. Consider a fractional G4 only after confirming the allocated
  memory and compute are sufficient.
- Use A100/H100/H200-class machines only when measured model or throughput
  requirements justify the additional cost. An idle GPU node continues to
  incur compute charges.
- G2/G4 accelerator-optimized machine types include their GPUs. N1 GPU pools
  require a compatible N1 machine type and explicit `guest_accelerator`
  configuration.
- G4 fractional pools require a sufficiently recent GKE Standard version
  (GKE 1.34.5-gke.1153000 or later for 1.34, or 1.35.3-gke.1389000 or later
  for 1.35+; verify current requirements). Check the
  [GKE GPU requirements](https://cloud.google.com/kubernetes-engine/docs/how-to/gpus)
  before using fractional G4 or other newer accelerators.
- T4 and P4 are legacy options with published end-of-support dates; avoid
  choosing them for a new long-lived deployment without checking their current
  lifecycle.

## Operating and cost recommendations

- Review every plan before applying. GKE cluster settings, region changes,
  node-pool machine families, Spot settings, and bucket locations can cause
  updates or replacement. Back up bucket data before any operation that could
  replace a bucket.
- The GKE cluster has private nodes but currently a public control-plane
  endpoint. Restrict control-plane access or use a private endpoint where
  appropriate; do not treat private nodes as a private API endpoint.
- Keep buckets private. The configured GCP bucket uses uniform bucket-level
  access and Public Access Prevention. Grant only the workload identities and
  users that need access; avoid service-account keys.
- GKE GPU nodes use a GPU taint. Schedule GPU workloads with the matching
  toleration and request `nvidia.com/gpu`. Check the generated node-pool name
  and labels before using a node selector.
- In dev, the GPU pool is configured with a minimum of one node. That node,
  the system pool, disks, Cloud NAT, network egress, storage, and GKE management
  can all incur charges while idle. Scale down or disable resources when they
  are not needed, while respecting the configured minimum.
- Spot GPU capacity can be interrupted and is not guaranteed. GPU quotas,
  available zones, supported machine families, and regional capacity all need
  independent verification. A multi-zone pool does not guarantee capacity.
- The GPU pool upgrade strategy uses zero surge and one unavailable node to
  limit temporary GPU quota demand; upgrades can leave no GPU node available
  during maintenance.
- Set budget alerts and monitor usage. Budget alerts are notifications, not a
  hard spending limit. Check current prices for your region before deployment.
- The optional model bucket and NAT have ongoing storage, gateway, processing,
  and egress costs. Keep data only as long as needed and account for network
  egress when estimating model download and image-pull costs.

The dev GPU smoke test is at
[`environments/dev/gpu-smoke-test.yaml`](./environments/dev/gpu-smoke-test.yaml).
Run the following commands from the repository root.
Connect to the intended cluster first, verify the current context, then apply
the test, wait for the Pod to become ready, inspect its logs, and delete it
when finished:

```powershell
gcloud container clusters get-credentials YOUR_CLUSTER_NAME `
  --location YOUR_GKE_LOCATION `
  --project YOUR_GCP_PROJECT_ID
kubectl config current-context
kubectl apply -f environments/dev/gpu-smoke-test.yaml
kubectl wait --for=condition=Ready pod/gpu-smoke-test --timeout=30m
kubectl logs gpu-smoke-test
kubectl delete pod gpu-smoke-test
```

The smoke test runs `nvidia-smi` and then sleeps for an hour. It verifies GPU
visibility from a container; it is not a production workload or benchmark.

## Further reading

- [GKE Workload Identity Federation](https://cloud.google.com/kubernetes-engine/docs/how-to/workload-identity)
- [GKE private clusters](https://cloud.google.com/kubernetes-engine/docs/how-to/private-clusters)
- [GKE GPUs](https://cloud.google.com/kubernetes-engine/docs/how-to/gpus)
- [Google Cloud GPU pricing](https://cloud.google.com/compute/gpus-pricing)
- [Google Cloud accelerator-optimized machine pricing](https://cloud.google.com/products/compute/pricing/accelerator-optimized)
- [Google Cloud GPU regions and zones](https://cloud.google.com/compute/docs/gpus/gpu-regions-zones)
- [Cloud NAT pricing](https://cloud.google.com/nat/pricing)
- [Amazon EKS IAM roles for service accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
- [Azure AKS Workload Identity](https://learn.microsoft.com/azure/aks/workload-identity-overview)
