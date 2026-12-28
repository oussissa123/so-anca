import uuid

from app.ids import uuid7
from app.models import Assignment, ModerationFlag, Pair, Sentence, SentenceVersion, SourceSentence
from app.services import settings_store

from .conftest import add_control, add_sources, ses_text


def test_translate_batch_never_repeats_and_respects_target(make_user, db):
    add_sources(3)
    a = make_user()
    b = make_user()
    t1 = a.get("/tasks/translate?dir=fra-ses&n=10").json()["tasks"]
    assert len(t1) == 3
    # Toutes réservées par A (N=1) → B ne reçoit rien
    assert b.get("/tasks/translate?dir=fra-ses&n=10").json()["tasks"] == []
    # A ne reçoit jamais deux fois la même phrase
    assert a.get("/tasks/translate?dir=fra-ses&n=10").json()["tasks"] == []
    assert {t["source"]["lang"] for t in t1} == {"fra"}


def test_target_count_n(make_user):
    add_sources(1, target_count=2)
    a, b, c = make_user(), make_user(), make_user()
    assert len(a.get("/tasks/translate").json()["tasks"]) == 1
    assert len(b.get("/tasks/translate").json()["tasks"]) == 1
    assert c.get("/tasks/translate").json()["tasks"] == []


def test_domain_filter_and_glossary(make_user, db):
    from app.models import GlossaryEntry

    add_sources(2, domain="sante")
    add_sources(2, domain="education")
    db.add(GlossaryEntry(ses_term="habu", fra_term="phrase", domain=None))
    db.commit()
    a = make_user()
    tasks = a.get("/tasks/translate?domain=sante").json()["tasks"]
    assert len(tasks) == 2 and all(t["source"]["domain"] == "sante" for t in tasks)
    assert tasks[0]["glossary"][0]["translation"] == "habu"


def test_submit_translation_creates_pair_with_versions(make_user, db):
    add_sources(1)
    a = make_user()
    task = a.get("/tasks/translate").json()["tasks"][0]
    cid = str(uuid7())
    r = a.post(
        "/contributions/translations",
        {"id": cid, "task_id": task["task_id"], "text": "ay  ga koy ’habu’", "typing_ms": 12000},
    )
    assert r.status_code == 200 and r.json()["status"] == "accepted"
    pair = db.get(Pair, uuid.UUID(cid))
    assert pair.status == "in_review" and pair.origin_lang == "fra"
    ses = pair.ses
    assert ses.text_original == "ay  ga koy ’habu’"  # RG-07
    assert ses.current_text == "ay ga koy 'habu'"
    reasons = [v.reason for v in db.query(SentenceVersion).filter_by(sentence_id=ses.id)]
    assert reasons == ["saisie", "normalisation"]
    assert db.get(SourceSentence, pair.source_sentence_id).completed_count == 1
    # Idempotence : renvoi du même UUID
    r2 = a.post("/contributions/translations", {"id": cid, "task_id": task["task_id"], "text": "autre chose ici"})
    assert r2.json()["duplicate"] is True
    assert db.query(Pair).count() == 1


def test_auto_rejections(make_user, db):
    add_sources(5)
    a = make_user()
    tasks = a.get("/tasks/translate").json()["tasks"]
    texts = ["", "ay", tasks[2]["source"]["text"], "Je veux aller au marché avec mon frère", "ay ga " * 80]
    expected = ["empty", "too_short", "identical_to_source", "french_in_ses", "too_long"]
    for task, text, reason in zip(tasks, texts, expected, strict=True):
        r = a.post("/contributions/translations", {"id": str(uuid7()), "task_id": task["task_id"], "text": text})
        assert r.json()["status"] == "rejected_auto", (text, r.json())
        assert r.json()["reason"] == reason
    hist = a.get("/me/contributions?status=rejected").json()["items"]
    assert len(hist) == 5 and all(i["status"] == "auto_rejected" for i in hist)


def test_exact_duplicate_of_pending_is_grouped(make_user, db):
    add_sources(2)
    a = make_user()
    tasks = a.get("/tasks/translate").json()["tasks"]
    text = ses_text(1)
    first = str(uuid7())
    assert (
        a.post("/contributions/translations", {"id": first, "task_id": tasks[0]["task_id"], "text": text}).json()[
            "status"
        ]
        == "accepted"
    )
    second = str(uuid7())
    r = a.post(
        "/contributions/translations",
        {"id": second, "task_id": tasks[1]["task_id"], "text": text.lower().rstrip(".")},
    ).json()
    # L'ancienne n'est pas validée : la nouvelle est acceptée et les deux sont à départager ensemble
    assert r["status"] == "accepted" and r["duplicates"]["grouped"] is True
    p1, p2 = db.get(Pair, uuid.UUID(first)), db.get(Pair, uuid.UUID(second))
    assert p1.dup_group_id and p1.dup_group_id == p2.dup_group_id


def test_flags_ratio_pii_mt_rhythm(make_user, db):
    add_sources(1, mt_output="ay ga koy habu ni boro kaa")
    a = make_user()
    task = a.get("/tasks/translate").json()["tasks"][0]
    cid = str(uuid7())
    a.post(
        "/contributions/translations",
        {"id": cid, "task_id": task["task_id"], "text": "ay ga koy habu ni boro kaa", "typing_ms": 800},
    )
    pair = db.get(Pair, uuid.UUID(cid))
    assert "mt_suspected" in pair.flags
    kinds = {f.kind for f in db.query(ModerationFlag)}
    assert {"mt_suspected", "fast_typing"} <= kinds


