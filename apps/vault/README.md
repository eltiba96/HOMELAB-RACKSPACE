# HashiCorp Vault

Vault is the central secrets management system for this homelab. All sensitive credentials (database passwords, API tokens, SMTP credentials, OAuth client secrets) are stored in Vault and delivered to Kubernetes workloads via the **External Secrets Operator**.

---

## Role in the Homelab

```
Vault (KV store)
    │
    ▼
External Secrets Operator
    │
    ▼
Kubernetes Secret
    │
    ▼
Application Pod
```

Vault is the single source of truth for secrets. No credentials are stored directly in this Git repository or in Kubernetes Secrets created manually.

---

## Configuration

- **Storage backend:** Raft (integrated HA storage)
- **TLS:** disabled (TLS is terminated by the cluster ingress / Cloudflare)
- **UI:** enabled
- **Replicas:** 1

---

## Installation

Vault is deployed via ArgoCD using the official HashiCorp Helm chart. The ArgoCD application is defined in `application.yaml`.

Chart: `hashicorp/vault` v0.28.0

---

## Initial Setup (first time only)

These steps are performed **once** after Vault is deployed for the first time. They are not managed by ArgoCD.

All Vault configuration below was done through the **Vault web UI** (`ui = true` in `values.yaml`). The only `kubectl` step that remains is creating the `vault-token` Secret, which acts on Kubernetes — not on Vault.

### 1. Initialize Vault — UI

Open the Vault UI. On first load it shows the **Initialize** screen.

- Set **Key shares** and **Key threshold** (e.g. 1 / 1 for a single-operator homelab).
- Click **Initialize**.

> **Important:** Download the generated unseal key(s) and root token and store them in a secure offline location. They are shown only once. Never commit them to Git.

### 2. Unseal and log in — UI

On the **Unseal** screen, paste each unseal key until the threshold is met. Then log in with the **root token** (method: *Token*).

### 3. Enable KV v2 secret engine — UI

**Secrets** → **Enable new engine** → **KV** → Path `kv`, Version `2`.

### 4. Create a Vault policy for ESO — UI

The External Secrets Operator only needs read access to the `kv/` path.

**Policies** → **ACL Policies** → **Create ACL policy** → Name `external-secrets`:

```hcl
path "kv/data/*"     { capabilities = ["read"] }
path "kv/metadata/*" { capabilities = ["read", "list"] }
```

### 5. Issue a token for ESO and store it in the cluster

ESO authenticates to Vault using a **static token** stored in a Kubernetes Secret named `vault-token` in the `external-secrets` namespace. This is the auth method declared in `apps/external-secrets-operator/secret-store.yaml`.

Create the token in the UI (**Access** → **Tokens** → **Create token**):

- **Policies:** `external-secrets`
- **Period:** `720h` (periodic token — renews indefinitely while ESO uses it)
- **No default policy:** enabled

Then hand the token to ESO. This writes a Kubernetes Secret, so it is done with `kubectl`:

```bash
kubectl create namespace external-secrets --dry-run=client -o yaml | kubectl apply -f -
kubectl -n external-secrets create secret generic vault-token \
  --from-literal=token="<TOKEN_FROM_UI>"
```

### 6. Enable Kubernetes Auth (for cert-manager only) — UI

cert-manager uses the Kubernetes auth method (its `ClusterIssuer` authenticates via its own ServiceAccount). ESO does **not** use this method.

1. **Access** → **Authentication Methods** → **Enable new method** → **Kubernetes**. Set **Kubernetes host** to `https://kubernetes.default.svc`.
2. **Policies** → **ACL Policies** → **Create ACL policy** → Name `cert-manager`:

   ```hcl
   path "pki/sign/homelab-role" { capabilities = ["create", "update"] }
   ```

3. Under the **Kubernetes** auth method → **Create role**:
   - **Role name:** `cert-manager-auth-role`
   - **Bound service account names:** `cert-manager`
   - **Bound service account namespaces:** `cert-manager`
   - **Policies:** `cert-manager`
   - **TTL:** `1h`

> The role name `cert-manager-auth-role` is referenced by `apps/cert-manager/vault-issuer.yaml`. Do not rename it without updating the ClusterIssuer.

### 7. Enable PKI for cert-manager — UI

1. **Secrets** → **Enable new engine** → **PKI**. After enabling, set **Max lease TTL** to `87600h` in the engine's configuration.
2. Generate the root CA — **Configure** → **Generate root** (type *internal*):
   - **Common name:** `Homelab Root CA`
   - **TTL:** `87600h`
3. Create the role — **Roles** → **Create role** → Name `homelab-role`:
   - **Allowed domains:** `<YOUR-DOMAIN>,svc.cluster.local`
   - **Allow subdomains:** enabled
   - **Max TTL:** `72h`

> The current certificates for Jenkins and n8n use `duration=1h15m` for didactic purposes (to observe the rotation cycle). The `max_ttl=72h` is the upper bound allowed by Vault — cert-manager can request any duration up to that limit.

---

## Secret Paths (KV v2)

The following paths are used by ExternalSecrets across the cluster. The `kv/` prefix is the KV engine mount and is **implicit** for the ExternalSecret `remoteRef.key` field — do not include it there.

| Vault path | Properties | Used by |
|---|---|---|
| `kv/argocd-oauth` | `client_secret` | ArgoCD Keycloak OIDC |
| `kv/cloudflare/tunnel` | `token` | Cloudflare Tunnel |
| `kv/grafana` | `username`, `password` | Grafana admin |
| `kv/grafana-oauth` | `client_secret` | Grafana Keycloak OIDC |
| `kv/jenkins` | `username`, `password`, `keystore_password` | Jenkins admin + PKCS12 keystore |
| `kv/keycloak` | `username`, `password` | Keycloak admin |
| `kv/postgres/superuser` | `username`, `password` | CNPG superuser (shared by CNPG, Keycloak DB, n8n DB, Grafana DB) |
| `kv/backblaze/s3` | `access-key-id`, `secret-access-key` | Backblaze B2 S3 credentials (shared by Vault Raft backup and CNPG backups) |
| `kv/alertmanager/telegram` | `bot-token` | Alertmanager Telegram bot |

---

## CA Certificate

The `secret/homelab-ca.crt` file contains the **public** root CA certificate used by cert-manager. This can be safely committed to the repository and distributed to clients that need to trust certificates issued by the homelab PKI.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition (Helm chart + manifests, 3 separate sources) |
| `values.yaml` | Helm values for Vault |
| `cronjob-backup.yaml` | CronJob: daily Raft snapshot to Backblaze B2 at 04:00 UTC |
| `external-secret-backup.yaml` | ESO: pulls B2 credentials from Vault for the backup CronJob |
| `secret/homelab-ca.crt` | Public root CA certificate |
