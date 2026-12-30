"""Case-level follow-up, audited staff exceptions and full-period aggregates."""

import re
from datetime import datetime, timezone, timedelta
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from pydantic import BaseModel, Field
from google.cloud.firestore_v1.base_query import FieldFilter

if __package__:
    from . import access, casework as cw, workqueue as w, alerts
else:
    import access, casework as cw, workqueue as w, alerts

router = APIRouter(prefix="/cases")
DAY = timedelta(days=1)


def now():
    return datetime.now(timezone.utc)


def visible(c):
    return (
        c
        and not any(
            c.get(k) for k in ("hidden", "isDeleted", "mergedInto", "uploadPending")
        )
        and c.get("status") not in ("deleted", "removed", "withdrawn")
    )


def active(c):
    return visible(c) and cw.canonical(c.get("status")) in cw.OFFICER


def late(c, t):
    return active(c) and "Overdue" in w.lanes(c, {}, None, t)


def scope(c):
    return (c.get("department"), c.get("jurisdiction"))


def mapped(config, c):
    dept, area = scope(c)
    return (
        config.get("offices", {}).get(dept)
        if access.covered(config, dept, area)
        else None
    )


def supervisor(db, c, tx=None):
    if not all(scope(c)):
        return False
    return any(
        d.to_dict().get("active")
        and d.to_dict().get("supervisorGrant") == d.to_dict().get("grantId")
        and d.to_dict().get("grantId")
        for d in w.scope_query(db.collection("staffAccess"), c).stream(transaction=tx)
    )


def display(data, uid, key):
    return dict(
        key=key,
        **{
            k: data.get(k)
            for k in (
                "reason",
                "destination",
                "level",
                "count",
                "result",
                "state",
                "reference",
                "reply",
                "attemptNote",
            )
        },
        **{
            k: w.millis(data.get(k))
            for k in (
                "created",
                "queued",
                "escalated",
                "teamAck",
                "attempted",
                "ack",
                "next",
                "closed",
                "retryAt",
            )
        },
    )


def current(db, key):
    return db.collection("caseFollowups").document(key)


@router.get("/follow-up")
def history(case_id: str, claims=Depends(access.identity)):
    if not re.fullmatch(cw.ID, case_id):
        raise HTTPException(422, "Check case")
    db = access.db()
    case = db.collection("cases").document(case_id).get().to_dict()
    if not visible(case):
        raise HTTPException(404, "Case unavailable")
    root = current(db, case_id)
    data = root.get().to_dict() or {}
    rows = [
        display(d.to_dict(), claims["uid"], d.id)
        for d in root.collection("rounds")
        .order_by("created", direction="DESCENDING")
        .stream()
    ]
    team = mapped(access.directory(db).get().to_dict() or {}, case)
    return {
        "active": bool(active(case)),
        "overdue": bool(late(case, now())),
        "team": team and team["name"],
        "supervisor": bool(team and supervisor(db, case)),
        "history": rows,
        "requester": data.get("requester") == claims["uid"],
        "joined": bool(
            data
            and root.collection("rounds")
            .document(data["key"])
            .collection("members")
            .document(claims["uid"])
            .get()
            .exists
        ),
        "now": w.millis(now()),
    }


class Request(BaseModel):
    id: str = Field(pattern=cw.ID)
    action: Literal["request", "join", "escalate", "ack", "reply", "attempt"]
    reason: str = Field(default="", max_length=450)
    key: str = Field(default="", max_length=48, pattern=r"^[a-zA-Z0-9_-]*$")


