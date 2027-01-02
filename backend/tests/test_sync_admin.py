import io
import json
import uuid
import zipfile

import pytest
from sqlalchemy import select

from app.ids import uuid7
from app.models import AuditLog, Export, ImportBatch, Pair, Sentence, SourceSentence, User
from app.services import settings_store

from .conftest import add_control, add_sources, ses_text
from .test_validation import make_pair, review


def test_offline_sync_ten_translations_no_duplicates(make_user, db):
    """Critère 13.2-2 : 10 phrases traduites en mode avion, reçues sans doublon au retour du réseau."""
    add_sources(10)
    a = make_user()
    tasks = a.get("/tasks/translate?n=10").json()["tasks"]
    items = [
        {
            "id": str(uuid7()),
            "type": "translation",
            "payload": {
                "task_id": t["task_id"],
                "text": ses_text(i),
                "typing_ms": 9000,
                "created_at": "2026-12-01T10:00:00Z",
            },
        }
        for i, t in enumerate(tasks)
    ]
    r = a.post("/sync", {"items": items})
    assert r.status_code == 200
    assert [x["status"] for x in r.json()["results"]] == ["accepted"] * 10
    # renvoi complet (coupure réseau pendant la réponse) → aucun doublon
    r2 = a.post("/sync", {"items": items})
    assert all(x["duplicate"] for x in r2.json()["results"])
    assert db.query(Pair).count() == 10


def test_sync_mixed_items_and_conflicts(make_user, db):
    add_sources(3)
    author = make_user()
    v = make_user(validator=True)
    tasks = author.get("/tasks/translate").json()["tasks"]
    items = [
        {"id": str(uuid7()), "type": "translation", "payload": {"task_id": tasks[0]["task_id"], "text": ses_text(1)}},
        {"id": str(uuid7()), "type": "translation", "payload": {"task_id": tasks[1]["task_id"], "text": ""}},
        {"id": str(uuid7()), "type": "skip", "payload": {"task_id": tasks[2]["task_id"]}},
        {
            "id": str(uuid7()),
            "type": "text",
            "payload": {"genre": "proverbe", "copy_ack": True, "sentences": [{"ses": ses_text(2)}]},
        },
        {"id": str(uuid7()), "type": "translation", "payload": {"task_id": str(uuid.uuid4()), "text": ses_text(3)}},
    ]
    res = author.post("/sync", {"items": items}).json()["results"]
    assert [r["status"] for r in res] == ["accepted", "rejected_auto", "accepted", "accepted", "conflict"]
    assert res[1]["reason"] == "empty"
    # avis hors-ligne
    t = v.get("/tasks/review").json()["tasks"]
    res = v.post(
        "/sync",
        {
            "items": [
                {"id": str(uuid7()), "type": "review", "payload": {"task_id": x["task_id"], "decision": "validate"}}
                for x in t
            ]
        },
    ).json()["results"]
    assert all(r["status"] == "accepted" for r in res)


def test_expired_assignment_still_accepted(make_user, db):
    from datetime import timedelta

    from app.ids import utcnow
    from app.models import Assignment

    add_sources(1)
    a = make_user()
    task = a.get("/tasks/translate").json()["tasks"][0]
    asg = db.get(Assignment, uuid.UUID(task["task_id"]))
    asg.expires_at = utcnow() - timedelta(days=1)
    db.commit()
    r = a.post(
        "/sync",
        {
            "items": [
                {
                    "id": str(uuid7()),
                    "type": "translation",
                    "payload": {"task_id": task["task_id"], "text": ses_text(9)},
                }
            ]
        },
    ).json()["results"][0]
    assert r["status"] == "accepted" and r.get("conflict") is True


def test_sync_batch_limit(make_user):
    a = make_user()
    items = [{"id": str(uuid7()), "type": "skip", "payload": {"task_id": str(uuid.uuid4())}} for _ in range(51)]
    assert a.post("/sync", {"items": items}).status_code == 422


