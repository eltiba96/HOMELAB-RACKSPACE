# CloudNative PostgreSQL (CNPG)

CNPG is the PostgreSQL operator used in this homelab. It manages a PostgreSQL cluster as a first-class Kubernetes resource, with automated backups and point-in-time recovery.

---

## Role in the Homelab

The CNPG cluster provides the PostgreSQL database backend for multiple applications:

| Database | Used by |
|---|---|
| `keycloak` | Keycloak identity provider |
| `n8n` | n8n workflow automation |
| `grafana` | Grafana dashboards (session store) |

---

## Structure

```
cnpg/
├── operator/     # CNPG operator installation
└── cluster/      # PostgreSQL cluster + backup configuration
```

---

## Operator

The operator is deployed first and manages the lifecycle of PostgreSQL clusters. Chart version: `0.28.0`.

See `operator/application.yaml` for the ArgoCD Application definition.

---

## Cluster

### Configuration

- **PostgreSQL version:** default (managed by CNPG operator)
- **Instances:** 1 (single node)
- **Storage:** 5Gi (`sata` StorageClass)
- **Superuser:** `pgadmin` (credentials from Vault)
- **Database:** `app_db` (additional databases created by applications)

### Endpoints

| Service | Purpose |
|---|---|
| `postgres-rw.postgres.svc.cluster.local:5432` | Read-Write (primary) |
| `postgres-ro.postgres.svc.cluster.local:5432` | Read-Only |

Applications connect to the `-rw` service.

---

## Backup Strategy

### Continuous Backup (WAL archiving)

`backup-schedule.yaml` defines a `ScheduledBackup` that runs daily at **02:00 UTC**.

- **Retention:** 7 days
- **Destination:** Backblaze B2 S3
- **Bucket:** `s3://postgres-rackspace/`
- **Compression:** gzip
- **Method:** Barman (WAL archiving + base backups)

### Logical Dumps

`backup-dump.yaml` defines a `CronJob` that runs daily at **03:00 UTC**.

It performs `pg_dump` for each database individually:
- `keycloak`
- `n8n`
- `grafana`

Dumps are stored in: `s3://postgres-rackspace/logical-dumps/`

This provides an additional human-readable backup independent of Barman.

---

## Point-in-Time Recovery

The `test-restore/postgres-restore.yaml` file is a **manual-only** restore manifest — it is not managed by ArgoCD. Apply it only when you need to restore the cluster to a specific point in time.

```yaml
bootstrap:
  recovery:
    source: postgres-backup
    recoveryTarget:
      targetTime: "2026-05-03 12:30:00+00"
```

To perform a restore, apply this manifest in a separate namespace or after removing the existing cluster.

---

## Secrets

| ExternalSecret | Vault path | Purpose |
|---|---|---|
| `external-secret-postgres.yaml` | `kv/postgres/superuser` | Cluster superuser credentials |
| `external-secret-backup.yaml` | `kv/backblaze/s3` | Backblaze B2 S3 credentials (shared with Vault Raft backup) |

---

## Monitoring

`pod-monitor.yaml` configures a `PodMonitor` so Prometheus scrapes CNPG metrics every 30 seconds. Dashboards are available in Grafana.

---

## Key Files

| File | Purpose |
|---|---|
| `operator/application.yaml` | ArgoCD Application for the CNPG operator |
| `cluster/application.yaml` | ArgoCD Application for the PostgreSQL cluster |
| `cluster/cluster.yaml` | PostgreSQL cluster definition |
| `cluster/backup-schedule.yaml` | Daily WAL backup to Backblaze B2 |
| `cluster/backup-dump.yaml` | Daily logical pg_dump CronJob |
| `cluster/pod-monitor.yaml` | Prometheus PodMonitor |
| `test-restore/postgres-restore.yaml` | Example: point-in-time restore |
