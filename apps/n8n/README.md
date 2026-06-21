# n8n

n8n is a workflow automation platform that allows building integrations and automations through a visual node-based editor.

---

## Role in the Homelab

n8n runs automations and integrations between services. Examples of what it can automate:

- Trigger actions based on webhooks
- Integrate external APIs (Slack, email, cloud services)
- Schedule recurring tasks
- Build notification pipelines

---

## Configuration

- **Image:** `n8nio/n8n:latest`
- **Replicas:** 1
- **Database backend:** PostgreSQL (CNPG cluster)
- **Persistence:** 5Gi (`sata` StorageClass) for n8n data files
- **Resources:**
  - CPU: 250m request / 500m limit
  - Memory: 256Mi request / 512Mi limit
- **Service:** ClusterIP on port 5678

---

## Database

n8n stores workflows, credentials, and execution history in PostgreSQL:

- **Host:** `postgres-rw.postgres.svc.cluster.local`
- **Database:** `n8n`
- **User:** `pgadmin`
- **Credentials:** pulled from Vault via ExternalSecret

---

## SSO Limitation

The **free (Community) edition of n8n does not support SAML/OIDC SSO**. SAML/LDAP authentication requires n8n Enterprise. n8n uses its own user management with email/password login.

---

## TLS (Internal)

n8n serves HTTPS internally using a certificate issued by cert-manager via the Vault PKI (`vault-issuer` ClusterIssuer).

- **Certificate:** `certificate.yaml` — requests a cert for `n8n.n8n.svc.cluster.local`
- **Secret:** `n8n-tls-secret` (created automatically by cert-manager)
- **Duration:** 1h15m, auto-renewed 1h before expiry (didactic — renews every ~15m to observe the rotation cycle)

The certificate is signed by **Homelab Root CA**. Browsers accessing n8n directly via Tailscale will show a "Not secure" warning unless the CA is installed in the OS trust store — the connection is still encrypted.

> **Note:** cert-manager updates the Kubernetes Secret when the certificate renews, but n8n does not dynamically reload its TLS config. A pod restart is required to pick up the new certificate. **Stakater Reloader** is installed and handles this automatically — it detects the Secret change and triggers a rolling restart of the n8n Deployment.

### Cloudflare Tunnel origin settings

Since n8n now speaks HTTPS with a private CA cert, the Cloudflare Tunnel must be configured to connect to the origin over HTTPS and skip TLS verification (Cloudflare cannot verify a private CA):

- **Origin protocol:** `HTTPS`
- **No TLS Verify:** ✅ enabled — allows Cloudflare to accept the private CA certificate without validation

This setting is configured in the Cloudflare dashboard under **Zero Trust → Networks → Tunnels → Configure → Public Hostnames → n8n**.

> **Why No TLS Verify is safe here:** Cloudflare terminates the public TLS connection with its own trusted certificate. The "No TLS Verify" only applies to the internal leg between Cloudflare's edge and the cluster pod — traffic is still encrypted end-to-end, Cloudflare just doesn't validate the origin cert's CA chain.

---

## Security

The container runs as a non-root user:
- `runAsUser: 1000`
- `fsGroup: 1000`

---

## Secrets

| ExternalSecret | Vault path | Purpose |
|---|---|---|
| `external-secret-n8n.yaml` | `kv/postgres/superuser` | PostgreSQL credentials (shared CNPG superuser) |

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `n8n.yaml` | Deployment, PVC, and Service for n8n |
| `certificate.yaml` | cert-manager Certificate for internal TLS |
| `external-secret-n8n.yaml` | Pulls PostgreSQL credentials from Vault |
