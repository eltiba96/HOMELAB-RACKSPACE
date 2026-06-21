$SERVER = kubectl config view --minify -o jsonpath="{.clusters[0].cluster.server}"
$CA = kubectl -n kube-system get secret admin-permanent-token -o jsonpath="{.data.ca\.crt}"
$TOKEN_B64 = kubectl -n kube-system get secret admin-permanent-token -o jsonpath="{.data.token}"
$TOKEN = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($TOKEN_B64))

$kubeconfig = @"
apiVersion: v1
kind: Config
clusters:
- cluster:
    certificate-authority-data: $CA
    server: $SERVER
  name: rackspace-homelab
contexts:
- context:
    cluster: rackspace-homelab
    user: admin-permanent
  name: rackspace-homelab
current-context: rackspace-homelab
users:
- name: admin-permanent
  user:
    token: $TOKEN
"@

$kubeconfig | Out-File -Encoding utf8 "$HOME\.kube\config-permanent.yaml"
Write-Host "Written to $HOME\.kube\config-permanent.yaml"

$env:KUBECONFIG = "$HOME\.kube\config-permanent.yaml"
kubectl get nodes
