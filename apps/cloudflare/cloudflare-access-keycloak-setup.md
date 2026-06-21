# Cloudflare Access + Keycloak for Heimdall

## 1. Keycloak — Create the Client

In the `homelab` realm, create a new client:

| Field | Value |
|---|---|
| Client ID | `cloudflare-access` |
| Client type | OpenID Connect |
| Client authentication | ON |
| Valid redirect URIs | `https://<YOUR-TEAM>.cloudflareaccess.com/cdn-cgi/access/callback` |
| Web origins | `https://<YOUR-TEAM>.cloudflareaccess.com` |

Copy the **Client Secret** from the Credentials tab.

---

## 2. Cloudflare Zero Trust — Add Keycloak as Identity Provider

**Integrations → Identity providers → Add an identity provider → OpenID Connect**

| Field | Value |
|---|---|
| Name | `Keycloak` |
| App ID | `cloudflare-access` |
| Client secret | (from Keycloak) |
| Auth URL | `https://keycloak.<YOUR-DOMAIN>/realms/homelab/protocol/openid-connect/auth` |
| Token URL | `https://keycloak.<YOUR-DOMAIN>/realms/homelab/protocol/openid-connect/token` |
| Certificate URL | `https://keycloak.<YOUR-DOMAIN>/realms/homelab/protocol/openid-connect/certs` |

Click **Save** then **Test** to verify ✅

---

## 3. Cloudflare Access — Create the Application

**Access controls → Applications → Add an application → Self-hosted**

| Field | Value |
|---|---|
| Application name | `Heimdall` |
| Subdomain | `heimdall` |
| Domain | `<YOUR-DOMAIN>` |

Under **Authentication**:
- Disable "Accept all available identity providers"
- Select `Keycloak` from the dropdown
- Enable "Apply instant authentication"

Add a **Policy**:
- Policy name: `Allow users`
- Action: `Allow`
- Include: your email

Click **Save** ✅

---

## 4. Cloudflare Tunnel — Expose Heimdall

**Networks → Tunnels → your tunnel → Public Hostname → Add a public hostname**

| Field | Value |
|---|---|
| Subdomain | `heimdall` |
| Domain | `<YOUR-DOMAIN>` |
| Service Type | `HTTP` |
| URL | `heimdall.heimdall.svc.cluster.local:80` |
