# Heimdall

Heimdall is the home portal / dashboard for this homelab. It provides a single landing page with links and status indicators for all services.

---

## Role in the Homelab

Heimdall acts as the front page of the homelab — a visual directory of all running services with clickable tiles. It replaces bookmarks with a centralized, self-hosted portal.

---

## Configuration

- **Image:** `lscr.io/linuxserver/heimdall:latest`
- **Replicas:** 1
- **Timezone:** `Europe/Rome`
- **PUID/PGID:** 1000
- **Persistence:** 5Gi PVC (`sata` StorageClass) for Heimdall configuration
- **Service:** ClusterIP on port 80
- **Resources:**
  - CPU: 100m request / 200m limit
  - Memory: 128Mi request / 256Mi limit

---

## Access

Heimdall is exposed publicly via Cloudflare Tunnel at:

```
https://heimdall.<YOUR-DOMAIN>
```

Access is protected by **Cloudflare Zero Trust Access** using Keycloak as the OIDC provider. Users must authenticate via Keycloak before reaching Heimdall.

---

## Cloudflare Access Protection

Since Heimdall does not have built-in authentication, Cloudflare Access acts as an authentication proxy in front of it:

```
User
  │
  ▼
Cloudflare Access (requires Keycloak login)
  │
  ▼
Cloudflare Tunnel
  │
  ▼
heimdall.heimdall.svc.cluster.local:80
```

See `apps/cloudflare/README.md` for Cloudflare Access + Keycloak setup instructions.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `deployment.yaml` | Deployment, PVC, and Service for Heimdall |
