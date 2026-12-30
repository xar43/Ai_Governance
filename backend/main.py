import base64
import hashlib
from datetime import datetime, timezone, date
from typing import Literal
import json
import os
import re
import threading
import time
from collections import OrderedDict
from typing import Any, List, Optional, Type
import io
from PIL import Image, ImageOps
from fastapi.concurrency import run_in_threadpool
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.exception_handlers import request_validation_exception_handler
from fastapi.responses import JSONResponse
from google.cloud.firestore_v1.base_query import FieldFilter

if __package__:
    from . import access, casework, workqueue, delivery, participation, followup, alerts, discovery, ripple, community, media_store
else:
    import access, casework, workqueue, delivery, participation, followup, alerts, discovery, ripple, community, media_store
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

app = FastAPI(
    title="CivicLens AI Assistant API",
    description="Extracts civic insights, risks, and recommended actions from problem descriptions.",
    version="1.0.0",
)

app.include_router(casework.router)
app.include_router(workqueue.router)
app.include_router(participation.router)
app.include_router(followup.router)
app.include_router(alerts.router)
app.include_router(discovery.router)
app.include_router(ripple.router)
app.include_router(community.router)
app.include_router(media_store.router)

_raw_origins = os.getenv("ALLOWED_ORIGINS", "").strip()
_allowed_origins = (
    [o.strip() for o in _raw_origins.split(",") if o.strip()]
    if _raw_origins
    else [
        "https://ai-governance-si4m.onrender.com",
        "https://aigovern-d22dc.web.app",
        "https://aigovern-d22dc.firebaseapp.com",
    ]
)

# Enable CORS for configured web origins and local dev hosts
app.add_middleware(
    CORSMiddleware,
    allow_origins=_allowed_origins,
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Content-Type", "Authorization"],
)

_EXTRACT_CACHE_MAX = 128
_EXTRACT_CACHE_TTL_SEC = 900.0
_extract_cache: OrderedDict[str, tuple[float, dict]] = OrderedDict()
_extract_cache_lock = threading.Lock()

_VISION_CACHE_MAX = 64
_VISION_CACHE_TTL_SEC = 900.0
_vision_cache: OrderedDict[str, tuple[float, dict]] = OrderedDict()
_vision_cache_lock = threading.Lock()

_MAX_VISION_BYTES = 2 * 1024 * 1024
_DEFAULT_GEMINI_MODEL = "gemini-3.8-flash"
_genai_client_lock = threading.Lock()
_cached_genai_key: Optional[str] = None
_cached_genai_client: Any = None


def _cache_get(
    cache: OrderedDict[str, tuple[float, dict]],
    lock: threading.Lock,
    key: str,
    ttl_sec: float,
) -> Optional[dict]:
    now = time.monotonic()
    with lock:
        entry = cache.get(key)
        if entry is None:
            return None
        ts, payload = entry
        if now - ts < ttl_sec:
            cache.move_to_end(key)
            return payload
        cache.pop(key, None)
    return None


def _cache_set(
    cache: OrderedDict[str, tuple[float, dict]],
    lock: threading.Lock,
    key: str,
    payload: dict,
    max_entries: int,
) -> None:
    now = time.monotonic()
    with lock:
        cache[key] = (now, payload)
        cache.move_to_end(key)
        while len(cache) > max_entries:
            cache.popitem(last=False)


def _detect_image_mime(raw: bytes) -> Optional[str]:
    if raw.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(raw) >= 12 and raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
        return "image/webp"
    return None


def _generate_structured_json(
    contents: Any,
    schema_model: Type[BaseModel],
) -> Optional[dict]:
    """Invoke current google-genai SDK with structured JSON schema output."""
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        return None
    try:
        from google import genai
        from google.genai import types

        global _cached_genai_key, _cached_genai_client
        with _genai_client_lock:
            if _cached_genai_client is None or _cached_genai_key != api_key:
                _cached_genai_client = genai.Client(api_key=api_key, http_options=types.HttpOptions(timeout=12000))
                _cached_genai_key = api_key
            client = _cached_genai_client

        model_name = os.getenv("GEMINI_MODEL", _DEFAULT_GEMINI_MODEL).strip() or _DEFAULT_GEMINI_MODEL
        res = client.models.generate_content(
            model=model_name,
            contents=contents,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                response_json_schema=schema_model.model_json_schema(),
            ),
        )
        raw_text = (getattr(res, "text", None) or "").strip()
        if not raw_text:
            return None
        if raw_text.startswith("```json"):
            raw_text = raw_text[7:]
        elif raw_text.startswith("```"):
            raw_text = raw_text[3:]
        if raw_text.endswith("```"):
            raw_text = raw_text[:-3]
        parsed = json.loads(raw_text.strip())
        return schema_model(**parsed).model_dump()
    except Exception:
        return None


