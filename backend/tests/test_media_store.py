import base64
import io
import os
import sys
from datetime import datetime, timezone

from fastapi.testclient import TestClient
from PIL import Image
import pytest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))
import delivery  # noqa: E402
import discovery  # noqa: E402
import legacy_migration  # noqa: E402
import main  # noqa: E402
import media_store  # noqa: E402
import participation  # noqa: E402
import ripple  # noqa: E402

client = TestClient(main.app)
access = main.access


class _FakeSnap:
    def __init__(self, doc_id, data, ref=None):
        self.id = doc_id
        self._data = data
        self.reference = ref

    @property
    def exists(self):
        return self._data is not None

    def to_dict(self):
        return dict(self._data) if self._data is not None else None


class _FakeDocRef:
    def __init__(self, col, doc_id):
        self._col = col
        self.id = doc_id

    def get(self):
        return _FakeSnap(self.id, self._col._docs.get(self.id))

    def set(self, data, merge=False):
        if merge and self.id in self._col._docs:
            self._col._docs[self.id] = {**self._col._docs[self.id], **data}
        else:
            self._col._docs[self.id] = dict(data)

    def update(self, data):
        if self.id not in self._col._docs:
            raise KeyError(self.id)
        self._col._docs[self.id] = {**self._col._docs[self.id], **data}

    def delete(self):
        self._col._docs.pop(self.id, None)

    def collection(self, name):
        return self._col._db.collection(f"{self._col._path}/{self.id}/{name}")


class _FakeQuery:
    def __init__(self, col, max_items=None):
        self._col = col
        self._max = max_items

    def limit(self, n):
        return _FakeQuery(self._col, n)

    def stream(self):
        items = [_FakeSnap(k, v, _FakeDocRef(self._col, k)) for k, v in self._col._docs.items()]
        return items[: self._max] if self._max is not None else items

    def get(self):
        return self.stream()


class _FakeCollection:
    def __init__(self, db, path):
        self._db = db
        self._path = path
        self._docs = db._store.setdefault(path, {})

    def document(self, doc_id):
        return _FakeDocRef(self, doc_id)

    def limit(self, n):
        return _FakeQuery(self, n)

    def stream(self):
        return _FakeQuery(self).stream()


class _FakeBatch:
    def __init__(self):
        self._ops = []

    def create(self, ref, data):
        self._ops.append(("create", ref, dict(data)))

    def set(self, ref, data, merge=False):
        self._ops.append(("set", ref, dict(data), merge))

    def commit(self):
        for op in self._ops:
            if op[0] == "create":
                _, ref, data = op
                ref._col._docs[ref.id] = data
            else:
                _, ref, data, merge = op
                ref.set(data, merge=merge)


class _FakeDB:
    def __init__(self):
        self._store = {}

    def collection(self, path):
        return _FakeCollection(self, path)

    def batch(self):
        return _FakeBatch()


def _jpeg_bytes(size=(24, 24), color=(120, 40, 200)) -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", size, color).save(buf, "JPEG")
    return buf.getvalue()


@pytest.fixture
def fake_store(monkeypatch):
    db = _FakeDB()
    app = type("App", (), {"project_id": "aigovern-d22dc"})()
    access._windows.clear()
    monkeypatch.delenv("FIREBASE_STORAGE_BUCKET", raising=False)
    monkeypatch.setattr(access, "firebase", lambda: app)
    monkeypatch.setattr(access, "db", lambda: db)
    state = {"uid": "owner_1", "provider": "password"}
    monkeypatch.setattr(
        access.auth,
        "verify_id_token",
        lambda *a, **kw: {"uid": state["uid"], "firebase": {"sign_in_provider": state["provider"]}},
    )
    client.headers["Authorization"] = "Bearer ok"
    yield db, state
    access._windows.clear()


