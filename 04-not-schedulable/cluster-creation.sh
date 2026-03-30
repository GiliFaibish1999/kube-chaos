#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="gili"

echo "========================"
echo "Create kind cluster"
echo "========================"

if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
  echo "Cluster ${CLUSTER_NAME} already exists. Deleting it first..."
  kind delete cluster --name "${CLUSTER_NAME}"
fi

kind create cluster --config cluster/kind-cluster.yaml

echo "========================"
echo "Label worker nodes"
echo "========================"

kubectl label node gili-worker tier=frontend --overwrite || true
kubectl label node gili-worker2 tier=backend --overwrite || true