# Merge Kubeconfig Files

Merge two kubeconfig files into the default `~/.kube/config`.

## PowerShell

```powershell
# 1. Load both files into kubectl for this session
$env:KUBECONFIG = "$HOME\.kube\config;C:\Users\<USER>\.kube\rackspace-kubeconfig.yaml"

# 2. Generate a merged (flattened) file
kubectl config view --flatten > $HOME\.kube\config_merged

# 3. Replace the existing config with the merged one
Move-Item "$HOME\.kube\config_merged" "$HOME\.kube\config" -Force

# 4. Clear the temporary variable
$env:KUBECONFIG = $null
```

## Verify

```powershell
kubectl config get-contexts
kubectl config current-context
```
