"""Account-scoped Ripple actions and ward discovery. All writes use Admin SDK."""

from datetime import datetime, timezone, timedelta
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from google.cloud.firestore_v1.base_query import FieldFilter
from pydantic import BaseModel, Field, ConfigDict

if __package__:
    from . import access, alerts, delivery, participation as p, casework as cw
else:
    import access, alerts, delivery, participation as p, casework as cw

router = APIRouter()
POINTS = {"quick": 5, "quote": 8}


def audience(db, uid):
    profile = db.collection("users").document(uid)
    options = alerts.areas(db)
    ward = str((profile.get().to_dict() or {}).get("ward") or "").strip().casefold()
    matches = [v for v in options if ward in (v, v.split("|")[-1])]
    selected = set((alerts.preferences(db, uid).get().to_dict() or {}).get("areas", []))
    if ward and len(matches) == 1:
        selected.add(matches[0])
    blocked = (
        profile.collection("private").document("moderation").get().to_dict() or {}
    ).get("blockedUids", [])
    return sorted(selected.intersection(options)), set(blocked)


def visible(c):
    return (
        p.available(c)
        and not c.get("mergedInto")
        and not c.get("uploadPending")
        and not c.get("officialsOnly")
        and c.get("visibility") != "officials_only"
    )


def rate(times, now):
    recent = sorted(t for t in times if t > now - timedelta(hours=1))
    if len(recent) >= 8:
        wait = int((recent[0] + timedelta(hours=1) - now).total_seconds()) + 1
        raise HTTPException(
            429,
            f"8 boosts per hour. Retry in {wait} seconds. Undo is available.",
            headers={"Retry-After": str(wait)},
        )
    return recent + [now]


class Boost(BaseModel):
    model_config = ConfigDict(extra="forbid")
    id: str = Field(pattern=cw.ID)
    action: Literal["quick", "quote", "undo", "read"] = "read"
    text: str = Field(default="", max_length=500)
    revision: int = Field(default=0, ge=0)


@router.post("/cases/ripple")
def ripple(payload: Boost, claims=Depends(access.identity)):
    db, uid = access.db(), claims["uid"]
    ref = db.collection("cases").document(payload.id)
    campaign = db.collection("ripple_campaigns").document(ref.id)
    member = campaign.collection("members").document(uid)
    profile = db.collection("users").document(uid)
    quota = db.collection("rippleLimits").document(uid)
    text = payload.text.strip()
    if (payload.action == "quote") != bool(text):
        raise HTTPException(
            422, "Quote needs 1 to 500 characters. Other actions take no text."
        )

    @firestore.transactional
    def apply(tx):
        def read(doc):
            return doc.get(transaction=tx).to_dict() or {}

        case = read(ref)
        if not visible(case) and payload.action != "undo":
            raise HTTPException(404, "Report unavailable")
        own = p.owner(db, ref.id, tx) == uid or case.get("reporterId") == uid
        data = read(campaign)
        state = read(member)
        # Older campaigns recorded member IDs and separate event documents.
        # Only active legacy IDs count. Never trust a client-supplied score.
        ids = set(data.get("rippledUserIds", []))
        legacy = {}
        if ids and not data.get("serverManaged"):
            for event in (
                db.collection("ripple_events")
                .where(filter=FieldFilter("issueId", "==", ref.id))
                .stream(transaction=tx)
            ):
                e = event.to_dict()
                if e.get("userId") in ids and e.get("type") == "quote_ripple":
                    legacy[e["userId"]] = str(e.get("quoteText", ""))[:500]
        quoted = set(data.get("quotedIds", legacy)) & ids
        revision = state.get("revision", 0)
        active = uid in ids
        undo = payload.action == "undo"
        change = payload.action != "read" and active == undo
        if change and payload.revision != revision:
            raise HTTPException(
                409, "Ripple changed on another device. Refresh before retrying."
            )
        if change and own and not undo:
            raise HTTPException(403, "Share your own case instead.")
        if change:
            person = read(profile)
            score = max(0, int(person.get("civicScore", 0)))
            revision += 1
            if undo:
                ids.remove(uid)
                quoted.discard(uid)
                legacy.pop(uid, None)
                score = max(0, score - state.get("earned", 0))
                tx.set(member, {"active": False, "revision": revision})
            else:
                recent = rate(read(quota).get("times", []), datetime.now(timezone.utc))
                ids.add(uid)
                if text:
                    quoted.add(uid)
                earned = min(POINTS[payload.action], max(0, 10000000 - score))
                score += earned
                tx.set(quota, {"times": recent})
                tx.set(
                    member,
                    {
                        "active": True,
                        "revision": revision,
                        "text": text,
                        "name": (
                            str(person.get("name") or "Resident")[:80] if text else ""
                        ),
                        "earned": earned,
                        "at": p.STAMP,
                    },
                )
            tx.set(profile, {"civicScore": score}, merge=True)
            if case:
                tx.update(ref, {"rippleCount": len(ids), "lastRippledAt": p.STAMP})
            tx.set(
                campaign,
                dict(
                    serverManaged=True,
                    issueId=ref.id,
                    rippledUserIds=sorted(ids),
                    quotedIds=sorted(quoted),
                    totalRipples=len(ids),
                    quoteRipples=len(quoted),
                    legacyQuotes=(
                        data.get("legacyQuotes", legacy)
                        if uid not in data.get("legacyQuotes", {})
                        else {k: v for k, v in data["legacyQuotes"].items() if k != uid}
                    ),
                    lastRippledAt=p.STAMP,
                ),
            )
        return dict(
            count=len(ids),
            quotes=len(quoted),
            active=uid in ids,
            own=own,
            revision=revision,
            changed=change,
            legacy=data.get("legacyQuotes", legacy),
            readable=visible(case),
        )

    with delivery.case_lock("ripple:" + ref.id):
        result = apply(db.transaction())
    legacy = result.pop("legacy")
    result["notes"] = []
    if result.pop("readable") and result["quotes"]:
        blocked = (
            profile.collection("private").document("moderation").get().to_dict() or {}
        ).get("blockedUids", [])
        notes = []
        for snap in (
            campaign.collection("members")
            .where(filter=FieldFilter("active", "==", True))
            .stream()
        ):
            row = snap.to_dict()
            if row.get("text") and snap.id not in blocked:
                notes.append(dict(name=row["name"], text=row["text"]))
        notes.extend(
            dict(name="Resident", text=v) for k, v in legacy.items() if k not in blocked
        )
        result["notes"] = notes
    return result


@router.get("/cases/boosts")
def boosts(claims=Depends(access.identity)):
    db = access.db()
    wards, blocked = audience(db, claims["uid"])
    out = []
    if wards:
        for row in (
            db.collection("cases")
            .where(filter=FieldFilter("jurisdiction", "in", wards))
            .select(
                "title category jurisdiction rippleCount lastRippledAt hidden status isDeleted mergedInto uploadPending isAnonymous reporterId".split()
            )
            .stream()
        ):
            c = row.to_dict()
            if (
                not visible(c)
                or not c.get("rippleCount")
                or (not c.get("isAnonymous") and c.get("reporterId") in blocked)
            ):
                continue
            out.append(
                dict(
                    id=row.id,
                    title=c.get("title"),
                    category=c.get("category"),
                    area=c["jurisdiction"],
                    count=c["rippleCount"],
                    at=p.ms(c.get("lastRippledAt")) or 0,
                )
            )
    return {"items": sorted(out, key=lambda i: -i["at"]), "wards": wards}
