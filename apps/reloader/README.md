# Stakater Reloader

Stakater Reloader is a Kubernetes controller that automatically triggers rolling restarts of Deployments, StatefulSets, and DaemonSets when their referenced ConfigMaps or Secrets change.

---

## Role in the Homelab

cert-manager automatically renews TLS certificates before expiry, but applications like Jenkins and n8n do not dynamically reload their TLS configuration — they require a pod restart to pick up the new certificate.

Reloader watches for changes to Kubernetes Secrets and triggers a rolling restart of any annotated Deployment when the secret data changes. This closes the gap between cert-manager rotating a certificate and the application actually using the new one.

**Annotated Deployments:**

| Deployment | Namespace | Watched Secret(s) |
|---|---|---|
| `n8n` | `n8n` | `n8n-tls-secret` |
| `jenkins` | `jenkins` | `jenkins-tls-secret`, `jenkins-keystore-password` |

---

## Configuration

- **Chart:** `stakater/reloader` v1.0.119
- **Namespace:** `reloader`
- **`watchGlobally: true`** — watches all namespaces cluster-wide, but only triggers rollouts on Deployments that carry the opt-in annotation

---

## How It Works

1. cert-manager renews the certificate and **updates** the existing TLS Secret with new `tls.crt` and `tls.key` data
2. Reloader detects the Secret's data checksum has changed
3. Reloader triggers a rolling restart of every annotated Deployment referencing that Secret
4. The new pod mounts the updated Secret and serves the new certificate

To opt a Deployment into this behavior, add the following annotation to its metadata:

```yaml
metadata:
  annotations:
    reloader.stakater.com/auto: "true"
```

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Helm values: `watchGlobally: true` |
