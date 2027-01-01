"""Member discovery uses only published fields, never raw report details."""

from datetime import datetime, timedelta, timezone
import unicodedata
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from google.cloud.firestore_v1.base_query import FieldFilter
from pydantic import BaseModel, Field

if __package__:
    from . import access, workqueue
    from .legacy_migration import ensure_legacy_migrated, parse_dt
else:
    import access, workqueue
    from legacy_migration import ensure_legacy_migrated, parse_dt

router = APIRouter()
GROUPS = (
    "All",
    "Open",
    "Waiting for proof",
    "Action needed",
    "Overdue",
    "Fixed",
    "My reports",
    "Needs my review",
    "No response",
)
RANKS = (
    "Latest",
    "Most supported",
    "Most discussed",
    "Oldest unanswered",
    "Overdue",
    "Recently reopened",
    "No update",
    "Critical",
    "Needs my review",
    "Long pending",
)
CLOSED = {"resolved", "closed", "withdrawn", "rejected", "duplicate"}
FIELDS = "reporterId isAnonymous officialsOnly visibility createdAt timestamp category jurisdiction title description status version decisionSource citizenConfirmedAt priority upvotes commentsCount firstResponseAt responseTargetHours responseSource policyVersion expectedFix expectedFixSource nextUpdate nextUpdateSource lastActionAt lastStatusChange lastObservedAt observationCount latitude longitude geopoint locationSource hidden isDeleted mergedInto uploadPending".split()


class Cursor(BaseModel):
    at: int
    rank: tuple[int, int, str]


class Search(BaseModel):
    area: str = Field(default="", max_length=121)
    query: str = Field(default="", max_length=200)
    status: str = "All"
    category: str = Field(default="", max_length=80)
    sort: str = "Latest"
    bounds: tuple[float, float, float, float] | None = None
    cursor: Cursor | None = None
    limit: int = Field(default=20, ge=1, le=30)


def norm(text):
    return " ".join(unicodedata.normalize("NFKC", text or "").casefold().split())


def stage(c):
    raw = c.get("status", "pending")
    if raw in ("pending", "submitted"):
        return "submitted"
    if (
        not c.get("version")
        or c.get("decisionSource") not in ("reporter", "officer", "reviewer")
        or (raw == "resolved" and not c.get("citizenConfirmedAt"))
    ):
        return "history_unknown"
    return raw


def pin(c):
    pt = c.get("geopoint")
    x, y = (
        (pt.latitude, pt.longitude)
        if hasattr(pt, "latitude")
        else (c.get("latitude"), c.get("longitude"))
    )
    if (
        not isinstance(x, (int, float))
        or not isinstance(y, (int, float))
        or not (-90 <= x <= 90 and -180 <= y <= 180)
        or x == y == 0
    ):
        return None
    if c.get("locationSource") in (None, "legacy") and (
        (x, y) == (28.6139, 77.209)
        or (c.get("locationSource") == "legacy" and (x, y) == (28.61, 77.21))
    ):
        return None
    return [round(x, 2), round(y, 2)]


def inside(point, bounds):
    if not bounds:
        return True
    if not point:
        return False
    s, w, n, e = bounds
    x, y = point
    return s <= x <= n and (w <= y <= e if w <= e else y >= w or y <= e)


def facts(c, mine, t):
    st = stage(c)
    active = st not in CLOSED
    waiting = active and st != "resolution_submitted"
    first_resp = parse_dt(c.get("firstResponseAt"))
    unanswered = waiting and not first_resp
    created = parse_dt(c.get("createdAt"), c.get("timestamp"))
    last = (
        parse_dt(c.get("lastActionAt"))
        or parse_dt(c.get("lastStatusChange"))
        or first_resp
        or created
    )
    due = []
    for k in ("expectedFix", "nextUpdate"):
        dt = parse_dt(c.get(k)) if c.get(k + "Source") == "officer" else None
        if dt:
            due.append(dt)
    hrs = c.get("responseTargetHours")
    if (
        unanswered
        and created
        and c.get("policyVersion")
        and c.get("responseSource") in ("platform", "authority")
        and isinstance(hrs, (int, float))
        and 0 < hrs <= 87600
    ):
        due.append(created + timedelta(hours=hrs))
    deadline = min(due, default=None)
    overdue = bool(active and deadline and deadline < t)
    review = mine and st in ("resolution_submitted", "rejected")
    flags = {
        "All": True,
        "Open": active,
        "Waiting for proof": st
        in ("verified", "assigned", "in_progress", "escalated", "on_hold", "reopened"),
        "Action needed": st in ("resolution_submitted", "rejected", "reopened"),
        "Fixed": st == "resolved",
        "My reports": mine,
        "Needs my review": review,
        "No response": unanswered,
        "Overdue": overdue,
        "Oldest unanswered": unanswered,
        "Recently reopened": st == "reopened",
        "No update": bool(waiting and last and last <= t - timedelta(days=7)),
        "Critical": waiting and norm(c.get("priority")) in ("urgent", "critical"),
        "Long pending": bool(waiting and created and created <= t - timedelta(days=7)),
    }
    return flags, deadline, last


def micros(dt):
    parsed = parse_dt(dt)
    return int(parsed.timestamp() * 1000000) if parsed else 0