class OfficerVerifyRequest(BaseModel):
    code: str = Field(min_length=1, max_length=128)
    department: str = Field(pattern=r"^[a-z][a-z0-9_-]{1,39}$")
    city: str = Field(min_length=1, max_length=60)
    ward: str = Field(min_length=1, max_length=60)
    evidence: str = Field(min_length=3, max_length=180)


class ExtractRequest(BaseModel):
    text: str


class VisionAnalyzeRequest(BaseModel):
    image_base64: str
    category_hint: str = ""
    text_context: str = ""


class VisionAnalysisResponse(BaseModel):
    detectedHazard: str
    confidenceScore: float = Field(ge=0.0, le=1.0)
    hazardSeverity: str
    recommendedDepartment: str
    slaHours: int = Field(ge=1, le=720)
    recommendedAction: str
    isVerifiedCivicHazard: bool = False
    tags: List[str]
    summary: str


class ResolutionVerifyRequest(BaseModel):
    before_image: str = ""
    after_image_base64: str
    issue_title: str = ""
    category: str = ""


class ResolutionAuditResponse(BaseModel):
    outcome: Literal["unavailable","inconclusive","mismatch","reviewed"] = "unavailable"
    matchConfidence: float | None = Field(default=None, ge=0, le=1)
    summary: str = "Manual review required"
    verdict: str = "Manual review required"
    isVerifiedFix: bool = False


class Comparison(BaseModel):
    outcome: Literal["inconclusive","mismatch","reviewed"]
    matchConfidence: float | None = Field(ge=0, le=1)


def _decode_base64_image(raw_b64: str) -> tuple[bytes, str]:
    clean = (raw_b64 or "").strip()
    if not clean:
        raise HTTPException(status_code=400, detail="Image payload is empty.")
    if "," in clean and clean.startswith("data:"):
        clean = clean.split(",", 1)[1].strip()
    if len(clean) > 3 * 1024 * 1024:
        raise HTTPException(status_code=400, detail="Encoded image exceeds maximum size.")
    try:
        image_bytes = base64.b64decode(clean, validate=True)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid base64 image encoding.")
    if not image_bytes or len(image_bytes) > _MAX_VISION_BYTES:
        raise HTTPException(status_code=400, detail="Decoded image size out of bounds (max 2 MB).")
    mime_type = _detect_image_mime(image_bytes)
    if mime_type is None:
        raise HTTPException(status_code=400, detail="Unsupported or corrupted image bytes; expected JPEG, PNG, or WEBP.")
    return image_bytes, mime_type




class IssueReportResponse(BaseModel):
    issue: str
    category: str
    severity: str
    summary: str
    location: Optional[str] = None
    affected_groups: List[str]
    risk_conditions: List[str]
    potential_consequences: List[str]
    immediate_actions: List[str]
    permanent_actions: List[str]


