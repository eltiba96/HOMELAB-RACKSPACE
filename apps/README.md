# Apps

This folder contains all ArgoCD Application definitions and Helm values for the homelab. Each subfolder corresponds to one application deployed in the cluster.

---

## App of Apps

The file `app-of-apps.yaml` at the root of this folder is the entry point. Apply it once manually, and ArgoCD will discover and deploy everything else automatically.

```bash
kubectl apply -f apps/app-of-apps.yaml
```

---

## Applications

| Folder | Application | Purpose |
|---|---|---|
| `argocd/` | ArgoCD | GitOps controller + SSO |
| `vault/` | HashiCorp Vault | Secrets management |
| `external-secrets-operator/` | External Secrets Operator | Vault → K8s Secrets bridge |
| `cert-manager/` | cert-manager | TLS certificate automation |
| `cnpg/` | CloudNative PostgreSQL | Managed PostgreSQL cluster + backups |
| `keycloak/` | Keycloak | Identity provider (SSO/OIDC) |
| `cloudflare/` | Cloudflare Tunnel | Public ingress (zero-trust) |
| `tailscale/` | Tailscale | Private VPN subnet router |
| `monitoring/` | kube-prometheus-stack | Prometheus + Grafana + Alertmanager |
| `tempo/` | Grafana Tempo | Distributed tracing backend |
| `opentelemetry/` | OpenTelemetry Collector | Telemetry routing layer |
| `beyla/` | Grafana Beyla | eBPF auto-instrumentation |
| `pvc-monitor/` | PVC Monitor | PVC usage metrics via Pushgateway |
| `reloader/` | Stakater Reloader | Auto-restart pods on secret/configmap changes |
| `jenkins/` | Jenkins | CI/CD pipelines |
| `n8n/` | n8n | Workflow automation |
| `heimdall/` | Heimdall | Home portal / dashboard |

---

## Recommended Deployment Order

When deploying from scratch, some applications depend on others being ready first:

```
1. Vault              (secrets store — everything depends on this)
2. External Secrets   (depends on Vault)
3. cert-manager       (depends on Vault for PKI)
4. CNPG operator      (database operator)
5. CNPG cluster       (depends on CNPG operator)
6. Keycloak           (depends on CNPG cluster for database)
7. All other apps     (depend on Vault for secrets, Keycloak for SSO)
```

In practice, ArgoCD syncs all applications simultaneously. The ExternalSecret resources will retry until Vault is ready, so eventual consistency is achieved automatically without manual ordering.

---

## Adding a New Application

1. Create a new folder under `apps/`
2. Add an `application.yaml` (ArgoCD Application definition pointing to the new folder)
3. Add a `values.yaml` or manifests as needed
4. Commit and push — ArgoCD picks it up on the next sync cycle
