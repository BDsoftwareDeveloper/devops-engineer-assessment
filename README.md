# DevOps Engineer Assessment — Go Service

A hands-on, single-host lab project for the DevOps Engineer assessment. The repository is structured to grow from a tested Go service into Docker Compose observability, Kubernetes, Terraform/AWS, and GitHub Actions delivery.

## Current implementation status

- [x] Go HTTP service: `/`, `/health`, `/metrics`
- [x] JSON structured logs, environment configuration, graceful shutdown
- [x] Unit tests
- [x] Multi-stage, non-root Docker image and Compose service
- [x] `system_health.sh` with thresholds, JSON output, exit codes, and help
- [x] Prometheus metrics collection from the API, Node Exporter, cAdvisor, and Prometheus
- [x] Grafana provisioning configuration for Prometheus and Loki data sources
- [x] Three Grafana dashboard definitions: application, host health, and container health
- [x] Loki and Grafana Alloy Docker log collection with JSON parsing
- [x] Six Prometheus alert rules loaded and validated
- [x] ApplicationDown alert tested through pending, firing, and recovery
- [ ] Grafana UI verification of data sources, Explore queries, and all dashboards
- [ ] Kubernetes HPA and rollout/rollback exercise
- [ ] Terraform AWS infrastructure and remote state
- [ ] GitHub Actions build, scan, publish, deploy, smoke test, and rollback

The observability stack has been validated through API queries and log ingestion tests. Grafana UI verification remains outstanding. Do not treat this starter lab as a completed assessment submission.

## Prerequisites

- Go 1.23+
- Docker Engine and Docker Compose plugin
- Git
- Optional later stages: Terraform, kubectl, kind, AWS CLI

## Run locally

```bash
go test ./...
go run ./cmd/server
```

In another terminal:

```bash
curl -i http://localhost:8080/
curl -i http://localhost:8080/health
curl -s http://localhost:8080/metrics
```

## Run with Docker Compose

```bash
docker compose up --build -d
docker compose ps
docker compose logs -f app
```

Then:

```bash
curl http://localhost:8080/health
curl http://localhost:8080/metrics
```

Stop:

```bash
docker compose down
```

## Configuration

| Variable | Default | Description |
|---|---|---|
| `APP_NAME` | `assessment-api` | Service name |
| `APP_ENV` | `development` | Environment label |
| `HTTP_ADDR` | `:8080` | HTTP listen address |
| `SHUTDOWN_TIMEOUT` | `10s` | Graceful shutdown timeout |

Grafana credentials are configured through the local `.env` file. Create it from the project's environment template if needed. Do not commit `.env` or share its contents.

## Observability stack

The Compose monitoring environment contains:

| Component | Purpose | Container port |
|---|---|---:|
| Prometheus | Metrics scraping, querying, and alert evaluation | 9090 |
| Grafana | Metrics and log visualization | 3000 |
| Loki | Log storage and querying | 3100 |
| Grafana Alloy | Docker log discovery, collection, and processing | 12345 |
| Node Exporter | Host-level metrics | 9100 |
| cAdvisor | Container resource metrics | 8080 |

### Architecture and data flow

**Metrics pipeline**

1. The Go API exposes application metrics at `/metrics`.
2. Node Exporter exposes host metrics.
3. cAdvisor exposes container metrics.
4. Prometheus scrapes all four configured targets.
5. Grafana queries Prometheus to display metrics dashboards.

**Logging pipeline**

1. Docker containers write logs to their standard output and error streams.
2. Grafana Alloy discovers Docker containers through the Docker socket.
3. Alloy extracts Compose service and container labels.
4. Alloy parses JSON log fields, including `level`, `msg`, and `time`.
5. Alloy forwards processed logs to Loki.
6. Grafana queries Loki to display application logs.

### Prometheus configuration

Configuration:

```text
deploy/compose/prometheus/prometheus.yml
deploy/compose/prometheus/alerts.yml
```

Scrape jobs:

- `prometheus`
- `assessment-api`
- `node-exporter`
- `cadvisor`

Configured scrape interval: 15 seconds.

Configured Prometheus retention: 7 days.

Validate target health:

```bash
docker compose exec prometheus \
  wget -qO- http://localhost:9090/api/v1/targets
```

Query all target health values:

```bash
docker compose exec prometheus \
  wget -qO- 'http://localhost:9090/api/v1/query?query=up'
```

A value of `1` indicates a successful scrape.

### Grafana dashboards

Provisioning configuration:

```text
deploy/compose/grafana/provisioning/
```

Dashboard definitions:

```text
deploy/compose/grafana/dashboards/
├── application.json
├── host-health.json
└── container-health.json
```

The dashboards cover:

