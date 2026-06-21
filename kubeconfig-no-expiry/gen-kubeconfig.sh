#!/usr/bin/env bash
set -e

SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
CA=$(kubectl -n kube-system get secret admin-permanent-token -o jsonpath='{.data.ca\.crt}')
TOKEN=$(kubectl -n kube-system get secret admin-permanent-token -o jsonpath='{.data.token}' | base64 -d)

cat > ~/.kube/config-permanent.yaml << EOF
apiVersion: v1
kind: Config
clusters:
- cluster:
    certificate-authority-data: ${CA}
    server: ${SERVER}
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
    token: ${TOKEN}
EOF

echo "Written to ~/.kube/config-permanent.yaml"
KUBECONFIG=~/.kube/config-permanent.yaml kubectl get nodes
