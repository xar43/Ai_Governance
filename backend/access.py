import hashlib
import secrets
"""Firebase identity and staff grants. No service credentials in the client."""
import argparse
import os
import threading
import time
import uuid
from collections import OrderedDict

import json
import firebase_admin
from firebase_admin import auth, credentials, firestore
from google.auth.credentials import AnonymousCredentials
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer


_lock = threading.Lock()
_windows = OrderedDict()
_bearer = HTTPBearer(auto_error=False)


def _inline_credentials():
    for name in (
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        "GOOGLE_APPLICATION_CREDENTIALS_JSON",
        "GOOGLE_APPLICATION_CREDENTIALS",
    ):
        raw = (os.getenv(name) or "").strip()
        if not raw or not raw.startswith("{"):
            continue
        info = json.loads(raw)
        if not isinstance(info, dict):
            raise ValueError(f"Invalid Firebase service account JSON in {name}")
        return info, credentials.Certificate(info)
    return None, None


def firebase():
    with _lock:
        try:
            return firebase_admin.get_app()
        except ValueError:
            info, cert = _inline_credentials()
            project = (os.getenv("FIREBASE_PROJECT_ID") or "").strip()
            if not project and info:
                project = str(info.get("project_id") or "").strip()
            if not project:
                raise ValueError("Missing Firebase project")
            if project.startswith("demo-") or any(os.getenv(name) for name in ("FIREBASE_AUTH_EMULATOR_HOST", "FIRESTORE_EMULATOR_HOST")):
                if (project != "demo-ai-govern"
                        or os.getenv("FIREBASE_AUTH_EMULATOR_HOST") != "127.0.0.1:9099"
                        or os.getenv("FIRESTORE_EMULATOR_HOST") != "127.0.0.1:8080"):
                    raise ValueError("Expected the isolated demo emulators")
                return firebase_admin.initialize_app(AnonymousCredentials(), {"projectId": project})
            if cert is not None:
                return firebase_admin.initialize_app(cert, {"projectId": project})
            return firebase_admin.initialize_app(options={"projectId": project})


def db():
    return firestore.client(app=firebase())


def limit(key, maximum, seconds):
    """Bound memory and serialize updates across FastAPI worker threads."""
    now = time.monotonic()
    with _lock:
        start, count = _windows.get(key, (now, 0))
        if now - start >= seconds:
            start, count = now, 0
        if count >= maximum:
            raise HTTPException(429, "Try again later", headers={
                "Retry-After": str(max(1, int(seconds - (now - start)) + 1))
            })
        _windows[key] = (start, count + 1)
        _windows.move_to_end(key)
        if len(_windows) > 10000:
            _windows.popitem(last=False)


def signed_session(request: Request, credentials: HTTPAuthorizationCredentials = Depends(_bearer)):
    ip = request.client.host if request.client else "unknown"
    limit(("ip", ip), 120, 60)
    if not credentials:
        raise HTTPException(401, "Firebase sign-in required", headers={"WWW-Authenticate": "Bearer"})
    try:
        app = firebase()
    except Exception as exc:
        raise HTTPException(503, "Identity service is not configured") from exc
    try:
        claims = auth.verify_id_token(credentials.credentials, app=app, check_revoked=True)
    except (auth.InvalidIdTokenError, auth.UserDisabledError, auth.UserNotFoundError, ValueError) as exc:
        raise HTTPException(401, "Invalid or expired credentials") from exc
    except Exception as exc:
        raise HTTPException(503, "Identity verification unavailable") from exc
    return claims


def identity(request: Request, claims=Depends(signed_session)):
    if claims.get("firebase", {}).get("sign_in_provider") in (None, "anonymous"):
        raise HTTPException(403, "Registered account required")
    if request.url.path == "/verify-officer-code":
        ip = request.client.host if request.client else "unknown"
        limit(("invite-ip", ip), 30, 300)
        limit(("invite", claims["uid"]), 10, 300)
    elif request.url.path == "/cases/media":
        limit(("media", claims["uid"]), 120, 60)
    elif request.url.path.startswith("/cases/"):
        limit(("cases", claims["uid"]), 60, 60)
    else:
        limit(("ai", claims["uid"]), 30, 60)
    return claims


