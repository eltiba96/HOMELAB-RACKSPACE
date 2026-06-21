# Tailscale Subnet Router

Tailscale provides private WireGuard-based VPN access to the homelab. The Kubernetes Tailscale operator runs as a **subnet router**, advertising the cluster CIDR so any Tailnet device can reach ClusterIP services directly.

---

## Role in the Homelab

The homelab uses two separate networking layers:

| Layer | Tool | Purpose |
|---|---|---|
| Public | Cloudflare Tunnel | Internet-facing services, no open ports |
| Private | Tailscale | Admin access — Kubernetes API, internal dashboards, ClusterIP services |

```
Internet traffic  →  Cloudflare Edge  →  cloudflared pod  →  ClusterIP services
Private traffic   →  WireGuard (Tailscale)  →  subnet router pod  →  ClusterIP services
```

---

## Configuration

- **Operator:** Tailscale Kubernetes Operator (Helm)
- **Resource:** `Connector` (subnet router mode)
- **Advertised subnet:** `10.21.0.0/16`
- **Auth:** OAuth credentials (passed via `--set-string` at install time)

---

## Installation

> Tailscale is installed **manually** (not managed by ArgoCD). Run these commands once on a new cluster.

### 1. Generate OAuth credentials

Tailscale admin console → **Settings → OAuth Clients** → create client with `devices` write scope. Save the client ID and secret.

### 2. Install the Tailscale Operator

```bash
helm repo add tailscale https://pkgs.tailscale.com/helmcharts
helm repo update
helm upgrade --install tailscale-operator tailscale/tailscale-operator \
  -n tailscale --create-namespace \
  --set-string oauth.clientId=<CLIENT_ID> \
  --set-string oauth.clientSecret=<CLIENT_SECRET>
```

### 3. Apply the Connector

```bash
kubectl apply -f apps/tailscale/subnet-router.yaml
```

### 4. Approve the subnet route

Tailscale admin console → **Machines** → find subnet router → approve `10.21.0.0/16`.

### 5. Verify

```bash
kubectl get pods -n tailscale
kubectl get connector subnet-router
```

---

## Access Control

Use Tailscale ACLs to control which Tailnet devices reach the advertised subnet:

```json
{
  "action": "accept",
  "src": ["tag:admin"],
  "dst": ["10.21.0.0/16:*"]
}
```

---

## Key Files

| File | Purpose |
|---|---|
| `subnet-router.yaml` | Tailscale `Connector` resource advertising `10.21.0.0/16` |
