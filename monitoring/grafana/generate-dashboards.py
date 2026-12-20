import json
from pathlib import Path


OUTPUT = Path(__file__).resolve().parent

DATASOURCE = {
    "type": "prometheus",
    "uid": "prometheus",
}


def panel(
    panel_id,
    title,
    expression,
    legend,
    unit="short",
    panel_type="timeseries",
):
    position = panel_id - 1

    return {
        "id": panel_id,
        "title": title,
        "type": panel_type,
        "datasource": DATASOURCE,
        "gridPos": {
            "x": (position % 2) * 12,
            "y": (position // 2) * 8,
            "w": 12,
            "h": 8,
        },
        "targets": [
            {
                "refId": "A",
                "expr": expression,
                "legendFormat": legend,
                "datasource": DATASOURCE,
            }
        ],
        "fieldConfig": {
            "defaults": {
                "unit": unit,
                "decimals": 2,
                "color": {
                    "mode": "palette-classic"
                },
            },
            "overrides": [],
        },
        "options": {
            "legend": {
                "displayMode": "list",
                "placement": "bottom",
                "showLegend": True,
            },
            "tooltip": {
                "mode": "multi",
                "sort": "desc",
            },
        },
    }


def dashboard(uid, title, panels):
    return {
        "uid": uid,
        "title": title,
        "tags": [
            "framefeed",
            "production",
            "aws",
            "eks",
        ],
        "timezone": "Asia/Kolkata",
        "schemaVersion": 39,
        "version": 1,
        "refresh": "15s",
        "editable": False,
        "time": {
            "from": "now-30m",
            "to": "now",
        },
        "panels": panels,
    }


def save(name, definition):
    filename = f"{name}.json"

    configmap = {
        "apiVersion": "v1",
        "kind": "ConfigMap",
        "metadata": {
            "name": name,
            "namespace": "monitoring",
            "labels": {
                "grafana_dashboard": "1",
                "app": "framefeed",
            },
        },
        "data": {
            filename: json.dumps(
                definition,
                indent=2,
            )
        },
    }

    destination = OUTPUT / f"{name}.configmap.json"

    destination.write_text(
        json.dumps(configmap, indent=2) + "\n",
        encoding="utf-8",
    )

    print(f"Generated {destination.name}")


kubernetes = dashboard(
    "ff-kubernetes",
    "FrameFeed | 01 Kubernetes Resources",
    [
        panel(
            1,
            "CPU utilization by pod",
            'sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="framefeed",container!="",container!="POD"}[2m]))',
            "{{pod}}",
            "cores",
        ),
        panel(
            2,
            "Memory working set by pod",
            'sum by (pod) (container_memory_working_set_bytes{namespace="framefeed",container!="",container!="POD"})',
            "{{pod}}",
            "bytes",
        ),
        panel(
            3,
            "Container restarts",
            'sum by (pod) (increase(kube_pod_container_status_restarts_total{namespace="framefeed"}[15m]))',
            "{{pod}}",
        ),
        panel(
            4,
            "Ready application pods",
            'sum(kube_pod_status_ready{namespace="framefeed",condition="true",pod=~"framefeed-(web|photos|posts|reels|worker)-.*"})',
            "Ready pods",
            "short",
            "stat",
        ),
        panel(
            5,
            "CPU requests",
            'sum by (pod) (kube_pod_container_resource_requests{namespace="framefeed",resource="cpu"})',
            "{{pod}}",
            "cores",
        ),
        panel(
            6,
            "Memory requests",
            'sum by (pod) (kube_pod_container_resource_requests{namespace="framefeed",resource="memory"})',
            "{{pod}}",
            "bytes",
        ),
        panel(
            7,
            "Available deployment replicas",
            'kube_deployment_status_replicas_available{namespace="framefeed"}',
            "{{deployment}}",
        ),
        panel(
            8,
            "CPU throttling percentage",
            '100 * sum by (pod) (rate(container_cpu_cfs_throttled_periods_total{namespace="framefeed",container!="",container!="POD"}[5m])) / clamp_min(sum by (pod) (rate(container_cpu_cfs_periods_total{namespace="framefeed",container!="",container!="POD"}[5m])), 0.001)',
            "{{pod}}",
            "percent",
        ),
        panel(
            9,
            "Node CPU utilization",
            '100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)',
            "{{instance}}",
            "percent",
        ),
        panel(
            10,
            "Node memory utilization",
            "100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)",
            "{{instance}}",
            "percent",
        ),
        panel(
            11,
            "HPA current replicas",
            'kube_horizontalpodautoscaler_status_current_replicas{namespace="framefeed"}',
            "{{horizontalpodautoscaler}}",
        ),
        panel(
            12,
            "HPA desired replicas",
            'kube_horizontalpodautoscaler_status_desired_replicas{namespace="framefeed"}',
            "{{horizontalpodautoscaler}}",
        ),
    ],
)


application = dashboard(
    "ff-application",
    "FrameFeed | 02 Application Performance",
    [
        panel(
            1,
            "Requests per second",
            'sum by (service_role) (rate(framefeed_http_requests_total{namespace="framefeed"}[2m]))',
            "{{service_role}}",
            "reqps",
        ),
        panel(
            2,
            "HTTP 5xx error rate",
            '100 * sum by (service_role) (rate(framefeed_http_requests_total{namespace="framefeed",status=~"5.."}[5m])) / clamp_min(sum by (service_role) (rate(framefeed_http_requests_total{namespace="framefeed"}[5m])), 0.001)',
            "{{service_role}}",
            "percent",
        ),
        panel(
            3,
            "P50 request latency",
            'histogram_quantile(0.50, sum by (le,service_role) (rate(framefeed_http_duration_seconds_bucket{namespace="framefeed"}[5m])))',
            "{{service_role}}",
            "s",
        ),
        panel(
            4,
            "P95 request latency",
            'histogram_quantile(0.95, sum by (le,service_role) (rate(framefeed_http_duration_seconds_bucket{namespace="framefeed"}[5m])))',
            "{{service_role}}",
            "s",
        ),
        panel(
            5,
            "P99 request latency",
            'histogram_quantile(0.99, sum by (le,service_role) (rate(framefeed_http_duration_seconds_bucket{namespace="framefeed"}[5m])))',
            "{{service_role}}",
            "s",
        ),
        panel(
            6,
            "HTTP response codes",
            'sum by (status) (rate(framefeed_http_requests_total{namespace="framefeed"}[2m]))',
            "{{status}}",
            "reqps",
        ),
        panel(
            7,
            "Timeline cache results",
            'sum by (result) (rate(framefeed_cache_requests_total{namespace="framefeed"}[5m]))',
            "{{result}}",
            "ops",
        ),
        panel(
            8,
            "Timeline cache hit ratio",
            '100 * sum(rate(framefeed_cache_requests_total{namespace="framefeed",result="hit"}[5m])) / clamp_min(sum(rate(framefeed_cache_requests_total{namespace="framefeed"}[5m])), 0.001)',
            "Hit ratio",
            "percent",
        ),
    ],
)


worker = dashboard(
    "ff-media-worker",
    "FrameFeed | 03 Media Processing",
    [
        panel(
            1,
            "Media processing throughput",
            'sum by (result) (rate(framefeed_media_processed_total{namespace="framefeed"}[5m]))',
            "{{result}}",
            "ops",
        ),
        panel(
            2,
            "Processing failures",
            'sum(increase(framefeed_media_processed_total{namespace="framefeed",result="failure"}[15m]))',
            "Failures",
        ),
        panel(
            3,
            "P95 media processing duration",
            'histogram_quantile(0.95, sum by (le) (rate(framefeed_media_duration_seconds_bucket{namespace="framefeed"}[5m])))',
            "P95",
            "s",
        ),
        panel(
            4,
            "Worker CPU consumption",
            'sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="framefeed",container="worker"}[2m]))',
            "{{pod}}",
            "cores",
        ),
        panel(
            5,
            "Worker memory consumption",
            'sum by (pod) (container_memory_working_set_bytes{namespace="framefeed",container="worker"})',
            "{{pod}}",
            "bytes",
        ),
        panel(
            6,
            "Worker restarts",
            'sum(increase(kube_pod_container_status_restarts_total{namespace="framefeed",container="worker"}[15m]))',
            "Restarts",
        ),
    ],
)


save("framefeed-kubernetes", kubernetes)
save("framefeed-application", application)
save("framefeed-media-worker", worker)