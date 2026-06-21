# PVC Monitor

Monitors actual disk usage of all Kubernetes PVCs and exposes the data to Prometheus + Grafana.

## Why this exists

On Rackspace Spot, `kubelet_volume_stats_*` metrics and cadvisor filesystem metrics are not exposed. PVC volumes (Cinder/`/dev/xvd*`) are not visible to node-exporter. The only reliable way to get actual PVC usage is to `kubectl exec` into the pod and run `df`.

---

## Architecture

```
CronJob (every 5 min)
    │  kubectl exec <pod> -- df -B1 <mountpath>
    │  for every running pod with a PVC
    ▼
Pushgateway (prom/pushgateway)
    │
    │  Prometheus scrapes every 30s
    ▼
Prometheus
    │
    ▼
Grafana dashboard "PVC Storage Usage"
```

---

## Components

| Resource | Purpose |
|---|---|
| `pushgateway.yaml` | Pushgateway Deployment + Service + ServiceMonitor |
| `rbac.yaml` | ServiceAccount + ClusterRole allowing pod list + exec |
| `script-configmap.yaml` | Shell script that collects df metrics and pushes them |
| `cronjob.yaml` | CronJob running the script every 5 minutes |
| `dashboard-configmap.yaml` | Grafana dashboard (auto-imported via sidecar) |

---

## Metrics

| Metric | Description |
|---|---|
| `pvc_size_bytes` | Total capacity of the PVC |
| `pvc_used_bytes` | Bytes currently used |
| `pvc_available_bytes` | Bytes available |

All metrics have labels: `namespace`, `pvc`, `pod`.

---

## Grafana Dashboard

The dashboard "PVC Storage Usage" is auto-imported via the Grafana sidecar (label `grafana_dashboard: "1"`).

It shows:
- **Bar gauge:** usage % per PVC with color thresholds (green < 70%, yellow < 90%, red ≥ 90%)
- **Table:** one row per PVC with Namespace, PVC, Size, Used, Available, Used % columns sorted by Used % descending

The table uses `format: table` instant queries + `merge` + `groupBy` (lastNotNull on namespace/pvc) to produce one clean row per PVC.

---

## How the script works

1. `kubectl get pods --all-namespaces -o json` — lists all running pods
2. `jq` extracts: namespace, pod name, PVC name, mount path (correlating `spec.volumes` to `spec.containers[].volumeMounts`)
3. For each PVC mount: `kubectl exec <pod> -- df -B1 <mountpath>` — gets usage in bytes
4. Pushes 3 metrics to Pushgateway via HTTP POST
5. Prometheus scrapes the Pushgateway every 30s

---

## Notes

- `concurrencyPolicy: Forbid` — prevents overlapping runs if a job takes longer than 5 minutes
- `honorLabels: true` on the ServiceMonitor — preserves the `pvc`/`namespace` labels pushed by the script
- Pushgateway stores metrics in memory — if it restarts, metrics reappear after the next CronJob run (within 5 minutes)
- The script does not use `set -e` — if a single `kubectl exec` or `curl` fails for one pod, the job continues with the remaining PVCs instead of failing entirely
- If a `KubeJobFailed` alert fires for an old pvc-monitor job, delete it to clear the alert: `kubectl delete job -n monitoring <job-name>`
