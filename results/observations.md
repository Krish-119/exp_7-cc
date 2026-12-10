# Experiment 7 – Observation Tables & Analysis

## Table 1: Deployment Observations

| Parameter | Observation |
| --- | --- |
| Kubernetes cluster | `serverless-lab` (Kind `v0.33.0`, node `kindest/node:v1.35.0`) |
| Node status | `Ready` (`serverless-lab-control-plane`) |
| Framework | OpenFaaS Community Edition (`faas-netes-ce v0.18.17`, Gateway `v0.27.14`) |
| Function | `hello-cloud` (`krishjan/hello-cloud:latest`) |
| Programming language | Python (`python3-http`) |
| Initial replicas | `1` |
| Scaled replicas | `2` |
| Function status | `Running` (`1/1` -> `2/2`) |

---

## Table 2: Performance Observations

Measurements were collected over 20 sequential HTTP requests per replica configuration against `http://127.0.0.1:8080/function/hello-cloud` after a warm-up request. Resource usage was captured via `kubectl top pods -n openfaas-fn`.

| Measurement | 1 Replica | 2 Replicas |
| --- | --- | --- |
| Number of pods | 1 | 2 |
| Number of requests | 20 | 20 |
| Average response time | 15.38 ms | 17.63 ms |
| Minimum response time | 13.26 ms | 13.02 ms |
| Maximum response time | 18.66 ms | 33.41 ms |
| CPU usage | 2m | 8m (`2m + 6m`) |
| Memory usage | 27 Mi | 51 Mi (`25 Mi + 26 Mi`) |

---

## Live Evidence Screenshots

### 1. Function Invocation Count & Pod Resource Usage (`faas-cli list` & `kubectl top pods`)

![faas-cli list and kubectl top pods](../screenshots/faas_list_and_top_pods.png)

- `faas-cli list` reports `hello-cloud` with `26` total invocations and `2` active replicas.
- `kubectl top pods -n openfaas-fn` reports:
  - `hello-cloud-7cb7996684-2f7c9`: `2m` CPU, `25Mi` memory
  - `hello-cloud-7cb7996684-gjfm2`: `6m` CPU, `26Mi` memory
  - Combined footprint for 2 replicas: `8m` CPU, `51Mi` memory.

### 2. Performance Comparison Summary (1 Replica vs 2 Replicas)

![Performance comparison table](../screenshots/performance_comparison_table.png)

---

## Observations & Analysis

1. **Sequential Latency vs. Replica Count:**
   - With sequential requests (one after another), adding a second replica did not reduce average response time (`15.38 ms` with 1 replica vs `17.63 ms` with 2 replicas, with a max spike of `33.41 ms`).
   - Because requests arrive sequentially, only one pod handles a request at any given moment; Kubernetes service load balancing across two pods introduces slight variance (and potential cold-cache/first-hit jitter on the newly scheduled pod) without improving single-client sequential latency.
   - Multi-replica scaling improves **throughput** and **availability** under **concurrent** load, rather than sequential single-request latency.
2. **Resource Footprint Scaling:**
   - Memory usage scaled nearly linearly from `27 Mi` (1 pod) to `51 Mi` (`25 Mi + 26 Mi` across 2 pods) because each replica runs its own Python/Waitress HTTP server process.
   - CPU usage rose from `2m` to `8m` (`2m + 6m`) across the two active pods.
