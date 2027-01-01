"""Privacy-safe migration from legacy `/issues` records into sanitized `/cases`."""

from datetime import datetime, timezone
import io
import math
import re
from threading import Lock
import uuid

from firebase_admin import firestore
from PIL import Image, ImageOps

if __package__:
    from . import casework, media_store
else:
    import casework, media_store

_lock = Lock()
_migrated_scopes = set()
_REF_RE = re.compile(r"^GOV-[A-F0-9]{12}$")
_SAFE_CASE_PATH = re.compile(r"^caseFiles/[A-Za-z0-9_-]{1,128}/(?:original|preview)_[0-4]\.jpg$")


def parse_dt(raw, fallback=None):
    """Parse Firestore Timestamp/datetime, epoch ms/s ints, or ISO strings into UTC datetime."""
    for candidate in (raw, fallback):
        if candidate is None:
            continue
        if isinstance(candidate, datetime):
            return candidate if candidate.tzinfo else candidate.replace(tzinfo=timezone.utc)
        if isinstance(candidate, (int, float)) and not isinstance(candidate, bool):
            value = float(candidate)
            if not math.isfinite(value) or value <= 0:
                continue
            seconds = value / 1000.0 if value > 1e11 else value
            try:
                return datetime.fromtimestamp(seconds, tz=timezone.utc)
            except (OverflowError, OSError, ValueError):
                continue
        if isinstance(candidate, str):
            text = candidate.strip()
            if not text:
                continue
            if text.endswith("Z"):
                text = text[:-1] + "+00:00"
            try:
                dt = datetime.fromisoformat(text)
                return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
            except ValueError:
                continue
    return None


def _clean_coords(raw):
    pt = raw.get("geopoint") or raw.get("location_coords")
    if hasattr(pt, "latitude") and hasattr(pt, "longitude"):
        lat, lng = pt.latitude, pt.longitude
    else:
        lat = raw.get("latitude", raw.get("lat"))
        lng = raw.get("longitude", raw.get("lng", raw.get("long")))
    try:
        lat_f = float(lat)
        lng_f = float(lng)
    except (TypeError, ValueError):
        return None
    if not (math.isfinite(lat_f) and math.isfinite(lng_f)):
        return None
    if not (-90 <= lat_f <= 90 and -180 <= lng_f <= 180) or (lat_f == 0 and lng_f == 0):
        return None
    loc_src = raw.get("locationSource")
    if loc_src in (None, "legacy") and (
        (lat_f, lng_f) == (28.6139, 77.209)
        or (loc_src == "legacy" and (lat_f, lng_f) == (28.61, 77.21))
    ):
        return None
    return round(lat_f, 2), round(lng_f, 2), lat_f, lng_f


def _safe_avatar(raw_url):
    url = str(raw_url or "").strip()
    lower = url.lower()
    if not url or "data:image/" in lower or "token=" in lower or "firebasestoragedownloadtokens" in lower:
        return ""
    if not url.startswith("https://"):
        return ""
    return url[:500]


def _reserve_ref(db, case_id, preferred=None):
    if isinstance(preferred, str):
        cand = preferred.strip().upper()
        if _REF_RE.fullmatch(cand):
            ref_doc = db.collection("caseReferences").document(cand)
            snap = ref_doc.get().to_dict() or {}
            if not snap or snap.get("caseId") == case_id:
                return cand
    for _ in range(5):
        cand = "GOV-" + uuid.uuid4().hex[:12].upper()
        if not db.collection("caseReferences").document(cand).get().exists:
            return cand
    return "GOV-" + uuid.uuid4().hex[:12].upper()