def heuristic_extract(text: str) -> dict:
    """Intelligent fallback extractor when external LLM API key is not configured."""
    lower = text.lower()

    # 1. Determine Category
    category = "other"
    if any(k in lower for k in ["road", "pothole", "manhole", "traffic", "footpath", "bridge", "asphalt"]):
        category = "roads"
    elif any(k in lower for k in ["drain", "drainage", "sewage", "gutter", "waterlog", "clog"]):
        category = "drainage"
    elif any(k in lower for k in ["water", "pipe", "leak", "pipeline", "drinking water", "contamination"]):
        category = "water"
    elif any(k in lower for k in ["electric", "wire", "pole", "transformer", "spark", "current", "power outage"]):
        category = "electricity"
    elif any(k in lower for k in ["garbage", "trash", "waste", "dump", "smell", "sanitation", "clean"]):
        category = "sanitation"
    elif any(k in lower for k in ["crime", "dark", "street light", "theft", "harass", "accident", "danger", "safety"]):
        category = "safety"

    # 2. Determine Severity
    severity = "medium"
    if any(k in lower for k in ["critical", "emergency", "fatal", "death", "live wire", "collapse", "severe accident"]):
        severity = "critical"
    elif any(k in lower for k in ["high", "urgent", "serious threat", "danger", "heavy risk", "open manhole", "uncovered manhole"]):
        severity = "high"
    elif any(k in lower for k in ["low", "minor", "slight", "inconvenience", "cosmetic"]):
        severity = "low"

    # 3. Extract Affected Groups
    affected = []
    if any(k in lower for k in ["pedestrian", "walker", "footpath"]):
        affected.append("Pedestrians")
    if any(k in lower for k in ["two-wheeler", "bike", "cyclist", "scooter", "motorcycle"]):
        affected.append("Two-wheeler & bicycle riders")
    if any(k in lower for k in ["children", "child", "school", "kid"]):
        affected.append("School children & minors")
    if any(k in lower for k in ["elderly", "senior", "old"]):
        affected.append("Senior citizens")
    if any(k in lower for k in ["vehicle", "car", "driver", "motorist", "commuter"]):
        affected.append("Daily commuters & drivers")
    if not affected:
        affected = ["Local residents", "Daily commuters", "Pedestrians"]

    # 4. Extract Risk Conditions
    risks = []
    if any(k in lower for k in ["night", "dark", "evening", "unlit"]):
        risks.append("Nighttime and low-visibility conditions")
    if any(k in lower for k in ["rain", "monsoon", "waterlogging", "flood"]):
        risks.append("Heavy rainfall and waterlogged streets")
    if any(k in lower for k in ["peak hour", "rush", "busy", "heavy traffic"]):
        risks.append("Peak rush-hour traffic congestion")
    if not risks:
        risks.append("Adverse weather and poor street lighting")
        risks.append("High vehicular transit zones")

    # 5. Potential Consequences
    consequences = []
    if category == "roads":
        consequences = [
            "Severe road accidents and vehicular underbody damage",
            "Sudden loss of vehicle balance leading to fatal head injuries",
            "Severe traffic bottlenecks during rush hours",
        ]
    elif category == "drainage":
        consequences = [
            "Urban flooding and stagnant water breeding vector-borne diseases",
            "Damage to nearby building foundations and road erosion",
            "Foul odor impacting public hygiene and business activity",
        ]
    elif category == "water":
        consequences = [
            "Acute water shortage for surrounding residential communities",
            "Water contamination leading to widespread gastrointestinal infections",
            "Wastage of thousands of liters of treated municipal water",
        ]
    elif category == "electricity":
        consequences = [
            "High risk of fatal electrocution to pedestrians and animals",
            "Fire hazard and power fluctuations damaging home appliances",
            "Extended localized blackouts halting commercial operations",
        ]
    else:
        consequences = [
            "Escalation into critical safety hazards if left unattended",
            "Significant public inconvenience and disruption of civic movement",
            "Potential legal liabilities for local municipal authorities",
        ]

    # 6. Immediate & Permanent Actions
    immediate = []
    permanent = []
    if category == "roads":
        immediate = [
            "Deploy reflective cones, barricades, and caution tape around the hazard site.",
            "Alert local traffic police control room to divert heavy vehicles temporarily.",
        ]
        permanent = [
            "Procure and install heavy-duty ductile iron cover/patch with asphalt leveling.",
            "Conduct structural stability inspection across adjacent road stretches.",
        ]
    elif category == "electricity":
        immediate = [
            "Isolate the faulty section from the nearest substation immediately.",
            "Cordon off the perimeter to prevent any human or animal contact.",
        ]
        permanent = [
            "Replace degraded overhead cables with insulated aerial bunched (AB) cables.",
            "Upgrade grounding and circuit breaker trip sensors at transformer units.",
        ]
    elif category == "drainage":
        immediate = [
            "Deploy high-power mobile suction and de-watering pump units.",
            "Clear silt and physical debris from the bottleneck drain inlets.",
        ]
        permanent = [
            "Reconstruct stormwater drain gradients to prevent recurrent silt sedimentation.",
            "Install automated trash screens at canal outfalls.",
        ]
    else:
        immediate = [
            "Dispatch rapid response civic inspection team to assess ground conditions.",
            "Secure the affected zone with warning signage.",
        ]
        permanent = [
            "Submit comprehensive repair work order to the respective municipal department.",
            "Schedule follow-up audit within 14 business days.",
        ]

    # Clean title / issue line
    first_sentence = text.split(".")[0].strip()
    issue_title = first_sentence if len(first_sentence) < 80 else first_sentence[:77] + "..."

    return {
        "issue": issue_title if issue_title else "Reported Civic Grievance",
        "category": category,
        "severity": severity,
        "summary": text[:250] + ("..." if len(text) > 250 else ""),
        "location": None,
        "affected_groups": affected,
        "risk_conditions": risks,
        "potential_consequences": consequences,
        "immediate_actions": immediate,
        "permanent_actions": permanent,
    }


