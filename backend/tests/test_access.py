import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import access


def _clear_firebase_env(monkeypatch):
    for key in (
        "FIREBASE_PROJECT_ID",
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        "GOOGLE_APPLICATION_CREDENTIALS_JSON",
        "GOOGLE_APPLICATION_CREDENTIALS",
        "FIREBASE_AUTH_EMULATOR_HOST",
        "FIRESTORE_EMULATOR_HOST",
    ):
        monkeypatch.delenv(key, raising=False)


def test_firebase_accepts_inline_service_account_json(monkeypatch):
    _clear_firebase_env(monkeypatch)
    monkeypatch.setenv(
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        json.dumps({"project_id": "aigovern-d22dc", "client_email": "svc@example.com"}),
    )

    seen = {}

    def fake_get_app():
        raise ValueError("not initialized")

    def fake_certificate(info):
        seen["cert_info"] = info
        return "FAKE_CERT"

    def fake_initialize_app(credential=None, options=None):
        seen["credential"] = credential
        seen["options"] = options
        return "FAKE_APP"

    monkeypatch.setattr(access.firebase_admin, "get_app", fake_get_app)
    monkeypatch.setattr(access.credentials, "Certificate", fake_certificate)
    monkeypatch.setattr(access.firebase_admin, "initialize_app", fake_initialize_app)

    assert access.firebase() == "FAKE_APP"
    assert seen["cert_info"]["project_id"] == "aigovern-d22dc"
    assert seen["credential"] == "FAKE_CERT"
    assert seen["options"] == {"projectId": "aigovern-d22dc"}


def test_firebase_accepts_raw_json_in_google_application_credentials(monkeypatch):
    _clear_firebase_env(monkeypatch)
    monkeypatch.setenv("FIREBASE_PROJECT_ID", "override-project")
    monkeypatch.setenv(
        "GOOGLE_APPLICATION_CREDENTIALS",
        json.dumps({"project_id": "aigovern-d22dc"}),
    )

    seen = {}

    monkeypatch.setattr(access.firebase_admin, "get_app", lambda: (_ for _ in ()).throw(ValueError()))
    monkeypatch.setattr(access.credentials, "Certificate", lambda info: ("CERT", info["project_id"]))
    monkeypatch.setattr(
        access.firebase_admin,
        "initialize_app",
        lambda credential=None, options=None: seen.update({"credential": credential, "options": options}) or "APP",
    )

    assert access.firebase() == "APP"
    assert seen["credential"] == ("CERT", "aigovern-d22dc")
    assert seen["options"] == {"projectId": "override-project"}


def test_firebase_requires_project_when_unconfigured(monkeypatch):
    _clear_firebase_env(monkeypatch)
    monkeypatch.setattr(access.firebase_admin, "get_app", lambda: (_ for _ in ()).throw(ValueError()))

    with pytest.raises(ValueError, match="Missing Firebase project"):
        access.firebase()


def test_firebase_enforces_emulator_guard_before_inline_cert(monkeypatch):
    _clear_firebase_env(monkeypatch)
    monkeypatch.setenv(
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        json.dumps({"project_id": "demo-ai-govern"}),
    )
    monkeypatch.setattr(access.firebase_admin, "get_app", lambda: (_ for _ in ()).throw(ValueError()))
    monkeypatch.setattr(access.credentials, "Certificate", lambda info: "CERT")

    with pytest.raises(ValueError, match="isolated demo emulators"):
        access.firebase()
