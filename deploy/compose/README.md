# Observability stack — next stage

The application currently exports Prometheus metrics. The full required stack will add Prometheus, Grafana, Loki, Grafana Alloy, Node Exporter, and cAdvisor with pinned image versions, persistent volumes, dashboards-as-code, alerts, and host-mount security documentation.

Do not expose exporter, Prometheus, or Loki ports to the LAN. Bind any temporary UI ports to `127.0.0.1` until access controls are configured.
