# Permanent Kubeconfig (No Expiry)

By default, Rackspace HCP provides a kubeconfig with a short-lived token that expires. This folder contains the configuration for creating a **permanent ServiceAccount-based kubeconfig** that never expires.

---

## Why This Is Needed

Short-lived tokens require re-authentication frequently and don't work well with tools that cache the kubeconfig (e.g., k9s, Lens, kubectl aliases). A ServiceAccount token with no expiry provides stable, long-term cluster access for administrative use.

> **Security note:** This grants cluster-admin access with no expiry. Use it only for personal administrative access and store the kubeconfig securely. Never share it or commit it to Git.

---

## How It Works

`perm-admin.yaml` creates:

1. A `ServiceAccount` named `admin-permanent` in the `kube-system` namespace
2. A `ClusterRoleBinding` binding it to the built-in `cluster-admin` role
3. A `Secret` of type `kubernetes.io/service-account-token` — this type generates a **non-expiring token** and stores it in the Secret

---

## Setup Steps

### Step 1: Apply the manifest

```bash
kubectl apply -f perm-admin.yaml
```

### Step 2: Generate the kubeconfig

Use one of the provided scripts — they extract the token and CA from the Secret and write `~/.kube/config-permanent.yaml` automatically.

**Linux / macOS / Git Bash:**
```bash
chmod +x gen-kubeconfig.sh
./gen-kubeconfig.sh
```

**Windows (PowerShell):**
```powershell
& ".\gen-kubeconfig.ps1"
```

### Step 3: Use or merge the kubeconfig

To use it directly:

**Linux / Git Bash:**
```bash
export KUBECONFIG=~/.kube/config-permanent.yaml
kubectl get nodes
```

**Windows (PowerShell):**
```powershell
$env:KUBECONFIG = "$HOME\.kube\config-permanent.yaml"
kubectl get nodes
```

To merge with an existing kubeconfig:

```powershell
$env:KUBECONFIG = "$HOME\.kube\config;$HOME\.kube\config-permanent.yaml"
kubectl config view --flatten | Out-File -Encoding utf8 "$HOME\.kube\config-merged.yaml"
Copy-Item "$HOME\.kube\config-merged.yaml" "$HOME\.kube\config"
```

---

## Useful Context Commands

```bash
# list all available contexts
kubectl config get-contexts

# show active context
kubectl config current-context

# switch context
kubectl config use-context <name>

# show full kubeconfig
kubectl config view

# show only active context (minified)
kubectl config view --minify
```

With a specific kubeconfig file:
```bash
KUBECONFIG=~/.kube/config-permanent.yaml kubectl config get-contexts
```

Merge multiple kubeconfig files temporarily:
```bash
KUBECONFIG=~/.kube/config:~/.kube/config-permanent.yaml kubectl config get-contexts
```

---

## Key Files

| File | Purpose |
|---|---|
| `perm-admin.yaml` | ServiceAccount, ClusterRoleBinding, and non-expiring token Secret |
| `gen-kubeconfig.sh` | Generates `config-permanent.yaml` — Linux / macOS / Git Bash |
| `gen-kubeconfig.ps1` | Generates `config-permanent.yaml` — Windows PowerShell |
| `merge-kubeconfig.md` | Step-by-step guide to merge the permanent kubeconfig into `~/.kube/config` |
