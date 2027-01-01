"""Server-owned case receipts, workflow, proof checks and event projections."""
import math
import io
import os
import re
import uuid
from datetime import datetime, timezone, timedelta
from itertools import product

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import HTMLResponse
from firebase_admin import firestore
from google.cloud.firestore_v1.field_path import FieldPath
from PIL import Image
from pydantic import BaseModel, ConfigDict, Field, model_validator
from typing import Literal

if __package__:
    from . import access, delivery, alerts, media_store
else:
    import access
    import delivery, alerts, media_store

router = APIRouter()
router.include_router(delivery.router)
POLICY = "response-v1"
PENDING = "Awaiting routing"
HOURS = {"critical": 12, "high": 24, "urgent": 24, "normal": 48, "medium": 48, "low": 120}
OFFICER = {
    "submitted": ["under_verification", "verified", "duplicate", "rejected", "in_progress"],
    "under_verification": ["verified", "duplicate", "rejected", "in_progress"],
    "verified": ["assigned", "in_progress", "rejected", "duplicate"],
    "assigned": ["in_progress", "on_hold", "escalated"],
    "in_progress": ["resolution_submitted", "on_hold", "escalated"],
    "on_hold": ["in_progress", "escalated"],
    "escalated": ["in_progress", "resolution_submitted"],
    "reopened": ["in_progress", "assigned", "escalated"],
}
REPORTER = {
    "submitted": ["withdrawn"], "under_verification": ["withdrawn"],
    "resolution_submitted": ["resolved", "reopened"], "rejected": ["reopened"],
}
ID = r"^[A-Za-z0-9_-]{1,128}$"
REF = r"^GOV-[0-9A-F]{12}$"
STAMP = firestore.SERVER_TIMESTAMP


def cell(lat, lng):
    a,b=math.radians(lat),math.radians(lng)
    # A geocentric 250 m grid avoids a special case at the poles and dateline.
    return tuple(math.floor(6371000*x/250) for x in
                 (math.cos(a)*math.cos(b), math.cos(a)*math.sin(b), math.sin(a)))


def cell_id(lat,lng):
    return ",".join(map(str,cell(lat,lng)))


def neighbor_cells(lat,lng):
    xyz=cell(lat,lng)
    return [",".join(str(x+d) for x,d in zip(xyz,offset)) for offset in product((-1,0,1),repeat=3)]



