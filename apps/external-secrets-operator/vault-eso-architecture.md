# Vault + External Secrets Operator — Architecture

## Components

| Component | Role |
|---|---|
| **HashiCorp Vault** | Stores secrets in the KV v2 engine mounted at `kv/` (e.g. `kv/postgres/superuser`). |
| **Vault policy `external-secrets`** | Grants read access to `kv/data/*` and `kv/metadata/*`. Without this, any token presented by ESO would be rejected. |
| **Vault static token** | A long-lived periodic token (`-period=720h`) bound to the policy above. Created once during Vault post-install. |
| **K8s Secret `vault-token` (ns `external-secrets`)** | Holds the static token. Referenced by the ClusterSecretStore via `auth.tokenSecretRef`. |
| **External Secrets Operator (ESO)** | Reads the token from the K8s Secret and uses it to fetch values from Vault. |
| **ClusterSecretStore `vault-backend`** | Cluster-scoped CR that declares the Vault address, KV mount, version, and auth method. |
| **ExternalSecret** | Per-application CR that maps a Vault path/property to a key in a Kubernetes Secret. |

## Auth method: why Token instead of Kubernetes Auth

ESO supports both Token auth and Kubernetes auth. This homelab uses **Token auth** because:

- It works the same way whether Vault runs inside or outside the cluster.
- It does not depend on the Kubernetes auth backend being configured first (which simplifies the bootstrap sequence — Vault → ESO → cert-manager).
- The periodic token (`-period=720h`) self-renews indefinitely while ESO uses it, so there is no operational overhead.

cert-manager uses **Kubernetes auth** instead because its native `ClusterIssuer` integration expects a ServiceAccount-based flow. The two methods coexist on the same Vault instance.

## Flow

```
Vault (kv/ engine + policy `external-secrets`)
            ▲
            │   token from K8s Secret `vault-token` (ns external-secrets)
            │
External Secrets Operator
            │
            │   creates / updates
            ▼
Kubernetes Secret (in the consuming app's namespace)
            │
            ▼
Pod (env var or mounted file)
```

See `apps/vault/vault-post-install.md` for the exact commands that create the policy, issue the token, and seed the K8s Secret.