def officer(claims=Depends(identity)):
    if claims.get("role") != "Officer" or not claims.get("grantId") or not claims.get("department"):
        raise HTTPException(403, "Officer approval required")
    try:
        record = db().collection("staffAccess").document(claims["uid"]).get().to_dict() or {}
    except Exception as exc:
        raise HTTPException(503, "Officer verification unavailable") from exc
    if (record.get("active") is not True or record.get("department") != claims["department"]
            or not claims.get("jurisdiction") or record.get("jurisdiction") != claims["jurisdiction"]
            or record.get("grantId") != claims["grantId"]):
        raise HTTPException(403, "Officer access inactive")
    return claims


def require_reviewer(claims):
    if claims.get("admin") is not True:
        raise HTTPException(403, "Reviewer access required")
    live = auth.get_user(claims["uid"], app=firebase())
    if live.disabled or (live.custom_claims or {}).get("admin") is not True:
        raise HTTPException(403, "Reviewer access ended")
    return claims["uid"]


def reviewer(claims=Depends(identity)):
    return require_reviewer(claims)


def directory(store):
    return store.collection("routing").document("live")


def normalized(value):
    return " ".join(value.strip().lower().split())


def jurisdiction(city, ward):
    parts = [normalized(x) for x in (city, ward)]
    if (any(not part or "|" in part or len(part)>60 for part in parts)
            or any(c in parts[1] for c in ",/;")):
        raise HTTPException(422, "Enter one city and ward")
    return "|".join(parts)


def build_routes(offices):
    routes = {}
    for key, office in offices.items():
        if not office.get("wards") or not office.get("services") or not office.get("city"):
            raise HTTPException(422, "Missing city, ward or service mapping")
        for ward in office["wards"]:
            scope = jurisdiction(office["city"], ward)
            for category in office["services"]:
                route = f"{scope}|{category}"
                if route in routes:
                    raise HTTPException(409, f"Overlapping coverage for {route}")
                routes[route] = key
    return routes


def covered(config, department, scope):
    office = config.get("offices", {}).get(department)
    return bool(office and any(jurisdiction(office["city"], w) == scope for w in office["wards"]))


def log_action(tx, store, actor, subject, action, **fields):
    tx.create(store.collection("reviewAudit").document(), {
        "actor": actor, "subject": subject, "action": action,
        "at": firestore.SERVER_TIMESTAMP, **fields,
    })


def publish(actor, office, version):
    store = db()
    ref = directory(store)

    @firestore.transactional
    def commit(tx):
        config = ref.get(transaction=tx).to_dict() or {}
        if config.get("version", 0) != version:
            raise HTTPException(409, "Directory changed. Refresh before saving.")
        offices = config.get("offices", {})
        key = office["id"]
        if key in offices and normalized(offices[key]["city"]) != normalized(office["city"]):
            raise HTTPException(409, "A new city requires a new office ID")
        offices[key] = office
        if len(offices) > 100 or sum(len(x["wards"])*len(x["services"]) for x in offices.values()) > 2000:
            raise HTTPException(422, "Directory capacity exceeded")
        routes = build_routes(offices)
        tx.set(ref, {"version": version + 1, "offices": offices, "routes": routes})
        log_action(tx, store, actor, key, "published", version=version + 1)
        return {"version": version + 1}

    return commit(store.transaction())


def invite_key(code):
    return hashlib.sha256(code.strip().upper().encode()).hexdigest()


