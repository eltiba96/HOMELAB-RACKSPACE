# External Secrets Operator (ESO)

The External Secrets Operator bridges HashiCorp Vault and Kubernetes. It reads secrets from Vault and creates native Kubernetes `Secret` objects that applications can consume normally.

---

## Role in the Homelab

Without ESO, applications would need direct Vault integration. With ESO, the flow is transparent:

```
Vault KV store
      │
      │  (ESO reads from Vault using a token)
      ▼
ExternalSecret (CRD)
      │
      │  (ESO creates/syncs)
      ▼
Kubernetes Secret
      │
      ▼
Application Pod (sees a normal K8s Secret)
```

---

## Architecture

### ClusterSecretStore

The `secret-store.yaml` defines a `ClusterSecretStore` that tells ESO how to connect to Vault:

- **Backend:** HashiCorp Vault
- **Vault URL:** `http://vault.vault.svc.cluster.local:8200`
- **Auth method:** Token (stored in the `external-secrets` namespace)
- **Secret engine:** KV v2 at path `kv/`

The ClusterSecretStore is **cluster-scoped**, meaning all namespaces can reference it.

### ExternalSecret

Each application that needs secrets has its own `ExternalSecret` resource. For example:

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: my-app-secret
  namespace: my-app
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: ClusterSecretStore
  target:
    name: my-app-secret          # name of the K8s Secret to create
  data:
    - secretKey: password        # key in the K8s Secret
      remoteRef:
        key: my-app              # path in Vault, relative to the engine mount `kv/`
        property: password       # field within the Vault secret
```

> **Note:** the `kv/` engine mount is already configured in the ClusterSecretStore (`path: "kv"`). Do **not** include the `kv/` prefix in `remoteRef.key` — ESO would look up `kv/kv/my-app` and fail.

---

## Installation

Deployed via ArgoCD using the External Secrets Operator Helm chart v2.3.0.

---

## Vault Token

ESO authenticates to Vault using a token stored in a Kubernetes Secret in the `external-secrets` namespace. This token must be created manually before ESO can sync secrets:

```bash
kubectl create secret generic vault-token \
  -n external-secrets \
  --from-literal=token=<YOUR_VAULT_TOKEN>
```

> The token should have a Vault policy that allows reading from the `kv/` path. Do not use the root token in production — create a dedicated policy and token.

### Example Vault policy

Created in the Vault web UI under **Policies** → **ACL Policies** → **Create ACL policy** (name `external-secrets`):

```hcl
path "kv/*" {
  capabilities = ["read", "list"]
}
```

Then issue the token in the UI under **Access** → **Tokens** → **Create token** with policy `external-secrets` and *no default policy*, and place it in the cluster with the `kubectl create secret` command above.

---

## How ExternalSecrets Work

1. ESO reads the `ExternalSecret` CR
2. It authenticates to Vault using the token in `vault-token` secret
3. It fetches the value from the Vault path specified
4. It creates (or updates) a Kubernetes `Secret` with the fetched value
5. It re-syncs at the interval defined (`refreshInterval`)

If Vault is unreachable or the path doesn't exist, ESO sets a `SecretSyncError` condition on the ExternalSecret and retries.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `secret-store.yaml` | ClusterSecretStore pointing to Vault |
