"""Durable event fan-out and scheduled user reminders. No external push by default."""

from datetime import datetime, timezone, timedelta
from uuid import uuid5, NAMESPACE_URL
from collections import defaultdict
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from google.api_core.exceptions import AlreadyExists
from google.cloud.firestore_v1.base_query import FieldFilter
from pydantic import BaseModel, Field

if __package__:
    from . import access
else:
    import access

router = APIRouter(prefix="/cases")
STAMP = firestore.SERVER_TIMESTAMP


def key(*parts):
    return uuid5(NAMESPACE_URL, "/".join(map(str, parts))).hex


def enqueue(tx, db, case_id, event, actor, title, extra=(), proof=False):
    tx.create(
        db.collection("caseAlertJobs").document(key(case_id, event)),
        dict(
            case=case_id,
            actor=actor,
            title=title,
            extra=list(extra),
            proof=proof,
            created=STAMP,
        ),
    )


def stage_notice(tx, db, case_id, version, actor, stage, kind, changes, assignee):
    if kind == "note":
        return
    title = {
        "assigned": "Case assigned",
        "resolution_submitted": "Repair proof ready",
        "reopened": "Case reopened",
        "resolved": "Repair confirmed",
        "rejected": "Decision available",
        "withdrawn": "Case withdrawn",
    }.get(stage)
    if kind == "response" and any(
        changes.get(k) for k in ("nextUpdate", "expectedFix")
    ):
        title = "Target date changed"
    if not title:
        title = (
            "Target date changed"
            if any(changes.get(k) for k in ("nextUpdate", "expectedFix"))
            else "Case update available"
        )
    enqueue(
        tx,
        db,
        case_id,
        version,
        actor,
        title,
        [assignee] if assignee and stage == "reopened" else [],
        stage == "resolution_submitted",
    )


def quiet(p, t):
    hour = (t + timedelta(minutes=p.get("offset", 0))).hour
    start, end = p.get("start", 22), p.get("end", 7)
    return start <= hour < end if start <= end else hour >= start or hour < end


class Settings(BaseModel):
    inbox: bool = True
    push: bool = True
    follows: bool = True
    digest: bool = False
    areas: list[str] = Field(default_factory=list, max_length=20)
    start: int = Field(default=22, ge=0, le=23)
    end: int = Field(default=7, ge=0, le=23)
    offset: int = Field(default=0, ge=-720, le=840)


def preferences(db, uid):
    return db.collection("alertSettings").document(uid)


def areas(db):
    return sorted(
        set(
            k.rsplit("|", 1)[0]
            for k in (access.directory(db).get().to_dict() or {}).get("routes", {})
        )
    )


@router.get("/alerts")
def settings(claims=Depends(access.identity)):
    db = access.db()
    return {
        "options": areas(db),
        "settings": Settings(
            **(preferences(db, claims["uid"]).get().to_dict() or {})
        ).model_dump(),
    }


@router.post("/alerts")
def configure(payload: Settings, claims=Depends(access.identity)):
    db = access.db()
    if payload.areas and not set(payload.areas) <= set(areas(db)):
        raise HTTPException(422, "Refresh the ward list")
    preferences(db, claims["uid"]).set(payload.model_dump(), merge=True)
    return {"ok": True}


class Device(BaseModel):
    device: str = Field(pattern=r"^[a-zA-Z0-9_-]{8,128}$")
    token: str = Field(max_length=4096)


@router.post("/push-token")
def refresh(payload: Device, claims=Depends(access.identity)):
    doc = (
        preferences(access.db(), claims["uid"])
        .collection("devices")
        .document(payload.device)
    )
    if payload.token:
        doc.set({"token": payload.token, "updated": STAMP})
    else:
        doc.delete()
    return {"ok": True}


