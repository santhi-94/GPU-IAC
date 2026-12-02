# GPU-IAC

Terraform examples for deploying GPU infrastructure on Google Cloud. The dev
environment is configured for a GKE GPU node pool and retains optional Compute
Engine GPU VM code, disabled by default. Other environments also use GKE GPU
node pools.

Each environment is a standalone Terraform configuration.

```powershell
cd environments/dev
terraform init
terraform plan -out=tfplan
terraform show -no-color tfplan
terraform apply tfplan
#terraform plan -var-file=terraform.tfvars
#terraform apply -var-file=terraform.tfvars
```

Set `project_id` in the environment `terraform.tfvars` file before running Terraform.
Regenerate the plan after every configuration or variable change. Inspect it
before applying; it must not propose destroying or replacing the GKE cluster.
The cluster has Terraform `prevent_destroy` protection to block accidental
deletion or replacement.

## Network egress and model bucket

The optional dev GPU VM (when enabled) and GKE nodes use private IP addresses.
Cloud NAT provides outbound access for public registries and the VM's NVIDIA
driver installer, and Private Google Access supports Google APIs.
Cloud NAT has an ongoing gateway/IP charge, plus data processing and internet
egress charges; private VMs themselves do not add a separate NAT fee. The NAT
estimate for one VM is about $4.67/month before data processing and internet
egress, based on the pricing checked on 2026-11-22.

The optional dev VM is configured for `asia-south1-a`, has no external IP, and
uses `g2-standard-4` with one NVIDIA L4 GPU (24 GB). SSH is through Identity-
Aware Proxy (IAP); the caller needs IAP tunnel and Compute Engine SSH
permissions. It uses a 50 GB `pd-balanced` boot disk. Its startup script
installs the NVIDIA production driver. First boot can take several minutes
before `nvidia-smi` is available. Attempts in `us-east1-b` and `us-east1-c`
failed with capacity stockouts. The previously checked `NVIDIA_L4_GPUS` quota
of 1 (0 in use) was for `us-central1`; the current `asia-south1` quota and
capacity have not been verified. VM creation is disabled by default; set
`enable_gpu_vm = true` in the dev module call to allow Terraform to manage it.

The dev network and `aipl-storage` bucket are configured in `asia-south1`.
Changing the network region replaces the regional subnet, router, and NAT.
Changing an existing bucket's region requires replacing the bucket, so back up
any contents and review the plan before applying.

Dev is configured for GKE mode, while `enable_gpu_vm` remains false, so
Terraform will not create the optional VM or its VM-specific IAP firewall. The
dev GKE-node IAP firewall is enabled separately. Applying this mode will
create the GKE cluster, an untainted system node pool, and a tainted GPU node
pool; it may remove any VM tracked in the dev state. Review the plan before
applying. A VM uses the same zonal GPU capacity and quota as a GKE node, so it
does not bypass `ZONE_RESOURCE_POOL_EXHAUSTED` or GPU quota errors.

The system pool uses on-demand `e2-standard-4` nodes and autoscaling from one
to three nodes so core Kubernetes and telemetry Pods have general-purpose
capacity. No dummy health Pod is needed. Dev uses a regional GKE cluster in
`asia-south1`; its tainted GPU pool uses Spot `g2-standard-4` nodes across
`asia-south1-a`, `asia-south1-b`, and `asia-south1-c`. Autoscaling has a total
minimum and maximum of one node, so it can select any configured zone without
requesting three GPUs. Because the pool is initialized at zero nodes, a pending
GPU-requesting Pod is needed to trigger its first scale-up; after a node is
created, autoscaling keeps the pool at or above its minimum of one. Both pools
use COS Containerd and automatic node repair and upgrades. The system pool uses
a 30 GB `pd-standard` boot disk; the dev GPU pool uses a 200 GB `pd-standard`
boot disk. GPU upgrades use the
`SURGE` strategy with zero surge and one unavailable node to stay within the
one-GPU quota; this can temporarily leave no GPU node during an upgrade. The
system pool's minimum of one node and the GPU node both incur ongoing VM
charges. Spot capacity and the necessary Spot CPU/GPU quotas in `asia-south1`
must be available; neither quota nor multi-zone placement guarantees live GPU
capacity. Switching a node pool between Spot and on-demand requires pool
replacement. With a one-GPU quota, replacement must destroy the old pool
before creating the new one; do not use `create_before_destroy` unless quota
is raised. The prior multi-zone attempts in `us-central1` failed with both
`QUOTA_EXCEEDED` and `ZONE_RESOURCE_POOL_EXHAUSTED`; changing regions does not
guarantee that the new region has GPU capacity.