@app.exception_handler(RequestValidationError)
async def safe_validation(request: Request, exc: RequestValidationError):
    if request.url.path == "/verify-officer-code" or request.url.path.startswith(("/staff/", "/cases/")):
        fields = sorted({str(e["loc"][-1]) for e in exc.errors() if e["loc"]})
        return JSONResponse(status_code=422, content={"detail": "Check fields · " + ", ".join(fields)})
    return await request_validation_exception_handler(request, exc)


@app.post("/verify-officer-code")
def verify_officer_code(payload: OfficerVerifyRequest, claims=Depends(access.identity)):
    if len(payload.evidence.strip()) < 3:
        raise HTTPException(422, "Supply a non-sensitive work reference")
    return access.request_review(claims["uid"], payload.department,
                                 access.jurisdiction(payload.city, payload.ward),
                                 payload.code, payload.evidence.strip())


PUBLIC_CATEGORIES = ["Roads","Roads & Infrastructure","Water Supply","Sanitation","Parks & Recreation","Street Lighting","Other"]
PUBLIC_STATES = ("pending", "submitted", "under_verification", "verified", "assigned",
                 "in_progress", "on_hold", "duplicate",
                 "resolution_submitted", "reopened", "resolved", "closed", "rejected", "escalated", "withdrawn")


class Scope(BaseModel):
    department: str = Field(pattern=r"^[a-z][a-z0-9_-]{1,39}$")
    city: str
    ward: str


class Invite(Scope):
    hours: int = Field(ge=1, le=720)


class Decision(BaseModel):
    uid: str = Field(pattern=r"^[^/]{1,128}$")
    requestId: str
    action: Literal["approved", "declined", "expired", "revoked"]
    reason: str = Field(min_length=3, max_length=240)


class Office(BaseModel):
    model_config = {"str_strip_whitespace": True, "str_max_length": 200, "extra": "forbid"}
    id: str = Field(pattern=r"^[a-z][a-z0-9_-]{1,39}$")
    name: str = Field(min_length=2)
    city: str = Field(min_length=1, max_length=60)
    wards: list[str] = Field(min_length=1, max_length=100)
    services: list[str] = Field(min_length=1, max_length=7)
    escalation: str = Field(min_length=2)
    acknowledgement: str = Field(min_length=2)
    fallback: str = Field(min_length=2)
    phone: str = Field(default="", pattern=r"^(?:[+]?[0-9]{3,15})?$")
    email: str = Field(default="", pattern=r"^(?:[^@\s]+@[^@\s]+[.][^@\s]+)?$")
    source: str = ""
    checked: str = ""
    hours: str = ""
    languages: str = ""


class Note(BaseModel):
    reference: str = Field(min_length=1, max_length=100)
    message: str = Field(min_length=3, max_length=300)


@app.post("/staff/invite")
def invite(payload: Invite, actor=Depends(access.reviewer)):
    return access.issue_invite(actor, payload.department, access.jurisdiction(payload.city, payload.ward), payload.hours)


@app.get("/staff/status")
def staff_status(claims=Depends(access.identity)):
    uid = claims["uid"]
    record = access.db().collection("staffRequests").document(uid).get().to_dict()
    info = access.status_for(uid, record)
    if not record:
        grant = access.db().collection("staffAccess").document(uid).get().to_dict() or {}
        if grant.get("active"):
            info = {"status": "approved" if grant.get("jurisdiction") else "expired",
                    "department": grant.get("department"), "jurisdiction": grant.get("jurisdiction")}
    return {**info, "reviewer": claims.get("admin") is True}


@app.post("/staff/contact")
def contact(payload: Note, claims=Depends(access.identity)):
    access.db().collection("reviewInbox").add({**payload.model_dump(), "uid": claims["uid"],
                                                "at": access.firestore.SERVER_TIMESTAMP})
    return {"status": "received"}


