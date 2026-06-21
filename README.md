# Rackspace Homelab — GitOps Repository

This repository contains the full GitOps configuration for my Kubernetes homelab running on **Rackspace HCP** (Hosted Control Plane). All applications are deployed and managed via **ArgoCD** using the **App of Apps** pattern.

---

## Architecture Overview

```mermaid
flowchart TD
    GH["GitHub (this repo)"] --> ARGO["ArgoCD — App of Apps"]
    ARGO --> PLATFORM["Platform<br/>Vault · ESO · cert-manager · CNPG · Keycloak"]
    PLATFORM --> WORKLOADS["Workloads<br/>Jenkins · n8n · Heimdall"]
    PLATFORM --> OBS["Observability<br/>Prometheus · Grafana · Tempo · OTel · Beyla"]
    EDGE["Edge<br/>Cloudflare Tunnel · Tailscale"] --> WORKLOADS

    classDef gitops fill:#e8f0fe,stroke:#4285f4,color:#1a1a1a;
    classDef platform fill:#e6f4ea,stroke:#34a853,color:#1a1a1a;
    classDef edge fill:#fff4e5,stroke:#f9a825,color:#1a1a1a;
    class GH,ARGO gitops;
    class PLATFORM,WORKLOADS,OBS platform;
    class EDGE edge;
```

> **Notes on bootstrap scope:**
> - The `app-of-apps.yaml` glob `*/application.yaml` only matches one directory level. Nested apps (`apps/cnpg/operator/application.yaml`, `apps/cnpg/cluster/application.yaml`) are applied manually with `kubectl apply -f` once.
> - **Tailscale** is installed manually via Helm (see `apps/tailscale/README.md`), not managed by ArgoCD, because the OAuth client credentials must be passed as Helm CLI flags at install time.

---

## Technology Stack

| Category | Tool | Version |
|---|---|---|
| GitOps | ArgoCD | latest |
| Secrets | HashiCorp Vault | 0.28.0 chart |
| Secrets sync | External Secrets Operator | 2.3.0 |
| Certificates | cert-manager | 1.14.5 |
| Database | CloudNative PostgreSQL (CNPG) | 0.28.0 |
| Identity | Keycloak | 26.1.1 |
| Ingress | Cloudflare Tunnel | latest |
| VPN | Tailscale (subnet router) | latest |
| Metrics | Prometheus (kube-prometheus-stack) | 83.5.0 |
| Visualization | Grafana | bundled |
| Tracing | Grafana Tempo | 1.24.4 |
| Telemetry | OpenTelemetry Collector | 0.153.0 |
| eBPF | Grafana Beyla | 1.16.6 |
| CI/CD | Jenkins | 5.9.18 chart |
| Automation | n8n | latest |
| Dashboard | Heimdall | latest |
| Secret rotation | Stakater Reloader | 1.0.119 chart |
| PVC monitoring | Custom CronJob + Prometheus Pushgateway | — |

---

## How It Works

### App of Apps Pattern

The file `apps/app-of-apps.yaml` is the single ArgoCD Application that you deploy manually once. After that, ArgoCD automatically discovers and deploys every `application.yaml` found under the `apps/` directory in this repository.

Any new application added to this repo is deployed automatically on the next sync.

### Secrets Flow

```
Vault (KV store)
    │
    ▼
External Secrets Operator (ClusterSecretStore)
    │
    ▼
Kubernetes Secret (in the app namespace)
    │
    ▼
Pod (mounts secret as env var or volume)
```

### Certificate Flow

```
cert-manager → Vault PKI → TLS Certificate → Kubernetes Secret
```

---

## Repository Structure

```
rackspace-homelab/
├── apps/
│   ├── app-of-apps.yaml          # Root ArgoCD application
│   ├── argocd/                   # ArgoCD configuration + Keycloak SSO
│   ├── beyla/                    # eBPF auto-instrumentation
│   ├── cert-manager/             # TLS certificate management
│   ├── cloudflare/               # Cloudflare Tunnel (public ingress)
│   ├── cnpg/                     # CloudNative PostgreSQL cluster + backups
│   ├── external-secrets-operator/# ESO + Vault ClusterSecretStore
│   ├── heimdall/                 # Home portal dashboard
│   ├── jenkins/                  # CI/CD server
│   ├── keycloak/                 # Identity provider (OIDC)
│   ├── monitoring/               # Prometheus + Grafana + Alertmanager
│   ├── n8n/                      # Workflow automation
│   ├── opentelemetry/            # OpenTelemetry Collector (daemonset)
│   ├── pvc-monitor/              # PVC usage metrics via Pushgateway
│   ├── reloader/                 # Stakater Reloader (auto-restart on secret changes)
│   ├── tailscale/                # Tailscale subnet router (private VPN access)
│   ├── tempo/                    # Distributed tracing backend
│   └── vault/                   # HashiCorp Vault
└── kubeconfig-no-expiry/         # Guide: permanent kubeconfig via ServiceAccount
```

