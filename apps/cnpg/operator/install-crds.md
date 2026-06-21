# CNPG — Install CRDs

Install the CloudNative PostgreSQL CRDs and verify the version.

## Install

```bash
kubectl apply -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/main/releases/cnpg-1.29.0.yaml
kubectl apply -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.29/config/crd/bases/postgresql.cnpg.io_poolers.yaml
```

## Verify

```bash
kubectl get crd | grep cnpg
```