**Application Dashboard**
- HTTP requests per second by method
- HTTP 5xx response rate
- p50, p95, and p99 request latency
- Application logs from Loki

**Host Health Dashboard**
- CPU utilization
- Memory utilization
- Root filesystem utilization

**Container Health Dashboard**
- Container memory working set
- Container memory usage relative to configured limits

Grafana data sources:

- Prometheus: `http://prometheus:9090`
- Loki: `http://loki:3100`

Access Grafana locally at:

```text
http://localhost:3000
```

### Loki and Alloy

Configuration:

```text
deploy/compose/loki/config.yml
deploy/compose/alloy/config.alloy
```

Loki uses filesystem-backed storage and a configured retention period of 168 hours (7 days).

Example Loki query:

```logql
{service="app"}
```

Validate log ingestion:

```bash
docker compose exec loki wget -qO- \
  'http://localhost:3100/loki/api/v1/labels'
```

Query recent application logs:

```bash
docker compose exec loki wget -qO- \
  'http://localhost:3100/loki/api/v1/query_range?query=%7Bservice%3D%22app%22%7D&limit=5&direction=backward'
```

### Alert rules

Six Prometheus alert rules are configured in:

```text
deploy/compose/prometheus/alerts.yml
```

| Alert | Condition | Duration | Severity |
|---|---|---:|---|
| ApplicationDown | API scrape returns 0 | 60s | Critical |
| HighHTTP5xxRate | HTTP 5xx rate exceeds 5% | 300s | Warning |
| HighP95Latency | p95 latency exceeds 500ms | 300s | Warning |
| HighHostMemory | Host memory usage exceeds 90% | 300s | Warning |
| HighRootDiskUsage | Root disk usage exceeds 85% | 600s | Warning |
| ContainerMemoryHigh | Container memory exceeds 90% of its limit | 300s | Warning |

Validate loaded rules:

```bash
docker compose exec prometheus \
  wget -qO- http://localhost:9090/api/v1/rules
```

Inspect active alerts:

```bash
docker compose exec prometheus \
  wget -qO- http://localhost:9090/api/v1/alerts
```

### Alert lifecycle test

The `ApplicationDown` alert was tested by temporarily stopping the local API.

```bash
docker compose stop app
```

After the failure was detected, the alert transitioned through:

```text
inactive -> pending -> firing
```

The API was restored:

```bash
docker compose start app
```

Recovery was verified using:

```bash
curl -s http://localhost:8080/health
```

Prometheus subsequently returned:

```text
up{job="assessment-api"} = 1
```

The active alerts endpoint returned an empty alert list after recovery.

This validates the alert evaluation, pending duration, firing state, and recovery behavior.

## Security and lab safety

- The application and Grafana host ports are bound to loopback (`127.0.0.1`).
- Prometheus, Loki, Alloy, Node Exporter, and cAdvisor are not published directly to host ports.
- Grafana anonymous access and user signup are disabled.
- Grafana credentials are stored in `.env`, which must not be committed.
- Application containers use a read-only root filesystem, temporary filesystem storage, dropped Linux capabilities, and `no-new-privileges` where configured.
- Alloy requires Docker socket access to discover and collect container logs. A read-only socket mount does not eliminate the security risk of Docker API access.
- cAdvisor currently uses privileged mode for this local lab. This is a significant security exception and should be reviewed or replaced with a least-privilege configuration before production use.
- Persistent monitoring data is stored in Docker volumes.
- This lab must not alter the host's existing network configuration or static routes.
- Never commit credentials, `.env` files, Terraform state, or cloud access keys.

## Health script

```bash
chmod +x scripts/system_health.sh
./scripts/system_health.sh --help
./scripts/system_health.sh
./scripts/system_health.sh --json
```

Thresholds can be overridden with `CPU_WARN_PERCENT`, `MEM_WARN_PERCENT`, `DISK_WARN_PERCENT`, and `LOAD_WARN_PER_CORE`.

## Project layout

```text
cmd/server/             Go entry point
internal/httpserver/    HTTP handlers and server lifecycle
scripts/                Host health script
deploy/compose/         Compose and monitoring configuration
deploy/k8s/             Kubernetes manifests
infra/terraform/        Terraform starter
.github/workflows/      CI workflow starter
```

## Next steps

1. Complete Grafana UI verification, including data source tests, Explore queries, and dashboard panels.
2. Validate Prometheus alert expressions and test additional alert conditions.
3. Deploy to a local kind cluster using non-overlapping Pod/Service CIDRs.
4. Implement and test AWS Terraform in a disposable environment.
5. Complete GitHub Actions CI/CD, image scanning, deployment, smoke testing, and rollback.
6. Capture assessment evidence, including architecture diagrams, dashboards, alert transitions, test results, and deployment logs.
