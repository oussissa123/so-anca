import pyotp

from app.models import Consent, OtpChallenge, User
from app.security import decrypt_phone
from app.services import sms


def test_otp_flow_creates_user_with_encrypted_phone(client, db):
    r = client.post("/api/v1/auth/otp/request", json={"phone": "70 11 22 33"})
    assert r.status_code == 200
    body = r.json()
    assert body["is_new"] is True
    assert sms.SENT[-1] == ("+22370112233", body["dev_code"])
    r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": body["dev_code"]})
    assert r.status_code == 200
    tok = r.json()
    assert tok["is_new"] and tok["refresh_token"] and tok["expires_in"] == 900
    u = db.query(User).one()
    assert u.phone_hash and "70112233" not in (u.phone_hash or "")
    assert decrypt_phone(u.phone_enc) == "+22370112233"
    assert db.query(OtpChallenge).one().phone_enc == ""  # minimisation


def test_otp_wrong_code_and_attempt_limit(client):
    body = client.post("/api/v1/auth/otp/request", json={"phone": "+22371000001"}).json()
    wrong = "000000" if body["dev_code"] != "000000" else "111111"
    for _ in range(5):
        r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": wrong})
        assert r.status_code == 400
        assert r.headers["content-type"].startswith("application/problem+json")
        assert r.json()["code"] == "wrong_code"
    r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": body["dev_code"]})
    assert r.status_code == 429


def test_otp_rate_limit_per_phone(client):
    for _ in range(3):
        assert client.post("/api/v1/auth/otp/request", json={"phone": "+22371000002"}).status_code == 200
    r = client.post("/api/v1/auth/otp/request", json={"phone": "+22371000002"})
    assert r.status_code == 429 and r.json()["code"] == "too_many_requests"


def test_invalid_phone(client):
    r = client.post("/api/v1/auth/otp/request", json={"phone": "abcdefgh"})
    assert r.status_code == 422


def test_refresh_rotation_and_reuse_detection(client, make_user):
    api = make_user()
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": api.refresh_token})
    assert r.status_code == 200
    new = r.json()["refresh_token"]
    # réutilisation de l'ancien jeton → toute la famille est révoquée
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": api.refresh_token}).status_code == 401
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": new}).status_code == 401


def test_unauthenticated(client):
    r = client.get("/api/v1/me")
    assert r.status_code == 401 and r.json()["code"] == "unauthorized"


def test_profile_and_pseudonym_uniqueness(make_user):
    a = make_user()
    b = make_user(profile=False)
    assert b.get("/me").json()["profile_done"] is False
    pseudo = a.get("/me").json()["pseudonym"]
    assert b.get(f"/pseudonyms/check?pseudonym={pseudo}").json() == {"available": False, "reason": "taken"}
    r = b.patch("/me", {"pseudonym": pseudo})
    assert r.status_code == 409
    r = b.patch("/me", {"pseudonym": "x"})
    assert r.status_code == 422
    r = b.patch(
        "/me",
        {
            "pseudonym": "nouveau_nom",
            "variety": "zarma",
            "region": "Niamey",
            "country": "Niger",
            "level_fra": 3,
            "level_ses": 4,
            "age_range": "25-34",
        },
    )
    me = r.json()
    assert me["profile_done"] and me["pseudonym"] == "nouveau_nom" and me["phone_masked"].startswith("+223")


def test_consents_recorded_with_version(make_user, db):
    api = make_user()
    assert api.get("/me").json()["consent_ok"] is False
    r = api.post(
        "/me/consents",
        {"consents": [{"doc_type": t, "doc_version": "1.0", "lang": "fr"} for t in ("terms", "license", "privacy")]},
    )
    assert r.status_code == 200 and r.json()["consent_ok"] is True
    assert db.query(Consent).count() == 3
    r = api.post("/me/consents", {"consents": [{"doc_type": "terms", "doc_version": "0.9", "lang": "fr"}]})
    assert r.status_code == 409


def test_legal_document_fallback(client):
    r = client.get("/api/v1/legal/terms?lang=ses")
    assert r.status_code == 200 and r.json()["lang"] == "fr"


def test_delete_account_anonymizes(make_user, db):
    api = make_user()
    api.post("/me/consents", {"consents": [{"doc_type": "terms", "doc_version": "1.0", "lang": "fr"}]})
    assert api.delete("/me").json() == {"ok": True}
    u = db.get(User, __import__("uuid").UUID(api.user_id))
    db.refresh(u)
    assert u.status == "deleted" and u.pseudonym.startswith("anonyme-") and u.phone_hash is None and u.phone_enc is None
    assert all(c.revoked_at for c in db.query(Consent).filter_by(user_id=u.id))
    assert api.get("/me").status_code == 401


def test_data_export(make_user):
    api = make_user()
    data = api.get("/me/export").json()
    assert data["profile"]["phone"].startswith("+223")
    assert "contributions" in data and "consents" in data


def test_backoffice_login_requires_totp(client, db):
    from app.security import hash_password

    secret = pyotp.random_base32()
    db.add(User(pseudonym="chef", roles=["admin"], password_hash=hash_password("un-mot-de-passe"), totp_secret=secret))
    db.commit()
    url = "/api/v1/admin/auth/login"
    assert client.post(url, json={"login": "chef", "password": "faux"}).status_code == 401
    assert client.post(url, json={"login": "chef", "password": "un-mot-de-passe"}).json()["code"] == "totp_required"
    assert client.post(url, json={"login": "chef", "password": "un-mot-de-passe", "totp": "000000"}).status_code == 401
    r = client.post(url, json={"login": "chef", "password": "un-mot-de-passe", "totp": pyotp.TOTP(secret).now()})
    assert r.status_code == 200 and r.json()["scope"] == "backoffice"


def test_app_token_rejected_on_backoffice(make_user):
    api = make_user()
    r = api.get("/admin/dashboard")
    assert r.status_code == 403 and r.json()["code"] == "wrong_scope"


def test_rbac_moderator_cannot_manage_roles(make_staff, make_user):
    mod = make_staff("moderator")
    user = make_user()
    r = mod.patch(f"/admin/users/{user.user_id}", {"roles": ["validator"]})
    assert r.status_code == 403
    r = mod.patch(f"/admin/users/{user.user_id}", {"status": "suspended", "reason": "test"})
    assert r.status_code == 200 and r.json()["status"] == "suspended"
    assert mod.get("/admin/exports").status_code == 403


def test_multi_account_detection(make_user, db):
    from app.models import ModerationFlag

    make_user(device_id="device-123")
    make_user(device_id="device-123")
    assert db.query(ModerationFlag).filter_by(kind="multi_account").count() == 1


def test_config_endpoint(client):
    cfg = client.get("/api/v1/config").json()
    assert "ɲ" in cfg["special_chars"] and "ŋ" in cfg["special_chars"]
    assert cfg["legal_versions"]["terms"] == "1.0"
    assert len(cfg["domains"]) == 6
