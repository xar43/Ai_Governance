"""Server acknowledgements for private, resumable report evidence."""
import io
from threading import Lock
import os
from typing import Annotated
from urllib.parse import quote
from urllib.request import Request as StorageRequest, ProxyHandler, build_opener

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.concurrency import run_in_threadpool
from firebase_admin import firestore, storage
from PIL import Image, ImageOps
from pydantic import AfterValidator, BaseModel, Field

if __package__:
    from . import access
else:
    import access

router = APIRouter()

# Avoid competing local transactions waiting for the same Firestore document.
# Firestore still serializes writers across different workers.
_locks = [Lock() for _ in range(128)]


def case_lock(case_id):
    return _locks[hash(case_id) % len(_locks)]
MAX_BYTES = 3 * 1024 * 1024


def unique_slots(values):
    if len(set(values)) != len(values):
        raise ValueError("Duplicate photo slot")
    return values


Slots = Annotated[list[Annotated[int, Field(strict=True, ge=0, le=4)]],
                  Field(max_length=5), AfterValidator(unique_slots)]


class Finish(BaseModel):
    id: str = Field(pattern=r"^[A-Za-z0-9_-]{1,128}$")
    removed: Slots = Field(default_factory=list)


def manifest(slots, eligible):
    return {"slots": slots, "uploaded": [], "eligible": eligible}


def load(owner, uid, tx=None):
    data = owner.get(transaction=tx).to_dict() or {}
    if data.get("uid") != uid or not data.get("delivery"):
        raise HTTPException(403, "Receipt unavailable")
    return data["delivery"]


def status(owner, uid):
    state = load(owner, uid)
    stamp = state.get("syncedAt")
    return {"uploaded": state["uploaded"], "slots": state["slots"],
            "syncedAt": int(stamp.timestamp() * 1000) if stamp else None}


def path(case_id, slot, preview=False):
    prefix = "preview" if preview else "original"
    return f"caseFiles/{case_id}/{prefix}_{slot}.jpg"


def save_image(name, image):
    stream = io.BytesIO()
    image.save(stream, "JPEG", quality=82, optimize=True)
    app = access.firebase()
    if app.project_id == "demo-ai-govern":
        url = "http://127.0.0.1:9199/v0/b/demo-ai-govern.appspot.com/o?name=" + quote(name, safe="")
        req = StorageRequest(url, stream.getvalue(), {"Authorization": "Bearer owner",
                                                     "Content-Type": "image/jpeg"})
        with build_opener(ProxyHandler({})).open(req, timeout=8) as response:
            response.read()
    else:
        bucket = os.getenv("FIREBASE_STORAGE_BUCKET")
        if not bucket:
            raise HTTPException(503, "Storage unavailable")
        storage.bucket(bucket, app=app).blob(name).upload_from_string(
            stream.getvalue(), content_type="image/jpeg", timeout=10)


def attach(case_id, slot, raw, uid):
    with case_lock(case_id):
        return _attach(case_id, slot, raw, uid)


def _attach(case_id, slot, raw, uid):
    store = access.db()
    owner = store.collection("caseOwners").document(case_id)
    state = load(owner, uid)
    if slot in state["uploaded"]:
        return {"slot": slot}
    if slot not in state["slots"] or state.get("syncedAt"):
        raise HTTPException(409, "Photo not expected")
    try:
        with Image.open(io.BytesIO(raw), formats=["JPEG", "PNG", "WEBP"]) as photo:
            if photo.width * photo.height > 12000000:
                raise ValueError()
            photo.thumbnail((1280, 1280))
            pixels = ImageOps.exif_transpose(photo).convert("RGB")
            pixels.info.clear()
    except Exception as exc:
        raise HTTPException(422, "Replace unreadable photo") from exc
    save_image(path(case_id, slot), pixels)
    pixels.thumbnail((240, 240))
    save_image(path(case_id, slot, True), pixels)

    @firestore.transactional
    def acknowledge(tx):
        fresh = load(owner, uid, tx)
        if not fresh.get("syncedAt"):
            tx.update(owner, {"delivery.uploaded": firestore.ArrayUnion([slot])})
        elif slot not in fresh["uploaded"]:
            raise HTTPException(409, "Receipt already complete")

    acknowledge(store.transaction())
    return {"slot": slot}


@router.post("/cases/upload")
async def upload(request: Request, case_id: str, slot: int, claims=Depends(access.identity)):
    if not case_id or "/" in case_id or len(case_id) > 128 or slot not in range(5):
        raise HTTPException(422, "Invalid photo slot")
    raw = bytearray()
    async for chunk in request.stream():
        if len(raw) + len(chunk) > MAX_BYTES:
            raise HTTPException(413, "Choose a smaller image")
        raw.extend(chunk)
    return await run_in_threadpool(attach, case_id, slot, raw, claims["uid"])


@router.post("/cases/finalize")
def finish(payload: Finish, claims=Depends(access.identity)):
    store, uid = access.db(), claims["uid"]
    owner = store.collection("caseOwners").document(payload.id)
    case = store.collection("cases").document(payload.id)

    @firestore.transactional
    def commit(tx):
        state = load(owner, uid, tx)
        if state.get("syncedAt"):
            return
        record = case.get(transaction=tx).to_dict() or {}
        if not record or record.get("isDeleted"):
            raise HTTPException(404, "Report unavailable")
        kept = [s for s in state["slots"] if s not in payload.removed]
        if set(kept) != set(state["uploaded"]) or not set(payload.removed).issubset(state["slots"]):
            raise HTTPException(409, "Pending photos")
        files = [path(payload.id, slot) for slot in kept]
        thumbs = [path(payload.id, slot, True) for slot in kept]
        tx.update(case, {"imageUrls": files + [p for p in record.get("imageUrls", []) if p not in files],
                         "previewPaths": thumbs, "uploadPending": False})
        tx.update(owner, {"delivery.syncedAt": firestore.SERVER_TIMESTAMP, "delivery.slots": kept})
        if state["eligible"]:
            tx.set(store.collection("users").document(uid),
                   {"civicScore": firestore.Increment(10)}, merge=True)

    with case_lock(payload.id):
        commit(store.transaction())
    return status(owner, uid)