### Dev GPU weekly estimate

The dev GKE GPU pool requests one Spot `g2-standard-4` node with one NVIDIA L4
GPU. The published on-demand `us-central1` reference price is about
**$0.7068 per node-hour** (about **$118.74 for 168 hours**); this is not the
Spot price for `asia-south1`. This estimate excludes the always-on system
pool, boot disks, NAT, and network charges.

The following table compares on-demand machine costs in `us-central1` for the
L4, fractional RTX PRO 6000, and A100 40 GB options. The L4/G2 column matches
the configured dev node family; prices in other regions may differ.

| Runtime | L4 / G2 `g2-standard-4` | RTX PRO 6000 1/8 / G4 `g4-standard-6` | A100 40 GB / A2 `a2-highgpu-1g` |
|---|---:|---:|---:|
| 1 hour/day for 7 days | about $4.95 | about $4.53 | about $25.71 |
| 2 hours/day for 7 days | about $9.90 | about $9.06 | about $51.43 |
| 8 hours/day for 7 days | about $39.58 | about $36.23 | about $205.71 |
| Running continuously for 7 days | about $118.74 | about $108.68 | about $617.13 |

For a continuously running week, add about $1.08 for Cloud NAT's gateway and
one NAT IP, plus data processing, internet egress, boot disk, and storage.
GKE cluster management fees may also apply.
A continuously running L4 or fractional G4 week is within the $300 trial
credit. An A100/A2 reference week is about $617 in `us-central1`, exceeding
that credit by about $317 for compute alone. Free Trial accounts cannot create
GPU VMs; billing must be upgraded first. Any remaining trial credit expires
90 days after the original trial start date. Stop or destroy the GPU VM when
it is not being used; budget alerts are notifications, not a hard spending
cap.

The dev environment keeps the `aipl-storage` bucket and GKE compute in
`asia-south1`. The optional VM, when enabled, runs in `asia-south1-a`. The
bucket is private: Public Access Prevention is enforced by the organization,
so anonymous public reads are not allowed.
Grant access only to the specific users or service accounts that need it. Do
not store credentials or other sensitive data unless the required access
controls are in place.

## GKE GPU comparison

The table compares Google Cloud GPU node options for GKE Standard. Prices are
the published USD on-demand rates for `us-central1` (Iowa), checked on
2026-11-22. Prices can change and exclude items such as boot disks, network
traffic, and applicable taxes.

