import pyotp

from app.models import Consent, OtpChallenge, User
from app.services import mailer


def test_email_code_flow_creates_user(client, db):
    r = client.post("/api/v1/auth/otp/request", json={"email": "  Awa.Gao@Exemple.org "})
    assert r.status_code == 200
    body = r.json()
    assert body["is_new"] is True
    assert mailer.SENT[-1] == ("awa.gao@exemple.org", body["dev_code"])
    r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": body["dev_code"]})
    assert r.status_code == 200
    tok = r.json()
    assert tok["is_new"] and tok["refresh_token"] and tok["expires_in"] == 900 and tok["profile_done"] is False
    u = db.query(User).one()
    assert u.email == "awa.gao@exemple.org" and u.phone_enc is None
    ch = db.query(OtpChallenge).one()
    assert ch.email_enc == "" and "awa" not in ch.email_hash  # minimisation
    # reconnexion avec la même adresse : même compte
    body = client.post("/api/v1/auth/otp/request", json={"email": "awa.gao@exemple.org"}).json()
    assert body["is_new"] is False
    r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": body["dev_code"]})
    assert r.json()["is_new"] is False and r.json()["user_id"] == str(u.id)
    assert db.query(User).count() == 1


def test_otp_wrong_code_and_attempt_limit(client):
    body = client.post("/api/v1/auth/otp/request", json={"email": "essais@exemple.org"}).json()
    wrong = "000000" if body["dev_code"] != "000000" else "111111"
    for _ in range(5):
        r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": wrong})
        assert r.status_code == 400
        assert r.headers["content-type"].startswith("application/problem+json")
        assert r.json()["code"] == "wrong_code"
    r = client.post("/api/v1/auth/otp/verify", json={"challenge_id": body["challenge_id"], "code": body["dev_code"]})
    assert r.status_code == 429


def test_otp_rate_limit_per_email(client):
    for _ in range(3):
        assert client.post("/api/v1/auth/otp/request", json={"email": "limite@exemple.org"}).status_code == 200
    r = client.post("/api/v1/auth/otp/request", json={"email": "LIMITE@exemple.org"})
    assert r.status_code == 429 and r.json()["code"] == "too_many_requests"


def test_invalid_email(client):
    r = client.post("/api/v1/auth/otp/request", json={"email": "pas-un-email"})
    assert r.status_code == 422 and r.json()["code"] == "invalid_email"


def test_phone_required_and_validated_for_country(make_user):
    api = make_user(profile=False)
    base = {
        "pseudonym": "moussa_k",
        "variety": "gao",
        "region": "Gao",
        "country": "ML",
        "native_lang": "ses",
        "level_fra": 3,
        "level_ses": 5,
    }
    # sans téléphone, le profil n'est pas complet
    assert api.patch("/me", base).json()["profile_done"] is False
    # numéro trop court pour le Mali
    r = api.patch("/me", {"phone_country": "ML", "phone": "7011223"})
    assert r.status_code == 422 and r.json()["code"] == "invalid_phone"
    # numéro français alors que le pays choisi est le Mali
    assert api.patch("/me", {"phone_country": "ML", "phone": "+33612345678"}).status_code == 422
    # pays inconnu
    assert api.patch("/me", {"phone_country": "XX", "phone": "70112233"}).status_code == 422
    # numéro sans pays
    assert api.patch("/me", {"phone": "70112233"}).status_code == 422
    me = api.patch("/me", {"phone_country": "FR", "phone": "06 12 34 56 78"}).json()
    assert me["profile_done"] is True and me["phone_country"] == "FR" and me["phone_masked"].startswith("+336")
    me = api.patch("/me", {"phone_country": "ML", "phone": "70 11 22 33"}).json()
    assert me["phone_masked"].startswith("+223") and me["phone_country"] == "ML"


def test_shared_phone_is_flagged_not_rejected(make_user, db):
    from app.models import ModerationFlag

    a = make_user(profile=False)
    b = make_user(profile=False)
    assert a.patch("/me", {"phone_country": "ML", "phone": "76000001"}).status_code == 200
    assert b.patch("/me", {"phone_country": "ML", "phone": "+223 76 00 00 01"}).status_code == 200
    assert db.query(ModerationFlag).filter_by(kind="shared_phone").count() == 1


def test_native_language_and_origin(make_user):
    api = make_user()
    me = api.patch(
        "/me",
        {
            "native_lang": "khq",
            "origin": {
                "country": "ml",
                "region": "Tombouctou",
                "cercle": "Goundam",
                "commune": " Tonka ",
                "village": "",
            },
        },
    ).json()
    assert me["native_lang"] == "khq"
    assert me["origin"] == {"country": "ML", "region": "Tombouctou", "cercle": "Goundam", "commune": "Tonka"}
    assert api.patch("/me", {"origin": None}).json()["origin"] == {}
    assert api.patch("/me", {"origin": {"country": "Mali"}}).status_code == 422
    assert api.patch("/me", {"country": "Mali"}).status_code == 422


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
            "country": "NE",
            "phone_country": "NE",
            "phone": "90 12 34 56",
            "native_lang": "dje",
            "level_fra": 3,
            "level_ses": 4,
            "age_range": "25-34",
        },
    )
    me = r.json()
    assert me["profile_done"] and me["pseudonym"] == "nouveau_nom" and me["phone_masked"].startswith("+227")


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


def test_delete_account_erases_user_keeps_texts(make_user, db):
    import uuid

    from app.ids import uuid7
    from app.models import Pair, SentenceVersion
    from app.services.accounts import SYSTEM_USER_ID

    from .conftest import add_sources, ses_text

    api = make_user(email="efface@exemple.org")
    add_sources(1)
    task = api.get("/tasks/translate").json()["tasks"][0]
    pid = str(uuid7())
    api.post("/contributions/translations", {"id": pid, "task_id": task["task_id"], "text": ses_text(3)})
    uid = uuid.UUID(api.user_id)
    assert api.delete("/me").json() == {"ok": True}
    db.expire_all()
    assert db.get(User, uid) is None  # compte effacé, pas seulement anonymisé
    assert db.query(Consent).filter_by(user_id=uid).count() == 0
    pair = db.get(Pair, uuid.UUID(pid))
    assert pair is not None and pair.created_by == SYSTEM_USER_ID and pair.status == "in_review"
    assert db.query(SentenceVersion).filter_by(author_id=uid).count() == 0
    system = db.get(User, SYSTEM_USER_ID)
    assert system.status == "system" and system.email is None
    assert api.get("/me").status_code == 401
    # L'adresse est libérée : une nouvelle inscription crée un compte neuf
    again = make_user(email="efface@exemple.org")
    assert again.user_id != api.user_id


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
