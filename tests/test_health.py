from fastapi.testclient import TestClient
from sqlalchemy.exc import OperationalError

from app.database.session import get_db
from app.main import app


def test_health_check(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["service"] == "TaskForge"
    assert "X-Request-ID" in response.headers


def test_database_health_check_ok(client: TestClient) -> None:
    response = client.get("/health/db")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "connected"}


def test_database_health_check_unavailable(client: TestClient) -> None:
    class BrokenSession:
        def execute(self, *args, **kwargs):
            raise OperationalError("SELECT 1", {}, Exception("connection refused"))

    def override_broken_db():
        yield BrokenSession()

    app.dependency_overrides[get_db] = override_broken_db
    try:
        response = client.get("/health/db")
        assert response.status_code == 503
        assert response.json() == {"status": "degraded", "database": "unavailable"}
    finally:
        app.dependency_overrides.clear()


def test_swagger_docs_accessible(client: TestClient) -> None:
    response = client.get("/docs")
    assert response.status_code == 200