| Cost tier | GPU / GKE machine type | vCPU per node | GPU memory | GPU interconnect | CUDA cores per physical GPU | Published price | Selection notes |
|---|---|---:|---:|---|---:|---:|---|
| Low | NVIDIA T4 / N1 `n1-standard-4` + 1 T4 | 4 | 16 GB | PCIe Gen 3 | 2,560 | $0.35/GPU-hour **plus** N1 VM | Low GPU add-on cost; suitable for this short test, but reaches end of support on 2027-08-01. |
| Low | NVIDIA P4 / N1 `n1-standard-4` + 1 P4 | 4 | 8 GB | PCIe Gen 3 | 2,560 | $0.60/GPU-hour **plus** N1 VM | Legacy inference option; reaches end of support on 2027-08-01. Not recommended for a new cluster. |
| Low | NVIDIA L4 / G2 `g2-standard-4` | 4 | 24 GB | PCIe Gen 4 x16 | 7,424 | $0.7068/node-hour | Full GPU and 24 GB; a practical current-generation choice for small-model inference. |
| Low | NVIDIA RTX PRO 6000, 1/8 GPU / G4 `g4-standard-6` | 6 | 96 GB physical GPU; slice memory is fractional | PCIe Gen 5 | 24,064 physical | $0.6469/node-hour | Lowest listed modern G4 price; suitable only if the fractional GPU's compute and memory allocation fit the model. |
| Mid | NVIDIA V100 / N1 `n1-standard-4` + 1 V100 | 4 | 16 GB | PCIe Gen 3; NVLink available on GPU | 5,120 | $2.48/GPU-hour **plus** N1 VM | More compute than entry-level cards, but an older architecture and poor price compared with newer inference options. |
| Mid | NVIDIA A100 40 GB / A2 `a2-highgpu-1g` | 12 | 40 GB | PCIe Gen 4; NVLink | 6,912 | $3.6734/node-hour | More memory for larger models/context or experimentation; expensive for an idle learning cluster. |
| Mid | NVIDIA A100 80 GB / A2 `a2-ultragpu-1g` | 12 | 80 GB | PCIe Gen 4; NVLink | 6,912 | $5.0688/node-hour | Higher memory capacity, but usually unnecessary for small quantized models. |
| Mid | NVIDIA RTX PRO 6000, 1 full GPU / G4 `g4-standard-48` | 48 | 96 GB | PCIe Gen 5 | 24,064 | $4.4999/node-hour | Modern Blackwell GPU with much more memory; substantially more expensive than a fractional G4. |
| High | NVIDIA H100 80 GB / A3 `a3-highgpu-8g` | 208 | 80 GB per GPU; 8 GPUs per node | PCIe Gen 5; NVLink GPU fabric | 16,896 | $88.49/node-hour | High-throughput training/serving machine; far beyond a low-traffic learning requirement. |
| High | NVIDIA H200 141 GB / A3 `a3-ultragpu-8g` | 224 | 141 GB per GPU; 8 GPUs per node | NVLink GPU fabric | 16,896 | $84.81/node-hour | Large-model memory and bandwidth; not cost-effective for a small test model. |
| High | NVIDIA B200 180 GB / A4 `a4-highgpu-8g` | 224 | 180 GB per GPU; 8 GPUs per node | NVLink GPU fabric | Not listed in the cited Cloud spec | $64.44/node-hour Flex-start; standard on-demand price not listed | High-end 8-GPU machine; Flex-start price is capacity-dependent and not directly comparable to regular on-demand rates. |

### Reading the chart

- The CPU column is the vCPU count of the example node type, not a universal
  minimum required by the GPU. N1 GPU prices are **GPU add-on prices**; add the
  N1 VM's CPU and memory cost. Accelerator-optimized machine prices include
  their listed machine configuration.
- CUDA core counts are physical GPU specifications. A fractional G4 node gets
  only its configured GPU fraction; it does not get all 24,064 physical cores
  or necessarily all 96 GB of GPU memory.
- The low/mid/high labels are relative cost groupings, not performance
  guarantees. Check GPU quota, zone availability, GKE version support, and
  actual model memory requirements before deployment.
- **Recommended starting points:** G4 `g4-standard-6` has the lowest listed
  modern-GPU machine price, while G2 `g2-standard-4` provides a full 24 GB L4
  GPU. Dev's regional control plane and multi-zone GPU pool are currently in
  `asia-south1`.
  Listed support does not guarantee live capacity.
- T4 and P4 reach end of support on 2027-08-01. P100 reached end of support on
  2026-09-15 and is intentionally omitted from the selectable options.
- G4 fractional node pools require GKE Standard version
  `1.34.5-gke.1153000` or later for GKE 1.34, or
  `1.35.3-gke.1389000` or later for GKE 1.35+. G4 machine types with at least
  one GPU require `1.34.0-gke.1662000` or later. When dev is run in GKE mode,
  it uses the Stable release channel so GKE selects a supported version.
- N1 GPU node pools specify `guest_accelerator` type/count; GPU-optimized
  machine families such as G2 include the GPU in the machine type. A100 nodes
  require a compatible machine type such as `a2-highgpu-1g`. The optional dev
  VM installs the NVIDIA driver at startup using Google's Compute Engine GPU
  installer. Other accelerator families require their matching machine types
  and GKE version support.
- An idle GPU node or VM that remains running continues to incur compute
  charges. For occasional learning, scale the GPU pool to zero or stop/destroy
  the VM when unused.