def test_entry_test_sets_initial_reliability(make_user, db):
    for _ in range(3):
        add_control(entry=True, expected=("ay ga koy habu",))
    a = make_user()
    tasks = a.get("/tasks/entry-test").json()["tasks"]
    assert len(tasks) == 3
    answers = [{"task_id": t["task_id"], "answer": "ay ga koy habu" if i < 2 else "faux"} for i, t in enumerate(tasks)]
    r = a.post("/me/entry-test", {"answers": answers}).json()
    assert r["passed"] == 2 and r["success"] is True
    me = a.get("/me").json()
    assert me["entry_test_done"] and abs(me["reliability"] - 0.667) < 0.01


def test_entry_test_skip_only_without_items(make_user):
    a = make_user()
    assert a.post("/me/entry-test/skip").status_code == 200
    add_control(entry=True)
    b = make_user()
    assert b.post("/me/entry-test/skip").status_code == 409


def test_leaderboard_and_streak(make_user):
    author = make_user()
    make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    lb = author.get("/leaderboard?period=week").json()
    assert lb["rows"][0]["pseudonym"] == author.get("/me").json()["pseudonym"]
    assert lb["me"]["rank"] == 1 and lb["me"]["points"] == 10
    assert "user_id" not in lb["rows"][0]
    assert author.get("/me/stats").json()["streak"] == 1
    assert author.get("/leaderboard?period=all").status_code == 200


def test_campaign_join_progress_goal(make_user, make_staff, db):
    mod = make_staff("moderator")
    c = mod.post(
        "/admin/campaigns", {"name": "Radio test", "goal_count": 1, "partner": "Radio", "referral_code": "RAD1"}
    ).json()
    author = make_user()
    r = author.post("/campaigns/join", {"code": "rad1", "group_name": "Antenne Gao"})
    assert r.status_code == 200 and r.json()["joined"] is True
    assert author.post("/campaigns/join", {"code": "NOPE"}).status_code == 404
    make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    detail = author.get(f"/campaigns/{c['id']}").json()
    assert detail["progress"]["validated"] == 1 and detail["progress"]["goal_reached_at"]
    assert detail["groups"][0]["group"] == "Antenne Gao"
    kinds = [n["kind"] for n in author.get("/me/notifications").json()["items"]]
    assert "goal" in kinds


def test_attestation_pdf(make_user):
    a = make_user()
    r = a.get("/me/attestation.pdf")
    assert r.status_code == 200 and r.content[:4] == b"%PDF"


def test_import_preview_run_cancel(make_staff, db):
    admin = make_staff("admin")
    csv_data = "ses,fra,domain\nAy ga koy habu,Je vais au marché,vie_quotidienne\nNi ga kaa,Tu viens,\n,manque,\nJe veux aller au marché avec mon frère,x,\n"
    r = admin.post("/admin/imports/preview", data={"kind": "parallel"}, files={"file": ("p.csv", csv_data, "text/csv")})
    p = r.json()
    assert p["total"] == 4 and p["valid"] == 2 and {e["line"] for e in p["errors"]} == {3, 4}
    # provenance obligatoire
    r = admin.post(
        "/admin/imports",
        data={"kind": "parallel", "source": "", "rights_holder": "x", "agreement_ref": "x", "license": "CC-BY-4.0"},
        files={"file": ("p.csv", csv_data), "agreement_file": ("accord.pdf", b"%PDF")},
    )
    assert r.status_code == 422
    r = admin.post(
        "/admin/imports",
        data={
            "kind": "parallel",
            "source": "Radio X",
            "rights_holder": "Radio X",
            "agreement_ref": "ACC-1",
            "license": "CC-BY-4.0",
            "circuit": "validated",
        },
        files={"file": ("p.csv", csv_data), "agreement_file": ("accord.pdf", b"%PDF-1.4")},
    )
    assert r.status_code == 200, r.text
    b = r.json()
    assert b["status"] == "done" and b["imported_count"] == 2 and b["error_count"] == 2
    assert db.query(Pair).filter_by(status="validated", source_kind="import").count() == 2
    assert db.query(AuditLog).filter_by(action="import.create").count() == 1
    r = admin.post(f"/admin/imports/{b['id']}/cancel")
    assert r.json()["status"] == "canceled"
    assert db.query(Pair).filter_by(status="canceled").count() == 2


