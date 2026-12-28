from subprocess import CompletedProcess
from fastapi.testclient import TestClient
import app as api

client = TestClient(api.app)

def test_health_endpoint():
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert isinstance(body["binary_found"], bool)

def test_run_rejects_invalid_payload():
    response = client.post("/run", json={"inputs": "not_a_list"})
    assert response.status_code == 422

def test_run_returns_captured_stdout(monkeypatch):
    monkeypatch.setattr(api.subprocess, "run", lambda *args, **kwargs: CompletedProcess(args=args[0], returncode=0, stdout="Stand", stderr=""))
    response = client.post("/run", json={"inputs": ["S"]})
    assert response.status_code == 200
    assert response.json()["stdout"] == "Stand"
