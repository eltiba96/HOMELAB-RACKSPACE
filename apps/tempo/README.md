# Grafana Tempo

Grafana Tempo is the distributed tracing backend for this homelab. It stores and queries traces produced by Beyla and application-level OpenTelemetry instrumentation.

---

## Role in the Homelab

Tempo receives traces forwarded by the OpenTelemetry Collector and makes them queryable in Grafana. When Prometheus shows that a service has high latency, Tempo allows drilling down into individual traces to find the slow operation.

```
OpenTelemetry Collector
         │
         │  OTLP gRPC (port 4317)
         ▼
       Tempo
         │
         │  Tempo datasource
         ▼
       Grafana (TraceQL queries)
```

---

## Configuration

- **Chart:** `grafana/tempo` v1.24.4
- **Storage:** local filesystem
- **Retention:** 48 hours
- **Persistence:** 5Gi (`sata` StorageClass)
- **Metrics generator:** enabled — Tempo generates RED metrics from traces and writes them to Prometheus, creating service dependency graphs

---

## Storage

Tempo uses local filesystem storage. This is appropriate for a homelab with limited resources and short trace retention. For production use, consider object storage (S3, GCS).

Retention is set to 48 hours, which is sufficient for debugging recent issues.

---

## Metrics Generator

Tempo's built-in metrics generator produces:
- **Service graph metrics** — request rate and latency between services
- **Span metrics** — per-span RED metrics

These are written to Prometheus and allow Grafana to display service dependency maps without additional instrumentation.

---

## Grafana Integration

Tempo is pre-configured as a datasource in Grafana. You can:
- Search traces by service, duration, status code
- Write TraceQL queries for advanced filtering
- Click from a Grafana panel to a specific trace

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Tempo configuration: storage, retention, metrics generator |
