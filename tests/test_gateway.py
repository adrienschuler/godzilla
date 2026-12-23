"""End-to-end tests through the gateway of a running stack.

Each service's own tests cover its edge cases.
"""

import uuid

import pytest
import requests


def test_register_duplicate(base_url, session, user):
    assert session.post(f"{base_url}/user/register", json=user).status_code == 409


def test_login_invalid_credentials(base_url, anonymous):
    res = anonymous.post(f"{base_url}/user/login", json={"username": "nobody", "password": "wrong"})
    assert res.status_code == 401
    assert not res.cookies


def test_logout_revokes_session(base_url, session):
    token = session.cookies["auth_token"]
    assert session.get(f"{base_url}/discussion").status_code == 200

    assert session.post(f"{base_url}/user/logout").status_code == 200
    assert "auth_token" not in session.cookies
    replayed = requests.get(f"{base_url}/discussion", cookies={"auth_token": token}, timeout=5)
    assert replayed.status_code == 401


@pytest.mark.parametrize("path", ["/discussion", "/socket.io/?EIO=4&transport=websocket"])
def test_forged_identity_rejected(base_url, path):
    res = requests.get(f"{base_url}{path}", headers={"X-Authenticated-User": "adri"}, timeout=5)
    assert res.status_code == 401
    assert res.json() == {"status": "error", "message": "Unauthorized"}


def test_invited_user_joins(base_url, session, other_session, other_user):
    discussion = f"{base_url}/discussion/{uuid.uuid4().hex[:24]}"
    assert session.post(f"{discussion}/messages", json=[{"text": "hello"}]).status_code == 200
    assert other_session.get(f"{discussion}/messages").status_code == 404

    assert session.put(f"{discussion}/users/{other_user['username']}").status_code == 204
    [message] = other_session.get(f"{discussion}/messages").json()["messages"]
    assert message["text"] == "hello"


def test_identity_comes_from_the_session(base_url, session, user):
    url = f"{base_url}/discussion/{uuid.uuid4().hex[:24]}/messages"
    forged = {"X-Authenticated-User": "adri"}
    assert session.post(url, json=[{"text": "hello"}], headers=forged).status_code == 200

    [message] = session.get(url).json()["messages"]
    assert message["user_id"] == user["username"]
    assert message["created_at"].endswith(("Z", "+00:00"))