def test_avatar_upload_and_owner_scoped_media_read(fake_store):
    db, state = fake_store
    raw = _jpeg_bytes()

    res = client.post("/cases/avatar", content=raw, headers={"Content-Type": "application/octet-stream"})
    assert res.status_code == 200
    path = res.json()["path"]
    assert path.startswith("published/avatars/avatar_owner_1_")

    # Owner and other signed-in citizens can fetch published avatar bytes.
    got = client.get("/cases/media", params={"path": path})
    assert got.status_code == 200
    assert got.headers["content-type"].startswith("image/jpeg")
    assert len(got.content) > 0

    state["uid"] = "other_user"
    other_read = client.get("/cases/media", params={"path": path})
    assert other_read.status_code == 200

    # Non-owners cannot delete another citizen's published avatar.
    assert client.delete("/cases/media", params={"path": path}).status_code == 403

    # Anonymous sessions are blocked from reading media.
    state["provider"] = "anonymous"
    assert client.get("/cases/media", params={"path": path}).status_code == 403
    state["provider"] = "password"

    # Legacy privateAvatars/ remain strictly owner-only.
    media_store.save_bytes(
        "privateAvatars/owner_1/avatar_1.jpg",
        raw,
        owner_uid="owner_1",
        reviewed=True,
    )
    assert client.get("/cases/media", params={"path": "privateAvatars/owner_1/avatar_1.jpg"}).status_code == 403

    # Owner can delete their published avatar cleanly.
    state["uid"] = "owner_1"
    removed = client.delete("/cases/media", params={"path": path})
    assert removed.status_code == 200
    assert client.get("/cases/media", params={"path": path}).status_code == 404


def test_published_case_media_and_officials_only_visibility(fake_store):
    db, state = fake_store
    raw = _jpeg_bytes((320, 320))
    db.collection("cases")._docs["pub_1"] = {
        "id": "pub_1",
        "status": "submitted",
        "visibility": "public",
        "officialsOnly": False,
        "department": "Roads",
        "jurisdiction": "demo|north",
        "category": "Roads",
        "title": "Broken culvert",
        "createdAt": datetime(2026, 8, 29, tzinfo=timezone.utc),
    }
    db.collection("cases")._docs["priv_1"] = {
        "id": "priv_1",
        "status": "submitted",
        "visibility": "officials_only",
        "officialsOnly": True,
        "department": "Roads",
        "jurisdiction": "demo|north",
        "category": "Roads",
        "title": "Private report",
        "createdAt": datetime(2026, 8, 29, tzinfo=timezone.utc),
    }
    db.collection("caseOwners")._docs["priv_1"] = {"uid": "owner_1"}

    pub_thumb = delivery.published_path("pub_1", 0)
    priv_thumb = delivery.published_path("priv_1", 0)
    priv_orig = delivery.path("priv_1", 0)
    db.collection("cases")._docs["pub_1"]["publishedImagePaths"] = [pub_thumb]
    media_store.save_bytes(pub_thumb, raw, owner_uid="owner_1", case_id="pub_1", reviewed=True)
    media_store.save_bytes(priv_thumb, raw, owner_uid="owner_1", case_id="priv_1", reviewed=True)
    media_store.save_bytes(priv_orig, raw, owner_uid="owner_1", case_id="priv_1", reviewed=True)

    # Another signed-in citizen can view published public report photos, not officials-only media.
    state["uid"] = "stranger"
    assert client.get("/cases/media", params={"path": pub_thumb}).status_code == 200
    assert client.get("/cases/media", params={"path": priv_thumb}).status_code == 403
    assert client.get("/cases/media", params={"path": priv_orig}).status_code == 403

    # Case owner retains access to their private officials-only original case file.
    state["uid"] = "owner_1"
    assert client.get("/cases/media", params={"path": priv_orig}).status_code == 200
    assert client.get("/cases/media", params={"path": priv_thumb}).status_code == 403

    # Discovery, ripple, and public sharing helpers enforce officials_only isolation.
    now = datetime(2026, 8, 30, tzinfo=timezone.utc)
    rows = [("pub_1", db.collection("cases")._docs["pub_1"]), ("priv_1", db.collection("cases")._docs["priv_1"])]
    stranger_feed = discovery.page(rows, set(), set(), discovery.Search(), now)
    assert [item["id"] for item in stranger_feed["items"]] == ["pub_1"]

    owner_feed = discovery.page(rows, {"priv_1"}, set(), discovery.Search(), now)
    assert {item["id"] for item in owner_feed["items"]} == {"pub_1", "priv_1"}

    officer_feed = discovery.page(
        rows,
        set(),
        set(),
        discovery.Search(),
        now,
        staff={"active": True, "department": "Roads", "jurisdiction": "demo|north"},
    )
    assert {item["id"] for item in officer_feed["items"]} == {"pub_1", "priv_1"}

    assert participation.public_visible(db.collection("cases")._docs["pub_1"]) is True
    assert participation.public_visible(db.collection("cases")._docs["priv_1"]) is False
    assert ripple.visible(db.collection("cases")._docs["pub_1"]) is True
    assert ripple.visible(db.collection("cases")._docs["priv_1"]) is False


