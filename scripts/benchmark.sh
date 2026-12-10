#!/usr/bin/env bash
set -euo pipefail

# Experiment 7: Benchmark OpenFaaS function response time & resource usage
# across 1-replica and 2-replica deployments.

GATEWAY_URL="${OPENFAAS_URL:-http://127.0.0.1:8080}"
FUNCTION_NAME="${1:-hello-cloud}"
REQUESTS="${2:-20}"

PASSWORD=$(kubectl get secret -n openfaas basic-auth -o jsonpath="{.data.basic-auth-password}" | base64 --decode)

run_benchmark() {
  local replicas="$1"
  echo "=========================================="
  echo "Scaling ${FUNCTION_NAME} to ${replicas} replica(s)..."
  kubectl scale deployment "${FUNCTION_NAME}" --replicas="${replicas}" -n openfaas-fn
  kubectl rollout status deployment/"${FUNCTION_NAME}" -n openfaas-fn --timeout=120s

  echo "Warm-up request..."
  curl -s -u "admin:${PASSWORD}" "${GATEWAY_URL}/function/${FUNCTION_NAME}" >/dev/null

  echo "Measuring ${REQUESTS} sequential requests..."
  local times=()
  for i in $(seq 1 "${REQUESTS}"); do
    t=$(curl -s -u "admin:${PASSWORD}" -o /dev/null -w "%{time_total}" "${GATEWAY_URL}/function/${FUNCTION_NAME}")
    times+=("$t")
    printf "Request %2d: %s s\n" "$i" "$t"
  done

  awk -v count="${REQUESTS}" '
    BEGIN { min = 999999; max = 0; sum = 0 }
    {
      sum += $1
      if ($1 < min) min = $1
      if ($1 > max) max = $1
    }
    END {
      printf "Summary (%d requests):\n", count
      printf "  Average: %.2f ms\n", (sum / count) * 1000
      printf "  Minimum: %.2f ms\n", min * 1000
      printf "  Maximum: %.2f ms\n", max * 1000
    }
  ' <(printf "%s\n" "${times[@]}")

  echo "Pod resource usage (kubectl top):"
  if ! kubectl top pods -n openfaas-fn 2>/dev/null; then
    echo "Metrics API not available; falling back to docker stats --no-stream:"
    docker stats --no-stream
  fi
}

run_benchmark 1
run_benchmark 2
