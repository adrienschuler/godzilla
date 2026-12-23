import os
import re
import subprocess
import uuid
from collections.abc import Iterator

import pytest
import requests
from requests.adapters import HTTPAdapter
from urllib3.util import Retry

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


def new_session(base_url: str) -> requests.Session:
    """Retry on 429: a second run in a row meets the gateway's rate limit."""
    session = requests.Session()
    retry = Retry(status_forcelist=[429], allowed_methods=None, backoff_factor=1)
    session.mount(base_url, HTTPAdapter(max_retries=retry))
    return session


def login(base_url: str, user: dict[str, str]) -> requests.Session:
    """Register the user, then return their session."""
    session = new_session(base_url)
    assert session.post(f"{base_url}/user/register", json=user).status_code == 201
    assert session.post(f"{base_url}/user/login", json=user).status_code == 200
    return session


user = pytest.fixture(new_user, name="user")
other_user = pytest.fixture(new_user, name="other_user")


@pytest.fixture
def anonymous(base_url) -> requests.Session:
    return new_session(base_url)


@pytest.fixture
def session(base_url, user) -> requests.Session:
    return login(base_url, user)


@pytest.fixture
def other_session(base_url, other_user) -> requests.Session:
    return login(base_url, other_user)
