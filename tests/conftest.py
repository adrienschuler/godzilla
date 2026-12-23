import os
import re
import subprocess
import uuid
from collections.abc import Iterator

import pytest
import requests

PORT_FORWARD = "kubectl --context minikube --namespace godzilla port-forward svc/gateway-svc :80"


@pytest.fixture(scope="session")
def base_url() -> Iterator[str]:
    if url := os.getenv("BASE_URL"):
        yield url
        return
    with subprocess.Popen(PORT_FORWARD.split(), stdout=subprocess.PIPE, text=True) as proc:  # noqa: S603
        line = proc.stdout.readline()
        port = re.search(r"127\.0\.0\.1:(\d+)", line)
        assert port, "port-forward failed, see its error above"
        yield f"http://127.0.0.1:{port[1]}"
        proc.terminate()


def new_user() -> dict[str, str]:
    return {"username": f"test-{uuid.uuid4().hex[:12]}", "password": "correct-horse-battery"}


def login(base_url: str, user: dict[str, str]) -> requests.Session:
    """Register the user, then return their session."""
    session = requests.Session()
    assert session.post(f"{base_url}/user/register", json=user).status_code == 201
    assert session.post(f"{base_url}/user/login", json=user).status_code == 200
    return session


user = pytest.fixture(new_user, name="user")
other_user = pytest.fixture(new_user, name="other_user")


@pytest.fixture
def session(base_url, user) -> requests.Session:
    return login(base_url, user)


@pytest.fixture
def other_session(base_url, other_user) -> requests.Session:
    return login(base_url, other_user)