def test_import_sources_txt(make_staff, db):
    admin = make_staff("admin")
    txt = "Le soleil se lève.\nLa pluie tombe.\nLe soleil se lève.\n"
    r = admin.post(
        "/admin/imports",
        data={
            "kind": "source_fra",
            "source": "Corpus libre",
            "rights_holder": "Domaine public",
            "agreement_ref": "n/a",
            "license": "CC0",
            "domain": "actualite",
        },
        files={"file": ("s.txt", txt), "agreement_file": ("a.txt", b"accord")},
    )
    assert r.json()["imported_count"] == 2
    assert db.query(SourceSentence).filter_by(origin="import", domain="actualite").count() == 2


def test_import_rejected_after_export(make_staff, db):
    admin = make_staff("admin")
    data = {
        "kind": "mono_ses",
        "source": "s",
        "rights_holder": "r",
        "agreement_ref": "a",
        "license": "CC-BY-4.0",
        "circuit": "validated",
    }
    b = admin.post(
        "/admin/imports",
        data=data,
        files={
            "file": ("m.jsonl", '{"ses": "Ay ga koy habu"}\n{"ses": "Ni ga kaa hoo"}\n'),
            "agreement_file": ("a.pdf", b"x"),
        },
    ).json()
    assert b["imported_count"] == 2
    admin.post("/admin/exports", {})
    assert admin.post(f"/admin/imports/{b['id']}/cancel").status_code == 409


def test_export_jsonl_manifest(make_user, make_staff, db):
    """Critère 13.2-5 : export JSONL conforme au schéma § 8 avec manifeste."""
    author = make_user()
    author.patch("/me", {"credit_opt_in": True})
    make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    # une phrase monolingue validée réservée au jeu de test (EX-04)
    sid = str(uuid7())
    author.post(
        "/contributions/texts",
        {"id": str(uuid7()), "genre": "proverbe", "copy_ack": True, "sentences": [{"id": sid, "ses": ses_text(77)}]},
    )
    review(v1)
    review(v2)
    s = db.get(Sentence, uuid.UUID(sid))
    db.refresh(s)
    assert s.status == "validated"
    s.reserved_test = True
    db.commit()

    admin = make_staff("admin")
    e = admin.post("/admin/exports", {"notes": "Premier export"}).json()
    assert e["status"] == "done" and e["version"].startswith("corpus-v") and e["version"].endswith(".1")
    assert e["counts"]["pair"] == 1 and e["counts"]["mono"] == 0
    z = zipfile.ZipFile(io.BytesIO(admin.get(f"/admin/exports/{e['id']}/download").content))
    assert set(z.namelist()) == {"corpus.jsonl", "manifest.json", "CHANGELOG.md", "CREDITS.md"}
    rec = json.loads(z.read("corpus.jsonl").decode().splitlines()[0])
    for key in (
        "id",
        "type",
        "ses",
        "fra",
        "ses_original",
        "origin_lang",
        "variety",
        "region",
        "domain",
        "source",
        "document_id",
        "contributor",
        "validators",
        "quality",
        "created_at",
        "validated_at",
    ):
        assert key in rec
    assert rec["type"] == "pair" and rec["variety"] == "ses-gao" and rec["contributor"].startswith("c_")
    pseudo = author.get("/me").json()["pseudonym"]
    assert pseudo not in json.dumps(rec)  # EX-02
    manifest = json.loads(z.read("manifest.json"))
    import hashlib

    assert manifest["files"]["corpus.jsonl"]["sha256"] == hashlib.sha256(z.read("corpus.jsonl")).hexdigest()
    assert manifest["schema_version"] == "1.0" and pseudo in manifest["credits"]
    assert "Premier export" in z.read("CHANGELOG.md").decode()
    assert db.query(Pair).one().status == "exported"
    e2 = admin.post("/admin/exports", {}).json()
    assert e2["version"].endswith(".2") and e2["counts"]["new"] == 0
    assert db.query(Export).count() == 2


