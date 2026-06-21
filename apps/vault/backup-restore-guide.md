# Vault Backup and Restore Guide (Raft Snapshot)

## How it works

The backup uses Vault's native **Raft Snapshot** mechanism.
A snapshot captures the full logical state of Vault (KV secrets, policies, PKI, auth configs) into a single `.snap` file (~422KB for this homelab).

The Kubernetes CronJob (`cronjob-backup.yaml`) runs automatically every night at 04:00 UTC:
1. Authenticates to Vault via Kubernetes auth (ServiceAccount `vault-backup`)
2. Saves the Raft snapshot to `/tmp/vault.snap`
3. Uploads to Backblaze B2 bucket `vault-rackspace/backup/`

B2 credentials are pulled from the same Vault path used by CNPG (`backblaze/s3`).
Retention is handled by a **Backblaze B2 lifecycle rule** — no logic needed in the script.

---

## Initial Setup (one time only)

### 1. Create the Backblaze B2 bucket

In the Backblaze B2 dashboard, create a new private bucket named `vault-rackspace`.
Use the same account and credentials as `postgres-rackspace` — the existing key has access to all buckets.

### 2. Set the lifecycle rule on Backblaze B2

Bucket `vault-rackspace` → **Lifecycle Settings** → **Delete files older than: 7 days**.

### 3. Create the snapshot policy in Vault UI

**Policies → ACL Policies → Create ACL Policy**
- Name: `vault-snapshot`
- Policy:
```hcl
path "sys/storage/raft/snapshot" {
  capabilities = ["read"]
}
```

### 4. Create the Kubernetes auth role in Vault UI

**Access → Auth Methods → kubernetes → Roles → Create**
- Name: `vault-backup`
- Bound service account names: `vault-backup`
- Bound service account namespaces: `vault`
- Generated Token's Policies: `vault-snapshot`
- Generated Token's TTL: `1h`

### 5. Push to Git

`external-secret-backup.yaml` and `cronjob-backup.yaml` are automatically picked up by ArgoCD.

Verify the ExternalSecret is synced:
```bash
kubectl get externalsecret vault-backup-credentials -n vault
```

---

## Manual Backup

```bash
kubectl create job vault-backup-manual --from=cronjob/vault-raft-backup -n vault
kubectl logs -n vault job/vault-backup-manual -f
```

To clean up the job afterwards:
```bash
kubectl delete job vault-backup-manual -n vault
```

---

## Restore

> **Warning:** Restore completely overwrites the current Vault state with the snapshot. Any tokens issued after the backup will become invalid.

### 1. Download the snapshot from B2

```bash
aws s3 cp s3://vault-rackspace/backup/vault-<DATE>.snap ./vault-restore.snap \
  --endpoint-url https://s3.eu-central-003.backblazeb2.com
```

### 2. Copy the snapshot into the Vault pod

```bash
kubectl cp ./vault-restore.snap vault/vault-0:/tmp/restore.snap
```

### 3. Run the restore

```bash
kubectl exec -n vault vault-0 -- sh -c '
  export VAULT_ADDR=http://127.0.0.1:8200
  export VAULT_TOKEN=<ROOT_TOKEN>
  vault operator raft snapshot restore -force /tmp/restore.snap
'
```

### 4. Unseal Vault (it restarts sealed after restore)

```bash
kubectl exec -n vault vault-0 -- vault operator unseal <UNSEAL_KEY>
```

### 5. Restart ESO

After restore, application Vault tokens become invalid. Restart ESO to re-authenticate:

```bash
kubectl rollout restart deployment external-secrets -n external-secrets
kubectl rollout restart deployment external-secrets-cert-controller -n external-secrets
kubectl rollout restart deployment external-secrets-webhook -n external-secrets
```

ExternalSecrets will re-sync automatically.

---

## List snapshots on B2

```bash
aws s3 ls s3://vault-rackspace/backup/ \
  --endpoint-url https://s3.eu-central-003.backblazeb2.com
```

---

## Related files

| File | Purpose |
|---|---|
| `external-secret-backup.yaml` | Syncs B2 credentials from Vault KV (`backblaze/s3`) |
| `cronjob-backup.yaml` | CronJob + ServiceAccount for the nightly backup |
