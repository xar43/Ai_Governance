import base64
import os
import sys

import pytest

from fastapi.testclient import TestClient

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))
import main  # noqa: E402

client = TestClient(main.app)
access = main.access


@pytest.fixture(autouse=True)
def isolated_api(monkeypatch):
    access._windows.clear()
    monkeypatch.setattr(access, "firebase", lambda: object())
    monkeypatch.setattr(access.auth, "verify_id_token", lambda *a, **kw: {
        "uid": "tester", "firebase": {"sign_in_provider": "password"},
    })
    client.headers["Authorization"] = "Bearer unit-test"
    yield
    main.app.dependency_overrides.clear()
    access._windows.clear()

_SAMPLE_PNG_B64 = (
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
)


def test_health_check():
    res = client.get("/")
    assert res.status_code == 200
    body = res.json()
    assert body["status"] == "online"
    assert "/extract" in body["endpoints"]
    assert "/analyze-vision" in body["endpoints"]
    assert "/verify-officer-code" in body["endpoints"]
    assert body["postingConfigured"] is False
    assert body["uploadsConfigured"] is False
    schema = client.get("/openapi.json").json()["paths"]
    for route in ("/cases/submit", "/cases/upload", "/cases/finalize", "/cases/community"):
        assert route in body["endpoints"]
        assert "post" in schema[route]


@pytest.mark.parametrize("path", ["/extract", "/analyze-vision", "/verify-resolution", "/verify-officer-code"])
def test_protected_routes(path, monkeypatch):
    assert TestClient(main.app).post(path, json={}).status_code == 401
    monkeypatch.setattr(access.auth, "verify_id_token", lambda *a, **kw: {
        "uid": "guest", "firebase": {"sign_in_provider": "anonymous"},
    })
    assert client.post(path, json={}).status_code == 403


def test_invalid_token_and_citizen_review(monkeypatch):
    assert client.post("/verify-resolution", json={}).status_code == 403

    def invalid(token, app, check_revoked):
        assert check_revoked is True
        raise ValueError("invalid")

    monkeypatch.setattr(access.auth, "verify_id_token", invalid)
    assert client.post("/extract", json={"text": "Road blocked"}).status_code == 401


@pytest.mark.parametrize("path, attempts", [("/verify-officer-code", 10), ("/extract", 30)])
def test_throttle(path, attempts, monkeypatch):
    def deny(*args):
        raise main.HTTPException(403, "Invalid invitation")
    monkeypatch.setattr(access, "request_review", deny)
    body = {"code": "wrong", "department": "pwd", "city":"Delhi", "ward":"1", "evidence":"sample", "text":"short"}
    for _ in range(attempts):
        assert client.post(path, json=body).status_code in (400, 403)
    response = client.post(path, json=body)
    assert response.status_code == 429
    assert int(response.headers["retry-after"]) > 0


def test_verify_officer_code(monkeypatch):
    requests = []
    def submit(*args):
        requests.append(args)
        return {"status":"pending"}
    monkeypatch.setattr(access, "request_review", submit)
    data = {"code":"SAMPLE", "department":"pwd", "ward":" North  1 ", "city":" Delhi ", "evidence":"Roster 42"}
    assert client.post("/verify-officer-code", json={"code":"SAMPLE","department":"pwd"}).status_code == 422
    assert client.post("/verify-officer-code", json=data).json()["status"] == "pending"
    assert requests == [("tester","pwd","delhi|north 1","SAMPLE","Roster 42")]
    assert client.get("/staff/console").status_code == 403


def test_routing_conflicts_and_missing_scope():
    offices = {"a":{"city":"Delhi","wards":["Ward 1"],"services":["Water Supply"]}}
    assert access.build_routes(offices) == {"delhi|ward 1|Water Supply":"a"}
    with pytest.raises(main.HTTPException) as err:
        access.build_routes({**offices, "b":dict(offices["a"], wards=["ward 1"])})
    assert err.value.status_code == 409
    with pytest.raises(main.HTTPException):
        access.build_routes({"bad":dict(offices["a"], wards=[])})