- First set kubectl's context to the dev cluster with
  `gcloud container clusters get-credentials aipl-genai-gke-cluster-dev --region=asia-south1 --project=<project-id>`.
  List the GPU node and its zone using
  `kubectl get nodes -l cloud.google.com/gke-nodepool=aipl-genai-gke-gpu-nodepool-dev -L topology.kubernetes.io/zone`,
  then SSH with
  `gcloud compute ssh <node-name> --zone=<node-zone> --tunnel-through-iap --project=<project-id>`.
  Dev's IAP firewall allows TCP 22 only from IAP's `35.235.240.0/20` range;
  the caller needs IAP tunnel and Compute Engine SSH/OS Login permissions.
- `/proc/driver/nvidia/version` and `lspci` confirm the NVIDIA driver and L4
  from the reported node. `/dev/nvidia0` is a device node, not an executable,
  and `modinfo` might not be available on COS. The autoscaled GPU pool starts
  with zero nodes, so apply [the smoke-test Pod](./environments/dev/gpu-smoke-test.yaml)
  to create GPU demand and trigger scale-up:
  `kubectl apply -f environments/dev/gpu-smoke-test.yaml`. Wait for it with
  `kubectl wait --for=condition=Ready pod/gpu-smoke-test --timeout=30m`, then
  inspect `kubectl logs gpu-smoke-test`. The test sleeps for one hour after
  `nvidia-smi`; delete it when finished with `kubectl delete pod gpu-smoke-test`.

### Sources

- [Google Cloud accelerator-optimized machine pricing](https://cloud.google.com/products/compute/pricing/accelerator-optimized)
- [Google Cloud GPU attachment pricing](https://cloud.google.com/compute/gpus-pricing)
- [Install GPU drivers on Compute Engine](https://cloud.google.com/compute/docs/gpus/install-drivers-gpu)
- [Connect to Linux VMs using IAP](https://cloud.google.com/iap/docs/using-tcp-forwarding)
- [Google Cloud Free Trial terms](https://cloud.google.com/free/docs/free-cloud-features#free-trial)
- [Google Kubernetes Engine pricing and free tier](https://cloud.google.com/kubernetes-engine/pricing)
- [Google Cloud GPU models and specifications](https://cloud.google.com/compute/docs/accelerator-optimized-machines)
- [GKE GPU requirements and G4 version support](https://cloud.google.com/kubernetes-engine/docs/how-to/gpus)
- [GPU region and zone availability](https://cloud.google.com/compute/docs/gpus/gpu-regions-zones)
- [T4 end of support](https://cloud.google.com/compute/docs/eol/t4-eos)
- [P4 end of support](https://cloud.google.com/compute/docs/eol/p4-eos)
- NVIDIA product specifications: [T4](https://www.nvidia.com/en-us/data-center/tesla-t4/), [L4](https://www.nvidia.com/en-us/data-center/l4/), [A100](https://www.nvidia.com/en-us/data-center/a100/), [H100](https://www.nvidia.com/en-us/data-center/h100/), [H200](https://www.nvidia.com/en-us/data-center/h200/), and [RTX PRO 6000 Blackwell Server Edition](https://www.nvidia.com/en-us/data-center/rtx-pro-6000-blackwell-server-edition/).




gcloud container clusters get-credentials aipl-genai-gke-cluster-dev --region=asia-south1 --project=project-96303f5b-5b19-4d87-953
kubectl config current-context
kubectl get nodes -o wide
kubectl get pods -A --field-selector=status.phase=Pending

gcloud container node-pools describe aipl-genai-gke-gpu-nodepool-dev --project=project-96303f5b-5b19-4d87-953 --cluster=aipl-genai-gke-cluster-dev --region=asia-south1 --format='yaml(initialNodeCount,autoscaling,locations)'

gcloud compute project-info describe --project=project-96303f5b-5b19-4d87-953 --flatten=commonInstanceMetadata.items


gcloud compute firewall-rules list --project=project-96303f5b-5b19-4d87-953 --filter='sourceRanges.0=35.235.240.0/20' --format='table(name,network.basename(),direction,sourceRanges.list(),targetTags.list())'