def test_control_task_scored_silently(make_user, db):
    from app.models import ControlResult

    add_sources(10)
    add_control(expected=("ay ga koy habu",))
    settings_store.set_many(db, {"control_rate": 1.0})
    db.commit()
    a = make_user()
    tasks = a.get("/tasks/translate?n=10").json()["tasks"]
    control_tasks = [t for t in tasks if db.get(Assignment, uuid.UUID(t["task_id"])).item_type == "control"]
    assert len(control_tasks) == 1
    # le format est identique à une tâche normale
    assert set(control_tasks[0]) == set(tasks[-1])
    r = a.post(
        "/contributions/translations",
        {"id": str(uuid7()), "task_id": control_tasks[0]["task_id"], "text": "Ay ga koy habu."},
    )
    assert r.json()["status"] == "accepted"
    res = db.query(ControlResult).one()
    assert res.passed and res.score == 1.0
    assert db.query(Pair).count() == 0


def test_skip_and_report(make_user, db):
    from app.models import Report

    add_sources(2)
    a = make_user()
    tasks = a.get("/tasks/translate").json()["tasks"]
    assert a.post("/contributions/skip", {"task_id": tasks[0]["task_id"]}).json()["status"] == "accepted"
    assert db.get(Assignment, uuid.UUID(tasks[0]["task_id"])).status == "skipped"
    r = a.post("/reports", {"task_id": tasks[1]["task_id"], "reason": "offensive", "comment": "propos choquant"})
    assert r.json()["status"] == "accepted"
    rep = db.query(Report).one()
    assert rep.target_type == "source" and rep.reason == "offensive"


def test_source_auto_deactivated_after_three_reports(make_user, db):
    add_sources(1, target_count=5)
    for _ in range(3):
        u = make_user()
        task = u.get("/tasks/translate").json()["tasks"][0]
        u.post("/reports", {"task_id": task["task_id"], "reason": "erroneous"})
    assert db.query(SourceSentence).one().active is False


def test_free_text_submission(make_user, db):
    a = make_user()
    doc_id = str(uuid7())
    payload = {
        "id": doc_id,
        "title": "Le lièvre",
        "genre": "conte",
        "domain": "vie_quotidienne",
        "authorship": "oral_tradition",
        "copy_ack": True,
        "sentences": [
            {"ses": ses_text(10), "fra": "Le lièvre est parti au marché."},
            {"ses": ses_text(11)},
            {"ses": "Je veux aller au marché avec mon frère"},
        ],
        "typing_ms": 60000,
    }
    r = a.post("/contributions/texts", payload)
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["accepted"] == 2 and body["rejected"] == 1
    assert body["sentences"][2]["reason"] == "french_in_ses"
    pair = db.query(Pair).one()
    assert pair.origin_lang == "ses" and pair.source_kind == "free_text"
    monos = db.query(Sentence).filter_by(lang="ses", in_pair=False).all()
    assert len(monos) == 2  # une acceptée + une écartée
    # copy_ack obligatoire (F-SAI-05)
    r = a.post("/contributions/texts", payload | {"id": str(uuid7()), "copy_ack": False})
    assert r.status_code == 422


def test_daily_cap(make_user, db):
    add_sources(3)
    settings_store.set_many(db, {"daily_cap": 2})
    db.commit()
    a = make_user()
    tasks = a.get("/tasks/translate").json()["tasks"]
    for i in range(2):
        assert (
            a.post(
                "/contributions/translations",
                {"id": str(uuid7()), "task_id": tasks[i]["task_id"], "text": ses_text(100 + i)},
            ).status_code
            == 200
        )
    r = a.post(
        "/contributions/translations", {"id": str(uuid7()), "task_id": tasks[2]["task_id"], "text": ses_text(200)}
    )
    assert r.status_code == 429 and r.json()["code"] == "daily_cap"


def test_ses_to_fra_direction_from_validated_mono(make_user, db):
    from app.services import workflow

    a = make_user()
    sid = str(uuid7())
    a.post(
        "/contributions/texts",
        {"id": str(uuid7()), "genre": "proverbe", "copy_ack": True, "sentences": [{"id": sid, "ses": ses_text(5)}]},
    )
    s = db.get(Sentence, uuid.UUID(sid))
    workflow.set_status(s, "in_review")
    # deux validateurs valident la phrase monolingue
    from app.models import User

    for i in range(2):
        v = User(pseudonym=f"val{i}", roles=["validator"], reliability=0.9)
        db.add(v)
        db.flush()
        workflow.submit_review(db, v, s, review_id=uuid7(), decision="validate")
    db.commit()
    assert s.status == "validated"
    src = db.query(SourceSentence).filter_by(lang="ses").one()
    assert src.origin == "mono"
    # l'auteur ne se voit jamais proposer sa propre phrase
    assert a.get("/tasks/translate?dir=ses-fra").json()["tasks"] == []
    b = make_user()
    tasks = b.get("/tasks/translate?dir=ses-fra").json()["tasks"]
    assert len(tasks) == 1
    r = b.post(
        "/contributions/translations",
        {"id": str(uuid7()), "task_id": tasks[0]["task_id"], "text": "Une traduction française correcte."},
    )
    assert r.json()["status"] == "accepted"
    assert db.query(Pair).filter_by(origin_lang="ses").count() == 1


def test_live_check_tool(make_user):
    a = make_user()
    r = a.post("/tools/check", {"text": "ay ga koy le marché", "lang": "ses", "source": "Je vais au marché."}).json()
    assert r["blocking"] is None and "french_words" in r["warnings"]
    assert a.post("/tools/split", {"text": "Ay ga koy. Ni ga kaa."}).json()["sentences"] == ["Ay ga koy.", "Ni ga kaa."]
