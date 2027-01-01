"""Privacy-enforced media storage supporting GCS, local emulator, and Spark-tier Firestore."""

import base64
import hashlib
import io
import os
import re
import time
from urllib.parse import quote
from urllib.request import ProxyHandler, Request as StorageRequest, build_opener

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from fastapi.concurrency import run_in_threadpool
from firebase_admin import firestore, storage
from PIL import Image, ImageOps

if __package__:
    from . import access
else:
    import access

router = APIRouter()

COLLECTION = "mediaObjects"
MAX_UPLOAD_BYTES = 5 * 1024 * 1024
MAX_STORE_BYTES = 700 * 1024

_CASE_FILE_RE = re.compile(
    r"^caseFiles/([A-Za-z0-9_-]{1,128})/((?:original|preview)_[0-4]\.jpg|photo_[0-9]+\.jpg|(?:proof|dispute)_[a-f0-9]{32}\.jpg)$"
)
_AVATAR_RE = re.compile(
    r"^privateAvatars/([A-Za-z0-9_-]{1,128})/(avatar_[0-9]+\.(?:jpg|jpeg|png|webp))$"
)
_RECEIPT_RE = re.compile(r"^privateReceipts/([A-Za-z0-9_-]{1,128})/([A-Za-z0-9_-]{1,128})$")
_PUBLISHED_RE = re.compile(r"^published/(cases|avatars)/([A-Za-z0-9_.-]{1,128})$")


def doc_key(path: str) -> str:
    return hashlib.sha256(path.encode("utf-8")).hexdigest()


def parse_media_path(path: str) -> tuple[str, tuple[str, ...]]:
    """Validate and classify a logical storage object path."""
    if not isinstance(path, str) or not path or ".." in path or "\\" in path or "?" in path:
        raise HTTPException(422, "Invalid media path")
    if m := _CASE_FILE_RE.fullmatch(path):
        return "caseFile", (m.group(1), m.group(2))
    if m := _AVATAR_RE.fullmatch(path):
        return "privateAvatar", (m.group(1), m.group(2))
    if m := _RECEIPT_RE.fullmatch(path):
        return "privateReceipt", (m.group(1), m.group(2))
    if m := _PUBLISHED_RE.fullmatch(path):
        return "published", (m.group(1), m.group(2))
    raise HTTPException(422, "Unsupported media path")


def fit_jpeg(image: Image.Image, max_bytes: int = MAX_STORE_BYTES) -> bytes:
    """Encode a clean RGB JPEG within Firestore document byte limits."""
    working = image.convert("RGB")
    working.info.clear()
    for scale in (1.0, 0.75, 0.55):
        candidate = working if scale == 1.0 else working.resize(
            (max(1, int(working.width * scale)), max(1, int(working.height * scale))),
            Image.Resampling.LANCZOS,
        )
        for quality in (82, 70, 58, 45):
            buf = io.BytesIO()
            candidate.save(buf, "JPEG", quality=quality, optimize=True)
            data = buf.getvalue()
            if len(data) <= max_bytes:
                return data
    raise HTTPException(413, "Choose a smaller photo")


def sanitize_image_bytes(raw: bytes, max_dim: int = 1280, max_bytes: int = MAX_STORE_BYTES) -> bytes:
    """Decode JPEG/PNG/WEBP, strip EXIF, resize, and return compressed JPEG bytes."""
    if not raw or len(raw) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, "Choose a smaller image")
    try:
        with Image.open(io.BytesIO(raw), formats=["JPEG", "PNG", "WEBP"]) as src:
            if src.width * src.height > 12_000_000:
                raise ValueError("Image too large")
            src.thumbnail((max_dim, max_dim))
            clean = ImageOps.exif_transpose(src).convert("RGB")
            clean.info.clear()
            return fit_jpeg(clean, max_bytes=max_bytes)
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(422, "Choose a readable photo") from exc


def decode_data_uri(uri: str, max_bytes: int = MAX_UPLOAD_BYTES) -> bytes | None:
    """Decode a base64 data:image URI safely, returning raw bytes or None."""
    if not isinstance(uri, str):
        return None
    head, sep, b64 = uri.strip().partition(",")
    if not sep or not head.lower().startswith("data:image/") or ";base64" not in head.lower():
        return None
    if len(b64) > (max_bytes * 4) // 3 + 64:
        return None
    try:
        raw = base64.b64decode(b64, validate=True)
        return raw if 0 < len(raw) <= max_bytes else None
    except Exception:
        return None


def _emulator_put(name: str, data: bytes, content_type: str) -> None:
    url = "http://127.0.0.1:9199/v0/b/demo-ai-govern.appspot.com/o?name=" + quote(name, safe="")
    req = StorageRequest(url, data, {"Authorization": "Bearer owner", "Content-Type": content_type})
    with build_opener(ProxyHandler({})).open(req, timeout=8) as response:
        response.read()