def test_dashboard_overview(make_user, make_staff):
    author = make_user()
    make_pair(author, n=2)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    admin = make_staff("admin")
    d = admin.get("/admin/dashboard?fresh=true").json()
    assert d["progress"]["pairs_validated"] == 1
    assert d["queues"]["in_review"] == 1
    assert d["coverage"]["pairs"]["vie_quotidienne"] == 1
    assert d["quality"]["agreement"] == 1.0
    assert sum(d["volumes"]["series"]["translations"]) == 2
    assert d["progress"]["active_contributors_30d"] == 3


def test_admin_users_sources_controls_glossary_settings(make_user, make_staff, db):
    admin = make_staff("admin")
    u = make_user()
    lst = admin.get("/admin/users").json()
    assert lst["total"] >= 2
    detail = admin.get(f"/admin/users/{u.user_id}").json()
    assert "stats" in detail and detail["phone_masked"]
    r = admin.patch(f"/admin/users/{u.user_id}", {"roles": ["validator"]})
    assert "validator" in r.json()["roles"] and "contributor" in r.json()["roles"]
    src = admin.post(
        "/admin/sources", {"lang": "fra", "text": "Bonjour à tous.", "domain": "vie_quotidienne", "priority": 5}
    ).json()
    admin.patch(f"/admin/sources/{src['id']}", {"active": False})
    assert admin.post("/admin/sources/bulk", {"ids": [src["id"]], "active": True}).json()["updated"] == 1
    assert admin.get("/admin/sources?q=bonjour").json()["items"][0]["priority"] == 5
    c = admin.post(
        "/admin/controls",
        {"kind": "translate", "source_text": "Je mange.", "expected_answers": ["ay ga ɲaa"], "entry_test": True},
    ).json()
    assert c["entry_test"] is True
    assert admin.post("/admin/controls", {"kind": "review", "source_text": "x y"}).status_code == 422
    g = admin.post("/admin/glossary", {"ses_term": "habu", "fra_term": "marché"}).json()
    assert admin.get("/admin/glossary?q=mar").json()[0]["id"] == g["id"]
    assert u.get("/glossary?q=habu").json()[0]["fra"] == "marché"
    r = admin.put("/admin/settings", {"values": {"control_rate": 0.1, "special_chars": ["ɲ", "ŋ"]}})
    assert r.json()["values"]["control_rate"] == 0.1
    assert admin.put("/admin/settings", {"values": {"inconnu": 1}}).status_code == 422
    assert admin.get("/admin/audit-log").json()["items"][0]["action"] == "settings.update"
    staff = admin.post(
        "/admin/staff", {"pseudonym": "ling2", "password": "mot-de-passe-long", "roles": ["linguist"]}
    ).json()
    assert staff["totp_uri"].startswith("otpauth://")
    assert db.query(User).filter_by(pseudonym="ling2").one().totp_secret


def test_legal_new_version_requires_reconsent(make_user, make_staff):
    u = make_user()
    u.post(
        "/me/consents",
        {"consents": [{"doc_type": t, "doc_version": "1.0", "lang": "fr"} for t in ("terms", "license", "privacy")]},
    )
    assert u.get("/me").json()["consent_ok"] is True
    admin = make_staff("admin")
    admin.post("/admin/legal", {"doc_type": "terms", "version": "1.1", "lang": "fr", "title": "CGU", "body": "nouveau"})
    assert u.get("/me").json()["consent_ok"] is False
    assert u.get("/legal/terms").json()["version"] == "1.1"


