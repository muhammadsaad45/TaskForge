import os
from collections.abc import Generator

# Configure isolated test environment BEFORE importing application modules
os.environ["APP_ENV"] = "test"
os.environ["DATABASE_URL"] = "sqlite+pysqlite:///:memory:"
os.environ["JWT_SECRET_KEY"] = "test-only-secret-key-minimum-32-characters-long"
os.environ["LOG_LEVEL"] = "WARNING"

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import event

from app.core.config import get_settings
from app.database.base import Base
from app.database.session import engine

get_settings.cache_clear()


# Ensure SQLite enforces foreign key constraints (for ON DELETE CASCADE)
@event.listens_for(engine, "connect")
def _set_sqlite_pragma(dbapi_connection, connection_record) -> None:
    if engine.url.get_backend_name() == "sqlite":
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()


from app.main import app  # noqa: E402


@pytest.fixture(autouse=True)
def reset_database() -> Generator[None, None, None]:
    """Create a fresh schema before each test and tear it down after."""
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)


@pytest.fixture
def client() -> Generator[TestClient, None, None]:
    """Return a FastAPI TestClient."""
    with TestClient(app) as test_client:
        yield test_client


def register_and_login(
    client: TestClient,
    email: str,
    password: str = "StrongPass123!",
    full_name: str = "Test User",
) -> dict[str, str]:
    """Register a user and return Bearer authorization headers."""
    reg_res = client.post(
        "/auth/register",
        json={"email": email, "full_name": full_name, "password": password},
    )
    assert reg_res.status_code == 201, reg_res.text

    login_res = client.post(
        "/auth/login",
        json={"email": email, "password": password},
    )
    assert login_res.status_code == 200, login_res.text
    token = login_res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def user_a_headers(client: TestClient) -> dict[str, str]:
    """Auth headers for primary test user."""
    return register_and_login(client, email="alice@example.com", full_name="Alice")


@pytest.fixture
def user_b_headers(client: TestClient) -> dict[str, str]:
    """Auth headers for secondary test user (isolation checks)."""
    return register_and_login(client, email="bob@example.com", full_name="Bob")
