# ArgoCD

ArgoCD is the GitOps engine for this homelab. It continuously watches this GitHub repository and reconciles the cluster state to match what is declared in Git.

---

## Role in the Homelab

- Deploys and manages all applications via the **App of Apps** pattern
- Authenticates users via **Keycloak OIDC** (SSO)
- Self-heals: automatically reverts any manual changes made directly to the cluster

---

## App of Apps Pattern

The file `../app-of-apps.yaml` is the single application you apply manually. It points to this repository and watches the `apps/` directory for any file named `application.yaml`. Each such file declares another ArgoCD Application, which ArgoCD then deploys and manages.

```
app-of-apps.yaml
    └── watches apps/**/application.yaml
              ├── apps/argocd/application.yaml
              ├── apps/vault/application.yaml
              ├── apps/keycloak/application.yaml
              └── ... (all other apps)
```

---

## Installation

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
helm install argocd argo/argo-cd \
  -n argocd --create-namespace \
  -f values.yaml
```

### Retrieve the initial admin password

**Linux/macOS:**
```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d
```

**Windows (PowerShell):**
```powershell
$encoded = kubectl -n argocd get secret argocd-initial-admin-secret `
  -o jsonpath="{.data.password}"
[System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encoded))
```

---

## Deploy the App of Apps

```bash
kubectl apply -f apps/app-of-apps.yaml
```

After this, ArgoCD takes over and deploys everything else automatically.

---

## Keycloak SSO Integration

ArgoCD is configured to authenticate via Keycloak using OIDC.

- **Issuer:** `https://keycloak.<YOUR-DOMAIN>/realms/homelab`
- **Client ID:** `argocd`
- **Client secret:** pulled from Vault via the ExternalSecret defined in `external-secret-argocd-oauth.yaml`

### Keycloak client setup

1. In Keycloak, create a new client `argocd` in the `homelab` realm
2. Set the redirect URI to `https://<argocd-domain>/auth/callback`
3. Enable client authentication and copy the client secret to Vault at path `kv/argocd-oauth`

### Role mapping

| Keycloak group/attribute | ArgoCD role |
|---|---|
| email = your-admin@email.com | `role:admin` |
| username = your-user | `role:admin` |
| all others | `role:readonly` |

### DNS workaround (Rackspace / Kamaji)

Rackspace Spot uses **Kamaji** to manage the control plane. The CoreDNS ConfigMap is owned by Kamaji and cannot be edited — any change is immediately reverted. The default upstream resolver on the nodes does not resolve Cloudflare Tunnel domains like `keycloak.<YOUR-DOMAIN>`, so ArgoCD cannot reach Keycloak for OIDC discovery.

**Fix:** `global.hostAliases` in `values.yaml` injects the Cloudflare anycast IP directly into `/etc/hosts` of all ArgoCD pods, bypassing CoreDNS entirely for that hostname.

```yaml
global:
  hostAliases:
    - ip: "104.21.7.167"
      hostnames:
        - "keycloak.<YOUR-DOMAIN>"
```

> **Note:** `server.hostAliases` does NOT work in argo-cd Helm chart v9.x — use `global.hostAliases`.

If SSO stops working, re-verify the Cloudflare IP from inside the cluster and update `values.yaml`:

```bash
kubectl run debug --image=busybox --restart=Never --rm -it -- \
  nslookup keycloak.<YOUR-DOMAIN> 8.8.8.8
```

---

## Key Files

| File | Purpose |
|---|---|
| `values.yaml` | Helm values: server config, OIDC, RBAC |
| `external-secret-argocd-oauth.yaml` | Pulls Keycloak client secret from Vault |

---

## Force-delete a stuck ArgoCD Application

If an application is stuck in a terminating state:

```bash
kubectl patch app <APP-NAME> -n argocd \
  -p '{"metadata":{"finalizers":null}}' --type merge
```
