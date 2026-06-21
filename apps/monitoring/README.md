# Monitoring Stack (kube-prometheus-stack)

The monitoring stack provides full observability for the cluster: metrics, dashboards, alerting, and distributed tracing.

---

## Components

| Component | Role |
|---|---|
| **Prometheus** | Time-series metrics collection and storage |
| **Grafana** | Visualization dashboards |
| **Alertmanager** | Alert routing and notification → Telegram |
| **Grafana Tempo** | Distributed tracing backend (deployed separately, see `apps/tempo/`) |
| **OpenTelemetry Collector** | Telemetry routing layer (see `apps/opentelemetry/`) |
| **Beyla** | eBPF auto-instrumentation (see `apps/beyla/`) |

---

## Observability Architecture

```
Application pods
      │
      ▼
Beyla (eBPF) ──────────────────────────► OpenTelemetry Collector
                                               │         │
                                         metrics        traces
                                               │         │
                                               ▼         ▼
                                         Prometheus    Tempo
                                               │         │
                                               └────┬────┘
                                                    ▼
                                                Grafana
```

**Prometheus** answers: *Is there a problem? (when and how often)*
**Tempo** answers: *Where exactly is the problem, and why?*

---

## Configuration

- **Chart:** `kube-prometheus-stack` v83.5.0
- **Prometheus retention:** 2 days
- **Prometheus storage:** 5Gi (`sata` StorageClass)
- **Alertmanager storage:** 5Gi (`sata` StorageClass)
- **Grafana backend:** PostgreSQL (CNPG cluster)

---

## Grafana

### Access

Grafana is exposed via Cloudflare Tunnel at `grafana.<YOUR-DOMAIN>`.

### SSO with Keycloak

Grafana is configured for OIDC authentication via Keycloak:

- **Client ID:** `grafana`
- **Realm:** `homelab`
- **Client secret:** pulled from Vault via `external-secret-grafana-oauth.yaml`
- **Role mapping:** Keycloak roles map to Grafana roles (Admin, Editor, Viewer)

#### Keycloak client setup

1. Create client `grafana` in the `homelab` realm
2. Set redirect URI: `https://grafana.<YOUR-DOMAIN>/login/generic_oauth`
3. Enable client authentication and copy the secret to Vault at `kv/grafana-oauth`

### Datasources preconfigured

| Datasource | URL |
|---|---|
| Prometheus | `http://prometheus-operated.monitoring:9090` |
| Tempo | `http://tempo.tempo.svc.cluster.local:3200` |

---

## Alertmanager

Alertmanager routes all alerts to **Telegram**. The bot token is stored in Vault and injected as a mounted secret — it is never stored in Git.

### Setup (one-time)

1. Create a Telegram bot via `@BotFather` and copy the token
2. Add the token to Vault: path `alertmanager/telegram`, key `bot-token`
3. Set your chat ID in `values.yaml` (`chat_id` field)
4. Push — ArgoCD applies the ExternalSecret and Alertmanager config automatically

### Routing

Two receivers are configured:

| Receiver | Used for | `send_resolved` |
|---|---|---|
| `telegram` | All `critical` / `warning` alerts | `true` — notifies also when an alert resolves |
| `telegram-info` | All `info` alerts (backup success) | `false` — no "resolved" noise |

The following are silenced because they are false positives on Rackspace Spot (managed control plane / preemptible nodes):

| Silenced alert | Reason |
|---|---|
| `Watchdog` | Heartbeat alert, not a real issue |
| `InfoInhibitor` | Internal kube-prometheus-stack mechanism, not a real alert |
| `KubeSchedulerDown` | Rackspace manages the control plane — not scrape-able |
| `KubeControllerManagerDown` | Same reason |
| `KubeProxyDown` | Same reason |
| All `kube-system` alerts | Cilium and system pods are managed by Rackspace Spot |

### Message format

A custom Alertmanager template (`homelab.tmpl` via `templateFiles`) formats all Telegram messages:

- 🔴 critical, ⚠️ warning, ✅ info / resolved
- Bold alert title
- Description with contextual details (e.g. job duration)

### Testing alerts manually

```bash
# Port-forward Alertmanager
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-alertmanager 9093:9093

# Inject a test alert (second terminal)
curl -X POST http://localhost:9093/api/v2/alerts \
  -H 'Content-Type: application/json' \
  -d '[{
    "labels": {"alertname": "VaultBackupOK", "severity": "info"},
    "annotations": {
      "summary": "Vault backup completed",
      "description": "Duration: 1m 23s. Vault Raft snapshot uploaded to Backblaze B2."
    }
  }]'
```

---

## Active Alerts (PrometheusRules)

### Backup alerts (`backup-alerts.yaml`)

#### Failure alerts — fire when a backup has not run or has failed

| Alert | Condition | Severity |
|---|---|---|
| `VaultBackupNotRun` | Vault CronJob not successful in 26h | critical |
| `CNPGDumpNotRun` | pg_dump CronJob not successful in 26h | critical |
| `CNPGWALBackupFailed` | CNPG ScheduledBackup job failed | critical |

#### Success confirmations — fire for ~2h after a successful run

`$value` is the job duration in seconds, shown as `humanizeDuration` in the Telegram message.

| Alert | Condition | Severity |
|---|---|---|
| `VaultBackupOK` | Vault backup job succeeded within 2h | info |
| `CNPGDumpOK` | pg_dump job succeeded within 2h | info |
| `CNPGWALBackupOK` | CNPG WAL backup job succeeded within 2h | info |

> The job duration covers the full execution: dump creation + upload to Backblaze B2. Separating the two phases would require custom metrics pushed to the Pushgateway from within the backup scripts.

### PVC alerts (`pvc-alerts.yaml` in `apps/pvc-monitor/`)

| Alert | Condition | Severity |
|---|---|---|
| `PVCUsageHigh` | PVC usage > 80% | warning |
| `PVCUsageCritical` | PVC usage > 90% | critical |

---

## Secrets

| ExternalSecret | Vault path | Purpose |
|---|---|---|
| `external-secret-grafana.yaml` | `kv/grafana` | Grafana admin credentials |
| `external-secret-grafana-oauth.yaml` | `kv/grafana-oauth` | Keycloak OIDC client secret |
| `external-secret-postgres.yaml` | `kv/postgres/superuser` | Grafana PostgreSQL access |
| `external-secret-alertmanager.yaml` | `alertmanager/telegram` | Alertmanager Telegram bot token |

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Helm values: Grafana SSO, Prometheus storage, Alertmanager + Telegram config |
| `backup-alerts.yaml` | PrometheusRule: Vault and CNPG backup alerts |
| `external-secret-alertmanager.yaml` | Telegram bot token from Vault |
| `external-secret-grafana.yaml` | Grafana admin credentials from Vault |
| `external-secret-grafana-oauth.yaml` | Grafana OAuth client secret from Vault |
| `external-secret-postgres.yaml` | PostgreSQL credentials from Vault |
