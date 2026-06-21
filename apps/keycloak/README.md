# Keycloak

Keycloak is the Identity Provider (IdP) for this homelab. It provides Single Sign-On (SSO) via OIDC for all applications that support it.

---

## Role in the Homelab

Keycloak is the central authentication hub. Instead of managing separate user accounts in each application, all logins go through Keycloak:

```
User
  │
  ▼
Keycloak (authenticates)
  │
  ├──► ArgoCD
  ├──► Grafana
  ├──► Jenkins
  └──► Cloudflare Access (protects Heimdall and other services)
```

---

## Configuration

- **Helm chart:** `bitnami/keycloak` v24.4.9
- **Keycloak image:** `bitnamilegacy/keycloak:26.1.1-debian-12-r0`
- **Realm:** `homelab`
- **Database backend:** External PostgreSQL (CNPG cluster)
- **Domain:** `keycloak.<YOUR-DOMAIN>`
- **Proxy mode:** `edge` (Cloudflare terminates TLS)

---

## OIDC Clients Configured

| Client ID | Application |
|---|---|
| `argocd` | ArgoCD web UI |
| `grafana` | Grafana dashboards |
| `cloudflare-access` | Cloudflare Zero Trust IdP |

Each client is configured in the `homelab` realm with its own redirect URIs and client secret. Client secrets are stored in Vault and delivered to the applications via ExternalSecrets.

---

## Database

Keycloak uses PostgreSQL as its backend, provided by the CNPG cluster:

- **Host:** `postgres-rw.postgres.svc.cluster.local:5432`
- **Database:** `keycloak`
- **User:** `pgadmin`
- **Credentials:** pulled from Vault via `external-secret-db.yaml`

---

## Secrets

| ExternalSecret | Vault path | Purpose |
|---|---|---|
| `external-secret-db.yaml` | `kv/postgres/superuser` | PostgreSQL credentials |
| `external-secret-keycloak.yaml` | `kv/keycloak` | Keycloak admin user/password |

---

## Email / SMTP

SMTP configured manually via Admin Console → realm **homelab** → **Realm Settings** → **Email**. Persists in PostgreSQL.

Password reset enabled: **Realm Settings** → **Login** → **Forgot password** toggle ON.

---

## Installation Notes

- The `KC_PROXY=edge` setting is required because Cloudflare Tunnel terminates TLS before the request reaches Keycloak. Without this, Keycloak rejects requests or redirects incorrectly.
- `KC_HTTP_ENABLED=true` allows internal cluster communication over HTTP while HTTPS is enforced externally by Cloudflare.
- `KC_HOSTNAME_STRICT_HTTPS=true` ensures Keycloak generates HTTPS redirect URIs.

## Internal DNS Limitation (Rackspace / Kamaji)

Applications inside the cluster that need to reach Keycloak (e.g. ArgoCD for OIDC discovery) cannot resolve `keycloak.<YOUR-DOMAIN>` via CoreDNS. Rackspace Spot uses **Kamaji** to manage the control plane: the CoreDNS ConfigMap has an `ownerReference` controlled by Kamaji and reverts any manual edit. The node-level upstream resolver does not resolve Cloudflare Tunnel domains.

**Workaround:** inject the Cloudflare anycast IP directly into the consuming application's `/etc/hosts` via `hostAliases` in its Helm values. Example applied to ArgoCD:

```yaml
global:
  hostAliases:
    - ip: "104.21.7.167"
      hostnames:
        - "keycloak.<YOUR-DOMAIN>"
```

To verify or update the IP:
```bash
kubectl run debug --image=busybox --restart=Never --rm -it -- \
  nslookup keycloak.<YOUR-DOMAIN> 8.8.8.8
```

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Helm values: image, DB config, hostname, probes |
| `external-secret-db.yaml` | Pulls PostgreSQL credentials from Vault |
| `external-secret-keycloak.yaml` | Pulls Keycloak admin credentials from Vault |
