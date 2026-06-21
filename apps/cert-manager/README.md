# cert-manager

cert-manager automates the issuance and renewal of TLS certificates in the cluster. It is configured to use **HashiCorp Vault PKI** as the certificate authority.

---

## Role in the Homelab

cert-manager issues TLS certificates for internal cluster services that need mTLS or HTTPS. Public-facing services use TLS terminated by Cloudflare, so cert-manager is primarily used for internal PKI.

> **Note:** Currently only **Jenkins** and **n8n** use cert-manager, for testing and learning purposes. It is not yet used in production across all services.

### Certificate durations in use

| App | Duration | renewBefore | Effective renewal interval | Purpose |
|---|---|---|---|---|
| Jenkins | 1h15m | 1h | ~15 min | Didactic — observe rotation cycle |
| n8n | 1h15m | 1h | ~15 min | Didactic — observe rotation cycle |

For production services, use `duration: 72h` / `renewBefore: 24h` (Vault PKI `max_ttl` upper bound).

> **Important:** Applications do not reload TLS certificates dynamically when the Kubernetes Secret is updated. A pod restart is required to pick up the renewed certificate. Use **Stakater Reloader** to automate restarts on secret rotation.

---

## Configuration

- **Chart version:** 1.14.5
- **CRDs:** installed automatically
- **Resources:** minimal (10m CPU, 32Mi memory) — cert-manager is lightweight
- **Log level:** 2 (verbose, useful for debugging Vault integration)

---

## Vault PKI Integration

cert-manager is configured with a `ClusterIssuer` that requests certificates from Vault's PKI secrets engine.

### ClusterIssuer

Defined in `vault-issuer.yaml`:

- **Vault URL:** `http://vault.vault.svc.cluster.local:8200`
- **PKI path:** `pki/sign/homelab-role`
- **Auth method:** Kubernetes (cert-manager's ServiceAccount authenticates to Vault)

### How it works

1. A `Certificate` resource is created in the cluster
2. cert-manager sends a CSR to Vault at `pki/sign/homelab-role`
3. Vault signs it using the homelab Root CA
4. cert-manager stores the resulting certificate in a Kubernetes `Secret`
5. cert-manager monitors expiry and renews automatically

---

## RBAC

`rbac.yaml` grants cert-manager permission to create `serviceaccounts/token` — required for the Kubernetes auth flow with Vault.

---

## Prerequisites

Before cert-manager can issue certificates, Vault must be configured with:

1. PKI secrets engine enabled at `pki/`
2. A root CA generated
3. A role `homelab-role` allowing the required domains
4. A Kubernetes auth role bound to cert-manager's ServiceAccount

See `apps/vault/README.md` for Vault setup commands.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Helm values (resources, log level) |
| `vault-issuer.yaml` | ClusterIssuer backed by Vault PKI |
| `rbac.yaml` | RBAC for Kubernetes auth token creation |
