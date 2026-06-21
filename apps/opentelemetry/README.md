# OpenTelemetry Collector

The OpenTelemetry Collector acts as the central telemetry routing layer. It receives traces and metrics from applications and Beyla, enriches them with Kubernetes metadata, and forwards them to the appropriate backends (Prometheus and Tempo).

---

## Role in the Homelab

```
Beyla (eBPF) ──► OTel Collector ──► Tempo    (traces)
App OTLP     ──►                └──► Prometheus (metrics)
```

The Collector decouples instrumentation from backends. If you change your tracing backend, you only update the Collector configuration — applications don't change.

---

## Deployment Mode

**DaemonSet** — one Collector pod runs on every node in the cluster. This ensures Beyla (which runs with host PID access) can export directly to a local Collector endpoint.

---

## Pipeline Configuration

### Receivers

| Receiver | Protocol | Port |
|---|---|---|
| OTLP | gRPC | 4317 |
| OTLP | HTTP | 4318 |

Applications send traces and metrics to the Collector using the OTLP protocol.

### Processors

| Processor | Purpose | Configured via |
|---|---|---|
| `batch` | Batches data with 10s timeout for efficiency | `config.processors.batch` |
| `memory_limiter` | Prevents OOM crashes (80% / 25% spike) | `config.processors.memory_limiter` |
| `k8sattributes` | Enriches telemetry with pod/namespace/deployment labels | Helm preset `presets.kubernetesAttributes: true` (chart injects it automatically into all pipelines + creates the required ClusterRole) |

### Exporters

| Exporter | Destination | Data |
|---|---|---|
| `otlp/tempo` | `tempo.tempo.svc.cluster.local:4317` (gRPC, TLS insecure) | Traces |
| `prometheusremotewrite` | `http://prometheus-operated.monitoring.svc.cluster.local:9090/api/v1/write` | Metrics |
| `debug` | Collector logs (`verbosity: basic`) | Debug output |

A `service_graph` connector is also enabled, which generates service-graph metrics from traces and feeds them into the metrics pipeline alongside OTLP receivers.

---

## RBAC

`otel-rbac.yaml` grants the Collector's ServiceAccount read access to Kubernetes metadata (nodes, pods, services, deployments, etc.) — required for the `k8sattributes` processor to enrich telemetry with Kubernetes labels.

---

## Image

Uses `otel/opentelemetry-collector-contrib` which includes all community receivers, processors, and exporters (including `k8sattributes` and `prometheusremotewrite`).

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Collector pipeline: receivers, processors, exporters |
| `otel-rbac.yaml` | RBAC for Kubernetes metadata access |