@router.post("/follow-up")
def follow(payload: Request, claims=Depends(access.identity)):
    db = access.db()
    uid = claims["uid"]
    action = payload.action
    if action in ("ack", "reply"):
        access.officer(claims)
    root = current(db, payload.id)
    ref = db.collection("cases").document(payload.id)

    @firestore.transactional
    def save(tx):
        case = ref.get(transaction=tx).to_dict()
        if not visible(case):
            raise HTTPException(404, "Case unavailable")
        data = root.get(transaction=tx).to_dict() or {}
        config = access.directory(db).get(transaction=tx).to_dict() or {}
        office = mapped(config, case)
        t = now()
        opened = data.get("state") == "open"
        if action == "request" and not opened:
            if not active(case):
                raise HTTPException(409, "Case is no longer active")
            if data and (data["key"] != payload.key or data["retryAt"] > t):
                raise HTTPException(409, "Refresh or wait for the next request window")
            if len(payload.reason.strip()) < 5:
                raise HTTPException(422, "Add a reason")
            data = dict(
                key=root.collection("rounds").document().id,
                reason=cw.clean(payload.reason.strip()),
                count=0,
                created=t,
                state="open",
                reference=case.get("reference"),
                department=case.get("department"),
                jurisdiction=case.get("jurisdiction"),
                destination=office["name"] if office else "Manual handoff",
                level="team" if office else "manual",
                queued=t if office else None,
                next=t + DAY,
                retryAt=t + DAY,
                requester=uid,
            )
        elif not opened or (action != "request" and data["key"] != payload.key):
            raise HTTPException(409, "Request changed. Refresh the case.")
        row = root.collection("rounds").document(data["key"])
        member = row.collection("members").document(uid)
        if action in ("request", "join"):
            if member.get(transaction=tx).exists:
                return {"key": data["key"]}
            data["count"] += 1
            tx.create(member, {"at": t})
        elif action == "attempt":
            manual = not office or (
                (late(case, t) or data["next"] <= t) and not supervisor(db, case, tx)
            )
            if (data["level"] != "manual" and not manual) or data["requester"] != uid:
                raise HTTPException(403, "Manual requester only")
            if len(payload.reason.strip()) < 5:
                raise HTTPException(422, "Describe the attempt")
            data.update(
                **(
                    dict(state="closed", closed=t, retryAt=t + DAY)
                    if data["level"] == "manual"
                    else {}
                ),
                attempted=t,
                attemptNote=cw.clean(payload.reason.strip()),
            )
        elif action == "escalate":
            if data["level"] == "supervisor":
                return {"key": data["key"]}
            if not active(case) or not (late(case, t) or data["next"] <= t):
                raise HTTPException(409, "Review is not overdue")
            if not office or not supervisor(db, case, tx):
                raise HTTPException(
                    409, "No mapped supervisor. Use the manual summary."
                )
            data.update(
                level="supervisor",
                destination=office["name"] + " · Supervisor",
                department=case["department"],
                jurisdiction=case["jurisdiction"],
                escalated=t,
                next=t + DAY,
                queued=t,
                teamAck=data.get("ack"),
                ack=None,
            )
        else:
            grant = (
                db.collection("staffAccess").document(uid).get(transaction=tx).to_dict()
                or {}
            )
            owner = (
                db.collection("caseOwners")
                .document(payload.id)
                .get(transaction=tx)
                .to_dict()
                or {}
            )
            if (
                not office
                or scope(claims) != scope(case)
                or scope(data) != scope(case)
                or not w.active(grant, claims)
                or uid in (owner.get("uid"), data["requester"])
                or data["level"] == "manual"
                or (
                    data["level"] == "supervisor"
                    and grant.get("supervisorGrant") != claims["grantId"]
                )
            ):
                raise HTTPException(403, "Outside your queue")
            if action == "ack" and data.get("ack"):
                return {"key": data["key"]}
            data.update(ack=data.get("ack") or t, ackBy=uid, next=t + DAY)
            if action == "reply":
                if len(payload.reason.strip()) < 5:
                    raise HTTPException(422, "Add a public response")
                data.update(
                    reply=cw.clean(payload.reason.strip()),
                    result="Staff reply",
                    closed=t,
                    state="closed",
                    retryAt=t + DAY,
                )
            alerts.enqueue(
                tx,
                db,
                ref.id,
                data["key"] + "-" + action,
                uid,
                "Follow-up acknowledged" if action == "ack" else "Follow-up answered",
                extra=[data["requester"]],
            )
        tx.set(root, data)
        tx.set(row, data)
        return {"key": data["key"]}

    with cw.delivery.case_lock(payload.id):
        result = save(db.transaction())
    if action in ("ack", "reply"):
        alerts.dispatch(db, payload.id, result["key"] + "-" + action)
    return result