def _sanitize_issue(case_id, raw, created_dt, reference):
    raw_owner = str(raw.get("reporterId") or "").strip()
    valid_owner = bool(raw_owner and raw_owner not in ("anonymous", "guest_user") and "/" not in raw_owner)
    anon = bool(raw.get("isAnonymous")) or not valid_owner

    raw_title = str(raw.get("title") or "").strip()
    raw_desc = str(raw.get("description") or "").strip()
    raw_loc = str(raw.get("location") or "").strip()
    landmark = str(raw.get("landmark") or raw_loc)
    private = anon or casework.exposure(f"{raw_title} {raw_desc}", landmark)

    raw_status = str(raw.get("status") or "submitted").strip().lower()
    status = casework.canonical(raw_status)
    version = int(raw.get("version") or 0)
    decision_source = raw.get("decisionSource")
    if status == "submitted":
        version = max(version, 1)
        decision_source = decision_source if decision_source in ("reporter", "officer", "reviewer") else "reporter"

    priority = str(raw.get("priority") or "normal").strip().lower()
    if priority not in ("low", "normal", "medium", "high", "urgent", "critical", "unknown"):
        priority = "normal"
    if priority == "medium":
        priority = "normal"

    raw_upvoters = raw.get("upvotedBy")
    upvoters = sorted(
        {
            u.strip()
            for u in (raw_upvoters if isinstance(raw_upvoters, list) else [])
            if isinstance(u, str) and u.strip() and "/" not in u.strip()
        }
    )
    try:
        upvotes = max(int(raw.get("upvotes") or 0), len(upvoters))
    except (TypeError, ValueError):
        upvotes = len(upvoters)

    try:
        comments_count = max(0, int(raw.get("commentsCount") or 0))
    except (TypeError, ValueError):
        comments_count = 0

    department = str(raw.get("department") or casework.PENDING).strip() or casework.PENDING
    jurisdiction = str(raw.get("jurisdiction") or "").strip().lower()
    if department == casework.PENDING:
        jurisdiction = ""

    raw_files = [
        p
        for p in (raw.get("imageUrls") if isinstance(raw.get("imageUrls"), list) else [])
        if isinstance(p, str) and _SAFE_CASE_PATH.fullmatch(p)
    ]

    public = {
        "id": case_id,
        "reference": reference,
        "version": version,
        "title": "Civic report" if private else (casework.clean(raw_title)[:200] or "Civic report"),
        "description": "Details shared privately" if private else casework.clean(raw_desc)[:5000],
        "location": "Approximate area",
        "category": str(raw.get("category") or "Other").strip()[:80] or "Other",
        "department": department,
        "jurisdiction": jurisdiction,
        "priority": priority,
        "status": status,
        "createdAt": created_dt,
        "updatedAt": parse_dt(raw.get("updatedAt"), created_dt) or created_dt,
        "lastActionAt": parse_dt(raw.get("lastActionAt"), raw.get("lastStatusChange")) or created_dt,
        "lastActionKind": str(raw.get("lastActionKind") or "reported"),
        "imageUrls": raw_files,
        "upvotes": upvotes,
        "affectedCount": int(raw.get("affectedCount") or 0),
        "commentsCount": comments_count,
        "shares": int(raw.get("shares") or 0),
        "rippleCount": int(raw.get("rippleCount") or 0),
        "isAnonymous": anon,
        "reporterId": "anonymous" if anon else raw_owner,
        "reporterName": "Anonymous Citizen" if anon else (casework.clean(str(raw.get("reporterName") or "Citizen"))[:80] or "Citizen"),
        "reporterHandle": "@anonymous" if anon else (casework.clean(str(raw.get("reporterHandle") or "@citizen"))[:64] or "@citizen"),
        "reporterAvatar": "" if anon else _safe_avatar(raw.get("reporterAvatar")),
        "reporterRole": "Citizen",
        "legacyMigratedFrom": "issues",
    }
    if decision_source in ("reporter", "officer", "reviewer"):
        public["decisionSource"] = decision_source
    confirmed_at = parse_dt(raw.get("citizenConfirmedAt"))
    if confirmed_at:
        public["citizenConfirmedAt"] = confirmed_at
    first_resp = parse_dt(raw.get("firstResponseAt"))
    if first_resp:
        public["firstResponseAt"] = first_resp

    coords = _clean_coords(raw)
    details = {
        k: raw[k]
        for k in ("title", "description", "location", "city", "ward", "landmark")
        if raw.get(k) is not None
    }
    if coords is not None:
        r_lat, r_lng, exact_lat, exact_lng = coords
        public["latitude"] = r_lat
        public["longitude"] = r_lng
        public["geopoint"] = firestore.GeoPoint(r_lat, r_lng)
        public["locationSource"] = str(raw.get("locationSource") or "legacy")
        details["latitude"] = exact_lat
        details["longitude"] = exact_lng
        details["cell"] = casework.cell_id(exact_lat, exact_lng)
    else:
        public["locationSource"] = "manual"

    owner_doc = {"uid": raw_owner, "createdAt": created_dt, "legacy": True} if valid_owner else None
    return public, details, owner_doc, upvoters