class Submission(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    id: str = Field(pattern=ID)
    title: str = Field(min_length=3, max_length=200)
    description: str = Field(max_length=5000)
    location: str = Field(min_length=1, max_length=300)
    category: str = Field(min_length=1, max_length=80)
    city: str = Field(default="", max_length=100)
    ward: str = Field(default="", max_length=100)
    priority: str = Field(max_length=24)
    isAnonymous: bool = False
    visibility: Literal["public", "anonymous", "officials_only"] | None = None
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    recurrenceOf: str | None = Field(default=None,pattern=ID)
    potentialDuplicateOf: str | None = Field(default=None, pattern=ID)
    aiSuggestion: dict | None = None
    photoSlots: delivery.Slots | None = None
    landmark: str | None = Field(default=None, max_length=300)
    pin: str = Field(default="", pattern=r"^(?:[0-9]{6})?$")
    locationSource: Literal["manual", "gps", "adjusted"] | None = None
    accuracy: float | None = Field(default=None, ge=0, allow_inf_nan=False)
    prompts: dict[str, str] = Field(default_factory=dict, max_length=4)
    declaration: Literal["report-v1"] | None = None

    @model_validator(mode="after")
    def validate_fields(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Incomplete point")
        if self.locationSource and (self.locationSource == "manual") != (self.latitude is None):
            raise ValueError("Inconsistent location source")
        if self.accuracy is not None and self.locationSource != "gps":
            raise ValueError("Accuracy requires GPS")
        if self.priority.lower() not in {"critical", "high", "low", "medium", "normal"}:
            raise ValueError("Unknown severity")
        if any(k not in {"since","frequency","impact","previous"} or len(v)>150 for k,v in self.prompts.items()):
            raise ValueError("Invalid prompt")
        if self.landmark is not None:
            composed = self.landmark
            if self.ward and self.ward.lower() not in composed.lower():
                composed += ", " + self.ward
            if self.pin and self.pin not in composed:
                composed += " - " + self.pin
            if not self.landmark or composed != self.location or len(composed)>300 or not self.declaration:
                raise ValueError("Review address and declaration")
        if self.description == self.title:
            self.description = ""
        return self


class Change(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    id: str = Field(pattern=ID)
    version: int = Field(ge=0)
    current: str
    target: str
    remarks: str = Field(min_length=3, max_length=1000)
    proof: str | None = None
    rating: int | None = Field(default=None, ge=1, le=5)
    linkedReference: str | None = Field(default=None, pattern=REF)
    publicReason: str | None = Field(default=None, min_length=3, max_length=500)
    expectedFix: datetime | None = None
    nextUpdate: datetime | None = None
    correction: str | None = Field(default=None, min_length=3, max_length=500)
    siteChecked: bool = False
    repairChecked: bool = False
    disputePhoto: str | None = None
    grant: str | None = None

    reviewedPriority: Literal["Critical","High","Medium","Low"] | None = None

class PinConfirmation(BaseModel):
    id: str = Field(pattern=ID)
    latitude: float = Field(ge=-90,le=90)
    longitude: float = Field(ge=-180,le=180)


@router.post("/cases/confirm-pin")
def confirm_pin(payload: PinConfirmation, claims=Depends(access.identity)):
    store = access.db()
    ref = store.collection("cases").document(payload.id)

    @firestore.transactional
    def confirm(tx):
        owner = store.collection("caseOwners").document(payload.id).get(transaction=tx).to_dict() or {}
        case = ref.get(transaction=tx).to_dict() or {}
        if owner.get("uid") != claims["uid"] or owner.get("deleted"):
            raise HTTPException(403, "Only the reporter can confirm a point")
        point = case.get("geopoint") or case.get("location_coords")
        old = (point.latitude, point.longitude) if isinstance(point,firestore.GeoPoint) else (case.get("latitude"),case.get("longitude"))
        if (not case or case.get("isDeleted") or case.get("locationSource") not in (None,"legacy")
                or old not in [(28.6139,77.209), (28.61,77.21)]):
            raise HTTPException(409,"Confirmation unavailable")
        lat,lng = round(payload.latitude,2),round(payload.longitude,2)
        tx.update(ref,{"latitude":lat,"longitude":lng,"geopoint":firestore.GeoPoint(lat,lng),
                       "location_coords":firestore.DELETE_FIELD,"locationSource":"adjusted","pinConfirmedAt":STAMP})
        tx.set(store.collection("caseDetails").document(payload.id),
               {"latitude":payload.latitude,"longitude":payload.longitude,"cell":cell_id(payload.latitude,payload.longitude)},merge=True)
        return {"confirmed":True}

    return confirm(store.transaction())


def canonical(status):
    return "submitted" if status == "pending" else status


def clean(text):
    return re.sub(r"[^\s@]+@[^\s@]+|[a-z]{5}\d{4}[a-z]|(?:\+?\d[\s().-]*){7,}", "[private]",
                  text, flags=re.I)


def exposure(text, landmark):
    return (clean(text) != text or bool(re.search(r"\b(?:flat|house|apartment|home address|plot|room)\s*(?:no\.?|#)?\s*\d|मकान|घर का पता", text, re.I))
            or bool(landmark and len(landmark)>=5 and landmark.lower() in text.lower()))


def reserve(tx, store, case_id):
    for _ in range(5):
        ref = "GOV-" + uuid.uuid4().hex[:12].upper()
        entry = store.collection("caseReferences").document(ref)
        if not entry.get(transaction=tx).exists:
            tx.create(entry, {"caseId": case_id, "createdAt": STAMP})
            return ref
    raise HTTPException(503, "Retry reservation")


def append_event(tx, ref, version, source, before, after, actor, remarks, **public):
    key = f"v{version:09d}"
    row = {"issueId": ref.id, "version": version, "timestamp": STAMP, "source": source,
           "fromStatus": before, "toStatus": after, **public}
    tx.create(ref.collection("publishedEvents").document(key), row)
    tx.create(ref.collection("events").document(key), {**row, "performerId": actor, "remarks": remarks})


@router.post("/cases/submit")
def submit(payload: Submission, claims=Depends(access.identity)):
    store, uid = access.db(), claims["uid"]
    case_id = payload.id
    ref = store.collection("cases").document(case_id)
    owner = store.collection("caseOwners").document(case_id)

    @firestore.transactional
    def create(tx):
        previous = ref.get(transaction=tx).to_dict()
        link = owner.get(transaction=tx).to_dict()
        if previous or link:
            if not previous or not link or link.get("uid") != uid:
                raise HTTPException(409, "Submission conflict")
            if payload.photoSlots is not None and "delivery" not in link:
                tx.update(owner, {"delivery": delivery.manifest(payload.photoSlots, False)})
            return {"reference": previous.get("reference"), "created": False}
        related = payload.recurrenceOf or payload.potentialDuplicateOf
        prior = store.collection("cases").document(related).get(transaction=tx).to_dict() if related else None
        if payload.recurrenceOf and (not prior or not prior.get("citizenConfirmedAt") or
                prior.get("status") not in ("resolved","closed") or prior.get("hidden") or prior.get("isDeleted")):
            raise HTTPException(422,"Original fix unavailable")
        profile = store.collection("users").document(uid).get(transaction=tx).to_dict() or {}
        config = access.directory(store).get(transaction=tx).to_dict() or {}
        try:
            area = access.jurisdiction(payload.city, payload.ward)
        except HTTPException:
            area = ""
        department = config.get("routes", {}).get(f"{area}|{payload.category}", PENDING)
        if payload.category == "Other" or not payload.city or not payload.ward:
            department = PENDING
        if department == PENDING:
            area = ""
        priority = payload.priority.lower()
        hours = HOURS.get(priority)
        effective_visibility = payload.visibility or ("anonymous" if payload.isAnonymous else "public")
        officials_only = effective_visibility == "officials_only"
        anon = (not officials_only) and (payload.isAnonymous or effective_visibility == "anonymous")
        private = officials_only or anon or exposure(payload.title+" "+payload.description, payload.landmark or payload.location)
        reference = reserve(tx, store, case_id)
        if officials_only:
            public_title = "Private report"
            public_desc = "Shared with officials only"
            public_loc = "Restricted area"
            public_reporter = "restricted"
            public_name = "Citizen"
            public_handle = "@restricted"
            public_avatar = ""
        else:
            public_title = "Civic report" if private else clean(payload.title)
            public_desc = "Details shared privately" if private else clean(payload.description)
            public_loc = "Approximate area"
            public_reporter = "anonymous" if anon else uid
            public_name = "Anonymous Citizen" if anon else profile.get("name", "Citizen")
            public_handle = "@anonymous" if anon else profile.get("handle", "@citizen")
            public_avatar = "" if anon else profile.get("avatarUrl", "")
        public = {
            "id": case_id, "clientSubmissionId": case_id, "reference": reference, "version": 1,
            "title": public_title,
            "description": public_desc,
            "location": public_loc, "category": payload.category,
            "department": department, "jurisdiction": area, "routingSource": "directory_suggestion",
            "priority": priority if hours else "unknown", "prioritySource": "reporter_suggestion",
            "policyVersion": POLICY, "status": "submitted", "createdAt": STAMP, "updatedAt": STAMP,
            "lastActionAt": STAMP, "lastActionKind": "reported",
            "imageUrls": [], "publishedImagePaths": [], "reopenCount":0, "upvotes": 0, "affectedCount": 0,
            "commentsCount": 0, "shares": 0, "rippleCount": 0,
            "isAnonymous": anon, "officialsOnly": officials_only, "visibility": effective_visibility,
            "reporterId": public_reporter,
            "reporterName": public_name,
            "reporterHandle": public_handle,
            "reporterAvatar": public_avatar,
            "reporterRole": "Citizen",
        }
        if hours:
            public.update(responseTargetHours=hours, responseSource="platform")
        public["locationSource"] = payload.locationSource or ("legacy" if payload.latitude is not None else "manual")
        if payload.declaration:
            public["declarationVersion"] = payload.declaration
        if not officials_only and payload.latitude is not None and payload.longitude is not None:
            lat, lng = round(payload.latitude, 2), round(payload.longitude, 2)
            public.update(latitude=lat, longitude=lng, geopoint=firestore.GeoPoint(lat, lng))
        if payload.recurrenceOf:
            public["recurrenceReference"]=prior.get("reference")
        elif prior and not prior.get("isDeleted") and prior.get("status") in OFFICER:
            public["potentialDuplicateOf"] = related
            tx.create(store.collection("issue_reports").document("REV-"+uuid.uuid4().hex[:16].upper()),
                      {"issueId":case_id,"reporterUid":uid,"kind":"merge","master":prior.get("reference"),
                       "reason":"Separate report submitted near an existing case. Check both sites.",
                       "state":"open","createdAt":STAMP,"updatedAt":STAMP})
        record = {"uid": uid, "createdAt": STAMP}
        if payload.photoSlots is not None:
            record["delivery"] = delivery.manifest(payload.photoSlots, not anon)
            public["uploadPending"] = True
        tx.create(owner, record)
        details=payload.model_dump(
            include={"title","description","location","city","ward","latitude","longitude","aiSuggestion","landmark","pin","accuracy","prompts"},
            exclude_none=True)
        if payload.latitude is not None:
            details["cell"]=cell_id(payload.latitude,payload.longitude)
        tx.create(store.collection("caseDetails").document(case_id), details)
        tx.create(ref, public)
        append_event(tx, ref, 1, "system", "", "submitted", "platform", "Report received", kind="reported")
        return {"created": True, "reference": reference}

    with delivery.case_lock(case_id):
        result = create(store.transaction())
    if payload.photoSlots is not None:
        result.update(delivery.status(owner, uid))
    return result


def lookup_reference(store, value):
    text = value.strip().upper().lstrip("#")
    if re.fullmatch(REF, text):
        link = store.collection("caseReferences").document(text).get().to_dict() or {}
        if link.get("caseId"):
            return link["caseId"]
    # Previously displayed IDs were uppercased UUID prefixes. Check all case variants.
    prefix = text.removeprefix("GOV-")
    if re.fullmatch("[A-F0-9]{5,6}", prefix):
        cases, found = store.collection("cases"), set()
        for chars in product(*(sorted({ch, ch.lower()}) for ch in prefix)):
            key = "".join(chars)
            query = cases.order_by(FieldPath.document_id()).start_at([cases.document(key)]).end_at(
                [cases.document(key + "\uf8ff")]).limit(2)
            found.update(doc.id for doc in query.stream())
            if len(found) > 1:
                raise HTTPException(409, "Ambiguous old reference. Use the full GOV reference.")
        if found:
            return found.pop()
    raise HTTPException(404, "Reference unavailable")


@router.get("/cases/lookup")
def lookup(reference: str, claims=Depends(access.identity)):
    store = access.db()
    case_id = lookup_reference(store, reference)
    case = store.collection("cases").document(case_id).get().to_dict() or {}
    if case.get("mergedInto"):
        case_id=case["mergedInto"]
        case=store.collection("cases").document(case_id).get().to_dict() or {}
    if not case or case.get("hidden") or case.get("isDeleted") or case.get("status") in ("deleted","removed"):
        raise HTTPException(404, "Case unavailable")
    return {"id": case_id}



@router.get("/cases/time")
def server_time(claims=Depends(access.identity)):
    return {"epochMs": int(datetime.now(timezone.utc).timestamp() * 1000)}


@router.get("/cases/status")
def case_status(case_id: str, claims=Depends(access.identity)):
    """Return a reporter-only, non-generative answer from the public event log."""
    if not re.fullmatch(ID, case_id):
        raise HTTPException(404, "Case unavailable")
    store = access.db()
    owner = store.collection("caseOwners").document(case_id).get().to_dict() or {}
    if owner.get("uid") != claims["uid"]:
        raise HTTPException(404, "Case unavailable")
    ref = store.collection("cases").document(case_id)
    case = ref.get().to_dict() or {}
    if not case or case.get("isDeleted") or case.get("status") in ("deleted", "removed"):
        raise HTTPException(404, "Case unavailable")
    events = ref.collection("publishedEvents").order_by("version", direction="DESCENDING")
    for doc in events.stream():
        event = doc.to_dict()
        if event.get("kind") == "note":
            continue
        if not event.get("timestamp") or not event.get("toStatus"):
            break
        return {"reference": case.get("reference"), "status": event["toStatus"],
                "kind": event.get("kind"), "source": event.get("source"),
                "at": int(event["timestamp"].timestamp() * 1000),
                "message": event.get("message") if event.get("source") == "officer" else None}
    raise HTTPException(404, "No dated case update available")



@router.post("/cases/reference")
def legacy_reference(case_id: str, claims=Depends(access.identity)):
    if not re.fullmatch(ID, case_id):
        raise HTTPException(422, "Invalid ID")
    store = access.db()
    ref = store.collection("cases").document(case_id)

    @firestore.transactional
    def ensure(tx):
        case = ref.get(transaction=tx).to_dict()
        if not case or case.get("isDeleted"):
            raise HTTPException(404, "Case unavailable")
        if case.get("reference"):
            return case["reference"]
        code = reserve(tx, store, case_id)
        tx.update(ref, {"reference": code})
        return code

    return {"reference": ensure(store.transaction())}


def before_path(case_id, case):
    # Never substitute an arbitrary attachment for the original complaint.
    return next((p for p in case.get("imageUrls",[]) if isinstance(p,str) and
                 re.fullmatch(rf"caseFiles/{re.escape(case_id)}/(original|photo)_[0-4][.]jpg",p)),None)


def read_photo(path):
    try:
        loaded = media_store.read_bytes(path)
        if not loaded:
            raise ValueError("Missing photo")
        raw = loaded[0]
        if len(raw) > 10*1024*1024:
            raise ValueError()
        with Image.open(io.BytesIO(raw), formats=["JPEG", "PNG", "WEBP"]) as image:
            if image.width * image.height > 40000000:
                raise ValueError()
            image.load()
        return raw
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(422, "Proof missing or unreadable. Upload a new photo.") from exc


def validate_proof(path, case_id):
    if not path or not re.fullmatch(rf"caseFiles/{re.escape(case_id)}/proof_[a-f0-9]{{32}}[.]jpg",path):
        raise HTTPException(422,"Provide a new site photo")
    return read_photo(path)


def staged(tx, work, path, kind, payload, claims):
    if not path or not re.fullmatch(rf"caseFiles/{re.escape(payload.id)}/{kind}_[a-f0-9]{{32}}[.]jpg",path):
        raise HTTPException(422,"Upload a new photo for this case")
    doc = work.collection("uploads").document(path.split("/")[-1])
    data = doc.get(transaction=tx).to_dict() or {}
    if (data.get("uid")!=claims["uid"] or data.get("path")!=path or data.get("version")!=payload.version
            or (kind=="proof" and data.get("grant")!=claims.get("grantId"))):
        raise HTTPException(422,"Upload a new photo under your current assignment")
    read_photo(path)
    return doc,data


def valid_officer(tx, store, claims, case):
    if claims.get("role") != "Officer" or not claims.get("grantId"):
        return False
    grant = store.collection("staffAccess").document(claims["uid"]).get(transaction=tx).to_dict() or {}
    return (grant.get("active") is True and grant.get("grantId") == claims["grantId"]
            and all(case.get(k) and case[k] == grant.get(k) == claims.get(k)
                    for k in ("department", "jurisdiction")))


def conflict(case):
    raise HTTPException(409, {"status": canonical(case.get("status")), "version": case.get("version", 0)})


@router.post("/cases/change")
def change(payload: Change, claims=Depends(access.identity)):
    store, uid = access.db(), claims["uid"]
    ref = store.collection("cases").document(payload.id)
    target = payload.target

    @firestore.transactional
    def commit(tx):
        case = ref.get(transaction=tx).to_dict() or {}
        if not case or case.get("isDeleted"):
            raise HTTPException(404, "Case unavailable")
        before = canonical(case.get("status"))
        if payload.version != case.get("version", 0) or canonical(payload.current) != before:
            conflict(case)
        owner = store.collection("caseOwners").document(payload.id).get(transaction=tx).to_dict() or {}
        mine = owner.get("uid") == uid
        if not mine and not valid_officer(tx, store, claims, case):
            raise HTTPException(403, "This action is outside your grant")
        work = store.collection("workAssignments").document(ref.id)
        assignment = work.get(transaction=tx).to_dict() or {}
        if not mine and target != "note" and (assignment.get("uid") not in (None,uid) or assignment.get("to")):
            raise HTTPException(403,"Check the current owner and pending handoff")
        if not mine and assignment.get("uid") and assignment.get("grant")!=claims.get("grantId"):
            raise HTTPException(403,"Accept the assignment under your new grant")
        if target in ("on_hold","in_progress") and not payload.nextUpdate:
            raise HTTPException(422,"Provide the next review or update")
        if target=="on_hold" and not payload.publicReason:
            raise HTTPException(422,"Provide the blocker")
        if target=="rejected" and not payload.correction:
            raise HTTPException(422,"Provide correction instructions")
        if target=="reopened" and len(payload.remarks)<8:
            raise HTTPException(422,"Give a reason of at least 8 characters")
        if payload.disputePhoto and (target!="reopened" or before!="resolution_submitted"):
            raise HTTPException(422,"Dispute evidence requires a pending repair")
        if payload.rating is not None and target!="resolved":
            raise HTTPException(422,"Rate only a confirmed repair")
        kind = "status"
        if not mine and target in ("note", "response") and before in OFFICER:
            kind = target
        elif target not in (REPORTER if mine else OFFICER).get(before, []):
            raise HTTPException(403, "Action unavailable at this stage")
        after = before if kind != "status" else target
        version = payload.version + 1
        changes = {"version": version, "updatedAt": STAMP}
        public = {"kind": kind}
        source = "reporter" if mine else "officer"
        if payload.reviewedPriority:
            if mine or target != "response":
                raise HTTPException(403, "Staff reply required for a severity decision")
            changes.update(priority=payload.reviewedPriority.lower(), prioritySource="officer",
                           priorityReason=clean(payload.remarks))
            public["reviewedPriority"] = payload.reviewedPriority
        if kind == "status":
            changes.update(status=after, lastStatusChange=STAMP, decisionSource=source)
        if not mine:
            profile = store.collection("users").document(uid).get(transaction=tx).to_dict() or {}
            name = clean(profile.get("name") or "Department officer")[:80]
            if kind != "note":
                public.update(performerName=name, performerRole="Officer", department=case["department"])
                if not case.get("firstResponseAt"):
                    changes["firstResponseAt"] = STAMP
            if target in ("assigned","in_progress","resolution_submitted"):
                changes.update(acceptedDepartment=case["department"], assignedOfficer=name,
                               acceptedAt=case.get("acceptedAt") or STAMP, reviewDue=None)
            if target in ("rejected", "response"):
                public["message"] = clean(payload.remarks)
            if target == "rejected":
                    public["message"] += " · How to correct — " + clean(payload.correction)
                    changes["outcomeReason"] = public["message"]
            if target == "duplicate":
                if not payload.linkedReference:
                    raise HTTPException(422, "Provide the original case reference")
                link = store.collection("caseReferences").document(payload.linkedReference).get(transaction=tx).to_dict() or {}
                other_id = link.get("caseId")
                if not other_id or other_id == ref.id:
                    raise HTTPException(422, "Invalid original case")
                other = store.collection("cases").document(other_id).get(transaction=tx).to_dict() or {}
                if not other or other.get("isDeleted") or other.get("status") in ("duplicate","withdrawn","rejected"):
                    raise HTTPException(422, "Original unavailable")
                changes["linkedReference"] = public["linkedReference"] = payload.linkedReference
        for key in ("expectedFix", "nextUpdate"):
            when = getattr(payload, key)
            if when:
                if (mine or kind == "note" or target in ("rejected","duplicate","resolution_submitted")
                        or when.tzinfo is None or when <= datetime.now(timezone.utc)):
                    raise HTTPException(422, "Choose a future time for this officer update")
                changes[key] = public[key] = when
                changes[key + "Source"] = "officer"
        if payload.proof and target != "resolution_submitted":
            raise HTTPException(422, "Unexpected proof")
        if target == "resolution_submitted":
            if not payload.siteChecked or not payload.repairChecked or len(payload.remarks)<8:
                raise HTTPException(422,"Complete the site checklist and work notes")
            if not payload.grant or payload.grant!=claims.get("grantId"):
                raise HTTPException(403,"The field work grant changed")
            upload, staged_proof = staged(tx,work,payload.proof,"proof",payload,claims)
            changes.update(resolutionProofUrl=payload.proof, proofVersion=version,
                           reviewDue=datetime.now(timezone.utc)+timedelta(hours=72))
        if target=="reopened" and payload.disputePhoto:
            evidence, _ = staged(tx,work,payload.disputePhoto,"dispute",payload,claims)
        if target == "resolved":
            proof = case.get("resolutionProofUrl")
            if not proof or case.get("proofVersion") != payload.version:
                raise HTTPException(422, "A current proof event is required")
            event = ref.collection("events").document(f"v{payload.version:09d}").get(transaction=tx).to_dict() or {}
            if event.get("toStatus") != "resolution_submitted" or event.get("source") != "officer":
                raise HTTPException(422, "Missing staff proof event")
            validate_proof(proof, ref.id)
            changes.update(citizenConfirmedAt=STAMP, citizenRating=payload.rating)
        if target=="reopened":
            changes["reviewDue"] = datetime.now(timezone.utc)+timedelta(hours=24)
            changes.update(resolutionProofUrl=None, proofVersion=None, outcomeReason=None,
                           expectedFix=None, nextUpdate=None)
        if not case.get("reference"):
            changes["reference"] = reserve(tx, store, ref.id)
        if target in ("assigned","in_progress","resolution_submitted"):
            tx.set(work,{"uid":uid,"grant":claims["grantId"],"department":case["department"],
                         "jurisdiction":case["jurisdiction"],"unavailable":False,"remindedAt":None}, merge=True)
        if target=="resolution_submitted":
            tx.create(ref.collection("repairs").document(str(version)),{
                "version":version,"path":payload.proof,"before":staged_proof.get("before"),
                "reportedAt":case.get("createdAt"),"at":STAMP,"uploadedAt":staged_proof["at"],
                "actor":name,"department":case["department"],"source":staged_proof["source"],
                "workNote":clean(payload.remarks),"siteChecked":True,"repairChecked":True,
                "audit":{**staged_proof["audit"],"version":version},"reviewState":"pending"})
            tx.delete(upload)
        if before=="resolution_submitted" and target in ("resolved","reopened"):
            if payload.disputePhoto:
                tx.delete(evidence)
            repair = ref.collection("repairs").document(str(payload.version))
            tx.set(repair,{"version":payload.version,"path":case.get("resolutionProofUrl"),
                "decisionAt":STAMP, "reviewState":"confirmed" if target=="resolved" else "disagreed",
                "reason":payload.remarks if target=="reopened" else None,
                "disputePhoto":payload.disputePhoto, "rating":payload.rating},merge=True)
            if target=="resolved":
                changes["reviewDue"]=None
        if target=="reopened":
            changes["reopenCount"]=firestore.Increment(1)
        if target in ("withdrawn","duplicate","rejected"):
            tx.set(work,{"to":None,"from":None,"proposed":None,"toGrant":None},merge=True)
        if target in ("resolved", "rejected", "duplicate", "withdrawn", "resolution_submitted", "reopened"):
            changes.update(expectedFix=None, nextUpdate=None, expectedFixSource=None, nextUpdateSource=None)
        if kind != "note":
            if (not mine and case.get("nextUpdateSource") == "officer" and case.get("nextUpdate")
                    and case["nextUpdate"] < datetime.now(timezone.utc) and "nextUpdate" not in changes):
                changes.update(nextUpdate=None, nextUpdateSource=None)
            changes.update(lastActionAt=STAMP, lastActionKind=kind)
            for field in ("expectedFix", "nextUpdate"):
                old = case.get(field) if case.get(field + "Source") == "officer" else None
                new = changes.get(field)
                suffix = field[0].upper() + field[1:]
                if (old or new) and not case.get("original" + suffix):
                    changes["original" + suffix] = old or new
                if old and field in changes and old != new:
                    public["previous" + suffix] = old
                    public["missed" + suffix] = old < datetime.now(timezone.utc)
                    if new:
                        reason = payload.publicReason or public.get("message")
                        if not reason:
                            raise HTTPException(422, "Provide a public reason for the revised date")
                        public["revisionReason"] = changes["delayReason"] = clean(reason)
            if not mine and target == "on_hold":
                if payload.publicReason:
                    changes["delayReason"] = public["revisionReason"] = clean(payload.publicReason)
                else:
                    changes["delayReason"] = None
        actor = "anonymous" if mine and case.get("isAnonymous") else uid
        if target=="withdrawn":
            changes.update(title="Withdrawn report",description="",location="Area withheld",isAnonymous=True,
                           reporterId="anonymous",reporterName="Citizen",reporterHandle="@citizen",reporterAvatar="",
                           restricted=True,publishedImagePaths=[],latitude=firestore.DELETE_FIELD,
                           longitude=firestore.DELETE_FIELD,geopoint=firestore.DELETE_FIELD)
            tx.set(store.collection("caseDetails").document(ref.id),{"withdrawalReason":payload.remarks},merge=True)
        tx.update(ref, changes)
        append_event(tx, ref, version, source, before, after, actor, payload.remarks, **public)
        alerts.stage_notice(tx,store,ref.id,version,uid,after,kind,changes,assignment.get("uid"))
        return {"status": after, "version": version}

    with delivery.case_lock(payload.id):
        result=commit(store.transaction())
    alerts.dispatch(store,payload.id,result["version"])
    return result
