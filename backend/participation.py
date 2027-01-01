"""Case participation. Identity, exact pins and original media stay server-side."""

import base64
import html
import io
import math
import re
import uuid
from datetime import datetime, timezone
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse
from firebase_admin import firestore
from google.cloud.firestore_v1.base_query import FieldFilter
from pydantic import BaseModel, Field
from PIL import Image, ImageOps

if __package__:
    from . import access, casework as cw, delivery, workqueue
else:
    import access, casework as cw, delivery, workqueue

router = APIRouter()
STAMP = firestore.SERVER_TIMESTAMP
ACTIVE = set(cw.OFFICER) | {"resolution_submitted", "pending"}
CLOSED = {"resolved", "closed"}
CATEGORIES = {
    "Roads",
    "Roads & Infrastructure",
    "Water Supply",
    "Sanitation",
    "Parks & Recreation",
    "Street Lighting",
    "Other",
}
STAGES = ACTIVE | CLOSED | {"duplicate", "rejected", "withdrawn"}
MASK = {
    "title": "Civic report",
    "description": "Details withheld",
    "location": "Approximate area",
    "reporterName": "Citizen",
    "reporterHandle": "@citizen",
    "reporterAvatar": "",
    "reporterId": "anonymous",
    "isAnonymous": True,
    "publishedImagePaths": [],
}


def available(case):
    return bool(
        case
        and not case.get("isDeleted")
        and not case.get("hidden")
        and case.get("status") in STAGES
        and case.get("status") != "withdrawn"
    )


def public_visible(case):
    return bool(
        available(case)
        and not case.get("officialsOnly")
        and case.get("visibility") != "officials_only"
    )


def ms(value):
    return workqueue.millis(value)


def owner(db, key, tx=None):
    return (
        db.collection("caseOwners").document(key).get(transaction=tx).to_dict() or {}
    ).get("uid")


def private_vote(db, uid, key):
    return (
        db.collection("users").document(uid).collection("supportedCases").document(key)
    )


class Support(BaseModel):
    id: str = Field(pattern=cw.ID)
    enabled: bool = True