---

## Per-App Documentation

Each app has its own README with installation, configuration, secrets, and troubleshooting details.

| App | Purpose | Docs |
|---|---|---|
| ArgoCD | GitOps controller + Keycloak SSO | [apps/argocd/README.md](apps/argocd/README.md) |
| Vault | Secrets management + Raft backups | [apps/vault/README.md](apps/vault/README.md) |
| External Secrets Operator | Vault → Kubernetes Secrets bridge | [apps/external-secrets-operator/README.md](apps/external-secrets-operator/README.md) |
| cert-manager | TLS certs from Vault PKI | [apps/cert-manager/README.md](apps/cert-manager/README.md) |
| CNPG | CloudNative PostgreSQL + backups | [apps/cnpg/README.md](apps/cnpg/README.md) |
| Keycloak | Identity provider (OIDC/SSO) | [apps/keycloak/README.md](apps/keycloak/README.md) |
| Cloudflare Tunnel | Public ingress + Access SSO | [apps/cloudflare/README.md](apps/cloudflare/README.md) |
| Tailscale | Private VPN access | [apps/tailscale/README.md](apps/tailscale/README.md) |
| Monitoring | Prometheus + Grafana + Alertmanager | [apps/monitoring/README.md](apps/monitoring/README.md) |
| OpenTelemetry | Telemetry routing | [apps/opentelemetry/README.md](apps/opentelemetry/README.md) |
| Tempo | Distributed tracing backend | [apps/tempo/README.md](apps/tempo/README.md) |
| Beyla | eBPF auto-instrumentation | [apps/beyla/README.md](apps/beyla/README.md) |
| Jenkins | CI/CD server | [apps/jenkins/README.md](apps/jenkins/README.md) |
| n8n | Workflow automation | [apps/n8n/README.md](apps/n8n/README.md) |
| Heimdall | Home portal | [apps/heimdall/README.md](apps/heimdall/README.md) |
| pvc-monitor | PVC usage metrics via Pushgateway | [apps/pvc-monitor/README.md](apps/pvc-monitor/README.md) |
| Reloader | Auto-restart pods on Secret changes | [apps/reloader/README.md](apps/reloader/README.md) |

---

## Backup Strategy

All backups are pushed to Backblaze B2 (`s3.eu-central-003.backblazeb2.com`). Credentials are stored in Vault and synced via ExternalSecret.

| Backup | Schedule (UTC) | Destination | Alert if missing |
|---|---|---|---|
| Vault Raft snapshot | 04:00 daily | `s3://vault-rackspace/backup/` | `VaultBackupNotRun` (>26h) |
| CNPG WAL + base backup | 02:00 daily | `s3://postgres-rackspace/postgres/` | `CNPGWALBackupFailed` |
| CNPG logical `pg_dump` | 03:00 daily | `s3://postgres-rackspace/logical-dumps/` | `CNPGDumpNotRun` (>26h) |

See `apps/vault/backup-restore-guide.md` and `apps/cnpg/README.md` for restore procedures.

---

## Prerequisites

Before deploying this setup you need:

1. A running Kubernetes cluster with kubeconfig access
2. `kubectl` and `helm` installed locally
3. A Cloudflare account with a tunnel token
4. A Tailscale account with OAuth credentials
5. A Backblaze B2 account with a bucket for backups

---

## Getting Started

