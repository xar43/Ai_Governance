"""Department inbox, officer handoffs and citizen review follow-up."""
from datetime import datetime, timedelta, timezone
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from google.cloud.firestore_v1.base_query import FieldFilter
from pydantic import BaseModel, Field

if __package__:
    from . import access, delivery, casework as cw
else:
    import access, delivery, casework as cw

router = APIRouter()
LANES = ("All", "Unassigned", "Mine", "Incoming", "Due soon", "Overdue",
         "Awaiting citizen", "Disputed", "Human review", "Confirmed")
SOON = timedelta(hours=24)
REVIEW = timedelta(hours=72)
STAMP = firestore.SERVER_TIMESTAMP


def active(grant, claims):
    return grant.get("active") is True and all(
        claims.get(k) and grant.get(k) == claims[k] for k in ("grantId", "department", "jurisdiction"))


def lanes(case, work, uid, now):
    stage = cw.canonical(case.get("status"))
    tags = ["All"]
    if work.get("to") == uid:
        tags.append("Incoming")
    if stage == "resolved" and case.get("citizenConfirmedAt"):
        tags.append("Confirmed")
    if stage not in cw.OFFICER and stage != "resolution_submitted":
        return tags
    if not work.get("uid"):
        tags.append("Unassigned")
    elif work["uid"] == uid:
        tags.append("Mine")
    if stage == "resolution_submitted":
        tags.append("Awaiting citizen")
        if work.get("unavailable") or (case.get("reviewDue") and case["reviewDue"] <= now):
            tags.append("Human review")
        return tags
    if stage == "reopened":
        tags.append("Disputed")
    dates = [case.get(k) for k in ("expectedFix", "nextUpdate", "reviewDue") if case.get(k)]
    if not case.get("firstResponseAt") and case.get("responseTargetHours") and case.get("createdAt"):
        dates.append(case["createdAt"] + timedelta(hours=case["responseTargetHours"]))
    if dates and min(dates) <= now + SOON:
        tags.append("Overdue" if min(dates) < now else "Due soon")
    return tags


def scope_query(collection, claims):
    return (collection.where(filter=FieldFilter("department", "==", claims["department"]))
            .where(filter=FieldFilter("jurisdiction", "==", claims["jurisdiction"])))


def millis(value):
    return int(value.timestamp()*1000) if isinstance(value, datetime) else None


@router.get("/cases/queue")
def inbox(lane: str = "All", sort: str = "Priority", after: str = "", claims=Depends(access.officer)):
    if lane not in LANES or sort not in ("Priority", "Oldest", "Newest"):
        raise HTTPException(422, "Unknown sort or lane")
    db, uid = access.db(), claims["uid"]
    now = datetime.now(timezone.utc)
    # Count the entire authorized scope before applying the page boundary.
    assignments = db.collection("workAssignments")
    work = {d.id: d.to_dict() for d in scope_query(assignments, claims).stream()}
    cases = db.collection("cases")
    fields = ["status", "department", "jurisdiction", "version", "title", "priority", "createdAt",
              "reference", "firstResponseAt", "responseTargetHours", "expectedFix", "nextUpdate",
              "reviewDue", "assignedOfficer", "isDeleted", "hidden", "mergedInto", "category", "outcomeReason"]
    data = {d.id: d.to_dict() for d in scope_query(cases, claims).select(fields).stream()}
    for doc in assignments.where(filter=FieldFilter("to", "==", uid)).stream():
        offer = doc.to_dict()
        if offer.get("toGrant") != claims["grantId"] or offer.get("jurisdiction") != claims["jurisdiction"]:
            continue
        if doc.id not in data:
            incoming = cases.document(doc.id).get().to_dict()
            if not incoming or incoming.get("jurisdiction") != claims["jurisdiction"]:
                continue
            data[doc.id] = incoming
        work[doc.id] = offer
    counts = dict.fromkeys(LANES, 0)
    rows = []
    for key, case in data.items():
        if case.get("isDeleted") or case.get("hidden") or case.get("mergedInto") or case.get("status") in ("removed", "deleted"):
            continue
        record = work.get(key, {})
        tags = lanes(case, record, uid, now)
        for tag in tags:
            counts[tag] += 1
        if lane not in tags:
            continue
        rows.append({"id": key, "reference": case.get("reference"), "title": case.get("title") or case.get("category"),
                     "status": cw.canonical(case.get("status")), "version": case.get("version", 0),
                     "priority": case.get("priority"), "at": millis(case.get("createdAt")),
                     "department": case.get("department"), "owner": case.get("assignedOfficer"),
                     "proposed": record.get("proposed"), "due": millis(case.get("reviewDue") or case.get("nextUpdate")),
                     "unavailable": bool(record.get("unavailable")), "tags": tags,
                     "lastReminder": millis(record.get("remindedAt"))})
    rank = {"critical":0, "high":1, "urgent":1, "medium":2, "normal":2, "low":3}
    rows.sort(key=lambda row: (rank.get(str(row["priority"]).lower(),4) if sort == "Priority" else 0,
                              (row["at"] or 0) * (-1 if sort == "Newest" else 1), row["id"]))
    if after:
        offset = next((i+1 for i,r in enumerate(rows) if r["id"] == after), None)
        if offset is None:
            raise HTTPException(409, "Queue changed. Refresh the list.")
        rows = rows[offset:]
    return {"counts": counts, "items": rows[:20], "more": len(rows)>20, "at": millis(now)}