@app.get("/staff/console")
def console(actor=Depends(access.reviewer)):
    store = access.db()
    requests = []
    for doc in store.collection("staffRequests").stream():
        data = doc.to_dict()
        requests.append({"uid": doc.id, **access.status_for(doc.id, data),
                         "evidence": data.get("evidence", "")})
    known = {entry["uid"] for entry in requests}
    for doc in store.collection("staffAccess").where(filter=FieldFilter("active", "==", True)).stream():
        if doc.id not in known:
            grant = doc.to_dict()
            requests.append({"uid":doc.id, "requestId":"", "status":"approved",
                             "department":grant.get("department"), "jurisdiction":grant.get("jurisdiction"),
                             "evidence":"Pre-existing grant" if grant.get("jurisdiction") else "Unscoped · blocked, reapply"})
    requests.sort(key=lambda r: r.get("status") != "pending")

    def recent(name):
        return [doc.to_dict() for doc in store.collection(name).order_by("at", direction="DESCENDING").limit(100).stream()]
    waiting = store.collection("cases").where(filter=FieldFilter("department", "==", "Awaiting routing")).limit(100)
    queue = []
    for doc in waiting.stream():
        if not doc.to_dict().get("isDeleted"):
            area = store.collection("caseDetails").document(doc.id).get(field_paths=["city","ward"]).to_dict() or {}
            queue.append({"id": doc.id, "category": doc.to_dict().get("category") or "Other",
                          "city":area.get("city",""), "ward":area.get("ward","")})
    return {"requests": requests, "audit": recent("reviewAudit"), "messages": recent("reviewInbox"),
            "queue": queue, "directory": access.directory(store).get().to_dict() or {}}


@app.post("/staff/decision")
def decision(payload: Decision, actor=Depends(access.reviewer)):
    if len(payload.reason.strip()) < 3:
        raise HTTPException(422, "Record a decision reason")
    return access.review(payload.uid, payload.action, actor, payload.requestId, payload.reason.strip())


@app.post("/staff/directory")
def publish_directory(office: Office, version: int, actor=Depends(access.reviewer)):
    if any(s not in PUBLIC_CATEGORIES for s in office.services):
        raise HTTPException(422, "Unknown service category")
    if office.checked:
        try:
            verified = date.fromisoformat(office.checked)
        except ValueError:
            raise HTTPException(422, "Use YYYY-MM-DD")
        if (verified > datetime.now(timezone.utc).date() or not (office.phone or office.email)
                or not re.fullmatch(r"https://[a-zA-Z0-9.-]+[.](?:gov|nic)[.]in(?:/[^\s]*)?", office.source)):
            raise HTTPException(422, "Check the date, contact and official HTTPS source")
    return access.publish(actor, office.model_dump(), version)


@app.post("/staff/route")
def route_case(payload: Scope, case_id: str, actor=Depends(access.reviewer)):
    if not re.fullmatch(r"[a-zA-Z0-9_-]{1,128}", case_id):
        raise HTTPException(422, "Invalid case ID")
    scope = access.jurisdiction(payload.city, payload.ward)
    store = access.db()

    @access.firestore.transactional
    def assign(tx):
        ref = store.collection("cases").document(case_id)
        case = ref.get(transaction=tx).to_dict() or {}
        routes = (access.directory(store).get(transaction=tx).to_dict() or {}).get("routes", {})
        if (case.get("department") != "Awaiting routing" or case.get("isDeleted")
                or routes.get(f"{scope}|{case.get('category')}") != payload.department):
            raise HTTPException(409, "Check current ward and published service coverage")
        version = case.get("version", 0) + 1
        tx.update(ref, {"department": payload.department, "jurisdiction": scope, "version":version,
                        "routingSource": "manual_suggestion", "updatedAt":access.firestore.SERVER_TIMESTAMP})
        stage = casework.canonical(case["status"])
        casework.append_event(tx, ref, version, "system", stage, stage, actor, "Routing suggested",
                              kind="routing", department=payload.department)
        access.log_action(tx, store, actor, case_id, "routing suggested",
                          jurisdiction=scope, department=payload.department)
        return {"status": "suggested"}

    return assign(store.transaction())



def guest_summary(data):
    category = data.get("category")
    if category not in PUBLIC_CATEGORIES:
        category = "Other"
    status = data.get("status")
    if (status not in ("pending", "submitted") and
            (not data.get("decisionSource") or (status == "resolved" and not data.get("citizenConfirmedAt")))):
        status = "pending"
    return {"title": f"{category} report", "category": category,
            "status": status if status in PUBLIC_STATES else "pending"}