def _ingest_legacy_photos(case_id, raw, owner_id, publish_public=True):
    """Convert inline legacy base64 photos into private + optional public EXIF-stripped paths."""
    if not owner_id:
        return [], [], []
    candidates = raw.get("imageUrls") if isinstance(raw.get("imageUrls"), list) else []
    originals, previews, published = [], [], []
    slot = 0
    for item in candidates:
        if slot >= 5 or not isinstance(item, str):
            break
        raw_bytes = media_store.decode_data_uri(item)
        if not raw_bytes:
            continue
        try:
            with Image.open(io.BytesIO(raw_bytes), formats=["JPEG", "PNG", "WEBP"]) as src:
                if src.width * src.height > 12_000_000:
                    continue
                src.thumbnail((1280, 1280))
                clean = ImageOps.exif_transpose(src).convert("RGB")
                clean.info.clear()
                orig_path = f"caseFiles/{case_id}/original_{slot}.jpg"
                prev_path = f"caseFiles/{case_id}/preview_{slot}.jpg"
                media_store.save_image(orig_path, clean, owner_uid=owner_id, case_id=case_id)
                clean.thumbnail((900, 900))
                media_store.save_image(prev_path, clean, owner_uid=owner_id, case_id=case_id)
                originals.append(orig_path)
                previews.append(prev_path)
                if publish_public:
                    pub_path = f"published/cases/thumb_{case_id}_{slot}.jpg"
                    media_store.save_image(
                        pub_path, clean, owner_uid=owner_id, case_id=case_id, reviewed=True
                    )
                    published.append(pub_path)
                slot += 1
        except Exception:
            continue
    return originals, previews, published


def migrate_legacy_issues(db, apply=False, limit=100):
    """Safely migrate legacy `/issues` docs into sanitized `/cases` records."""
    counts = dict(scanned=0, migrated=0, skipped=0, anonymous=0, supporters=0)
    docs = list(db.collection("issues").limit(limit).stream())
    for doc in docs:
        counts["scanned"] += 1
        raw = doc.to_dict() or {}
        if raw.get("isDeleted") or raw.get("status") in ("deleted", "removed"):
            counts["skipped"] += 1
            continue
        case_ref = db.collection("cases").document(doc.id)
        existing_snap = case_ref.get()
        if existing_snap.exists:
            if apply:
                existing = existing_snap.to_dict() or {}
                raw_owner = str(raw.get("reporterId") or "").strip()
                valid_owner = bool(raw_owner and raw_owner not in ("anonymous", "guest_user") and "/" not in raw_owner)
                if (
                    existing.get("legacyMigratedFrom") == "issues"
                    and valid_owner
                    and (
                        (not existing.get("imageUrls") and not existing.get("previewPaths"))
                        or not existing.get("hqPreviewMigrated")
                        or (not existing.get("publishedImagePaths") and not existing.get("officialsOnly") and not existing.get("restricted"))
                    )
                ):
                    pub_ok = not existing.get("officialsOnly") and not existing.get("restricted")
                    originals, previews, published = _ingest_legacy_photos(
                        doc.id, raw, raw_owner, publish_public=pub_ok
                    )
                    if originals:
                        patch = {
                            "imageUrls": originals,
                            "previewPaths": previews,
                            "hqPreviewMigrated": True,
                        }
                        if published:
                            patch["publishedImagePaths"] = published
                        case_ref.update(patch)
            counts["skipped"] += 1
            continue
        created_dt = parse_dt(raw.get("createdAt"), raw.get("timestamp")) or datetime.now(timezone.utc)
        reference = _reserve_ref(db, doc.id, raw.get("reference"))
        public, details, owner_doc, upvoters = _sanitize_issue(doc.id, raw, created_dt, reference)
        if apply and owner_doc is not None and not public["imageUrls"]:
            originals, previews, published = _ingest_legacy_photos(doc.id, raw, owner_doc["uid"])
            if originals:
                public["imageUrls"] = originals
                public["previewPaths"] = previews
                if published:
                    public["publishedImagePaths"] = published
        if public["isAnonymous"]:
            counts["anonymous"] += 1
        counts["supporters"] += len(upvoters)
        counts["migrated"] += 1
        if not apply:
            continue

        batch = db.batch()
        batch.create(db.collection("caseReferences").document(reference), {"caseId": doc.id, "createdAt": created_dt})
        if owner_doc is not None:
            owner_ref = db.collection("caseOwners").document(doc.id)
            if not owner_ref.get().exists:
                batch.create(owner_ref, owner_doc)
        details_ref = db.collection("caseDetails").document(doc.id)
        if not details_ref.get().exists:
            batch.create(details_ref, details)
        batch.create(case_ref, public)
        event_ref = case_ref.collection("publishedEvents").document("v000000001")
        batch.set(
            event_ref,
            {
                "issueId": doc.id,
                "version": max(1, int(public["version"] or 1)),
                "timestamp": created_dt,
                "source": "system",
                "fromStatus": "",
                "toStatus": public["status"],
                "kind": "reported",
            },
        )
        batch.commit()

        for start in range(0, len(upvoters), 200):
            sup_batch = db.batch()
            for uid in upvoters[start : start + 200]:
                stamp = {"createdAt": created_dt}
                sup_batch.set(case_ref.collection("supporters").document(uid), stamp, merge=True)
                sup_batch.set(
                    db.collection("users").document(uid).collection("supportedCases").document(doc.id),
                    stamp,
                    merge=True,
                )
            sup_batch.commit()
    return counts


