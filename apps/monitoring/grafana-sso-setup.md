# Grafana SSO Setup via Keycloak + Cloudflare Access

## 1. Cloudflare Tunnel — Expose Grafana

**Networks → Tunnels → your tunnel → Public Hostname → Add**

| Field | Value |
|---|---|
| Subdomain | `grafana` |
| Domain | `<YOUR-DOMAIN>` |
| Service Type | `HTTP` |
| URL | `monitoring-grafana.monitoring.svc.cluster.local:80` |

---

## 2. Cloudflare Access — Create Application

**Access controls → Applications → Add → Self-hosted**

| Field | Value |
|---|---|
| Application name | `Grafana` |
| Subdomain | `grafana` |
| Domain | `<YOUR-DOMAIN>` |
| Authentication | Select `Keycloak` |
| Policy | `your-email@example.com` |

---

## 3. Keycloak — Create Client for Grafana

In the `homelab` realm, create a new client:

| Field | Value |
|---|---|
| Client ID | `grafana` |
| Client type | OpenID Connect |
| Client authentication | ON |
| Valid redirect URIs | `https://grafana.<YOUR-DOMAIN>/login/generic_oauth` |
| Web origins | `https://grafana.<YOUR-DOMAIN>` |

Copy the **Client Secret** from the Credentials tab.

---

## 4. Grafana — Configure OIDC

Add to `apps/monitoring/values.yaml`:

```yaml
grafana.ini:
  server:
    root_url: https://grafana.<YOUR-DOMAIN>
  auth.generic_oauth:
    enabled: true
    name: Keycloak
    allow_sign_up: true
    client_id: grafana
    # client_secret is mounted from a Vault-backed ExternalSecret (see external-secret-grafana-oauth.yaml)
    client_secret: $__file{/etc/secrets/grafana-oauth/client_secret}
    scopes: openid email profile groups
    # auth_url is public (browser-facing) → goes through Cloudflare
    auth_url: https://keycloak.<YOUR-DOMAIN>/realms/homelab/protocol/openid-connect/auth
    # token_url and api_url are server-to-server (Grafana → Keycloak) → use the in-cluster Service
    # to avoid an unnecessary round-trip through Cloudflare Tunnel
    token_url: http://keycloak.keycloak.svc.cluster.local:80/realms/homelab/protocol/openid-connect/token
    api_url:   http://keycloak.keycloak.svc.cluster.local:80/realms/homelab/protocol/openid-connect/userinfo
    # Map the Keycloak group "admins" to Grafana Admin, everyone else to Viewer
    role_attribute_path: "contains(groups[*], 'admins') && 'Admin' || contains(groups, 'admins') && 'Admin' || 'Viewer'"
```

> **Note:** the `client_secret` is **not** hardcoded — it is loaded at runtime from the file mounted by `external-secret-grafana-oauth.yaml` (Vault path `kv/grafana-oauth`, property `client_secret`).
>
> **Note:** the role mapping uses the **`groups`** claim, not `roles`. Make sure the Keycloak client maps groups into the ID token (Client → Client scopes → `groups` mapper).