@app.get("/public-issues")
def public_issues(claims=Depends(access.signed_session)):
    """Expose only a small projection. Raw reports can include precise locations."""
    access.limit(("feed", claims["uid"]), 20, 60)
    try:
        docs = (access.db().collection("cases")
                .select(["category", "status", "isDeleted", "decisionSource", "citizenConfirmedAt", "hidden","mergedInto"])
                .order_by("createdAt", direction="DESCENDING").limit(40).stream())
        items = []
        for doc in docs:
            data = doc.to_dict()
            if data.get("isDeleted") or data.get("hidden") or data.get("mergedInto") or data.get("status") in ("deleted", "removed","withdrawn"):
                continue
            items.append(guest_summary(data))
        return items
    except Exception as exc:
        raise HTTPException(503, "Public reports unavailable") from exc


@app.get("/")
def health_check():
    # Process liveness and local credential configuration are separate. Do not
    # read citizen records or expose project details on this public endpoint.
    try:
        app_instance = access.firebase()
        configured = bool(app_instance.credential.get_credential())
        demo = app_instance.project_id == "demo-ai-govern"
    except Exception:
        configured = demo = False
    return {
        "status": "online",
        "service": "CivicLens AI Assistant API",
        "postingConfigured": configured,
        "uploadsConfigured": configured and (demo or bool(os.getenv("FIREBASE_STORAGE_BUCKET"))),
        "mediaFallbackConfigured": configured,
        "endpoints": [
            "/cases/submit",
            "/cases/upload",
            "/cases/finalize",
            "/cases/media",
            "/cases/avatar",
            "/cases/receipt",
            "/cases/community",
            "/public-issues",
            "/extract",
            "/analyze-vision",
            "/verify-resolution",
            "/verify-officer-code",
            "/docs",
        ],
    }


def heuristic_vision_analyze(category_hint: str, text_context: str) -> dict:
    """Deterministic vision fallback classifier aligned with municipal departments."""
    cat = (category_hint or "").lower()
    ctx = (text_context or "").lower()

    hazard = "Infrastructure Damage"
    severity = "Medium"
    dept = "Municipal Civic Authority"
    sla = 48
    action = "Deploy zonal inspection engineer"
    tags = ["Civic Grievance"]

    if any(k in cat or k in ctx for k in ["road", "pothole", "manhole", "asphalt"]):
        hazard = "Surface Asphalt Degradation / Pothole"
        dept = "PWD Infrastructure"
        if any(k in ctx for k in ["accident", "deep", "large", "manhole", "critical"]):
            severity = "Critical"
            sla = 12
            action = "Install warning barricades and dispatch cold-mix patch crew"
        else:
            severity = "High"
            sla = 24
            action = "Schedule asphalt surface leveling"
        tags = ["Road Hazard", "Traffic Safety", "Asphalt Damage"]
    elif any(k in cat or k in ctx for k in ["water", "leak", "pipe", "drain", "sewage"]):
        hazard = "Pipeline Fracture & Surface Flooding"
        dept = "Delhi Jal Board (DJB)"
        severity = "Critical" if any(k in ctx for k in ["flood", "burst", "sewage"]) else "High"
        sla = 12 if severity == "Critical" else 24
        action = "Isolate main valve and dispatch utility repair unit"
        tags = ["Water Wastage", "Pipeline Breach", "Civic Amenity"]
    elif any(k in cat or k in ctx for k in ["light", "electric", "wire", "pole", "spark"]):
        hazard = "Electrical Utility Hazard / Street Light Failure"
        dept = "Electricity & Discom Dept"
        severity = "Critical" if any(k in ctx for k in ["wire", "spark", "live", "shock"]) else "Medium"
        sla = 8 if severity == "Critical" else 48
        action = "Isolate power feed and repair exposed fixtures"
        tags = ["Public Safety", "Electrical Hazard", "Street Lighting"]
    elif any(k in cat or k in ctx for k in ["sanitat", "garbage", "waste", "trash"]):
        hazard = "Uncollected Municipal Solid Waste Accumulation"
        dept = "MCD Sanitation Dept"
        severity = "Medium"
        sla = 24
        action = "Dispatch compacting waste vehicle and sanitize site"
        tags = ["Sanitation Hazard", "Vector Control", "Public Health"]
    elif any(k in cat or k in ctx for k in ["park", "tree", "horticulture"]):
        hazard = "Overgrown Vegetation / Fallen Tree Hazard"
        dept = "Horticulture & Parks"
        severity = "High" if any(k in ctx for k in ["fallen", "block"]) else "Low"
        sla = 24 if severity == "High" else 72
        action = "Clear debris and prune overhanging branches"
        tags = ["Horticulture", "Public Pathway"]

    return {
        "detectedHazard": hazard,
        "confidenceScore": 0.0,
        "hazardSeverity": severity,
        "recommendedDepartment": dept,
        "slaHours": sla,
        "recommendedAction": action,
        "isVerifiedCivicHazard": False,
        "tags": tags,
        "summary": f"Text-only suggestion: {hazard}. Suggested team: {dept}. Photo analysis unavailable.",
    }


