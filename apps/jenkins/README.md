# Jenkins

Jenkins is the CI/CD server for this homelab. It runs pipelines for building, testing, and deploying code.

---

## Role in the Homelab

Jenkins handles automation tasks that don't fit the GitOps model of ArgoCD — primarily build pipelines, image builds, and any scripted automation that requires triggering external systems.

---

## Configuration

- **Chart:** `jenkinsci/jenkins` v5.9.18
- **Jenkins version:** 2.555.2 (pinned via `controller.image.tag`)
- **Persistence:** 5Gi (`sata` StorageClass)
- **Resources:**
  - CPU: 500m request / 1000m limit
  - Memory: 1Gi request / 2Gi limit
- **Service type:** ClusterIP (no direct external access)

---

## Access

Jenkins is exposed via Cloudflare Tunnel. Access is protected through the Cloudflare Zero Trust / Keycloak SSO chain configured for the homelab.

---

## TLS (Internal)

Jenkins serves HTTPS using a certificate issued by cert-manager via the Vault PKI (`vault-issuer` ClusterIssuer).

Unlike n8n, Jenkins requires a **Java keystore** rather than plain PEM files. cert-manager generates a **PKCS12 keystore** alongside the certificate (supported natively by Java 11+, which Jenkins uses).

- **Certificate:** `certificate.yaml` — requests a cert for `jenkins.jenkins.svc.cluster.local` and generates a PKCS12 keystore
- **Secret:** `jenkins-tls-secret` (created by cert-manager, contains `tls.crt`, `tls.key`, and `keystore.p12`)
- **Keystore password:** pulled from Vault via `external-secret-jenkins-keystore.yaml` (path: `kv/jenkins`, property: `keystore_password`)
- **Duration:** 1h15m, auto-renewed 1h before expiry (didactic — renews every ~15m to observe the rotation cycle)

Jenkins is configured via `values.yaml` (`controller.httpsKeyStore`) to load the PKCS12 keystore and serve **only HTTPS on port 8443** (`servicePort: 8443`, `targetPort: 8443`). The chart's `controller.httpsKeyStore.httpPort` field requires a valid Kubernetes containerPort (it does **not** accept `-1` to disable HTTP), so it is set to `8080` but no Service routes traffic to it — effectively unused. Liveness and readiness probes are configured to use HTTPS on 8443.

> **Note:** cert-manager updates the Kubernetes Secret when the certificate renews, but Jenkins does not dynamically reload its keystore. A pod restart is required to pick up the new certificate. **Stakater Reloader** is installed and handles this automatically — it detects the Secret change and triggers a rolling restart of the Jenkins StatefulSet.
>
> The Reloader annotation is set via `controller.statefulSetAnnotations` in `values.yaml` (not `controller.annotations`, which does not apply to StatefulSet metadata in this chart).

### Cloudflare Tunnel origin settings

Since Jenkins now speaks HTTPS with a private CA cert, the Cloudflare Tunnel must be configured accordingly:

- **Origin URL:** `https://jenkins.jenkins.svc.cluster.local:8443` (HTTP is disabled)
- **No TLS Verify:** ✅ enabled — allows Cloudflare to accept the private CA certificate without validation

This is configured in the Cloudflare dashboard under **Zero Trust → Networks → Tunnels → Configure → Public Hostnames → jenkins**.

> **Why No TLS Verify is safe here:** Cloudflare terminates the public TLS connection with its own trusted certificate. The "No TLS Verify" only applies to the internal leg between Cloudflare's edge and the cluster pod — traffic is still encrypted end-to-end.

---

## Authentication

Jenkins admin credentials are stored in Vault and delivered via ExternalSecret.

> **Note:** SSO integration between Jenkins and Keycloak requires additional configuration in the Jenkins UI (Keycloak plugin). See the Jenkins documentation for the OIDC plugin setup.

---

## Plugins

The following plugin is pre-installed via Helm values:

- **locale** — forces the Jenkins UI language

---

## Secrets

| ExternalSecret | Vault path | Purpose |
|---|---|---|
| `external-secret-jenkins.yaml` | `kv/jenkins` | Jenkins admin username + password |
| `external-secret-jenkins-keystore.yaml` | `kv/jenkins` → `keystore_password` | PKCS12 keystore password |

---

## Key Files

| File | Purpose |
|---|---|
| `application.yaml` | ArgoCD Application definition |
| `values.yaml` | Helm values: persistence, resources, plugins, HTTPS keystore |
| `certificate.yaml` | cert-manager Certificate + PKCS12 keystore for internal TLS |
| `external-secret-jenkins-keystore.yaml` | Pulls PKCS12 keystore password from Vault |
| `external-secret-jenkins.yaml` | Pulls admin credentials from Vault |
