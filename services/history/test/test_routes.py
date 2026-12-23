from datetime import datetime

import pytest
from fastapi.testclient import TestClient
from src.main import app

DISCUSSION = "699b1f0e8c4a2d0012ab34cd"
MESSAGES = f"/discussion/{DISCUSSION}/messages"
USERS = f"/discussion/{DISCUSSION}/users"


def test_health():
    assert TestClient(app).get("/health").status_code == 200


@pytest.mark.parametrize(
    ("method", "path"),
    [("GET", "/discussion"), ("GET", MESSAGES), ("POST", MESSAGES), ("PUT", f"{USERS}/bob")],
)
def test_unauthenticated(method, path):
    assert TestClient(app).request(method, path, json=[{"text": "hi"}]).status_code == 401


def test_no_discussions(alice):
    res = alice.get("/discussion")
    assert res.status_code == 200
    assert res.json() == []


def test_post_creates_discussion(alice):
    res = alice.post(MESSAGES, json=[{"text": "hello"}, {"text": "world"}])
    assert res.status_code == 200
    posted = res.json()
    assert posted["inserted_count"] == 2

    [discussion] = alice.get("/discussion").json()
    assert discussion["id"] == DISCUSSION
    assert discussion["users"] == ["alice"]
    assert discussion["last_message"]["message_id"] == posted["last_message_id"]
    assert discussion["last_message"]["user_id"] == "alice"
    assert discussion["last_message"]["text"] == "world"

    messages = alice.get(MESSAGES).json()["messages"]
    assert [m["text"] for m in messages] == ["world", "hello"]


def test_timestamps_carry_their_offset(alice):
    alice.post(MESSAGES, json=[{"text": "hello"}])
    [message] = alice.get(MESSAGES).json()["messages"]
    assert datetime.fromisoformat(message["created_at"]).tzinfo


def test_discussion_is_private_to_its_users(alice, bob):
    alice.post(MESSAGES, json=[{"text": "secret"}])

    assert bob.get(MESSAGES).status_code == 404
    assert bob.post(MESSAGES, json=[{"text": "let me in"}]).status_code == 404
    assert bob.get("/discussion").json() == []
    assert [m["text"] for m in alice.get(MESSAGES).json()["messages"]] == ["secret"]


def test_invited_user_reads_and_posts(alice, bob):
    alice.post(MESSAGES, json=[{"text": "hello"}])
    for _ in range(2):
        assert alice.put(f"{USERS}/bob").status_code == 204

    assert bob.post(MESSAGES, json=[{"text": "hi alice"}]).status_code == 200
    assert [m["text"] for m in bob.get(MESSAGES).json()["messages"]] == ["hi alice", "hello"]
    [discussion] = alice.get("/discussion").json()
    assert discussion["users"] == ["alice", "bob"]
    assert discussion["last_message"]["text"] == "hi alice"


def test_invite_starts_a_discussion(alice, bob):
    assert alice.put(f"{USERS}/bob").status_code == 204
    [discussion] = bob.get("/discussion").json()
    assert discussion["users"] == ["alice", "bob"]
    assert discussion["last_message"] is None


def test_only_members_invite(alice, bob):
    alice.post(MESSAGES, json=[{"text": "secret"}])
    assert bob.put(f"{USERS}/bob").status_code == 404
    assert bob.get(MESSAGES).status_code == 404


def test_invalid_username_rejected(alice):
    assert alice.put(f"{USERS}/bob%20smith").status_code == 422


@pytest.mark.parametrize(
    "body",
    [
        pytest.param([], id="empty batch"),
        pytest.param([{"text": ""}], id="empty text"),
        pytest.param([{"text": "a" * 4097}], id="long text"),
        pytest.param([{"text": "a"}] * 101, id="long batch"),
    ],
)
def test_invalid_batch_rejected(alice, body):
    assert alice.post(MESSAGES, json=body).status_code == 422


@pytest.mark.parametrize("text", [r'"\ud800"', "NaN"])
def test_text_json_cannot_echo_rejected(alice, text):
    body = f'[{{"text": {text}}}]'
    res = alice.post(MESSAGES, content=body, headers={"Content-Type": "application/json"})
    assert res.status_code == 422


@pytest.mark.parametrize("path", ["/discussion/1234/messages", f"{MESSAGES}?cursor=1234"])
def test_invalid_id_rejected(alice, path):
    assert alice.get(path).status_code == 422


def test_cursor_pagination(alice):
    alice.post(MESSAGES, json=[{"text": "a"}, {"text": "b"}, {"text": "c"}])

    page = alice.get(MESSAGES, params={"limit": 2}).json()
    assert [m["text"] for m in page["messages"]] == ["c", "b"]

    page = alice.get(MESSAGES, params={"limit": 2, "cursor": page["next_cursor"]}).json()
    assert [m["text"] for m in page["messages"]] == ["a"]
    assert page["next_cursor"] is None