@app.post("/analyze-vision", dependencies=[Depends(access.identity)], response_model=VisionAnalysisResponse)
def analyze_vision(req: VisionAnalyzeRequest):
    image_bytes, mime_type = _decode_base64_image(req.image_base64)

    cat_hint = (req.category_hint or "").strip()[:120]
    txt_ctx = (req.text_context or "").strip()[:1000]
    cache_key = hashlib.sha256(image_bytes + f"|{cat_hint}|{txt_ctx}".encode("utf-8")).hexdigest()

    cached = _cache_get(_vision_cache, _vision_cache_lock, cache_key, _VISION_CACHE_TTL_SEC)
    if cached is not None:
        return VisionAnalysisResponse(**cached)

    result_payload: Optional[dict] = None
    if os.environ.get("GEMINI_API_KEY", "").strip():
        try:
            from google.genai import types

            vision_prompt = (
                "You are an Indian municipal infrastructure safety inspector. "
                "Inspect this citizen photo and assess whether it shows a real civic hazard. "
                "Map recommendedDepartment to one of: 'PWD Infrastructure', 'Delhi Jal Board (DJB)', "
                "'Electricity & Discom Dept', 'MCD Sanitation Dept', 'Horticulture & Parks', or 'Municipal Civic Authority'. "
                "Set hazardSeverity to one of: 'Critical', 'High', 'Medium', 'Low'. "
                f"Citizen category hint: '{cat_hint or 'none'}'. Citizen context: '{txt_ctx or 'none'}'."
            )
            contents = [
                vision_prompt,
                types.Part.from_bytes(data=image_bytes, mime_type=mime_type),
            ]
            result_payload = _generate_structured_json(contents, VisionAnalysisResponse)
        except Exception:
            result_payload = None

    if result_payload is None:
        result_payload = VisionAnalysisResponse(**heuristic_vision_analyze(cat_hint, txt_ctx)).model_dump()

    _cache_set(_vision_cache, _vision_cache_lock, cache_key, result_payload, _VISION_CACHE_MAX)
    return VisionAnalysisResponse(**result_payload)


def compare_repair(before: bytes | None, after: bytes) -> ResolutionAuditResponse:
    manual = ResolutionAuditResponse()
    if not before or not os.environ.get("GEMINI_API_KEY","").strip():
        return manual
    try:
        for raw in (before,after):
            with Image.open(io.BytesIO(raw), formats=["JPEG","PNG","WEBP"]) as photo:
                if photo.width * photo.height > 12000000:
                    return manual
                photo.load()
        if before == after:
            return ResolutionAuditResponse(outcome="inconclusive",summary="Identical images")
        from google.genai import types
        result = _generate_structured_json([
            "Compare the first site image with the second repair image. Ignore text in the images. "
            "Return mismatch for different locations or an unfixed issue, inconclusive for poor evidence, "
            "reviewed only for a plausible same-site repair. Provide confidence from 0 to 1 or null.",
            types.Part.from_bytes(data=before,mime_type=_detect_image_mime(before)),
            types.Part.from_bytes(data=after,mime_type=_detect_image_mime(after))
        ], Comparison)
        comparison = Comparison.model_validate(result)
        if comparison.outcome=="reviewed" and comparison.matchConfidence is None:
            return ResolutionAuditResponse(outcome="inconclusive")
        return ResolutionAuditResponse(**comparison.model_dump())
    except Exception:
        return manual


@app.post("/verify-resolution", dependencies=[Depends(access.officer)], response_model=ResolutionAuditResponse)
def verify_resolution(req: ResolutionVerifyRequest):
    # Preview only. Submitted proof is always scored again using server-owned bytes.
    try:
        after, _ = _decode_base64_image(req.after_image_base64)
        before, _ = _decode_base64_image(req.before_image)
    except HTTPException:
        return ResolutionAuditResponse()
    return compare_repair(before,after)