@router.get("/requests-queue")
def requests_queue(claims=Depends(access.officer)):
    db = access.db()
    grant = db.collection("staffAccess").document(claims["uid"]).get().to_dict()
    items = []
    for d in w.scope_query(db.collection("caseFollowups"), claims).stream():
        row = d.to_dict()
        if (
            row["state"] != "open"
            or row["level"] == "manual"
            or (
                row["level"] == "supervisor"
                and grant.get("supervisorGrant") != claims["grantId"]
            )
        ):
            continue
        case = db.collection("cases").document(d.id).get().to_dict()
        if visible(case) and scope(case) == scope(row):
            items.append(dict(id=d.id, **display(row, claims["uid"], row["key"])))
    return {"items": sorted(items, key=lambda r: r["next"])}


@router.get("/scorecard")
def scorecard(days: int = 30, claims=Depends(access.identity)):
    if days not in (7, 30, 90, 365):
        raise HTTPException(422, "Choose reporting period")
    db = access.db()
    end = now()
    start = end - timedelta(days=days)
    config = access.directory(db).get().to_dict() or {}
    rows = {}
    unknown = 0
    for doc in (
        db.collection("cases")
        .where(filter=FieldFilter("createdAt", ">=", start))
        .stream()
    ):
        c = doc.to_dict()
        if not visible(c) or c["createdAt"] > end:
            continue
        if not mapped(config, c):
            unknown += 1
            continue
        r = rows.setdefault(
            c["department"], dict(total=0, fixed=0, rejected=0, overdue=0)
        )
        r["total"] += 1
        r["fixed"] += int(
            cw.canonical(c["status"]) == "resolved"
            and bool(c.get("citizenConfirmedAt"))
        )
        r["rejected"] += int(c["status"] == "rejected")
        r["overdue"] += int(bool(late(c, end)))
    return dict(start=w.millis(start), end=w.millis(end), rows=rows, unmapped=unknown)


class SetSupervisor(BaseModel):
    uid: str = Field(pattern=cw.ID)
    grant: str = Field(min_length=1, max_length=160)
    enabled: bool


@router.post("/supervisor")
def designate(payload: SetSupervisor, actor=Depends(access.reviewer)):
    db = access.db()
    ref = db.collection("staffAccess").document(payload.uid)

    @firestore.transactional
    def save(tx):
        staff = ref.get(transaction=tx).to_dict() or {}
        if not staff.get("active") or payload.grant != staff.get("grantId"):
            raise HTTPException(409, "Grant changed")
        tx.update(ref, {"supervisorGrant": payload.grant if payload.enabled else None})
        access.log_action(
            tx,
            db,
            actor,
            payload.uid,
            "supervisor",
            enabled=payload.enabled,
            grant=payload.grant,
        )
        return {"ok": True}

    return save(db.transaction())


@router.get("/exceptions")
def exceptions(
    department: str = "",
    area: str = "",
    export: str = "",
    actor=Depends(access.reviewer),
):
    db = access.db()
    staff = []
    for doc in (
        db.collection("staffAccess")
        .where(filter=FieldFilter("active", "==", True))
        .stream()
    ):
        g = doc.to_dict()
        if not all(scope(g)) or not g.get("grantId"):
            continue
        staff.append(
            dict(
                uid=doc.id,
                grant=g["grantId"],
                department=g["department"],
                area=g["jurisdiction"],
                supervisor=g.get("supervisorGrant") == g["grantId"],
            )
        )
    if not department or not area:
        return {"staff": staff}
    if not any(s["department"] == department and s["area"] == area for s in staff):
        raise HTTPException(403, "Select an active staff scope")
    groups = {
        k: []
        for k in (
            "Unassigned",
            "Transfers",
            "Repeated reopen",
            "Critical",
            "Missing proof",
        )
    }
    if export and export not in groups:
        raise HTTPException(422, "Unknown export")
    f = dict(department=department, jurisdiction=area)
    work = {
        d.id: d.to_dict()
        for d in w.scope_query(db.collection("workAssignments"), f).stream()
    }
    t = now()
    for doc in w.scope_query(db.collection("cases"), f).stream():
        c = doc.to_dict()
        if not visible(c):
            continue
        a = work.get(doc.id, {})
        stage = c.get("status")
        age = max(0, (t - c["createdAt"]).days) if c.get("createdAt") else None
        row = {
            "id": doc.id,
            "reference": c.get("reference"),
            "age": age,
            "stage": stage,
        }
        if active(c):
            if not a.get("uid"):
                groups["Unassigned"].append(row)
            if a.get("to"):
                groups["Transfers"].append(row)
            if str(c.get("priority", "")).lower() == "critical":
                groups["Critical"].append(row)
        if stage in ("resolved", "resolution_submitted") and not (
            c.get("proofVersion") and c.get("resolutionProofUrl")
        ):
            groups["Missing proof"].append(row)
        if c.get("reopenCount", 0) >= 2 or (
            "reopenCount" not in c
            and c.get("version", 0) > 3
            and len(
                list(
                    doc.reference.collection("publishedEvents")
                    .where(filter=FieldFilter("toStatus", "==", "reopened"))
                    .limit(2)
                    .stream()
                )
            )
            >= 2
        ):
            groups["Repeated reopen"].append(row)
    for rows in groups.values():
        rows.sort(key=lambda r: r["age"] or 0, reverse=True)
    if export:
        groups = {export: groups[export]}
    batch = db.batch()
    access.log_action(
        batch,
        db,
        actor,
        department,
        "backlog_export" if export else "backlog_view",
        area=area,
        group=export,
        counts={k: len(v) for k, v in groups.items()},
    )
    batch.commit()
    return {"groups": groups}