def _emulator_get(name: str) -> bytes | None:
    url = "http://127.0.0.1:9199/v0/b/demo-ai-govern.appspot.com/o/" + quote(name, safe="") + "?alt=media"
    try:
        with build_opener(ProxyHandler({})).open(
            StorageRequest(url, headers={"Authorization": "Bearer owner"}), timeout=5
        ) as response:
            return response.read(10 * 1024 * 1024 + 1)
    except Exception:
        return None


def save_bytes(
    name: str,
    data: bytes,
    *,
    content_type: str = "image/jpeg",
    owner_uid: str | None = None,
    case_id: str | None = None,
    reviewed: bool = False,
) -> None:
    """Persist bytes to GCS if available, otherwise fall back to server-only Firestore mediaObjects."""
    app = access.firebase()
    if getattr(app, "project_id", None) == "demo-ai-govern":
        _emulator_put(name, data, content_type)
        return

    bucket_name = (os.getenv("FIREBASE_STORAGE_BUCKET") or "").strip()
    if bucket_name:
        try:
            storage.bucket(bucket_name, app=app).blob(name).upload_from_string(
                data, content_type=content_type, timeout=8
            )
            return
        except Exception:
            # Spark plan projects have no GCS bucket provisioned; store server-side in Firestore.
            pass

    if len(data) > MAX_STORE_BYTES:
        data = sanitize_image_bytes(data, max_bytes=MAX_STORE_BYTES)

    record = {
        "path": name,
        "contentType": content_type,
        "data": data,
        "size": len(data),
        "reviewed": reviewed,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    }
    if owner_uid:
        record["ownerUid"] = owner_uid
    if case_id:
        record["caseId"] = case_id
    access.db().collection(COLLECTION).document(doc_key(name)).set(record)


def save_image(
    name: str,
    image: Image.Image,
    *,
    owner_uid: str | None = None,
    case_id: str | None = None,
    reviewed: bool = False,
) -> None:
    raw = fit_jpeg(image, max_bytes=MAX_STORE_BYTES)
    save_bytes(
        name,
        raw,
        content_type="image/jpeg",
        owner_uid=owner_uid,
        case_id=case_id,
        reviewed=reviewed,
    )


def read_bytes(name: str) -> tuple[bytes, str, dict] | None:
    """Read bytes from emulator, Firestore mediaObjects, or GCS fallback."""
    app = access.firebase()
    if getattr(app, "project_id", None) == "demo-ai-govern":
        raw = _emulator_get(name)
        return (raw, "image/jpeg", {}) if raw else None

    snap = access.db().collection(COLLECTION).document(doc_key(name)).get()
    if snap.exists:
        doc = snap.to_dict() or {}
        blob = doc.get("data")
        if isinstance(blob, (bytes, bytearray)):
            return bytes(blob), str(doc.get("contentType") or "image/jpeg"), doc

    bucket_name = (os.getenv("FIREBASE_STORAGE_BUCKET") or "").strip()
    if bucket_name:
        try:
            blob = storage.bucket(bucket_name, app=app).blob(name)
            raw = blob.download_as_bytes(end=10 * 1024 * 1024, timeout=8)
            meta = dict(blob.metadata or {})
            return raw, str(blob.content_type or "image/jpeg"), meta
        except Exception:
            return None
    return None


def delete_path(name: str) -> None:
    app = access.firebase()
    if getattr(app, "project_id", None) == "demo-ai-govern":
        return
    try:
        access.db().collection(COLLECTION).document(doc_key(name)).delete()
    except Exception:
        pass
    bucket_name = (os.getenv("FIREBASE_STORAGE_BUCKET") or "").strip()
    if bucket_name:
        try:
            storage.bucket(bucket_name, app=app).blob(name).delete()
        except Exception:
            pass


def _covers_case(db, claims: dict, case_doc: dict) -> bool:
    if claims.get("role") != "Officer" or not claims.get("grantId"):
        return False
    staff = db.collection("staffAccess").document(claims["uid"]).get().to_dict() or {}
    return (
        staff.get("active") is True
        and staff.get("grantId") == claims.get("grantId")
        and bool(claims.get("jurisdiction"))
        and staff.get("jurisdiction") == claims.get("jurisdiction") == case_doc.get("jurisdiction")
        and staff.get("department") == claims.get("department") == case_doc.get("department")
    )


