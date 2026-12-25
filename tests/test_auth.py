from fastapi.testclient import TestClient


def test_register_and_login_flow(client: TestClient) -> None:
    reg = client.post(
        "/auth/register",
        json={
            "email": "DevUser@Example.com",
            "full_name": "Dev User",
            "password": "MySecurePassword123",
        },
    )
    assert reg.status_code == 201
    user_data = reg.json()
    assert user_data["email"] == "devuser@example.com"
    assert "hashed_password" not in user_data

    login = client.post(
        "/auth/login",
        json={"email": "devuser@example.com", "password": "MySecurePassword123"},
    )
    assert login.status_code == 200
    token_data = login.json()
    assert token_data["token_type"] == "bearer"
    assert token_data["expires_in"] > 0

    me = client.get(
        "/auth/me",
        headers={"Authorization": f"Bearer {token_data['access_token']}"},
    )
    assert me.status_code == 200
    assert me.json()["email"] == "devuser@example.com"


def test_duplicate_email_returns_409(client: TestClient) -> None:
    payload = {
        "email": "dup@example.com",
        "full_name": "Dup User",
        "password": "MySecurePassword123",
    }
    assert client.post("/auth/register", json=payload).status_code == 201
    assert client.post("/auth/register", json=payload).status_code == 409


def test_short_password_rejected(client: TestClient) -> None:
    res = client.post(
        "/auth/register",
        json={
            "email": "short@example.com",
            "full_name": "Short Pass",
            "password": "123",
        },
    )
    assert res.status_code == 422


def test_invalid_login_returns_401(client: TestClient) -> None:
    client.post(
        "/auth/register",
        json={
            "email": "user@example.com",
            "full_name": "User",
            "password": "CorrectPassword123",
        },
    )
    bad_pass = client.post(
        "/auth/login",
        json={"email": "user@example.com", "password": "WrongPassword"},
    )
    assert bad_pass.status_code == 401

    unknown_user = client.post(
        "/auth/login",
        json={"email": "nobody@example.com", "password": "CorrectPassword123"},
    )
    assert unknown_user.status_code == 401


def test_protected_endpoint_requires_valid_token(client: TestClient) -> None:
    assert client.get("/auth/me").status_code == 401
    assert (
        client.get("/auth/me", headers={"Authorization": "Bearer invalid.token.here"}).status_code
        == 401
    )