def deliver(
    db,
    uid,
    event,
    title,
    body,
    kind="case",
    case_id=None,
    ref=None,
    t=None,
    push=None,
    following=False,
):
    t = t or datetime.now(timezone.utc)
    settings = preferences(db, uid)
    p = settings.get().to_dict() or {}
    if following and not p.get("follows", True):
        return False
    ident = "event_" + key(event, uid)
    ledger = settings.collection("delivered").document(ident)
    row = dict(
        type=kind,
        title=title,
        body=body,
        actorUid="system",
        actorName="AI Govern",
        isRead=False,
        createdAt=STAMP,
        epochMs=int(t.timestamp() * 1000),
    )
    if case_id:
        row["issueId"] = case_id
    if ref:
        row["reference"] = ref
    batch = db.batch()
    receipt = {"at": STAMP}
    if not p.get("inbox", True) and p.get("push", True):
        receipt["target"] = row
    batch.create(ledger, receipt)
    if p.get("inbox", True):
        batch.create(
            db.collection("users")
            .document(uid)
            .collection("notifications")
            .document(ident),
            row,
        )
    try:
        batch.commit()
    except AlreadyExists:
        return False
    if push and p.get("push", True) and not quiet(p, t):
        for dev in settings.collection("devices").stream():
            push(
                dev.to_dict()["token"],
                {"id": ident, "type": kind, "link": f"aigovern://alert/{ident}"},
            )
    return True


def members(db, keys):
    result = defaultdict(set)
    for d in db.collection_group("followedCases").stream():
        if d.id in keys:
            result[d.id].add(d.reference.parent.parent.id)
    return result


def flush(db, job, followers=None, push=None):
    data = job.get().to_dict()
    if not data:
        return
    case_id = data["case"]
    case = db.collection("cases").document(case_id).get().to_dict() or {}
    if case and not case.get("hidden") and not case.get("isDeleted"):
        owner = (
            db.collection("caseOwners").document(case_id).get().to_dict() or {}
        ).get("uid")
        primary = set(data.get("extra", [])) | {owner}
        subscribers = (
            followers if followers is not None else members(db, {case_id})[case_id]
        )
        for uid in (primary | subscribers) - {data.get("actor"), None, ""}:
            deliver(
                db,
                uid,
                job.id,
                data["title"],
                "Review the latest case activity.",
                kind="proof" if data.get("proof") else "case",
                case_id=case_id,
                ref=case.get("reference"),
                following=uid not in primary,
                push=push,
            )
    job.delete()


def dispatch(db, case_id, event):
    # Called after commit. A failed fan-out remains available to the scheduled sweep.
    try:
        flush(db, db.collection("caseAlertJobs").document(key(case_id, event)))
    except Exception:
        import logging

        logging.exception("Case alert deferred")


def weekly(db, snap, t, push=None):
    p = snap.reference.get().to_dict() or {}
    if not p.get("digest") or not p.get("areas") or quiet(p, t):
        return
    start = p.get("lastDigest") or t - timedelta(days=7)
    if p.get("lastDigest") and t - start < timedelta(days=7):
        return
    counts = defaultdict(lambda: [0, 0, 0])
    for d in (
        db.collection("cases")
        .where(filter=FieldFilter("updatedAt", ">", start))
        .stream()
    ):
        c = d.to_dict()
        area = c.get("jurisdiction")
        if (
            area not in p["areas"]
            or c.get("hidden")
            or c.get("mergedInto")
            or c.get("isDeleted")
            or c.get("uploadPending")
            or c.get("officialsOnly")
            or c.get("visibility") == "officials_only"
        ):
            continue
        if c.get("status") in (
            "withdrawn",
            "duplicate",
            "rejected",
            "removed",
            "deleted",
            "closed",
        ):
            continue
        fixed = c.get("status") == "resolved" and c.get("citizenConfirmedAt")
        counts[area][1 if fixed else 0] += 1
        if c.get("recurrenceReference"):
            counts[area][2] += 1
    if not counts:
        return
    fresh = snap.reference.get().to_dict() or {}
    if not fresh.get("digest") or p["areas"] != fresh.get("areas"):
        return
    body = "\n".join(
        f"{area.replace('|', ' · ')} — {a} unresolved, {b} fixed, {c} recurring"
        for area, (a, b, c) in sorted(counts.items())
    )
    deliver(
        db,
        snap.id,
        key("weekly", t.date()),
        "Weekly ward changes",
        body,
        "digest",
        t=t,
        push=push,
    )
    snap.reference.set({"lastDigest": t}, merge=True)


