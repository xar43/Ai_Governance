"""Public community projections. Voters and attendees stay in server-only documents."""

from datetime import datetime, timezone
import hashlib
from typing import Literal
import os
import unicodedata
from fastapi import APIRouter, Depends, HTTPException, Query
from firebase_admin import firestore
from pydantic import BaseModel, ConfigDict, Field

if __package__:
    from . import access, alerts, delivery, ripple, participation as p, casework as cw, workqueue
else:
    import access, alerts, delivery, ripple, participation as p, casework as cw, workqueue

router = APIRouter()
NOTICES = {"notice", "bulletin"}
TIMED = NOTICES | {"poll", "drive"}
TALK = {"discussion", "question"}


def now():
    return p.ms(datetime.now(timezone.utc))


class Post(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    submissionId: str | None = Field(default=None, pattern=cw.ID)
    type: Literal["discussion", "question", "notice", "bulletin", "drive", "poll"]
    title: str = Field(min_length=3, max_length=140)
    description: str = Field(default="", max_length=1500)
    area: str = Field(default="", max_length=200)
    until: int = Field(default=0, ge=0, le=253402300799000)
    caseId: str | None = Field(default=None, pattern=cw.ID)
    options: list[str] = Field(default_factory=list, max_length=6)
    meeting: str = Field(default="", max_length=180)
    capacity: int = Field(default=0, ge=0, le=200)


def validate(post, t):
    if post.type in TIMED and post.until <= t:
        raise HTTPException(422, "Choose a future date and time.")
    if post.caseId and post.type not in TALK:
        raise HTTPException(422, "Only discussions and questions can link a case.")
    if post.type == "poll":
        options = [
            unicodedata.normalize("NFKC", " ".join(s.split())).casefold()
            for s in post.options
        ]
        if (
            not 2 <= len(options) <= 6
            or any(not s or len(s) > 80 for s in options)
            or len(set(options)) != len(options)
        ):
            raise HTTPException(
                422, "Choose 2 to 6 distinct options, up to 80 characters each."
            )
    if post.type == "drive" and (not post.capacity or len(post.meeting) < 3):
        raise HTTPException(422, "Enter a meeting point and capacity from 1 to 200.")


def office(db, claims):
    grant = db.collection("staffAccess").document(claims["uid"]).get().to_dict() or {}
    return (
        grant.get("jurisdiction")
        if claims.get("role") == "Officer" and workqueue.active(grant, claims)
        else None
    )


def can_read(post, uid, wards, blocked, t):
    if not post or post.get("authorId") in blocked or post.get("hidden"):
        return False
    kind = post.get("type")
    if post.get("authorId") == "system":
        return bool(os.environ.get("FIRESTORE_EMULATOR_HOST"))
    if not post.get("managed"):
        return kind in TALK | {"drive", "poll"}
    return kind not in NOTICES or (post.get("area") in wards and post["until"] > t)


def project(row, uid, t):
    kind = row["type"]
    result = {
        key: row.get(key)
        for key in (
            "type",
            "title",
            "description",
            "authorName",
            "area",
            "caseId",
            "until",
            "meeting",
            "capacity",
            "cancelled",
        )
    }
    result.update(
        mine=row["authorId"] == uid,
        created=p.ms(row.get("createdAt")),
        likes=len(row.get("likedBy", [])),
        liked=uid in row.get("likedBy", []),
        comments=row.get("commentsCount", 0),
        sample=row["authorId"] == "system",
        closed=bool(
            row.get("cancelled") or (kind in TIMED and row.get("until", 0) <= t)
        ),
    )
    if kind == "bulletin":
        result["department"] = row["department"]
    if kind == "poll":
        result.update(
            options=row.get("pollOptions", []), choice=row.get("votedBy", {}).get(uid)
        )
    if kind == "drive":
        people = row.get("attendeeIds", [])
        result.update(joined=uid in people, going=len(people))
    return result


@router.get("/cases/community")
def feed(limit: int = Query(30, ge=1), claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    wards, blocked = ripple.audience(db, uid)
    t = now()
    rows = []
    for doc in (
        db.collection("community_posts")
        .order_by("createdAt", direction=firestore.Query.DESCENDING)
        .stream()
    ):
        row = doc.to_dict()
        if can_read(row, uid, wards, blocked, t):
            rows.append(dict(id=doc.id, **project(row, uid, t)))
            if len(rows) > limit:
                break
    return dict(
        items=rows[:limit],
        more=len(rows) > limit,
        at=t,
        wards=wards,
        office=office(db, claims),
    )


@router.post("/cases/community")
def publish(post: Post, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    # Retrying a timed-out publish must not create a second public post.
    key = None
    if post.submissionId:
        key = hashlib.sha256(f"{uid}:{post.submissionId}".encode()).hexdigest()
    ref = db.collection("community_posts").document(key)
    wards, _ = ripple.audience(db, uid)

    @firestore.transactional
    def write(tx):
        if key:
            previous = ref.get(transaction=tx)
            if previous.exists:
                if previous.to_dict().get("authorId") != uid:
                    raise HTTPException(409, "Submission reference unavailable.")
                return
        validate(post, now())
        person = (
            db.collection("users").document(uid).get(transaction=tx).to_dict() or {}
        )
        row = dict(
            managed=True,
            type=post.type,
            title=post.title,
            description=post.description,
            authorId=uid,
            authorName=str(person.get("name") or "Resident")[:80],
            createdAt=p.STAMP,
        )
        if post.type in TIMED:
            row["until"] = post.until
        if post.type == "bulletin":
            scope = dict(jurisdiction=post.area, department=claims.get("department"))
            if not cw.valid_officer(tx, db, claims, scope):
                raise HTTPException(
                    403, "Active office access for this ward is required."
                )
            row.update(area=post.area, department=claims["department"])
        if post.type == "notice":
            if post.area not in wards:
                raise HTTPException(403, "Select your own or a followed ward.")
            row["area"] = post.area
        if post.caseId:
            case = (
                db.collection("cases")
                .document(post.caseId)
                .get(transaction=tx)
                .to_dict()
            )
            if not ripple.visible(case):
                raise HTTPException(404, "Linked report is unavailable.")
            row["caseId"] = post.caseId
        if post.type == "poll":
            row["pollOptions"] = [dict(text=s, votes=0) for s in post.options]
        if post.type == "drive":
            row.update(capacity=post.capacity, meeting=post.meeting)
        tx.create(ref, row)

    with delivery.case_lock("post:" + ref.id):
        write(db.transaction())
    return {"id": ref.id}


class Action(BaseModel):
    model_config = ConfigDict(extra="forbid")
    id: str = Field(pattern=cw.ID)
    action: Literal[
        "vote", "join", "leave", "cancel", "like", "unlike", "comment", "deleteComment"
    ]
    choice: int = -1
    text: str = Field(default="", max_length=1000)
    comment: str | None = Field(default=None, pattern=cw.ID)


def participate(row, uid, action, t):
    kind = row["type"]
    if (
        kind not in ("poll", "drive")
        or not row.get("managed")
        or row.get("until", 0) <= t
        or row.get("cancelled")
    ):
        raise HTTPException(409, "Closed or cancelled. Refresh for the latest status.")
    if kind == "poll" and action.action == "vote":
        options = row["pollOptions"]
        votes = row.setdefault("votedBy", {})
        if uid in votes:
            raise HTTPException(409, "Your vote has already been recorded.")
        if not 0 <= action.choice < len(options):
            raise HTTPException(422, "Choose one option.")
        votes[uid] = action.choice
        options[action.choice]["votes"] += 1
    elif kind == "drive" and action.action in ("join", "leave", "cancel"):
        people = row.setdefault("attendeeIds", [])
        if action.action == "cancel":
            if uid != row["authorId"]:
                raise HTTPException(403, "Only the organizer can cancel.")
            row["cancelled"] = True
        elif action.action == "join" and uid not in people:
            if len(people) >= row["capacity"]:
                raise HTTPException(
                    409, "Drive is full. Refresh to check availability."
                )
            people.append(uid)
        elif action.action == "leave" and uid in people:
            people.remove(uid)
    else:
        raise HTTPException(422, "This action does not apply here.")


@router.post("/cases/community/action")
def act(action: Action, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ref = db.collection("community_posts").document(action.id)
    wards, blocked = ripple.audience(db, uid)

    @firestore.transactional
    def update(tx):
        row = ref.get(transaction=tx).to_dict()
        t = now()
        if not can_read(row, uid, wards, blocked, t) or row.get("authorId") == "system":
            raise HTTPException(404, "Post unavailable or expired.")
        if action.action in ("like", "unlike"):
            likes = set(row.get("likedBy", []))
            (likes.add if action.action == "like" else likes.discard)(uid)
            row.update(likedBy=sorted(likes), likesCount=len(likes))
        elif action.action in ("comment", "deleteComment"):
            comment = ref.collection("comments").document(action.comment)
            if action.action == "comment":
                if action.comment or not action.text.strip():
                    raise HTTPException(422, "Write a comment.")
                person = (
                    db.collection("users").document(uid).get(transaction=tx).to_dict()
                    or {}
                )
                tx.create(
                    comment,
                    dict(
                        userId=uid,
                        userName=str(person.get("name") or "Resident")[:80],
                        text=action.text.strip(),
                        createdAt=p.STAMP,
                    ),
                )
                row["commentsCount"] = row.get("commentsCount", 0) + 1
            else:
                if (
                    not action.comment
                    or (comment.get(transaction=tx).to_dict() or {}).get("userId")
                    != uid
                ):
                    raise HTTPException(403, "Only your comments can be removed.")
                tx.delete(comment)
                row["commentsCount"] = max(0, row.get("commentsCount", 0) - 1)
        else:
            participate(row, uid, action, t)
            if action.action == "cancel":
                for person in row["attendeeIds"]:
                    note = (
                        db.collection("users")
                        .document(person)
                        .collection("notifications")
                        .document("drive_" + ref.id)
                    )
                    tx.set(
                        note,
                        dict(
                            type="drive",
                            actorUid="system",
                            actorName="AI Govern",
                            title="Drive cancelled",
                            body=row["title"],
                            isRead=False,
                            createdAt=p.STAMP,
                        ),
                    )
        tx.set(ref, row)
        return dict(id=ref.id, **project(row, uid, t))

    with delivery.case_lock("post:" + ref.id):
        return update(db.transaction())


@router.get("/cases/community/comments")
def comments(id: str = Query(pattern=cw.ID), claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    wards, blocked = ripple.audience(db, uid)
    ref = db.collection("community_posts").document(id)
    if not can_read(ref.get().to_dict(), uid, wards, blocked, now()):
        raise HTTPException(404, "Post unavailable or expired.")
    rows = []
    for doc in ref.collection("comments").order_by("createdAt").stream():
        c = doc.to_dict()
        if c.get("userId") not in blocked:
            rows.append(
                dict(
                    id=doc.id,
                    mine=c.get("userId") == uid,
                    name=c.get("userName", "Resident"),
                    text=c["text"],
                )
            )
    return {"items": rows}
