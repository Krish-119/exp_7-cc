# Experiment 7: Deploy and Evaluate Serverless Framework on Kubernetes

Deployment and evaluation of a Python serverless function (`hello-cloud`) using **OpenFaaS** on a local **Kubernetes (Kind)** cluster running on **WSL2 Ubuntu** + **Docker Desktop**.

---

## Objective

- Provision a local Kubernetes cluster (`serverless-lab`) using Kind.
- Install and configure **OpenFaaS Community Edition** using Helm / Arkade.
- Create, containerize, push, and deploy a Python HTTP serverless function (`hello-cloud`) with `faas-cli`.
- Invoke the function through the OpenFaaS Gateway, scale replicas manually with `kubectl`, and evaluate response time and CPU/memory utilization across **1 replica** vs **2 replicas**.

---

## Environment & Tooling

| Component | Version / Detail |
| --- | --- |
| Host OS | Windows 11 + WSL2 (`Ubuntu`) |
| Container Runtime | Docker Desktop (`Docker 29.8.0`) |
| Kubernetes CLI | `kubectl v1.37.4` |
| Cluster Provisioner | `kind v0.33.0` (`kindest/node:v1.35.0`) |
| Package Manager | `helm v3.22.2` & `arkade` |
| Serverless Platform | OpenFaaS CE (`faas-netes-ce v0.18.17`, Gateway `v0.27.14`) |
| OpenFaaS CLI | `faas-cli v0.18.18` |
| Function Template | `python3-http` |
| Container Image | `krishjan/hello-cloud:latest` |

---

## Repository Structure

```text
exp_7-cc/
├── .gitignore
├── README.md
├── stack.yaml                          # OpenFaaS function stack manifest
├── hello-cloud/
│   ├── handler.py                      # Python serverless function handle
│   ├── handler_test.py                 # Pytest unit test for handler()
│   ├── requirements.txt                # Function Python dependencies
│   └── tox.ini                         # Lint (flake8) and test (pytest) config
├── scripts/
│   └── benchmark.sh                    # Automated 1 vs 2 replica benchmark script
├── results/
│   └── observations.md                 # Part 10 observation tables & analysis
└── screenshots/
    ├── faas_list_and_top_pods.png      # faas-cli list & kubectl top pods output
    └── performance_comparison_table.png # 1 replica vs 2 replicas comparison
```

---

## Function Implementation

`hello-cloud/handler.py` handles incoming HTTP requests through the `python3-http` template and returns a JSON payload:

```python
def handle(event, context):
    return {
        "statusCode": 200,
        "body": {
            "message": "Hello from Serverless Computing!",
            "platform": "OpenFaaS",
            "orchestration": "Kubernetes",
            "function": "hello-cloud"
        },
        "headers": {
            "Content-Type": "application/json"
        }
    }
```

Configured in `stack.yaml`:

```yaml
version: 1.0
provider:
  name: openfaas
  gateway: http://127.0.0.1:8080
functions:
  hello-cloud:
    lang: python3-http
    handler: ./hello-cloud
    image: krishjan/hello-cloud:latest
```

---

## Setup & Deployment Workflow

### 1. Create Kind Cluster & Install OpenFaaS

```bash
kind create cluster --name serverless-lab --image kindest/node:v1.35.0
kubectl get nodes

arkade install openfaas-ce
kubectl get pods -n openfaas
```

### 2. Port-Forward & Authenticate with OpenFaaS Gateway

```bash
# Terminal 1
kubectl port-forward -n openfaas svc/gateway 8080:8080

# Terminal 2
export OPENFAAS_URL=http://127.0.0.1:8080
PASSWORD=$(kubectl get secret -n openfaas basic-auth -o jsonpath="{.data.basic-auth-password}" | base64 --decode)
echo -n "$PASSWORD" | faas-cli login --gateway "$OPENFAAS_URL" --username admin --password-stdin
```

### 3. Pull Template, Build, Push & Deploy

```bash
faas-cli template store pull python3-http
docker login
faas-cli up -f stack.yaml
```

### 4. Verify & Invoke

```bash
faas-cli list
kubectl get pods -n openfaas-fn
curl -u "admin:$PASSWORD" http://127.0.0.1:8080/function/hello-cloud
```

Expected JSON response:

```json
{
  "function": "hello-cloud",
  "message": "Hello from Serverless Computing!",
  "orchestration": "Kubernetes",
  "platform": "OpenFaaS"
}
```

---

## Scaling & Performance Evaluation

### Manual Replica Scaling

```bash
kubectl scale deployment hello-cloud --replicas=2 -n openfaas-fn
kubectl get pods -n openfaas-fn
```

### Automated Benchmark

Run the included benchmark script (performs warm-up, 20 sequential requests per configuration, latency min/avg/max summary, and `kubectl top pods`):

```bash
chmod +x scripts/benchmark.sh
./scripts/benchmark.sh hello-cloud 20
```

---

## Observation Tables (Summary)

### Table 1: Deployment Observations

| Parameter | Observation |
| --- | --- |
| Kubernetes cluster | `serverless-lab` |
| Node status | `Ready` |
| Framework | OpenFaaS |
| Function | `hello-cloud` |
| Programming language | Python |
| Initial replicas | `1` |
| Scaled replicas | `2` |
| Function status | `Running` |

### Table 2: Performance Observations (20 Sequential Requests)

| Measurement | 1 Replica | 2 Replicas |
| --- | --- | --- |
| Number of pods | 1 | 2 |
| Number of requests | 20 | 20 |
| Average response time | 15.38 ms | 17.63 ms |
| Minimum response time | 13.26 ms | 13.02 ms |
| Maximum response time | 18.66 ms | 33.41 ms |
| CPU usage | 2m | 8m |
| Memory usage | 27 Mi | 51 Mi |

See [results/observations.md](results/observations.md) for full details and analysis.

### Captured Screenshots

![faas-cli list and kubectl top pods](screenshots/faas_list_and_top_pods.png)

![Performance comparison table](screenshots/performance_comparison_table.png)

---

## Cleanup

```bash
faas-cli remove hello-cloud
helm uninstall openfaas -n openfaas
kubectl delete namespace openfaas openfaas-fn
kind delete cluster --name serverless-lab
```