_MIGRATION_VERSION = 4


def _publish_existing_case_media(db, limit=200):
    """Ensure previously finalized public cases expose clean published thumbnails."""
    for doc in db.collection("cases").limit(limit).stream():
        c = doc.to_dict() or {}
        if (
            c.get("isDeleted")
            or c.get("hidden")
            or c.get("restricted")
            or c.get("officialsOnly")
            or c.get("visibility") == "officials_only"
            or c.get("uploadPending")
            or c.get("publishedImagePaths")
        ):
            continue
        files = [
            p for p in (c.get("imageUrls") or [])
            if isinstance(p, str) and _SAFE_CASE_PATH.fullmatch(p)
        ]
        if not files:
            continue
        pub = []
        for idx, path in enumerate(files[:5]):
            loaded = media_store.read_bytes(path)
            if not loaded:
                continue
            try:
                clean_bytes = media_store.sanitize_image_bytes(loaded[0], max_dim=900)
                pub_path = f"published/cases/thumb_{doc.id}_{idx}.jpg"
                media_store.save_bytes(
                    pub_path,
                    clean_bytes,
                    content_type="image/jpeg",
                    case_id=doc.id,
                    reviewed=True,
                )
                pub.append(pub_path)
            except Exception:
                continue
        if pub:
            doc.reference.update({"publishedImagePaths": pub})


def ensure_legacy_migrated(db):
    """Run one idempotent pass per project client so legacy `/issues` appear in `/cases`."""
    scope = getattr(db, "project", None) or id(db)
    with _lock:
        if scope in _migrated_scopes:
            return
    try:
        marker_ref = db.collection("system").document("legacyMigration")
        marker = marker_ref.get().to_dict() or {}
        if marker.get("v") == _MIGRATION_VERSION:
            with _lock:
                _migrated_scopes.add(scope)
            return
        has_any = db.collection("issues").limit(1).get()
        if has_any:
            migrate_legacy_issues(db, apply=True, limit=500)
        _publish_existing_case_media(db, limit=200)
        marker_ref.set({"v": _MIGRATION_VERSION, "doneAt": firestore.SERVER_TIMESTAMP}, merge=True)
        with _lock:
            _migrated_scopes.add(scope)
    except Exception:
        # Leave uncached if transient DB read failed so next discover retries cleanly.
        return