def issue_invite(actor, department, scope, hours):
    store = db()
    if not covered(directory(store).get().to_dict() or {}, department, scope):
        raise HTTPException(409, "Publish the department and ward first")
    code = secrets.token_hex(16).upper()
    record = {"department": department, "jurisdiction": scope,
              "expiresAt": int(time.time()) + hours * 3600, "issuer": actor}
    batch = store.batch()
    batch.create(store.collection("staffInvites").document(invite_key(code)), record)
    log_action(batch, store, actor, department, "invited", jurisdiction=scope, expiresAt=record["expiresAt"])
    batch.commit()
    return {"code": code, "expiresAt": record["expiresAt"]}


def request_review(uid, department, scope, code, evidence):
    store = db()
    invite = store.collection("staffInvites").document(invite_key(code))
    pending = store.collection("staffRequests").document(uid)

    @firestore.transactional
    def submit(tx):
        invitation = invite.get(transaction=tx).to_dict() or {}
        if (invitation.get("department") != department or invitation.get("jurisdiction") != scope
                or invitation.get("expiresAt", 0) <= time.time() or invitation.get("usedBy")):
            raise HTTPException(403, "Invalid, used or expired invitation")
        if not covered(directory(store).get(transaction=tx).to_dict() or {}, department, scope):
            raise HTTPException(409, "Coverage changed")
        if not store.collection("users").document(uid).get(transaction=tx).exists:
            raise HTTPException(409, "Complete your profile before applying")
        prior = pending.get(transaction=tx).to_dict() or {}
        staff = store.collection("staffAccess").document(uid).get(transaction=tx).to_dict() or {}
        if (staff.get("active") and staff.get("jurisdiction")) or (prior.get("status") == "pending" and prior["expiresAt"] > time.time()):
            raise HTTPException(409, "Access already active or under review")
        if prior.get("status") == "pending":
            log_action(tx, store, "system", uid, "expired", requestId=prior["requestId"])
        elif prior and not prior.get("status"):
            log_action(tx, store, "system", uid, "legacy request superseded", department=prior.get("department"))
        fields = {"department": department, "jurisdiction": scope, "expiresAt": invitation["expiresAt"],
                  "requestId": uuid.uuid4().hex}
        tx.update(invite, {"usedBy": uid, "usedAt": firestore.SERVER_TIMESTAMP})
        tx.set(pending, {**fields, "status": "pending", "evidence": evidence, "invite": invite.id,
                         "requestedAt": firestore.SERVER_TIMESTAMP})
        log_action(tx, store, uid, uid, "pending", **fields)
        return {"status": "pending", **fields}

    return submit(store.transaction())


def review(uid, action, actor, request_id, reason):
    """Decisions are compare-and-set. A grant is unusable without matching signed claims."""
    if uid == actor:
        raise HTTPException(403, "Another reviewer must decide your request")
    store = db()
    staff = store.collection("staffAccess").document(uid)
    profile = store.collection("users").document(uid)
    pending = store.collection("staffRequests").document(uid)

    @firestore.transactional
    def decide(tx):
        record = pending.get(transaction=tx).to_dict() or {}
        grant = staff.get(transaction=tx).to_dict() or {}
        if request_id != record.get("requestId", ""):
            raise HTTPException(409, "Stale review. Refresh the queue.")
        status = action
        if action == "revoked":
            if not grant.get("active") and record.get("status") != "approved":
                raise HTTPException(409, "No active grant")
            record.setdefault("department", grant.get("department"))
            record.setdefault("jurisdiction", grant.get("jurisdiction"))
        elif record.get("status") != "pending":
            raise HTTPException(409, "Only a current scoped request may be reviewed")
        elif record.get("expiresAt", 0) <= time.time():
            status = "expired"
        elif action == "approved":
            invite = store.collection("staffInvites").document(record["invite"]).get(transaction=tx).to_dict() or {}
            config = directory(store).get(transaction=tx).to_dict() or {}
            if (invite.get("usedBy") != uid or not record.get("evidence")
                    or any(invite.get(k) != record[k] for k in ("department", "jurisdiction", "expiresAt"))
                    or not covered(config, record["department"], record["jurisdiction"])
                    or not profile.get(transaction=tx).exists):
                raise HTTPException(409, "Scope, profile or evidence no longer valid")
        scope = {k: record.get(k) for k in ("department", "jurisdiction")}
        change = {"status": status, "reviewedAt": firestore.SERVER_TIMESTAMP, "reviewer": actor}
        if status in ("approved", "revoked"):
            grant_id = uuid.uuid4().hex
            change["grantId"] = grant_id
            tx.set(staff, {**scope, "active": status == "approved", "grantId": grant_id,
                           "updatedAt": firestore.SERVER_TIMESTAMP})
            tx.update(profile, {"role": "Officer" if status == "approved" else "Citizen",
                                "assignedDepartment": scope["department"] if status == "approved" else None})
        tx.set(pending, {**scope, **change}, merge=True)
        log_action(tx, store, actor, uid, status, requestId=request_id, reason=reason, **scope)
        return {**scope, **change}

    result = decide(store.transaction())
    if result["status"] in ("approved", "revoked"):
        sync_claims(uid)
    return {"status": result["status"]}