@router.post("/cases/support")
def support(payload: Support, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ref = db.collection("cases").document(payload.id)

    @firestore.transactional
    def save(tx):
        case = ref.get(transaction=tx).to_dict()
        if not public_visible(case) or case.get("mergedInto"):
            raise HTTPException(404, "Report unavailable or moved")
        if owner(db, ref.id, tx) == uid:
            raise HTTPException(403, "Open your own report to update it")
        legacy_upvoters = [
            str(u).strip()
            for u in (case.get("upvotedBy") or [])
            if isinstance(u, str) and str(u).strip()
        ]
        ids = [ref.id, *case.get("mergedIds", [])]
        voted = [
            key for key in ids if private_vote(db, uid, key).get(transaction=tx).exists
        ]
        has_legacy_vote = not voted and uid in legacy_upvoters
        count = max(int(case.get("upvotes", 0)), len(legacy_upvoters))
        if (bool(voted) or has_legacy_vote) == payload.enabled:
            if legacy_upvoters:
                tx.update(ref, {"upvotes": count, "upvotedBy": firestore.DELETE_FIELD})
            return {
                "supported": bool(voted) or has_legacy_vote,
                "count": count,
                "changed": False,
                "reference": case.get("reference"),
            }
        if payload.enabled:
            tx.create(private_vote(db, uid, ref.id), {"createdAt": STAMP})
            tx.create(ref.collection("supporters").document(uid), {"createdAt": STAMP})
            count += 1
        else:
            for key in voted:
                source = db.collection("cases").document(key)
                tx.delete(private_vote(db, uid, key))
                tx.delete(source.collection("supporters").document(uid))
                if key != ref.id:
                    tx.update(source, {"upvotes": firestore.Increment(-1)})
            count = max(0, count - 1)
        tx.update(ref, {"upvotes": count, "upvotedBy": firestore.DELETE_FIELD})
        reporter = case.get("reporterId")
        if reporter and reporter != "anonymous" and not case.get("isAnonymous"):
            person = db.collection("users").document(reporter)
            tx.set(
                person,
                {"civicScore": firestore.Increment(2 if payload.enabled else -2)},
                merge=True,
            )
            notice = person.collection("notifications").document(
                "upvote_" + uuid.uuid5(uuid.NAMESPACE_URL, ref.id + "/" + uid).hex
            )
            if payload.enabled:
                tx.set(
                    notice,
                    {
                        "actorUid": "system",
                        "actorName": "Resident",
                        "title": "New support",
                        "body": "A resident supported your report.",
                        "issueId": ref.id,
                        "type": "upvote",
                        "isRead": False,
                        "createdAt": STAMP,
                        "epochMs": ms(datetime.now(timezone.utc)),
                    },
                )
            else:
                tx.delete(notice)
        return {
            "supported": payload.enabled,
            "count": count,
            "changed": True,
            "reference": case.get("reference"),
        }

    with delivery.case_lock(ref.id):
        return save(db.transaction())


class Nearby(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    category: str = Field(max_length=80)
    title: str = Field(max_length=200)


def distance(a, b, c, d):
    lat = math.radians(c - a)
    lon = math.radians(d - b)
    x = (
        math.sin(lat / 2) ** 2
        + math.cos(math.radians(a)) * math.cos(math.radians(c)) * math.sin(lon / 2) ** 2
    )
    return 12742000 * math.asin(min(1, math.sqrt(x)))


def words(text):
    return {s for s in re.findall(r"[\w\u0900-\u097F]+", text.lower()) if len(s) > 2}


def public_title(case):
    category = case.get("category")
    return (category if category in CATEGORIES else "Other") + " report"


@router.post("/cases/nearby")
def nearby(payload: Nearby, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    cells = cw.neighbor_cells(payload.latitude, payload.longitude)
    query = db.collection("caseDetails").where(filter=FieldFilter("cell", "in", cells))
    ranked = []
    for detail in query.select(
        ["latitude", "longitude", "title", "correctedTitle"]
    ).stream():
        raw = detail.to_dict()
        metres = distance(
            payload.latitude, payload.longitude, raw["latitude"], raw["longitude"]
        )
        if metres > 200:
            continue
        case = db.collection("cases").document(detail.id).get().to_dict()
        if (
            not public_visible(case)
            or case.get("mergedInto")
            or case["status"] not in ACTIVE | CLOSED
        ):
            continue
        past = case["status"] in CLOSED
        if past and not case.get("citizenConfirmedAt"):
            continue
        same = case.get("category") == payload.category
        a, b = (
            words(payload.title),
            words(raw.get("correctedTitle") or raw.get("title", "")),
        )
        similarity = len(a & b) / max(1, len(a | b))
        if not same and similarity < 0.45:
            continue
        score = (1 - metres / 200) * 0.45 + 0.35 * similarity + 0.20 * same
        if score < 0.30 and not (same and metres < 60):
            continue
        image = (
            None
            if case.get("restricted")
            else next(
                (
                    p
                    for p in case.get("publishedImagePaths", [])
                    if re.fullmatch(r"published/cases/thumb_[\w.-]+", p)
                ),
                None,
            )
        )
        ranked.append(
            (
                score,
                {
                    "id": detail.id,
                    "title": case.get("title") or public_title(case),
                    "category": case.get("category"),
                    "status": case["status"],
                    "within": max(25, math.ceil(metres / 25) * 25),
                    "same": same,
                    "reference": case.get("reference"),
                    "image": image,
                    "createdAt": ms(case.get("createdAt")),
                    "past": past,
                    "owned": owner(db, detail.id) == uid,
                    "supported": any(
                        private_vote(db, uid, k).get().exists
                        for k in [detail.id, *case.get("mergedIds", [])]
                    ),
                },
            )
        )
    ranked.sort(key=lambda p: (p[1]["past"], -p[0]))
    return {"matches": [item for _, item in ranked]}


class Voice(BaseModel):
    id: str = Field(pattern=cw.ID)
    entry: str = Field(pattern=r"^[0-9a-f-]{32,36}$")
    kind: Literal["witness", "affected", "unresolved"]
    note: str = Field(max_length=800)
    observed: datetime
    photo: str | None = Field(default=None, max_length=4200000)


def notice_ticket(ref, uid, kind, reason, **extra):
    return {
        "issueId": ref.id,
        "reporterUid": uid,
        "kind": kind,
        "reason": reason,
        "state": "open",
        "createdAt": STAMP,
        "updatedAt": STAMP,
        **extra,
    }


def ticket_id():
    return "REV-" + uuid.uuid4().hex[:16].upper()


@router.post("/cases/voice")
def voice(payload: Voice, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ref = db.collection("cases").document(payload.id)
    event = ref.collection("observations").document(payload.entry)
    member = ref.collection("affected").document(uid)
    if not payload.observed.tzinfo or payload.observed > datetime.now(timezone.utc):
        raise HTTPException(422, "Choose a past observation")
    if not payload.note.strip() and not payload.photo and payload.kind == "witness":
        raise HTTPException(422, "Add an observation or a photo")
    if not available(ref.get().to_dict()):
        raise HTTPException(404, "Report unavailable")
    path = None
    if payload.photo and not event.get().exists:
        try:
            with Image.open(
                io.BytesIO(base64.b64decode(payload.photo, validate=True)),
                formats=["JPEG", "PNG", "WEBP"],
            ) as image:
                if image.width * image.height > 12000000:
                    raise ValueError()
                image.thumbnail((1000, 1000))
                pixels = ImageOps.exif_transpose(image).convert("RGB")
                pixels.info.clear()
        except Exception as exc:
            raise HTTPException(422, "Choose a readable image") from exc
        path = f"residentEvidence/{ref.id}/{uuid.uuid4().hex}.jpg"
        delivery.save_image(path, pixels)

    @firestore.transactional
    def save(tx):
        case = ref.get(transaction=tx).to_dict()
        old = event.get(transaction=tx).to_dict()
        if old:
            if old["uid"] != uid:
                raise HTTPException(409, "Observation unavailable")
            return {"entry": event.id, "saved": True}
        if (
            not public_visible(case)
            or case.get("mergedInto")
            or case["status"] not in ACTIVE
        ):
            raise HTTPException(409, "This report is no longer active")
        patch = {"observationCount": firestore.Increment(1), "lastObservedAt": STAMP}
        if payload.kind != "witness":
            if not member.get(transaction=tx).exists:
                patch["affectedCount"] = firestore.Increment(1)
            tx.set(member, {"lastObserved": payload.observed, "updatedAt": STAMP})
        tx.create(
            event,
            {
                "uid": uid,
                "kind": payload.kind,
                "note": cw.clean(payload.note.strip()),
                "observed": payload.observed,
                "added": STAMP,
                "photo": path,
                "approved": False,
            },
        )
        tx.update(ref, patch)
        if path:
            tx.create(
                db.collection("issue_reports").document(ticket_id()),
                notice_ticket(
                    ref, uid, "photo", "Review resident photo", entry=event.id
                ),
            )
        return {"entry": event.id, "saved": True}

    with delivery.case_lock(ref.id):
        return save(db.transaction())


@router.get("/cases/observations")
def observations(case_id: str, claims=Depends(access.identity)):
    if not re.fullmatch(cw.ID, case_id):
        raise HTTPException(404)
    db = access.db()
    case = db.collection("cases").document(case_id).get().to_dict()
    if not available(case):
        raise HTTPException(404, "Report unavailable")
    rows = []
    for key in [case_id, *case.get("mergedIds", [])]:
        ref = db.collection("cases").document(key)
        source = ref.get().to_dict() if key != case_id else case
        if not available(source):
            continue
        for doc in (
            ref.collection("observations")
            .order_by("added", direction="DESCENDING")
            .stream()
        ):
            item = doc.to_dict()
            if item.get("hidden"):
                continue
            rows.append(
                {
                    "id": doc.id,
                    "caseId": key,
                    "from": source.get("reference"),
                    "kind": item["kind"],
                    "mine": item["uid"] == claims["uid"],
                    "note": item["note"],
                    "observed": ms(item["observed"]),
                    "added": ms(item["added"]),
                    "photo": bool(item.get("photo")),
                    "approved": bool(item.get("approved")),
                }
            )
    return {
        "items": sorted(rows, key=lambda x: x["added"], reverse=True),
        "affected": case.get("affectedCount", 0),
    }


@router.get("/cases/resident-photo")
def resident_photo(case_id: str, entry: str, claims=Depends(access.identity)):
    if not all(re.fullmatch(cw.ID, value) for value in (case_id, entry)):
        raise HTTPException(404)
    ref = access.db().collection("cases").document(case_id)
    case = ref.get().to_dict()
    row = ref.collection("observations").document(entry).get().to_dict() or {}
    if (
        not row.get("photo")
        or not available(case)
        or case.get("restricted")
        or row.get("hidden")
    ):
        raise HTTPException(404, "Photo unavailable")
    if not row.get("approved") and row["uid"] != claims["uid"]:
        access.require_reviewer(claims)
    return {"bytes": base64.b64encode(cw.read_photo(row["photo"])).decode()}


class Share(BaseModel):
    id: str = Field(pattern=cw.ID)
    result: Literal["success", "dismissed", "unavailable"]


@router.post("/cases/share")
def record_share(payload: Share, claims=Depends(access.identity)):
    db = access.db()
    ref = db.collection("cases").document(payload.id)
    if not public_visible(ref.get().to_dict()):
        raise HTTPException(404, "Case unavailable")
    if payload.result == "success":
        ref.update({"shares": firestore.Increment(1)})
    db.collection("shareMetrics").document(ref.id).set(
        {payload.result: firestore.Increment(1)}, merge=True
    )
    return {"ok": True}


class RequestReview(BaseModel):
    id: str = Field(pattern=cw.ID)
    kind: Literal[
        "report", "privacy", "correction", "appeal", "merge", "comment", "observation"
    ]
    reason: str = Field(min_length=5, max_length=800)
    entry: str | None = Field(default=None, pattern=cw.ID)
    master: str | None = Field(default=None, pattern=cw.REF)
    previous: str | None = Field(default=None, pattern=cw.ID)


@router.post("/cases/request-review")
def request_review(payload: RequestReview, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ref = db.collection("cases").document(payload.id)
    case = ref.get().to_dict()
    if not case or case.get("isDeleted") or len(payload.reason.strip()) < 5:
        raise HTTPException(422, "Check the case and reason")
    if payload.kind == "correction" and owner(db, ref.id) != uid:
        raise HTTPException(403, "Only the reporter can request corrections")
    if payload.kind == "appeal":
        prior = (
            db.collection("issue_reports")
            .document(payload.previous or "none")
            .get()
            .to_dict()
            or {}
        )
        if prior.get("issueId") != ref.id or uid not in (
            prior.get("reporterUid"),
            prior.get("author"),
        ):
            raise HTTPException(403, "Decision unavailable")
        if prior.get("state") == "open":
            raise HTTPException(422, "Wait for a decision")
    if payload.kind == "merge" and not payload.master:
        raise HTTPException(422, "Provide a master reference")
    if payload.kind in ("comment", "observation") and not payload.entry:
        raise HTTPException(422, "Select a contribution")
    ident = ticket_id()
    ticket = notice_ticket(
        ref,
        uid,
        payload.kind,
        payload.reason.strip(),
        entry=payload.entry,
        master=payload.master,
        previous=payload.previous,
    )
    if payload.kind == "appeal":
        ticket.update(
            subject=prior.get("subject", prior.get("kind")),
            entry=prior.get("entry"),
            master=prior.get("master"),
        )
    batch = db.batch()
    batch.create(db.collection("issue_reports").document(ident), ticket)
    if payload.kind == "privacy":
        batch.update(
            ref, {"restricted": True, "pendingPrivacy": firestore.Increment(1)}
        )
    batch.commit()
    return {"ticket": ident}


def tickets(db, uid=None):
    queue = db.collection("issue_reports")
    if uid:
        items = {
            d.id: d
            for role in ("reporterUid", "author")
            for d in queue.where(filter=FieldFilter(role, "==", uid)).stream()
        }
    else:
        items = {d.id: d for d in queue.stream()}
    result = []
    for key, doc in items.items():
        row = doc.to_dict()
        source = db.collection("cases").document(row["issueId"])
        case = source.get().to_dict() or {}
        data = {
            k: row.get(k)
            for k in (
                "kind",
                "state",
                "master",
                "subject",
                "previous",
                "decision",
                "explanation",
            )
        }
        data.update(
            ticket=key,
            id=source.id,
            reference=case.get("reference"),
            at=ms(row.get("updatedAt")) or 0,
        )
        if not uid or row.get("reporterUid") == uid:
            data.update(reason=row.get("reason"))
        if not uid:
            data.update(
                entry=row.get("entry"),
                preview=case.get("title"),
                description=case.get("description"),
            )
            if row.get("entry"):
                group = (
                    "comments"
                    if (row.get("subject") or row["kind"]) == "comment"
                    else "observations"
                )
                body = (
                    source.collection(group).document(row["entry"]).get().to_dict()
                    or {}
                )
                data.update(
                    preview=body.get("text") or body.get("note"),
                    description="",
                    photo=bool(body.get("photo")),
                )
        result.append(data)
    return {"items": sorted(result, key=lambda x: (x["state"] != "open", -x["at"]))}


@router.get("/cases/reviews")
def my_requests(claims=Depends(access.identity)):
    return tickets(access.db(), claims["uid"])


@router.get("/cases/moderation")
def reviewer_queue(actor=Depends(access.reviewer)):
    return tickets(access.db())


class Decision(BaseModel):
    ticket: str = Field(pattern=cw.ID)
    action: Literal[
        "hide", "restore", "redact", "dismiss", "approve", "merge", "split", "correct"
    ]
    reason: str = Field(min_length=5, max_length=500)
    replacement: str = Field(default="", max_length=180)
    master: str | None = Field(default=None, pattern=cw.REF)


def merge(tx, db, source, case, master_ref, split, reason, actor):
    if not master_ref or not re.fullmatch(cw.REF, master_ref):
        raise HTTPException(422, "Choose a valid master")
    match = (
        db.collection("caseReferences")
        .document(master_ref)
        .get(transaction=tx)
        .to_dict()
        or {}
    )
    if not match.get("caseId"):
        raise HTTPException(404, "Master unavailable")
    root = db.collection("cases").document(match["caseId"])
    base = root.get(transaction=tx).to_dict() or {}
    if (
        source.id == root.id
        or (not split and not available(base))
        or base.get("mergedInto")
        or case.get("mergedIds")
        or case.get("upvotedBy")
        or base.get("upvotedBy")
    ):
        raise HTTPException(422, "Check source and master")
    children = list(base.get("mergedIds", []))
    if split:
        if case.get("mergedInto") != root.id or source.id not in children:
            raise HTTPException(409, "This merge is no longer active")
        children.remove(source.id)
        stage = case.get("preMergeStatus", "submitted")
    else:
        if (
            case.get("mergedInto")
            or not available(case)
            or case.get("status") not in cw.OFFICER
            or base.get("status") not in ACTIVE
            or case.get("uploadPending")
        ):
            raise HTTPException(409, "Both cases must be active and uploads complete")
        children.append(source.id)
        stage = "duplicate"
    # Keep original memberships and evidence in place. Only the displayed union changes.
    supporters = set()
    for key in [root.id, *children]:
        supporters.update(
            d.id
            for d in db.collection("cases")
            .document(key)
            .collection("supporters")
            .select([])
            .stream(transaction=tx)
        )
    version = case.get("version", 0) + 1
    tx.update(root, {"mergedIds": children, "upvotes": len(supporters)})
    tx.update(
        source,
        {
            "status": stage,
            "mergedInto": None if split else root.id,
            "preMergeStatus": None if split else case["status"],
            "linkedReference": None if split else master_ref,
            "decisionSource": "reviewer",
            "version": version,
            "updatedAt": STAMP,
            "lastActionAt": STAMP,
            "lastActionKind": "split" if split else "merge",
        },
    )
    cw.append_event(
        tx,
        source,
        version,
        "reviewer",
        case["status"],
        stage,
        actor,
        reason,
        kind="split" if split else "merge",
        linkedReference=master_ref,
    )
    tx.create(
        db.collection("mergeHistory").document(),
        {
            "source": case["reference"],
            "master": master_ref,
            "evidenceSource": source.id,
            "action": "split" if split else "merge",
            "reason": reason,
            "at": STAMP,
            "actor": actor,
        },
    )


@router.post("/cases/moderate")
def moderate(payload: Decision, actor=Depends(access.reviewer)):
    db = access.db()
    ticket = db.collection("issue_reports").document(payload.ticket)
    action = payload.action
    if len(payload.reason.strip()) < 5:
        raise HTTPException(422, "Give a decision reason")

    @firestore.transactional
    def decide(tx):
        row = ticket.get(transaction=tx).to_dict() or {}
        if not row:
            raise HTTPException(404, "Unknown ticket")
        if row.get("state") == "decided" and not (
            (row.get("decision") == "merge" and action == "split")
            or (
                row.get("decision") in ("hide", "redact", "correct")
                and action == "restore"
            )
        ):
            raise HTTPException(409, "Already decided. Refresh the review queue.")
        ref = db.collection("cases").document(row["issueId"])
        case = ref.get(transaction=tx).to_dict()
        if not case:
            raise HTTPException(404, "Case unavailable")
        author = owner(db, ref.id, tx)
        kind = row.get("subject") or row.get("kind", "report")
        master = payload.master or row.get("master")
        if action in ("merge", "split"):
            if kind != "merge":
                raise HTTPException(422, "A merge proposal is required")
            merge(tx, db, ref, case, master, action == "split", payload.reason, actor)
        elif kind in ("photo", "observation", "comment"):
            comment = kind == "comment"
            item = ref.collection("comments" if comment else "observations").document(
                row["entry"]
            )
            body = item.get(transaction=tx).to_dict()
            if not body:
                raise HTTPException(404, "Contribution unavailable")
            author = body.get("userId" if comment else "uid")
            key = "text" if comment else "note"
            archive = item.collection("moderation").document("original")
            backup = archive.get(transaction=tx).to_dict() or {}
            if action == "approve" and body.get("photo") and not body.get("hidden"):
                tx.update(item, {"approved": True, "hidden": False})
            elif action in ("hide", "redact"):
                if not backup:
                    tx.set(
                        archive,
                        {
                            key: body[key],
                            **(
                                {}
                                if comment
                                else {"approved": body.get("approved", False)}
                            ),
                        },
                    )
                tx.update(
                    item,
                    {
                        key: "[Content withheld]",
                        "hidden": True,
                        **({} if comment else {"approved": False}),
                    },
                )
            elif action == "restore" and backup:
                tx.update(item, {**backup, "hidden": False})
                tx.delete(archive)
            elif action != "dismiss":
                raise HTTPException(422, "Choose a contribution decision")
        elif action in ("hide", "redact", "restore", "correct", "dismiss"):
            archive = db.collection("moderationArchive").document(ref.id)
            old = archive.get(transaction=tx).to_dict() or {}
            if case["status"] == "withdrawn" and action != "dismiss":
                raise HTTPException(409, "Withdrawal is preserved")
            pending = case.get("pendingPrivacy", 0)
            if row.get("kind") == "privacy" and row.get("state") == "open":
                pending = max(0, pending - 1)
                tx.update(ref, {"pendingPrivacy": pending})
            if action in ("hide", "redact", "correct"):
                if not old:
                    tx.set(archive, {k: case.get(k) for k in MASK if k in case})
                changes = dict(
                    MASK, hidden=action == "hide", masked=True, restricted=True
                )
                if action == "correct":
                    if kind != "correction" or len(payload.replacement.strip()) < 3:
                        raise HTTPException(422, "Review the corrected title")
                    changes = {
                        "title": cw.clean(payload.replacement.strip()),
                        "description": "Corrected by review",
                    }
                    changed_detail = db.collection("caseDetails").document(ref.id)
                    tx.set(
                        changed_detail, {"correctedTitle": changes["title"]}, merge=True
                    )
                tx.update(ref, changes)
            elif action == "restore":
                tx.update(
                    ref,
                    {
                        **old,
                        "hidden": False,
                        "masked": False,
                        "restricted": pending > 0,
                    },
                )
                tx.delete(archive)
                if kind == "correction":
                    tx.set(
                        db.collection("caseDetails").document(ref.id),
                        {"correctedTitle": firestore.DELETE_FIELD},
                        merge=True,
                    )
            elif (
                kind == "privacy"
                and not case.get("hidden")
                and not case.get("masked")
                and case.get("status") != "withdrawn"
            ):
                tx.update(ref, {"restricted": pending > 0})
        else:
            raise HTTPException(422, "Invalid decision")
        explanation = cw.clean(payload.reason.strip())
        tx.update(
            ticket,
            {
                "state": "decided",
                "author": author,
                "decision": action,
                "master": master,
                "explanation": explanation,
                "updatedAt": STAMP,
            },
        )
        tx.create(
            ticket.collection("history").document(),
            {"action": action, "reason": explanation, "actor": actor, "at": STAMP},
        )
        for target in {author, row.get("reporterUid")}:
            if target:
                workqueue.notify(
                    tx, db, target, ref, f"Review {payload.ticket} · {action}"
                )
        return {"result": action}

    return decide(db.transaction())


def projection(case):
    stage = case.get("status")
    if stage not in STAGES or (
        stage == "resolved" and not case.get("citizenConfirmedAt")
    ):
        stage = "pending"
    if stage == "withdrawn":
        return {"title": "Withdrawn report", "stage": stage}
    lat, lon = case.get("latitude"), case.get("longitude")
    area = "Area withheld"
    if isinstance(lat, (int, float)) and isinstance(lon, (int, float)):
        area = f"Approximate area · {lat:.1f}°, {lon:.1f}°"
    return {
        "title": public_title(case),
        "stage": stage,
        "area": area,
        "support": int(case.get("upvotes", 0)),
        "created": ms(case.get("createdAt")),
    }


@router.get("/case/{reference}", response_class=HTMLResponse)
def share_page(reference: str, request: Request):
    access.limit(
        ("shared", request.client.host if request.client else "local"), 100, 60
    )
    if not re.fullmatch(cw.REF, reference):
        raise HTTPException(404, "Reference unavailable")
    db = access.db()
    key = cw.lookup_reference(db, reference)
    ref = db.collection("cases").document(key)
    case = ref.get().to_dict() or {}
    if case.get("mergedInto"):
        ref = db.collection("cases").document(case["mergedInto"])
        case = ref.get().to_dict() or {}
        reference = case.get("reference", "")
    if (
        not re.fullmatch(cw.REF, reference)
        or case.get("hidden")
        or case.get("isDeleted")
        or case.get("officialsOnly")
        or case.get("visibility") == "officials_only"
        or case.get("status") not in STAGES
    ):
        raise HTTPException(404, "Reference unavailable")
    data = projection(case)
    body = ""
    if data["stage"] != "withdrawn":
        age = "Date unavailable"
        if data["created"]:
            days = max(
                0, (ms(datetime.now(timezone.utc)) - data["created"]) // 86400000
            )
            age = f"Reported {days} days ago" if days else "Reported today"
        body = f"<p>{data['area']} · {age}</p><p>{data['support']} supporters</p><h2>Case history</h2>"
        for doc in (
            ref.collection("publishedEvents")
            .order_by("version", direction="DESCENDING")
            .limit(20)
            .stream()
        ):
            item = doc.to_dict()
            stage = item.get("toStatus")
            if (
                item.get("kind") not in ("reported", "status", "merge", "split")
                or stage not in STAGES
                or not ms(item.get("timestamp"))
                or (stage == "resolved" and not case.get("citizenConfirmedAt"))
            ):
                continue
            body += f"<p>{item['timestamp']:%d %b %Y} · {stage.replace('_', ' ').title()}</p>"
        body += f'<p><a href="aigovern://case/{reference}?action=support">Open to support</a></p>'
    page = f"""<!doctype html><html lang="en"><meta name="viewport" content="width=device-width, initial-scale=1">
    <title>AI Govern · {reference}</title><style>body{{font:17px/1.6 system-ui;color:#14352f;background:#f5f7f3}}
    main{{max-width:36rem;padding:2rem;margin:6vh auto;background:white;border-radius:18px}}a{{color:#006854}}
    h1,h2{{line-height:1.25}}small{{letter-spacing:.1em}}</style><main><small>AI GOVERN · {reference}</small>
    <h1>{html.escape(data["title"])}</h1><strong>{data["stage"].replace("_", " ").title()}</strong>{body}
    <a href="aigovern://case/{reference}?action=view">View in AI Govern</a>
    <p>Sign in to participate. This page is read-only.</p></main></html>"""
    return HTMLResponse(
        page,
        headers={
            "Cache-Control": "no-store",
            "Referrer-Policy": "no-referrer",
            "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'",
        },
    )