def test_reports_and_flags_moderation(make_user, make_staff, db):
    add_sources(1)
    u = make_user()
    task = u.get("/tasks/translate").json()["tasks"][0]
    u.post("/reports", {"task_id": task["task_id"], "reason": "erroneous"})
    u.post(
        "/contributions/translations",
        {
            "id": str(uuid7()),
            "text": ses_text(4),
            "source_sentence_id": str(db.query(SourceSentence).first().id),
            "typing_ms": 100,
        },
    )
    mod = make_staff("moderator")
    reps = mod.get("/admin/reports").json()
    assert reps[0]["reason"] == "erroneous" and reps[0]["text"]
    assert mod.post(
        f"/admin/reports/{reps[0]['id']}/resolve", {"status": "resolved", "deactivate_source": True}
    ).json()["ok"]
    flags = mod.get("/admin/flags").json()
    assert flags[0]["kind"] == "fast_typing"
    mod.post(f"/admin/flags/{flags[0]['id']}/resolve", {"status": "resolved", "suspend_user": True})
    assert db.get(User, uuid.UUID(u.user_id)).status == "suspended"


def test_contribution_history_traceability(make_user, make_staff):
    author = make_user()
    [pid] = make_pair(author)
    v1 = make_user(validator=True)
    review(v1)
    ling = make_staff("linguist")
    d = ling.get(f"/admin/contributions/pair/{pid}").json()
    assert d["versions"] and d["reviews"][0]["decision"] == "validate" and d["author"]
    assert ling.post("/admin/contributions/mark-test", {"target_type": "pair", "ids": [pid]}).json()["updated"] == 1
    lst = ling.get("/admin/contributions?type=pair&status=in_review").json()
    assert lst["items"][0]["reserved_test"] is True


def test_settings_daily_cap_from_config(client, db):
    settings_store.set_many(db, {"daily_cap": 42})
    db.commit()
    assert client.get("/api/v1/config").json()["limits"]["daily_cap"] == 42


def test_import_batch_model_defaults(db):
    assert ImportBatch.__tablename__ == "import_batch"


def test_signed_download_links_and_support(make_user, client):
    a = make_user()
    link = a.post("/me/downloads?kind=attestation").json()["url"]
    r = client.get(link)
    assert r.status_code == 200 and r.content[:4] == b"%PDF"
    assert client.get(link.replace("attestation?", "export?")).status_code == 401
    link = a.post("/me/downloads?kind=export").json()["url"]
    assert client.get(link).json()["profile"]["phone"].startswith("+223")
    assert a.post("/support", {"message": "Le clavier ne s'affiche pas"}).json()["ok"]


def test_staff_email_normalized_and_unique(make_staff, db):
    admin = make_staff("admin")
    body = {
        "pseudonym": "ling.un",
        "email": "  Ling.Un@Exemple.ORG ",
        "password": "motdepasse-solide",
        "roles": ["linguist"],
    }
    r = admin.post("/admin/staff", json=body)
    assert r.status_code == 200, r.text
    u = db.scalar(select(User).where(User.pseudonym == "ling.un"))
    assert u.email == "ling.un@exemple.org"
    r = admin.post("/admin/staff", json={**body, "pseudonym": "ling.deux", "email": "LING.UN@exemple.org"})
    assert r.status_code == 409 and r.json()["code"] == "email_taken", r.text
    r = admin.post("/admin/staff", json={**body, "pseudonym": "ling.trois", "email": "pas-une-adresse"})
    assert r.status_code == 422


def test_create_admin_cli_normalizes_email(db, monkeypatch):
    from app import cli

    monkeypatch.setattr(cli.getpass, "getpass", lambda _: "motdepasse-tres-solide")
    cli.create_admin("chef", " Chef@Exemple.ORG")
    u = db.scalar(select(User).where(User.pseudonym == "chef"))
    assert u.email == "chef@exemple.org"
    with pytest.raises(SystemExit, match="e-mail déjà"):
        cli.create_admin("chef2", "CHEF@exemple.org")