def test_extract_validation_and_heuristic(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert client.post("/extract", json={"text": "short"}).status_code == 400
    assert client.post("/extract", json={"text": "x" * 8001}).status_code == 400

    res = client.post(
        "/extract",
        json={"text": "Deep uncovered manhole on busy road near school children"},
    )
    assert res.status_code == 200
    body = res.json()
    assert body["category"] == "roads"
    assert body["severity"] in {"high", "critical"}
    assert len(body["immediate_actions"]) >= 1


def test_analyze_vision_validation_and_fallback(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert client.post("/analyze-vision", json={"image_base64": ""}).status_code == 400

    bad_bytes = base64.b64encode(b"not-a-real-image").decode("ascii")
    assert client.post("/analyze-vision", json={"image_base64": bad_bytes}).status_code == 400

    res = client.post(
        "/analyze-vision",
        json={
            "image_base64": _SAMPLE_PNG_B64,
            "category_hint": "Road Pothole",
            "text_context": "Deep pothole causing bike accidents",
        },
    )
    assert res.status_code == 200
    body = res.json()
    assert body["recommendedDepartment"] == "PWD Infrastructure"
    assert body["hazardSeverity"] == "Critical"
    assert body["slaHours"] == 12
    assert body["isVerifiedCivicHazard"] is False
    assert body["confidenceScore"] == 0



def test_verify_resolution_validation_and_fallback(monkeypatch):
    main.app.dependency_overrides[access.officer] = lambda: {"uid": "tester"}
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert (
        client.post(
            "/verify-resolution",
            json={"after_image_base64": "not_valid_base64"},
        ).status_code
        == 200
    )

    res = client.post(
        "/verify-resolution",
        json={
            "before_image": _SAMPLE_PNG_B64,
            "after_image_base64": _SAMPLE_PNG_B64,
            "issue_title": "Pothole repair on Ring Road",
            "category": "Roads & Infrastructure",
        },
    )
    assert res.status_code == 200
    body = res.json()
    assert body["isVerifiedFix"] is False
    assert body["matchConfidence"] is None and body["outcome"] == "unavailable"
    assert body["verdict"] == "Manual review required"

    after_only = client.post("/verify-resolution", json={"after_image_base64": _SAMPLE_PNG_B64})
    assert after_only.status_code == 200
    assert after_only.json()["isVerifiedFix"] is False


def test_audit_decodes_both_images_and_handles_timeout(monkeypatch):
    import io
    from PIL import Image
    def sample(colour):
        stream = io.BytesIO()
        Image.new("RGB",(32,32),colour).save(stream,format="PNG")
        return stream.getvalue()
    before, after = sample("black"), sample("white")
    monkeypatch.setenv("GEMINI_API_KEY","unit-test")
    def timeout(*args):
        raise TimeoutError()
    monkeypatch.setattr(main, "_generate_structured_json",timeout)
    for original, repair in [(None,after),(before,b"unreadable"),(before,after)]:
        result=main.compare_repair(original,repair)
        assert result.matchConfidence is None and result.outcome=="unavailable"
        assert result.isVerifiedFix is False
    for state in ("inconclusive","mismatch","reviewed"):
        monkeypatch.setattr(main,"_generate_structured_json",
                            lambda *args: {"outcome":state,"matchConfidence":0.86})
        result=main.compare_repair(before,after)
        assert result.outcome==state and not result.isVerifiedFix
    assert main.compare_repair(before,before).outcome=="inconclusive"


def test_silence_is_never_confirmation():
    from datetime import datetime, timedelta, timezone
    now=datetime.now(timezone.utc)
    case={"status":"resolution_submitted","reviewDue":now-timedelta(minutes=1)}
    lanes=main.workqueue.lanes(case,{"uid":"a"},"a",now)
    assert "Human review" in lanes and "Awaiting citizen" in lanes and "Confirmed" not in lanes
    case["status"]="reopened"
    lanes=main.workqueue.lanes(case,{"uid":"a"},"a",now)
    assert {"Mine","Disputed","Overdue"} <= set(lanes)
    case["reviewDue"]=now+timedelta(hours=2)
    assert "Due soon" in main.workqueue.lanes(case,{},"b",now)
    assert "Confirmed" not in main.workqueue.lanes({"status":"resolved"},{},"b",now)



def test_guest_projection_drops_contact_and_untrusted_labels():
    secret = "Demo Person 9999999999"
    report = dict(title=secret, description=secret, category="Roads", status="pending",
                  reporterId="private-user", imageUrls=["private.jpg"])
    assert main.guest_summary(report) == dict(title="Roads report", category="Roads", status="pending")
    report.update(category=secret, status=secret)
    assert main.guest_summary(report) == dict(title="Other report", category="Other", status="pending")
