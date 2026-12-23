import pytest
from fastapi.testclient import TestClient
from mongomock_motor import AsyncMongoMockClient
from src import service
from src.main import app


@pytest.fixture(autouse=True)
def db(monkeypatch):
    db = AsyncMongoMockClient(tz_aware=True)["test_history"]
    monkeypatch.setattr(service, "db", db)
    return db


@pytest.fixture
def alice():
    return TestClient(app, headers={"X-Authenticated-User": "alice"})


@pytest.fixture
def bob():
    return TestClient(app, headers={"X-Authenticated-User": "bob"})