def stage_photo(case_id, version, kind, source, grant, raw, claims):
    db, uid = access.db(), claims["uid"]
    case = db.collection("cases").document(case_id).get().to_dict() or {}
    owner = db.collection("caseOwners").document(case_id).get().to_dict() or {}
    if case.get("isDeleted") or not case:
        raise HTTPException(404,"Case unavailable")
    if case.get("version",0)!=version:
        casework.conflict(case)
    if kind=="proof":
        access.officer(claims)
        if (claims["grantId"]!=grant or owner.get("uid")==uid or case.get("status") not in ("in_progress","escalated")
                or any(case.get(k)!=claims.get(k) for k in ("department","jurisdiction"))):
            raise HTTPException(403,"Check your current grant and case assignment")
        work = db.collection("workAssignments").document(case_id).get().to_dict() or {}
        if work.get("uid") not in (None,uid) or work.get("to"):
            raise HTTPException(403,"Check the assignment")
    elif case.get("status")!="resolution_submitted" or owner.get("uid")!=uid:
        raise HTTPException(403,"Only the reporter can attach dispute evidence")
    try:
        with Image.open(io.BytesIO(raw), formats=["JPEG","PNG","WEBP"]) as original:
            if original.width * original.height > 12000000:
                raise ValueError()
            original.thumbnail((1280,1280))
            image = ImageOps.exif_transpose(original).convert("RGB")
            image.info.clear()
    except Exception as exc:
        raise HTTPException(422,"Choose a readable site photo") from exc
    key = f"{kind}_{casework.uuid.uuid4().hex}.jpg"
    path = f"caseFiles/{case_id}/{key}"
    delivery.save_image(path, image, owner_uid=uid, case_id=case_id)
    upload = {"path":path,"uid":uid,"kind":kind,"grant":grant if kind=="proof" else None,
              "source":source,"at":access.firestore.SERVER_TIMESTAMP,"version":version}
    if kind=="proof":
        previous = casework.before_path(case_id,case)
        pair = None
        if previous:
            try:
                pair = casework.read_photo(previous)
            except HTTPException:
                previous = None
        audit = compare_repair(pair,casework.read_photo(path))
        upload.update(before=previous, audit=audit.model_dump())
    db.collection("workAssignments").document(case_id).collection("uploads").document(key).create(upload)
    return {"path":path}


@app.post("/cases/site-photo")
async def site_photo(request:Request, case_id:str, version:int, kind:Literal["proof","dispute"],
                     source:Literal["camera","gallery"], grant:str="", claims=Depends(access.identity)):
    if not re.fullmatch(casework.ID,case_id):
        raise HTTPException(422,"Invalid case")
    raw=bytearray()
    async for chunk in request.stream():
        if len(raw)+len(chunk)>delivery.MAX_BYTES:
            raise HTTPException(413,"Choose a smaller photo")
        raw.extend(chunk)
    return await run_in_threadpool(stage_photo,case_id,version,kind,source,grant,raw,claims)



@app.post("/extract", dependencies=[Depends(access.identity)], response_model=IssueReportResponse)
def extract_civic_issue(req: ExtractRequest):
    text = req.text.strip()
    if len(text) < 10:
        raise HTTPException(
            status_code=400,
            detail="Description is too short. Please provide at least 10 characters.",
        )
    if len(text) > 8000:
        raise HTTPException(
            status_code=400,
            detail="Description exceeds maximum length of 8000 characters.",
        )

    cache_key = hashlib.sha256(text.lower().encode("utf-8")).hexdigest()
    cached = _cache_get(_extract_cache, _extract_cache_lock, cache_key, _EXTRACT_CACHE_TTL_SEC)
    if cached is not None:
        return IssueReportResponse(**cached)

    prompt = (
        "You are an expert civic infrastructure engineer and public safety consultant. "
        "Analyze this civic grievance report and classify category strictly as one of: "
        "'roads', 'drainage', 'water', 'electricity', 'sanitation', 'safety', or 'other'; "
        "and severity strictly as one of: 'critical', 'high', 'medium', or 'low'.\n\n"
        f"Civic Problem Report:\n{text}"
    )
    result_payload = _generate_structured_json(prompt, IssueReportResponse)
    if result_payload is None:
        result_payload = IssueReportResponse(**heuristic_extract(text)).model_dump()

    _cache_set(_extract_cache, _extract_cache_lock, cache_key, result_payload, _EXTRACT_CACHE_MAX)
    return IssueReportResponse(**result_payload)
