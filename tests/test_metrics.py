from fastapi.testclient import TestClient


def test_metrics_endpoint_exposes_prometheus_metrics(client: TestClient) -> None:
    health_res = client.get("/health")
    assert health_res.status_code == 200

    metrics_res = client.get("/metrics")
    assert metrics_res.status_code == 200
    assert "text/plain" in metrics_res.headers["content-type"]
    body = metrics_res.text
    assert "http_requests_total" in body
    assert "http_request_duration_seconds" in body
    assert "taskforge_db_up 1.0" in body
