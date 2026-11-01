import os
import re
from typing import List, Optional
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

app = FastAPI(
    title="CivicLens AI Assistant API",
    description="Extracts civic insights, risks, and recommended actions from problem descriptions.",
    version="1.0.0",
)

# Enable CORS for Flutter web / emulator / mobile app
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class ExtractRequest(BaseModel):
    text: str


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
    elif any(k in lower for k in ["high", "urgent", "serious threat", "danger", "heavy risk", "open manhole"]):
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


@app.get("/")
def health_check():
    return {
        "status": "online",
        "service": "CivicLens AI Assistant API",
        "endpoints": ["/extract", "/docs"],
    }


@app.post("/extract", response_model=IssueReportResponse)
async def extract_civic_issue(req: ExtractRequest):
    text = req.text.strip()
    if len(text) < 10:
        raise HTTPException(
            status_code=400,
            detail="Description is too short. Please provide at least 10 characters.",
        )

    # Optional: If GEMINI_API_KEY is provided in environment, query Gemini LLM
    api_key = os.environ.get("GEMINI_API_KEY")
    if api_key:
        try:
            import json
            import google.generativeai as genai

            genai.configure(api_key=api_key)
            model = genai.GenerativeModel("gemini-1.5-flash")

            prompt = f"""
You are an expert civic infrastructure engineer and public safety consultant.
Analyze this civic problem report and output ONLY a valid JSON object with these exact keys:
{{
  "issue": "short clear title of the issue",
  "category": "roads" | "drainage" | "water" | "electricity" | "sanitation" | "safety" | "other",
  "severity": "critical" | "high" | "medium" | "low",
  "summary": "2-3 sentences concise professional overview",
  "location": "location mentioned in text or null",
  "affected_groups": ["list of citizen groups affected"],
  "risk_conditions": ["environmental or situational conditions worsening the risk"],
  "potential_consequences": ["direct consequences if unresolved"],
  "immediate_actions": ["quick safety steps to take within 24 hours"],
  "permanent_actions": ["long term civil engineering/governance solutions"]
}}

Civic Problem Report:
"{text}"
"""
            res = model.generate_content(prompt)
            raw_text = res.text.strip()
            # Clean markdown codeblocks if returned
            if raw_text.startswith("```json"):
                raw_text = raw_text[7:]
            if raw_text.startswith("```"):
                raw_text = raw_text[3:]
            if raw_text.endswith("```"):
                raw_text = raw_text[:-3]

            parsed = json.loads(raw_text.strip())
            return IssueReportResponse(**parsed)
        except Exception:
            # Fallback to local heuristic extractor on any LLM failure
            pass

    # Use built-in heuristic civic extractor
    data = heuristic_extract(text)
    return IssueReportResponse(**data)