def sync_claims(uid):
    # Retryable after an Auth outage. Revocation always closes the database first.
    staff = db().collection("staffAccess").document(uid)
    for _ in range(3):
        grant = staff.get().to_dict() or {}
        claims = dict(auth.get_user(uid, app=firebase()).custom_claims or {})
        for key in ("officer", "role", "department", "jurisdiction", "grantId"):
            claims.pop(key, None)
        if grant.get("active") and grant.get("jurisdiction"):
            claims.update(role="Officer", **{k: grant[k] for k in ("department", "jurisdiction", "grantId")})
        auth.set_custom_user_claims(uid, claims, app=firebase())
        if (staff.get().to_dict() or {}).get("grantId") == grant.get("grantId"):
            return
    raise HTTPException(409, "Grant changed. Refresh and retry sync.")


def status_for(uid, record):
    if not record:
        return {"status": "none"}
    if "status" not in record:
        # Unscoped applications cannot be approved retroactively.
        store = db()
        ref = store.collection("staffRequests").document(uid)

        @firestore.transactional
        def close_legacy(tx):
            current = ref.get(transaction=tx).to_dict() or {}
            if current and "status" not in current:
                tx.update(ref, {"status": "expired", "reviewedAt": firestore.SERVER_TIMESTAMP})
                log_action(tx, store, "system", uid, "expired", reason="Missing invitation scope",
                           department=current.get("department"))
                current["status"] = "expired"
            return current

        record = close_legacy(store.transaction())
    if record.get("status") == "pending" and record["expiresAt"] <= time.time():
        try:
            review(uid, "expired", "system", record["requestId"], "Invite deadline")
        except HTTPException as exc:
            if exc.status_code != 409:
                raise
        record = db().collection("staffRequests").document(uid).get().to_dict() or {}
    return {k: record.get(k) for k in ("status", "department", "jurisdiction", "expiresAt", "requestId")}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Review scoped staff requests using an authenticated admin ID token")
    parser.add_argument("uid", nargs="?")
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--list", action="store_true")
    action.add_argument("--decision", choices=["approved", "declined", "expired", "revoked"])
    parser.add_argument("--request-id", default="")
    parser.add_argument("--reason")
    args = parser.parse_args()
    actor = require_reviewer(auth.verify_id_token(os.environ["REVIEWER_ID_TOKEN"], app=firebase(), check_revoked=True))
    if args.list:
        for snap in db().collection("staffRequests").stream():
            print(snap.id, status_for(snap.id, snap.to_dict()))
    elif args.uid and "/" not in args.uid and args.reason and args.reason.strip():
        print(review(args.uid, args.decision, actor, args.request_id, args.reason.strip()))
    else:
        parser.error("Supply applicant UID, request ID and decision reason")
