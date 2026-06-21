# Vault — Post-Install Configuration

After installing Vault with Helm, configure the bridges between Vault and Kubernetes:

1. **External Secrets Operator (ESO)** — uses a **static token** to read secrets from `kv/`.
2. **cert-manager** — uses the **Kubernetes auth method** (ServiceAccount-based) to sign certificates via Vault PKI.

These are two different auth methods because each component has different requirements:

```
                                  Vault
                                    │
                ┌───────────────────┼────────────────────┐
                │                                        │
        Token auth                              Kubernetes auth
        (static token in K8s Secret)            (cert-manager SA → Vault role)
                │                                        │
                ▼                                        ▼
        ExternalSecrets Operator                    cert-manager
        (reads from kv/*)                           (signs certs via pki/sign/...)
```

> **Note:** All Vault configuration below was done through the **Vault web UI** (`ui = true` in `values.yaml`), not the CLI. The only `kubectl` steps that remain are the ones that act on Kubernetes itself (creating the `vault-token` Secret and applying the `ClusterSecretStore`) — those happen outside Vault.

## Steps

### 1. Initialize Vault (one-time) — UI

Open the Vault UI. On first load it shows the **Initialize** screen.

- Set **Key shares** and **Key threshold** (e.g. 1 / 1 for a single-operator homelab, or 5 / 3).
- Click **Initialize**.
- **Download the generated unseal key(s) and root token** — they are shown only once. Store them in a secure offline location, never in Git.

### 2. Unseal Vault — UI

After init the UI shows the **Unseal** screen.

- Paste each unseal key until the threshold is met.
- Vault unseals and shows the login screen.

### 3. Log in — UI

Log in with the **root token** (method: *Token*).

### 4. Enable the KV v2 engine — UI

**Secrets** → **Enable new engine** → **KV** →

- **Path:** `kv`
- **Version:** 2

### 5. Configure the ESO auth (token-based)

#### 5a. Create a Vault policy granting read access to `kv/` — UI

**Policies** → **ACL Policies** → **Create ACL policy**

- **Name:** `external-secrets`
- **Policy:**

```hcl
path "kv/data/*"     { capabilities = ["read"] }
path "kv/metadata/*" { capabilities = ["read", "list"] }
```

#### 5b. Issue a long-lived token bound to that policy — UI

**Access** → **Tokens** → **Create token** (or use the token auth method's create form)

- **Policies:** `external-secrets`
- **Period:** `720h` — makes it a periodic token that auto-renews indefinitely while ESO uses it.
- **No default policy:** enabled.
- Copy the generated token value.

#### 5c. Hand the token to ESO — kubectl (Kubernetes-side)

This step writes a Kubernetes Secret, so it is done with `kubectl`, not in the Vault UI:

```bash
kubectl create namespace external-secrets --dry-run=client -o yaml | kubectl apply -f -

kubectl -n external-secrets create secret generic vault-token \
  --from-literal=token="<TOKEN_FROM_STEP_5b>"
```

This matches the `tokenSecretRef` in `apps/external-secrets-operator/secret-store.yaml`.

### 6. Configure cert-manager auth (Kubernetes auth method) — UI

#### 6a. Enable the Kubernetes auth method

**Access** → **Authentication Methods** → **Enable new method** → **Kubernetes**.

In its configuration set:

- **Kubernetes host:** `https://kubernetes.default.svc`

#### 6b. Create a policy that allows signing certs

**Policies** → **ACL Policies** → **Create ACL policy**

- **Name:** `cert-manager`
- **Policy:**

```hcl
path "pki/sign/homelab-role" { capabilities = ["create", "update"] }
```

#### 6c. Bind cert-manager's ServiceAccount to that policy

Under the **Kubernetes** auth method → **Create role**:

- **Role name:** `cert-manager-auth-role`
- **Bound service account names:** `cert-manager`
- **Bound service account namespaces:** `cert-manager`
- **Policies:** `cert-manager`
- **TTL:** `1h`

> The role name `cert-manager-auth-role` is referenced by `apps/cert-manager/vault-issuer.yaml`. Renaming it here breaks the ClusterIssuer.

### 7. Apply the ClusterSecretStore — kubectl (Kubernetes-side)

The `ClusterSecretStore` CR in `apps/external-secrets-operator/` points to Vault and uses the token from step 5b. It is a Kubernetes manifest, applied via ArgoCD or directly:

```bash
kubectl apply -f apps/external-secrets-operator/secret-store.yaml
```

### 8. Verify

```bash
# ESO can talk to Vault
kubectl get clustersecretstore vault-backend -o jsonpath='{.status.conditions[*]}'

# cert-manager can sign certs (apply a Certificate and check status)
kubectl get certificates -A
```