def test_case_media_authorization_and_gcs_failure_fallback(fake_store, monkeypatch):
    db, state = fake_store
    monkeypatch.setenv("FIREBASE_STORAGE_BUCKET", "missing-spark-bucket")
    monkeypatch.setattr(
        media_store.storage,
        "bucket",
        lambda *a, **kw: (_ for _ in ()).throw(RuntimeError("The specified bucket does not exist")),
    )

    db.collection("cases")._docs["case_1"] = {
        "status": "submitted",
        "isDeleted": False,
        "department": "Roads",
        "jurisdiction": "delhi|ward1",
    }
    db.collection("caseOwners")._docs["case_1"] = {"uid": "owner_1"}

    media_store.save_bytes(
        "caseFiles/case_1/original_0.jpg",
        _jpeg_bytes(),
        owner_uid="owner_1",
        case_id="case_1",
    )

    assert client.get("/cases/media", params={"path": "caseFiles/case_1/original_0.jpg"}).status_code == 200

    state["uid"] = "stranger"
    assert client.get("/cases/media", params={"path": "caseFiles/case_1/original_0.jpg"}).status_code == 403


def test_legacy_migration_rescues_inline_data_uri_photos(fake_store):
    db, _ = fake_store
    b64 = base64.b64encode(_jpeg_bytes((320, 320))).decode("ascii")
    db.collection("issues")._docs["legacy_photo_1"] = {
        "title": "Water leak",
        "description": "Pipe broken",
        "category": "Water Supply",
        "status": "pending",
        "reporterId": "owner_1",
        "imageUrls": [f"data:image/jpeg;base64,{b64}"],
        "createdAt": datetime(2026, 12, 16, tzinfo=timezone.utc),
    }
    # Simulate a record already migrated earlier without its inline photos.
    db.collection("cases")._docs["legacy_photo_1"] = {
        "id": "legacy_photo_1",
        "status": "submitted",
        "legacyMigratedFrom": "issues",
        "imageUrls": [],
        "previewPaths": [],
    }
    db.collection("caseOwners")._docs["legacy_photo_1"] = {"uid": "owner_1"}

    counts = legacy_migration.migrate_legacy_issues(db, apply=True)
    assert counts["skipped"] == 1
    case_doc = db.collection("cases")._docs["legacy_photo_1"]
    assert case_doc["imageUrls"] == ["caseFiles/legacy_photo_1/original_0.jpg"]
    assert case_doc["previewPaths"] == ["caseFiles/legacy_photo_1/preview_0.jpg"]

    got = client.get("/cases/media", params={"path": "caseFiles/legacy_photo_1/preview_0.jpg"})
    assert got.status_code == 200
    assert len(got.content) > 0


def test_hd_preview_generation_up_to_900px(fake_store):
    db, _ = fake_store
    b64 = base64.b64encode(_jpeg_bytes((1100, 1100))).decode("ascii")
    db.collection("issues")._docs["legacy_hd_1"] = {
        "title": "Road crack",
        "description": "Wide crack",
        "category": "Roads",
        "status": "pending",
        "reporterId": "owner_1",
        "imageUrls": [f"data:image/jpeg;base64,{b64}"],
        "createdAt": datetime(2026, 12, 16, tzinfo=timezone.utc),
    }
    db.collection("cases")._docs["legacy_hd_1"] = {
        "id": "legacy_hd_1",
        "status": "submitted",
        "legacyMigratedFrom": "issues",
        "imageUrls": [],
        "previewPaths": [],
    }
    db.collection("caseOwners")._docs["legacy_hd_1"] = {"uid": "owner_1"}

    legacy_migration.migrate_legacy_issues(db, apply=True)
    got = client.get("/cases/media", params={"path": "caseFiles/legacy_hd_1/preview_0.jpg"})
    assert got.status_code == 200
    with Image.open(io.BytesIO(got.content)) as prev:
        assert prev.size == (900, 900)
