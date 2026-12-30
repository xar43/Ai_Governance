from datetime import datetime, timezone
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import discovery
import legacy_migration


class _FakeSnap:
    def __init__(self, doc_id, data):
        self.id = doc_id
        self._data = data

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

    def collection(self, name):
        return self._col._db.collection(f"{self._col._path}/{self.id}/{name}")


class _FakeQuery:
    def __init__(self, col, max_items=None):
        self._col = col
        self._max = max_items

    def limit(self, n):
        return _FakeQuery(self._col, n)

    def stream(self):
        items = [_FakeSnap(k, v) for k, v in self._col._docs.items()]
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
                if ref.id in ref._col._docs:
                    raise ValueError("Already exists")
                ref._col._docs[ref.id] = data
            else:
                _, ref, data, merge = op
                if merge and ref.id in ref._col._docs:
                    ref._col._docs[ref.id] = {**ref._col._docs[ref.id], **data}
                else:
                    ref._col._docs[ref.id] = data


class _FakeDB:
    def __init__(self):
        self._store = {}

    def collection(self, path):
        return _FakeCollection(self, path)

    def batch(self):
        return _FakeBatch()


def test_parse_dt_handles_legacy_formats():
    ms = int(datetime(2026, 2, 1, 10, 0, tzinfo=timezone.utc).timestamp() * 1000)
    assert legacy_migration.parse_dt(ms) == datetime(2026, 2, 1, 10, 0, tzinfo=timezone.utc)
    assert legacy_migration.parse_dt("2026-02-01T10:00:00Z") == datetime(
        2026, 2, 1, 10, 0, tzinfo=timezone.utc
    )
    assert legacy_migration.parse_dt(None, ms) == datetime(
        2026, 2, 1, 10, 0, tzinfo=timezone.utc
    )


def test_migrate_legacy_issues_sanitizes_and_splits_records():
    db = _FakeDB()
    db.collection("issues")._docs["old_public"] = {
        "title": "Broken streetlight",
        "description": "Call me at 9876543210 near House 12",
        "location": "House 12, Main Road",
        "category": "Street Lighting",
        "status": "pending",
        "reporterId": "user_real_1",
        "reporterName": "Ravi",
        "reporterHandle": "@ravi",
        "reporterAvatar": "data:image/png;base64,abc",
        "imageUrls": ["https://firebasestorage.googleapis.com/v0/b/x/o/a?token=secret"],
        "upvotedBy": ["u1", "u2"],
        "upvotes": 2,
        "latitude": 28.65123,
        "longitude": 77.23456,
        "timestamp": 1767225600000,
    }
    db.collection("issues")._docs["old_anon"] = {
        "title": "Illegal dumping",
        "description": "Behind block B",
        "category": "Sanitation",
        "status": "submitted",
        "isAnonymous": True,
        "reporterId": "secret_uid_2",
        "createdAt": "2026-02-02T12:00:00Z",
    }

    counts = legacy_migration.migrate_legacy_issues(db, apply=True)
    assert counts["migrated"] == 2
    assert counts["anonymous"] == 1
    assert counts["supporters"] == 2

    cases = db._store["cases"]
    # Public PII exposure redacted + token/data-URI stripped + coords coarsened
    pub = cases["old_public"]
    assert pub["title"] == "Civic report"
    assert pub["description"] == "Details shared privately"
    assert pub["location"] == "Approximate area"
    assert pub["reporterAvatar"] == ""
    assert pub["imageUrls"] == []
    assert "upvotedBy" not in pub
    assert pub["upvotes"] == 2
    assert (pub["latitude"], pub["longitude"]) == (28.65, 77.23)
    assert db._store["caseOwners"]["old_public"]["uid"] == "user_real_1"
    assert "cell" in db._store["caseDetails"]["old_public"]
    assert set(db._store["cases/old_public/supporters"].keys()) == {"u1", "u2"}
    assert "old_public" in db._store["users/u1/supportedCases"]

    # Anonymous reporter identity masked publicly while owner keeps private ownership
    anon = cases["old_anon"]
    assert anon["isAnonymous"] is True
    assert anon["reporterId"] == "anonymous"
    assert anon["reporterName"] == "Anonymous Citizen"
    assert db._store["caseOwners"]["old_anon"]["uid"] == "secret_uid_2"

    # Re-running is idempotent
    second = legacy_migration.migrate_legacy_issues(db, apply=True)
    assert second["migrated"] == 0
    assert second["skipped"] == 2


def test_discovery_page_handles_legacy_int_and_iso_timestamps():
    t = datetime(2026, 8, 30, tzinfo=timezone.utc)
    ms_older = int(datetime(2026, 1, 1, tzinfo=timezone.utc).timestamp() * 1000)
    rows = [
        ("legacy_ms", {"status": "pending", "category": "Roads", "timestamp": ms_older}),
        (
            "legacy_iso",
            {
                "status": "submitted",
                "category": "Roads",
                "createdAt": "2026-06-01T12:00:00Z",
            },
        ),
    ]
    res = discovery.page(rows, set(), set(), discovery.Search(), t)
    assert [i["id"] for i in res["items"]] == ["legacy_iso", "legacy_ms"]