def _authorize_read(path: str, kind: str, groups: tuple[str, ...], claims: dict, meta: dict) -> None:
    db = access.db()
    uid = claims["uid"]

    if kind == "privateAvatar":
        owner_id = groups[0]
        if uid != owner_id and claims.get("admin") is not True:
            raise HTTPException(403, "Avatar access restricted")
        return

    if kind == "privateReceipt":
        owner_id, case_id = groups
        if uid != owner_id:
            raise HTTPException(403, "Receipt access restricted")
        owner = db.collection("caseOwners").document(case_id).get().to_dict() or {}
        if owner.get("uid") != uid:
            raise HTTPException(403, "Receipt unavailable")
        return

    if kind == "published":
        group, _ = groups
        if meta.get("reviewed") is not True and str(meta.get("reviewed", "")).lower() != "true":
            raise HTTPException(403, "Media not published")
        if group == "cases":
            case_id = str(meta.get("caseId") or "")
            if case_id:
                case_doc = db.collection("cases").document(case_id).get().to_dict() or {}
                if (
                    not case_doc
                    or case_doc.get("officialsOnly")
                    or case_doc.get("visibility") == "officials_only"
                    or case_doc.get("restricted")
                    or case_doc.get("hidden")
                    or case_doc.get("isDeleted")
                    or case_doc.get("status") == "withdrawn"
                    or path not in (case_doc.get("publishedImagePaths") or [])
                ):
                    raise HTTPException(403, "Case media unavailable")
        return

    # caseFile
    case_id, file_name = groups
    case_doc = db.collection("cases").document(case_id).get().to_dict() or {}
    if not case_doc or case_doc.get("isDeleted") or case_doc.get("status") == "withdrawn":
        raise HTTPException(404, "Case media unavailable")

    owner = db.collection("caseOwners").document(case_id).get().to_dict() or {}
    if owner.get("uid") == uid or _covers_case(db, claims, case_doc) or claims.get("admin") is True:
        return
    if re.fullmatch(r"photo_[0-9]{10,}\.jpg", file_name) and meta.get("ownerUid") == uid:
        return
    raise HTTPException(403, "Case media access restricted")


@router.get("/cases/media")
def get_media(
    path: str = Query(..., min_length=5, max_length=256),
    claims=Depends(access.identity),
):
    kind, groups = parse_media_path(path)
    loaded = read_bytes(path)
    if not loaded:
        raise HTTPException(404, "Media not found")
    raw, content_type, meta = loaded
    _authorize_read(path, kind, groups, claims, meta)
    return Response(
        content=raw,
        media_type=content_type,
        headers={"Cache-Control": "private, max-age=300"},
    )


@router.post("/cases/avatar")
async def upload_avatar(request: Request, claims=Depends(access.identity)):
    raw = bytearray()
    async for chunk in request.stream():
        if len(raw) + len(chunk) > MAX_UPLOAD_BYTES:
            raise HTTPException(413, "Choose a smaller photo")
        raw.extend(chunk)
    clean = await run_in_threadpool(sanitize_image_bytes, bytes(raw), 400, MAX_STORE_BYTES)
    uid = claims["uid"]
    path = f"published/avatars/avatar_{uid}_{int(time.time() * 1000)}.jpg"
    await run_in_threadpool(
        lambda: save_bytes(
            path, clean, content_type="image/jpeg", owner_uid=uid, reviewed=True
        )
    )
    return {"path": path}


@router.post("/cases/receipt")
async def upload_receipt(
    request: Request,
    case_id: str = Query(..., min_length=1, max_length=128),
    claims=Depends(access.identity),
):
    if "/" in case_id:
        raise HTTPException(422, "Invalid case")
    uid = claims["uid"]
    owner = access.db().collection("caseOwners").document(case_id).get().to_dict() or {}
    if owner.get("uid") != uid:
        raise HTTPException(403, "Only the case reporter can attach receipts")
    raw = bytearray()
    async for chunk in request.stream():
        if len(raw) + len(chunk) > 3 * 1024 * 1024:
            raise HTTPException(413, "Choose a smaller receipt")
        raw.extend(chunk)
    clean = await run_in_threadpool(sanitize_image_bytes, bytes(raw), 1280, MAX_STORE_BYTES)
    path = f"privateReceipts/{uid}/{case_id}"
    await run_in_threadpool(
        lambda: save_bytes(path, clean, content_type="image/jpeg", owner_uid=uid, case_id=case_id)
    )
    return {"path": path}


@router.delete("/cases/media")
def remove_media(
    path: str = Query(..., min_length=5, max_length=256),
    claims=Depends(access.identity),
):
    kind, groups = parse_media_path(path)
    uid = claims["uid"]
    db = access.db()

    if kind in ("privateAvatar", "privateReceipt"):
        if groups[0] != uid:
            raise HTTPException(403, "Access denied")
    elif kind == "caseFile":
        case_id, file_name = groups
        owner = db.collection("caseOwners").document(case_id).get().to_dict() or {}
        if owner.get("uid") != uid:
            raise HTTPException(403, "Access denied")
        if re.fullmatch(r"(?:original|preview)_[0-4]\.jpg", file_name):
            case_doc = db.collection("cases").document(case_id).get().to_dict() or {}
            if case_doc and case_doc.get("uploadPending") is True:
                raise HTTPException(409, "Uploads still pending")
    elif kind == "published":
        group, _ = groups
        loaded = read_bytes(path)
        meta = loaded[2] if loaded else {}
        if group == "avatars" and meta.get("ownerUid") == uid:
            pass
        else:
            raise HTTPException(403, "Published media cannot be deleted by members")
    else:
        raise HTTPException(403, "Published media cannot be deleted by members")

    delete_path(path)
    return {"deleted": True}