@router.get("/cases/staff")
def staff_picker(claims=Depends(access.officer)):
    db = access.db()
    staff = db.collection("staffAccess").where(filter=FieldFilter("jurisdiction","==",claims["jurisdiction"]))
    items = []
    for doc in staff.stream():
        grant = doc.to_dict()
        if grant.get("active") is True and doc.id != claims["uid"] and grant.get("grantId"):
            profile = db.collection("users").document(doc.id).get().to_dict() or {}
            items.append({"uid": doc.id, "department": grant["department"],
                          "name": cw.clean(profile.get("name") or "Department officer")[:80]})
    return {"items": items}


class Handoff(BaseModel):
    id: str = Field(pattern=cw.ID)
    version: int = Field(ge=0)
    action: Literal["claim", "offer", "accept", "return", "cancel", "remind", "unavailable"]
    recipient: str | None = Field(default=None, pattern=cw.ID)
    reason: str = Field(default="", max_length=500)


def notify(tx, store, uid, ref, title):
    if not uid:
        return
    doc = store.collection("users").document(uid).collection("notifications").document()
    tx.create(doc, {"type":"case", "issueId":ref.id, "actorUid":"system", "actorName":"Department",
                    "title":title, "body":"Open the case for details.", "createdAt":STAMP,
                    "epochMs":millis(datetime.now(timezone.utc)), "isRead":False})