def page(rows, owned, blocked, s, t, staff=None):
    if s.sort not in RANKS or s.status not in GROUPS:
        raise HTTPException(422, "Choose a valid filter")
    if s.bounds:
        south, west, north, east = s.bounds
        if not (
            -90 <= south <= north <= 90 and -180 <= west <= 180 and -180 <= east <= 180
        ):
            raise HTTPException(422, "Invalid map area")
    area = norm(s.area)
    words = norm(s.query).split()
    counts = dict.fromkeys(GROUPS, 0)
    attention = dict.fromkeys(
        ("Needs my review", "Oldest unanswered", "Long pending", "Critical"), 0
    )
    result = []
    for ident, c in rows:
        if any(
            c.get(k) for k in ("isDeleted", "hidden", "mergedInto", "uploadPending")
        ) or c.get("status") in ("removed", "withdrawn", "deleted"):
            continue
        if c.get("officialsOnly") or c.get("visibility") == "officials_only":
            covers = (
                staff is not None
                and bool(c.get("jurisdiction"))
                and c.get("jurisdiction") == staff.get("jurisdiction")
                and c.get("department") == staff.get("department")
            )
            if ident not in owned and not covers and not (staff and staff.get("admin")):
                continue
        if not c.get("isAnonymous") and c.get("reporterId") in blocked:
            continue
        place = norm(c.get("jurisdiction"))
        if area and not (
            place == area if "|" in area else place.startswith(area + "|")
        ):
            continue
        if s.category and s.category != c.get("category"):
            continue
        point = pin(c)
        if not inside(point, s.bounds):
            continue
        if words:
            text = norm(
                " ".join(
                    str(c.get(k) or "")
                    for k in ("title", "description", "category", "jurisdiction")
                ).replace("|", " ")
            )
            if not all(word in text for word in words):
                continue
        created = micros(c.get("createdAt") if c.get("createdAt") is not None else c.get("timestamp"))
        if created > micros(t):
            continue
        flags, due, last = facts(c, ident in owned, t)
        for k in attention:
            attention[k] += int(flags[k])
        if not flags.get(s.sort, True):
            continue
        for k in counts:
            counts[k] += int(flags[k])
        if not flags[s.status]:
            continue
        oldest = created or 10**18
        primary = {
            "Most supported": -int(c.get("upvotes") or 0),
            "Most discussed": -int(c.get("commentsCount") or 0),
            "Oldest unanswered": oldest,
            "Long pending": oldest,
            "Critical": oldest,
            "Overdue": micros(due),
            "Recently reopened": -micros(last),
            "No update": micros(last),
            "Needs my review": micros(last),
        }.get(s.sort, -created)
        rank = (primary, -created, ident)
        if s.cursor and rank <= s.cursor.rank:
            continue
        result.append(
            (
                rank,
                {
                    "id": ident,
                    "area": place,
                    "point": point,
                    "observed": workqueue.millis(parse_dt(c.get("lastObservedAt"))),
                },
            )
        )
    result.sort(key=lambda r: r[0])
    batch = result[: s.limit]
    return {
        "items": [r[1] for r in batch],
        "counts": counts,
        "attention": attention,
        "at": micros(t),
        "cursor": {"at": micros(t), "rank": batch[-1][0]}
        if len(result) > s.limit
        else None,
    }


@router.post("/cases/discover")
def discover(payload: Search, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ensure_legacy_migrated(db)
    t = datetime.now(timezone.utc)
    if payload.cursor:
        if not 0 < payload.cursor.at <= micros(t):
            raise HTTPException(422, "Refresh search")
        t = datetime.fromtimestamp(payload.cursor.at / 1000000, timezone.utc)
    private = (
        db.collection("users")
        .document(uid)
        .collection("private")
        .document("moderation")
        .get()
        .to_dict()
        or {}
    )
    owned = {
        d.id
        for d in db.collection("caseOwners")
        .where(filter=FieldFilter("uid", "==", uid))
        .select([])
        .stream()
    }
    query = db.collection("cases")
    area = norm(payload.area)
    if "|" in area:
        query = query.where(filter=FieldFilter("jurisdiction", "==", area))
    elif area:
        query = query.where(filter=FieldFilter("jurisdiction", ">=", area + "|")).where(
            filter=FieldFilter("jurisdiction", "<", area + "|\uf8ff")
        )
    elif payload.category:
        query = query.where(filter=FieldFilter("category", "==", payload.category))
    staff_scope = None
    if claims.get("admin") is True:
        staff_scope = {"admin": True}
    elif claims.get("role") == "Officer" and claims.get("grantId"):
        rec = db.collection("staffAccess").document(uid).get().to_dict() or {}
        if (
            rec.get("active") is True
            and rec.get("grantId") == claims.get("grantId")
            and rec.get("department") == claims.get("department")
            and rec.get("jurisdiction") == claims.get("jurisdiction")
        ):
            staff_scope = {
                "department": rec.get("department"),
                "jurisdiction": rec.get("jurisdiction"),
            }
    return page(
        ((d.id, d.to_dict()) for d in query.select(FIELDS).stream()),
        owned,
        set(private.get("blockedUids", [])),
        payload,
        t,
        staff=staff_scope,
    )
