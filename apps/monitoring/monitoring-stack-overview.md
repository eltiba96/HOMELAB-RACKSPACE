# Monitoring Stack — Component Overview

## Components

### 1. Beyla (eBPF Auto-Instrumentation)

Listens directly in the Linux kernel — no code changes needed in Keycloak or Postgres. Intercepts every HTTP request and SQL query automatically.

**Output:** raw traces and metrics.

### 2. OpenTelemetry Collector (Router and Translator)

Receives data from Beyla, enriches it (pod names, namespaces), and routes it to the correct backends. The `service_graph` connector converts traces into metrics for topology graphs.

**Output:** metrics → Prometheus, traces → Tempo.

### 3. Prometheus (Metrics Database)

Stores numerical time-series data (e.g. requests/second, latency in ms). Does not store per-request details — only aggregated numbers.

### 4. Grafana Tempo (Trace Database)

Stores the full journey of individual requests. Example: if a user clicks "Login", Tempo records the request passing through Cloudflare, then Keycloak, then Postgres.

### 5. Grafana (Dashboard UI)

Does not store data. Connects to Prometheus and Tempo, reads the data, and renders graphs, node graphs, and tables.

---

## Data Flow

```
User attempts to log in to Keycloak
        ↓
Beyla intercepts the call in the kernel → creates a Trace
        ↓
Beyla sends the trace to the OpenTelemetry Collector
        ↓
Collector:
  ├── sends trace to Tempo       (for future debugging)
  └── derives a metric           (e.g. Keycloak → Postgres latency) → sends to Prometheus
        ↓
Grafana:
  ├── Prometheus data  → topology bubbles and RED metrics graphs
  └── Click a bubble   → Tempo provides per-request trace detail
```

---

## Key Distinction

| Tool | Answers |
|---|---|
| **Prometheus** | *IF* there is a problem (e.g. latency spike) |
| **Tempo** | *WHERE* and *WHY* (e.g. a slow SQL query) |
| **Beyla** | Source of both — zero-instrumentation eBPF agent |
