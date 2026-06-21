# Beyla (eBPF Auto-Instrumentation)

Beyla is an eBPF-based auto-instrumentation agent by Grafana Labs. It intercepts HTTP and SQL traffic at the kernel level without requiring any code changes in the applications.

---

## Role in the Homelab

Beyla solves the problem of instrumenting applications that don't have built-in OpenTelemetry support. It automatically captures:

- HTTP request duration, status codes, method, path
- Database query latency and errors
- RED metrics (Rate, Errors, Duration)
- Distributed traces with span context

```
Kernel (eBPF hooks)
      │
      ▼
Beyla (captures HTTP/SQL)
      │
      ▼  OTLP HTTP (port 4318)
OpenTelemetry Collector
      │
      ├──► Prometheus (metrics)
      └──► Tempo (traces)
```

---

## Configuration

- **Chart:** `grafana/beyla` v1.16.6
- **Mode:** DaemonSet (runs on every node)
- **Host PID:** required (to see all processes)
- **Privileged:** required (for eBPF program loading)
- **Kubernetes attributes:** enabled (enriches spans with pod/namespace/service labels)

### Export targets

- **OTEL metrics:** OpenTelemetry Collector at port `4318` (HTTP)
- **OTEL traces:** OpenTelemetry Collector at port `4318` (HTTP)

---

## Why eBPF?

Traditional instrumentation requires either:
- Adding SDK code to each application (intrusive, language-specific)
- Sidecar proxies like Envoy/Istio (complex, resource overhead)

eBPF hooks directly into the Linux kernel's network and syscall layer. Beyla attaches to these hooks and can observe all HTTP/SQL traffic on the node without touching application code.

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Beyla configuration: export targets, K8s attributes |
