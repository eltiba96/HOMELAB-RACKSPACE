# Cloudflare Tunnel

Cloudflare Tunnel (`cloudflared`) exposes internal cluster services to the internet without opening any firewall ports. Traffic flows from the internet through Cloudflare's edge to the tunnel daemon running inside the cluster.

---

## Role in the Homelab

All public-facing services are exposed through the Cloudflare Tunnel. No NodePort, LoadBalancer, or port-forwarding is needed.

```
Internet user
     │
     ▼
Cloudflare Edge (TLS termination)
     │
     ▼  (encrypted tunnel)
cloudflared pod (inside k8s cluster)
     │
     ▼
Kubernetes Service (ClusterIP)
     │
     ▼
Application pod
```

---

## Configuration

- **Image:** `cloudflare/cloudflared:latest`
- **Replicas:** 1
- **Tunnel token:** pulled from Vault via ExternalSecret
- **Resources:** 256Mi memory, 200m CPU

---

## Exposed Services

Services are configured in the Cloudflare dashboard (Zero Trust → Tunnels → Configure):

| Public URL | Internal service |
|---|---|
| `heimdall.<YOUR-DOMAIN>` | `heimdall.heimdall.svc.cluster.local:80` |
| `keycloak.<YOUR-DOMAIN>` | `keycloak.keycloak.svc.cluster.local:80` |
| `grafana.<YOUR-DOMAIN>` | `monitoring-grafana.monitoring.svc.cluster.local:80` |

Add new public services by editing the tunnel configuration in the Cloudflare dashboard — no cluster changes are needed.

---

## Cloudflare Access + Keycloak SSO

Cloudflare Zero Trust Access protects services that don't have built-in authentication (e.g. Heimdall). Authentication is delegated to Keycloak via OIDC.

### Setup Steps

#### 1. Create the Keycloak client

In Keycloak (`homelab` realm):
1. Create a new client: `cloudflare-access`
2. Set **Client authentication** to ON
3. Add redirect URI: `https://<your-team>.cloudflareaccess.com/cdn-cgi/access/callback`
4. Copy the client secret

#### 2. Configure Cloudflare Zero Trust IdP

In Cloudflare dashboard → Zero Trust → Settings → Authentication:
1. Add a new IdP: **OpenID Connect**
2. Set the issuer URL: `https://keycloak.<YOUR-DOMAIN>/realms/homelab`
3. Enter the client ID (`cloudflare-access`) and client secret from Keycloak

#### 3. Create an Access Application

In Cloudflare Zero Trust → Access → Applications:
1. Create a new application for the service you want to protect
2. Set the domain (e.g. `heimdall.<YOUR-DOMAIN>`)
3. Add a policy that allows your Keycloak users to access it

---

## Secrets

| ExternalSecret | Vault path | Key |
|---|---|---|
| `external-secret-cloudflare.yaml` | `kv/cloudflare/tunnel` | `token` |

The tunnel token is created in the Cloudflare dashboard (Zero Trust → Networks → Tunnels → Create a tunnel → Docker connector → copy the token) and stored in Vault. Never commit it to Git.

```bash
vault kv put kv/cloudflare/tunnel token=<your-tunnel-token>
```

See `cloudflare-access-keycloak-setup.md` in this folder for the full step-by-step SSO setup, and `cloudflare-video-reference.md` for a video walkthrough.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `deployment.yaml` | cloudflared Deployment + Service |
| `external-secret-cloudflare.yaml` | Pulls tunnel token from Vault |