> **Read this before running anything:** on a fresh cluster the apps cannot all sync in parallel — Vault must be initialized and populated with secrets first, otherwise every other ExternalSecret will fail. The full dependency chain is documented in [Deployment Order](#deployment-order) below.

### 1. Install ArgoCD

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
helm install argocd argo/argo-cd -n argocd --create-namespace -f apps/argocd/values.yaml
```

### 2. Apply the App of Apps

```bash
kubectl apply -f apps/app-of-apps.yaml
```

ArgoCD now discovers every `application.yaml` under `apps/*/`. Expect downstream apps to report `Sync failed` until step 3 is complete — this is normal.

### 3. Initialize Vault and seed secrets (one-time, manual)

ArgoCD will create the Vault StatefulSet, but Vault itself needs a one-time bootstrap: `operator init`, unseal, enable KV/PKI, create the ESO token, create the cert-manager auth role.

Follow the step-by-step in `apps/vault/vault-post-install.md` and populate every path listed in the Secret Paths table in `apps/vault/README.md`.

### 4. Apply nested apps not picked up by App-of-Apps

```bash
kubectl apply -f apps/cnpg/operator/application.yaml
kubectl apply -f apps/cnpg/cluster/application.yaml
```

(See the note under the architecture diagram for why these are not auto-discovered.)

### 5. Install Tailscale (optional, manual)

See `apps/tailscale/README.md` for the Helm install command — the OAuth client credentials must be passed as CLI flags, so this step is not GitOps-managed.

Once Vault is healthy and seeded, ArgoCD reconciles the rest of the apps automatically in the order shown below.

---

## Deployment Order

Apps have a strict dependency chain. ArgoCD reconciles them all in parallel, so on a fresh cluster you must let them stabilize in this order, or expect transient `Sync failed` states until upstream dependencies are healthy.

| Order | App | Depends on | Why |
|---|---|---|---|
| 1 | **Vault** | — | Source of truth for all secrets |
| 2 | **External Secrets Operator** | Vault (static token in `external-secrets/vault-token`) | Reads from Vault, creates K8s Secrets |
| 3 | **cert-manager** | Vault (Kubernetes auth role `cert-manager-auth-role` + PKI) | Issues TLS certs from Vault PKI |
| 4 | **CNPG operator** | — | Runs PostgreSQL operator (applied manually — see step 4 above) |
| 5 | **CNPG cluster** | CNPG operator, ESO | Cluster needs operator CRDs + creds from Vault (applied manually) |
| 6 | **Keycloak** | CNPG cluster, ESO | DB-backed identity provider |
| 7 | **All other apps** | items above | OIDC/SSO via Keycloak, secrets via ESO, certs via cert-manager |

---

## ArgoCD Application Pattern (3 sources)

Every Helm-based app in this repo uses a **three-source** ArgoCD `Application` so that chart, values, and raw manifests are decoupled:

```yaml
sources:
  - repoURL: <helm-repo>                # 1. Helm chart upstream
    chart: <chart-name>
    targetRevision: <version>
    helm:
      valueFiles:
        - $values/apps/<app>/values.yaml
  - repoURL: https://github.com/<YOUR-GITHUB-USER>/rackspace-homelab
    ref: values                         # 2. Reference (no path) — exposes the repo as `$values`
  - repoURL: https://github.com/<YOUR-GITHUB-USER>/rackspace-homelab
    path: apps/<app>                    # 3. Raw manifests (ExternalSecrets, PrometheusRules, Certificates...)
```

- **Source 1** pulls the upstream Helm chart.
- **Source 2** mounts this Git repo as the variable `$values` so Helm can read overrides from `valueFiles`.
- **Source 3** applies any extra Kubernetes manifests (ExternalSecrets, RBAC, monitors, etc.) that live alongside the values file.

Apps without a Helm chart (raw manifests only) use a single `path:` source. Never put `ref:` and `path:` on the same source.

---

## Domain

All public services are exposed via Cloudflare Tunnel under the domain `<YOUR-DOMAIN>`.

Private access is available via Tailscale VPN on the `10.21.0.0/16` subnet.

---

## Storage

All stateful applications use the `sata` StorageClass provided by the Rackspace cluster.

---

## Rackspace Spot Pricing

This homelab runs on a single **Rackspace Spot** worker node (General Purpose — Large) as a test/proof-of-concept setup.

| Spec | Value |
|---|---|
| vCPUs | 4 |
| RAM | 15 GB |
| Disk | 40 GB |
| Nodes | 1 |
| Pricing strategy | Spot (Custom bid) |
| Current market price | ~$0.001 / node / hr |
| Max bid set | $0.01 / node / hr |
| Estimated monthly cost | ~$0.72 / month at market price |

Spot pricing means the node can be preempted when market demand rises. High restart counts on pods are normal and expected. For a production setup, use a higher bid (Low Risk tier at $0.035/hr) or switch to On-Demand pricing.

### Storage Pricing

| StorageClass | Price | Minimum |
|---|---|---|
| `ssd` | $0.06 / GB / month | 5 GB |
| `sata` | $0.02 / GB / month | 5 GB |

This homelab uses `sata` exclusively to minimize costs.
