# ArgoCD — Useful Commands

## Force-Delete a Stuck Application

If an ArgoCD application is stuck in a `Terminating` state, remove its finalizer:

```bash
kubectl patch app <APP-NAME> -n argocd -p '{"metadata":{"finalizers":null}}' --type merge
```