def review_reminders(db, t, push=None):
    if __package__:
        from . import followup
    else:
        import followup
    for d in (
        db.collection("caseFollowups")
        .where(filter=FieldFilter("state", "==", "open"))
        .stream()
    ):
        request = d.to_dict()
        if request["next"] > t or request["level"] == "manual":
            continue
        case = db.collection("cases").document(d.id).get().to_dict()
        if not followup.active(case) or followup.scope(case) != followup.scope(request):
            continue
        for staff in followup.w.scope_query(
            db.collection("staffAccess"), request
        ).stream():
            g = staff.to_dict()
            if (
                not g.get("active")
                or not g.get("grantId")
                or staff.id == request["requester"]
            ):
                continue
            if (
                request["level"] == "supervisor"
                and g.get("supervisorGrant") != g["grantId"]
            ):
                continue
            deliver(
                db,
                staff.id,
                key(d.id, request["key"], request["next"]),
                "Follow-up review due",
                "Check Update requests on your dashboard.",
                case_id=d.id,
                ref=case.get("reference"),
                t=t,
                push=push,
            )


def sweep(db, t=None, push=None):
    if __package__:
        from . import followup
    else:
        import followup
    t = t or datetime.now(timezone.utc)
    review_reminders(db, t, push)
    jobs = list(db.collection("caseAlertJobs").stream())
    due = {}
    for doc in db.collection("cases").stream():
        c = doc.to_dict()
        if followup.late(c, t):
            due[doc.id] = c
    watchers = members(db, set(due) | {d.to_dict()["case"] for d in jobs})
    for job in jobs:
        flush(db, job.reference, watchers[job.to_dict()["case"]], push)
    for cid, c in due.items():
        owner = (db.collection("caseOwners").document(cid).get().to_dict() or {}).get(
            "uid"
        )
        for uid in (watchers[cid] | {owner}) - {None, ""}:
            deliver(
                db,
                uid,
                key(
                    cid,
                    "unanswered",
                    c.get("nextUpdate"),
                    c.get("expectedFix"),
                    c.get("responseTargetHours"),
                ),
                "Update overdue",
                "Request an update or review your follow-up options.",
                case_id=cid,
                ref=c.get("reference"),
                t=t,
                following=uid != owner,
                push=push,
            )
    for doc in (
        db.collection_group("informationRequests")
        .where(filter=FieldFilter("remindAt", "<=", t))
        .stream()
    ):
        info = doc.to_dict()
        if info.get("remindAt") and info.get("stage") != "response":
            deliver(
                db,
                doc.reference.parent.parent.id,
                key("reminder", doc.id, info["remindAt"]),
                "Review your information request",
                "Open My requests to check for a response.",
                "request",
                t=t,
                push=push,
            )
    for p in (
        db.collection("alertSettings")
        .where(filter=FieldFilter("digest", "==", True))
        .stream()
    ):
        weekly(db, p, t, push)


@router.get("/alert-target")
def push_target(alert: str, claims=Depends(access.identity)):
    if not alert.startswith("event_") or "/" in alert:
        raise HTTPException(404, "Unavailable")
    record = (
        preferences(access.db(), claims["uid"])
        .collection("delivered")
        .document(alert)
        .get()
        .to_dict()
        or {}
    )
    row = record.get("target")
    if not row or datetime.now(timezone.utc) - record["at"] > timedelta(days=30):
        raise HTTPException(404, "Unavailable")
    return {k: row.get(k) for k in ("title", "body", "issueId", "type", "epochMs")}


@router.get("/alert-peer")
def peer(alert: str, claims=Depends(access.identity)):
    db = access.db()
    uid = claims["uid"]
    users = db.collection("users")
    if not alert or "/" in alert:
        raise HTTPException(422, "Invalid item")
    row = (
        users.document(uid).collection("notifications").document(alert).get().to_dict()
        or {}
    )
    other = row.get("actorUid")
    if (
        row.get("type") not in ("message", "dm", "follow")
        or not other
        or "/" in other
        or other == uid
    ):
        raise HTTPException(404, "Unavailable")
    for a, b in ((uid, other), (other, uid)):
        privacy = (
            users.document(a)
            .collection("private")
            .document("moderation")
            .get()
            .to_dict()
            or {}
        )
        if b in privacy.get("blockedUids", []):
            raise HTTPException(404, "Unavailable")
    profile = users.document(other).get().to_dict()
    if not profile or profile.get("isDeleted") or profile.get("disabled"):
        raise HTTPException(404, "Unavailable")
    if row["type"] != "follow":
        pair = sorted([uid, other])
        thread = (
            db.collection("dm_threads").document("dm_" + "_".join(pair)).get().to_dict()
            or {}
        )
        if sorted(thread.get("participantIds", [])) != pair or thread.get("isDeleted"):
            raise HTTPException(404, "Unavailable")
    return {"id": other, "name": profile.get("name") or "Citizen"}


if __name__ == "__main__":
    sweep(access.db())