# Editable private records are separate from legacy immutable rti_applications.
class Information(BaseModel):
    id: str = Field(pattern=cw.ID)
    version: int = Field(ge=0)
    action: Literal["draft", "attempt", "receipt", "response", "remind"]
    subject: str = Field(default="", max_length=200)
    applicant: str = Field(default="", max_length=150)
    address: str = Field(default="", max_length=500)
    office: str = Field(default="", max_length=160)
    questions: str = Field(default="", max_length=10000)
    note: str = Field(default="", max_length=500)
    reminder: datetime | None = None
    attachment: str = Field(default="", max_length=200)


def requests(db, uid):
    return db.collection("users").document(uid).collection("informationRequests")


@router.get("/information")
def mine(claims=Depends(access.identity)):
    db = access.db()
    items = []
    for doc in (
        requests(db, claims["uid"]).order_by("updated", direction="DESCENDING").stream()
    ):
        data = doc.to_dict()
        data.update(
            id=doc.id,
            remindAt=w.millis(data.get("remindAt")),
            updated=w.millis(data["updated"]),
        )
        items.append(data)
    for doc in (
        db.collection("rti_applications")
        .where(filter=FieldFilter("uid", "==", claims["uid"]))
        .stream()
    ):
        d = doc.to_dict()
        items.append(
            dict(
                legacy=True,
                subject=d.get("subject", "Draft"),
                questions=d.get("description", ""),
                applicant=d.get("applicantName", ""),
                office="",
                stage="draft",
                version=0,
            )
        )
    return {"items": items}


@router.post("/information")
def information(payload: Information, claims=Depends(access.identity)):
    db = access.db()
    ref = requests(db, claims["uid"]).document(payload.id)

    @firestore.transactional
    def save(tx):
        info = ref.get(transaction=tx).to_dict() or {}
        if info.get("version", 0) != payload.version:
            raise HTTPException(409, "Request changed. Refresh My requests.")
        stage = info.get("stage", "draft")
        a = payload.action
        t = now()
        if a == "draft":
            if (
                stage != "draft"
                or len(payload.subject.strip()) < 5
                or len(payload.questions.strip()) < 10
            ):
                raise HTTPException(422, "Check the draft and questions")
            info.update(
                payload.model_dump(
                    include={
                        "applicant",
                        "address",
                        "subject",
                        "office",
                        "questions",
                        "attachment",
                    }
                )
            )
        elif not info or stage == "response":
            raise HTTPException(409, "Record unavailable")
        elif a == "remind":
            date = payload.reminder
            if date and (not date.tzinfo or date <= t):
                raise HTTPException(422, "Choose a future reminder")
            info["remindAt"] = date
        else:
            if len(payload.note.strip()) < 3 or (a == "attempt" and stage == "receipt"):
                raise HTTPException(422, "Review your entry")
            info[a] = payload.note.strip()
            stage = a
            if a == "response":
                info["remindAt"] = None
        info.update(stage=stage, updated=t, version=payload.version + 1)
        info.setdefault("history", []).append(
            {
                "action": a,
                "at": w.millis(t),
                "note": payload.note if a in ("attempt", "receipt", "response") else "",
            }
        )
        tx.set(ref, info)
        return {"version": info["version"], "stage": stage}

    return save(db.transaction())