@router.post("/cases/handoff")
def handoff(payload: Handoff, claims=Depends(access.officer)):
    db, uid, action = access.db(), claims["uid"], payload.action
    ref = db.collection("cases").document(payload.id)
    work = db.collection("workAssignments").document(payload.id)

    @firestore.transactional
    def update(tx):
        case = ref.get(transaction=tx).to_dict() or {}
        assignment = work.get(transaction=tx).to_dict() or {}
        owner = db.collection("caseOwners").document(ref.id).get(transaction=tx).to_dict() or {}
        grant = db.collection("staffAccess").document(uid).get(transaction=tx).to_dict() or {}
        if not active(grant, claims) or owner.get("uid")==uid or case.get("isDeleted") or case.get("jurisdiction")!=claims["jurisdiction"]:
            raise HTTPException(403, "Outside your assignment")
        if case.get("version",0)!=payload.version:
            cw.conflict(case)
        stage = cw.canonical(case["status"])
        if action in ("accept", "return"):
            if assignment.get("to")!=uid or assignment.get("toGrant")!=claims["grantId"]:
                raise HTTPException(403, "Offer unavailable")
        elif case["department"]!=claims["department"]:
            raise HTTPException(403, "Wrong department")
        if action in ("remind", "unavailable"):
            if stage!="resolution_submitted" or not case.get("proofVersion"):
                raise HTTPException(422,"No pending proof")
            now = datetime.now(timezone.utc)
            if action=="remind":
                if assignment.get("remindedAt") and now-assignment["remindedAt"] < SOON:
                    raise HTTPException(422, "A reminder was sent within the last day")
                notify(tx, db, owner.get("uid"), ref, "Please review the repair evidence")
                tx.set(work, {"remindedAt":STAMP},merge=True)
            else:
                if len(payload.reason.strip())<8:
                    raise HTTPException(422,"Explain the contact attempt")
                tx.set(work, {"unavailable":True, "contactReason":payload.reason},merge=True)
                tx.update(ref.collection("repairs").document(str(case["proofVersion"])),
                          {"reviewState":"reporter_unavailable"})
            tx.create(work.collection("contacts").document(),{"at":STAMP,"uid":uid,"action":action,"reason":payload.reason})
            return {"status":stage}
        if stage not in cw.OFFICER:
            raise HTTPException(422, "No active assignment")
        reason = payload.reason.strip()
        if action in ("offer","return","cancel") and len(reason)<8:
            raise HTTPException(422,"Explain the handoff in at least 8 characters")
        profile = db.collection("users").document(uid).get(transaction=tx).to_dict() or {}
        name = cw.clean(profile.get("name") or "Department officer")[:80]
        version = payload.version+1
        changes = {"version":version,"updatedAt":STAMP,"lastActionAt":STAMP,"lastActionKind":action}
        target = assignment.get("uid") or assignment.get("from")
        team = assignment.get("proposed")
        if action in ("offer","claim") and assignment.get("to"):
            raise HTTPException(409,"Respond to the outstanding offer first")
        if action in ("offer","claim") and assignment.get("uid") not in (None,uid):
            previous = db.collection("staffAccess").document(assignment["uid"]).get(transaction=tx).to_dict() or {}
            if previous.get("active") and previous.get("grantId")==assignment.get("grant"):
                raise HTTPException(403,"Only the current owner can transfer this case")
        if action=="offer":
            target = payload.recipient
            if not target or target in (uid, owner.get("uid")):
                raise HTTPException(422,"Choose a different eligible officer")
            dest = db.collection("staffAccess").document(target).get(transaction=tx).to_dict() or {}
            if not dest.get("active") or not dest.get("grantId") or dest.get("jurisdiction")!=claims["jurisdiction"]:
                raise HTTPException(403,"Officer unavailable for this area")
            team = dest["department"]
            assignment.update(to=target,toGrant=dest["grantId"],proposed=team)
            assignment["from"]=uid
        else:
            if action=="cancel" and (not assignment.get("to") or assignment.get("from")!=uid):
                raise HTTPException(403,"Only the sender may cancel a proposal")
            if action in ("claim","accept"):
                assignment.update(uid=uid,grant=claims["grantId"])
                changes.update(department=claims["department"],assignedOfficer=name,acceptedAt=STAMP,
                               acceptedDepartment=claims["department"])
                if not case.get("firstResponseAt"):
                    changes["firstResponseAt"]=STAMP
            for k in ("to","from","toGrant","proposed"):
                assignment.pop(k,None)
        assignment.update(jurisdiction=case["jurisdiction"],department=changes.get("department",case["department"]))
        tx.set(work,assignment)
        tx.update(ref,changes)
        cw.append_event(tx,ref,version,"officer",stage,stage,uid,reason,kind=action,department=claims["department"],
                        performerRole="Officer",performerName=name,proposedDepartment=team)
        if action in ("claim","accept"):
            cw.alerts.enqueue(tx,db,ref.id,version,uid,"Case assigned")
        if target and target!=uid:
            notify(tx,db,target,ref,"Assignment update")
        return {"version":version}

    with delivery.case_lock(payload.id):
        result=update(db.transaction())
    if "version" in result and payload.action in ("claim","accept"):
        cw.alerts.dispatch(db,payload.id,result["version"])
    return result
