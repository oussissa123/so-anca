"""Doublons approchés (seuils réglables, groupes à départager) et modification / suppression par l'auteur."""

import uuid

from app.ids import uuid7
from app.models import DuplicateGroup, Pair, Review, Sentence, SourceSentence
from app.services import duplicates, settings_store, workflow

from .conftest import add_sources

BASE = "ay ga koy habu ni boro kaa hari ize fu"  # 10 mots distincts
NEAR = "ay ga koy habu ni boro kaa hari ize dumi"  # 9 / 10 en commun → 0,9
FAR = "tondi wayna kuuru goy bon yer nda haw"


def free_text(api, sentences, **kw):
    r = api.post(
        "/contributions/texts",
        {"id": str(uuid7()), "genre": "conte", "copy_ack": True, "sentences": sentences, **kw},
    )
    assert r.status_code == 200, r.text
    return r.json()


def translate(api, text):
    add_sources(1)
    task = api.get("/tasks/translate").json()["tasks"][0]
    cid = str(uuid7())
    r = api.post("/contributions/translations", {"id": cid, "task_id": task["task_id"], "text": text})
    return cid, r.json()


def validate_all(db):
    for p in db.query(Pair).all():
        workflow.set_status(p, "validated")
    for s in db.query(Sentence).filter_by(in_pair=False).all():
        s.status = "validated"
    db.commit()


def test_similarity_on_word_subsets():
    a, b = duplicates.tokens(BASE, "ses"), duplicates.tokens(NEAR, "ses")
    assert duplicates.similarity(a, b) == 0.9
    assert duplicates.similarity(a, duplicates.tokens(FAR, "ses")) == 0.0
    # casse, ponctuation et variantes de ŋ ignorées
    assert duplicates.tokens("Ay ƞa, koy !", "ses") == {"ay", "ŋa", "koy"}


def test_precheck_shows_similar_texts_with_thresholds(make_user, db):
    a, b = make_user(), make_user()
    free_text(a, [{"ses": BASE, "fra": "Je vais au marché avec mon frère aîné ce matin."}])
    r = b.post("/tools/duplicates", {"ses": NEAR}).json()
    assert r["warn_threshold"] == 0.7 and r["block_threshold"] == 0.9
    assert len(r["matches"]) == 1 and r["matches"][0]["score"] == 0.9
    assert r["matches"][0]["fra"] and r["grouped"] is True and r["blocked"] is False
    assert b.post("/tools/duplicates", {"ses": FAR}).json()["matches"] == []
    # La traduction française seule suffit à rapprocher deux contributions (« et/ou »)
    r = b.post("/tools/duplicates", {"ses": FAR, "fra": "Je vais au marché avec mon frère aîné ce soir."}).json()
    assert r["matches"] and r["matches"][0]["score"] >= 0.7
    # Seuils réglés dans l'admin
    settings_store.set_many(db, {"duplicate_warn_threshold": 0.95, "duplicate_block_threshold": 0.98})
    db.commit()
    assert b.post("/tools/duplicates", {"ses": NEAR}).json()["matches"] == []


def test_duplicate_of_validated_is_refused(make_user, db):
    a, b = make_user(), make_user()
    free_text(a, [{"ses": BASE}])
    validate_all(db)
    r = b.post("/tools/duplicates", {"ses": NEAR}).json()
    assert r["blocked"] is True and r["matches"][0]["validated"] is True
    res = free_text(b, [{"ses": NEAR}, {"ses": FAR}])
    assert [s["status"] for s in res["sentences"]] == ["rejected_auto", "accepted"]
    assert res["sentences"][0]["reason"] == "duplicate"
    _, r = translate(b, NEAR)
    assert r["status"] == "rejected_auto" and r["reason"] == "duplicate"


def test_duplicates_of_pending_are_grouped_and_resolved_together(make_user, db):
    a, b, c = make_user(validator=True), make_user(), make_user()
    first = free_text(a, [{"ses": BASE}])["sentences"][0]["sentence_id"]
    second = free_text(b, [{"ses": NEAR}])["sentences"][0]
    assert second["status"] == "accepted" and second["grouped"] is True
    third_id, r = translate(c, BASE + " dumi")  # proche des deux : même groupe (sous-ensemble > 2)
    assert r["status"] == "accepted" and r["duplicates"]["grouped"]
    s1 = db.get(Sentence, uuid.UUID(first))
    gid = s1.dup_group_id
    assert gid and db.get(Sentence, uuid.UUID(second["sentence_id"])).dup_group_id == gid
    assert db.get(Pair, uuid.UUID(third_id)).dup_group_id == gid

    # L'un des auteurs ne reçoit pas le groupe ; un validateur tiers le reçoit d'un bloc
    author_v = a
    assert all(t["target_type"] != "duplicates" for t in author_v.get("/tasks/review").json()["tasks"])
    v = make_user(validator=True)
    tasks = v.get("/tasks/review").json()["tasks"]
    groups = [t for t in tasks if t["target_type"] == "duplicates"]
    assert len(groups) == 1 and len(groups[0]["members"]) == 3
    assert all(t["target_type"] == "duplicates" for t in tasks)  # pas de validation individuelle en attendant
    # Un deuxième validateur ne reçoit pas le même groupe
    v2 = make_user(validator=True)
    assert all(t["target_type"] != "duplicates" for t in v2.get("/tasks/review").json()["tasks"])

    bad = v.post("/reviews", {"id": str(uuid7()), "task_id": groups[0]["task_id"], "decision": "duplicates"})
    assert bad.status_code == 422
    r = v.post(
        "/reviews",
        {"id": str(uuid7()), "task_id": groups[0]["task_id"], "decision": "duplicates", "keep": [first, third_id]},
    )
    assert r.status_code == 200 and r.json()["group_status"] == "resolved"
    db.expire_all()
    assert db.get(DuplicateGroup, gid).status == "resolved"
    dropped = db.get(Sentence, uuid.UUID(second["sentence_id"]))
    assert dropped.status == "rejected" and dropped.reject_reason == "duplicate" and dropped.dup_group_id is None
    kept = db.get(Sentence, uuid.UUID(first))
    assert kept.status == "in_review" and kept.dup_group_id is None
    # Les gardées repartent dans la validation normale
    kinds = {t["target_type"] for t in v2.get("/tasks/review").json()["tasks"]}
    assert kinds == {"sentence", "pair"}


def test_edit_own_pending_contribution(make_user, db):
    a = make_user()
    res = free_text(a, [{"ses": BASE, "fra": "Je vais au marché avec mon frère aîné ce matin."}])
    pid = res["sentences"][0]["pair_id"]
    item = a.get("/me/contributions").json()["items"][0]
    assert item["editable"] == ["ses", "fra"]
    r = a.patch(f"/me/contributions/pair/{pid}", {"ses": FAR + " ize", "fra": "Le soir, les enfants jouent."})
    assert r.status_code == 200, r.text
    assert r.json()["ses"] == FAR + " ize" and r.json()["status"] == "in_review"
    pair = db.get(Pair, uuid.UUID(pid))
    assert pair.revision == 2 and pair.ses.versions[-1].reason == "correction"
    # Contrôles rejoués
    r = a.patch(f"/me/contributions/pair/{pid}", {"ses": "Je veux aller au marché avec mon frère"})
    assert r.status_code == 422 and r.json()["code"] == "french_in_ses"
    # Pas la contribution d'un autre
    b = make_user()
    assert b.patch(f"/me/contributions/pair/{pid}", {"ses": BASE}).status_code == 404
    # Validée : plus modifiable ni supprimable
    validate_all(db)
    assert a.patch(f"/me/contributions/pair/{pid}", {"ses": BASE}).json()["code"] == "not_editable"
    assert a.delete(f"/me/contributions/pair/{pid}").status_code == 409
    assert a.get("/me/contributions").json()["items"][0]["editable"] == []


def test_edit_guided_translation_only_translated_side_and_duplicate_refused(make_user, db):
    a, b = make_user(), make_user()
    free_text(b, [{"ses": BASE}])
    validate_all(db)
    pid, r = translate(a, FAR)
    assert r["status"] == "accepted"
    assert a.get("/me/contributions").json()["items"][0]["editable"] == ["ses"]
    pair = db.get(Pair, uuid.UUID(pid))
    source_text = pair.fra.current_text
    r = a.patch(f"/me/contributions/pair/{pid}", {"fra": "Autre phrase source", "ses": FAR + " ize"})
    assert r.status_code == 200
    db.expire_all()
    assert db.get(Pair, uuid.UUID(pid)).fra.current_text == source_text  # côté source intouchable
    # Devenir le doublon d'un texte validé : refusé, rien n'est enregistré
    r = a.patch(f"/me/contributions/pair/{pid}", {"ses": NEAR})
    assert r.status_code == 409 and r.json()["code"] == "duplicate" and r.json()["duplicates"]["blocked"]
    db.expire_all()
    assert db.get(Pair, uuid.UUID(pid)).ses.current_text == FAR + " ize"


def test_edit_resets_reviews_and_rejected_can_be_resubmitted(make_user, db):
    a = make_user()
    pid, _ = translate(a, FAR)
    v1 = make_user(validator=True)
    t = v1.get("/tasks/review").json()["tasks"][0]
    v1.post("/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "reject", "reason": "spelling"})
    v2 = make_user(validator=True)
    t = v2.get("/tasks/review").json()["tasks"][0]
    v2.post("/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "reject", "reason": "spelling"})
    db.expire_all()
    assert db.get(Pair, uuid.UUID(pid)).status == "rejected"
    r = a.patch(f"/me/contributions/pair/{pid}", {"ses": FAR + " ize"})
    assert r.status_code == 200 and r.json()["status"] == "in_review" and r.json()["reason"] is None
    db.expire_all()
    pair = db.get(Pair, uuid.UUID(pid))
    assert workflow.counted_reviews(db, pair) == []  # les avis de l'ancienne version ne comptent plus
    assert db.query(Review).count() == 2


def test_delete_own_pending_contribution(make_user, db):
    a = make_user()
    pid, _ = translate(a, FAR)
    pair = db.get(Pair, uuid.UUID(pid))
    src_id, ses_id = pair.source_sentence_id, pair.ses_sentence_id
    assert db.get(SourceSentence, src_id).completed_count == 1
    mono = free_text(a, [{"ses": BASE}, {"ses": NEAR}])["sentences"]
    db.expire_all()
    assert db.get(Sentence, uuid.UUID(mono[0]["sentence_id"])).dup_group_id is not None
    assert a.delete(f"/me/contributions/pair/{pid}").json() == {"ok": True}
    assert a.delete(f"/me/contributions/mono/{mono[1]['sentence_id']}").json() == {"ok": True}
    db.expire_all()
    assert db.get(Pair, uuid.UUID(pid)) is None and db.get(Sentence, ses_id) is None
    assert db.get(SourceSentence, src_id).completed_count == 0  # la phrase source repart en circulation
    # Le groupe réduit à un membre est dissous
    assert db.get(Sentence, uuid.UUID(mono[0]["sentence_id"])).dup_group_id is None
    assert len(a.get("/me/contributions").json()["items"]) == 1
    assert a.delete(f"/me/contributions/mono/{uuid7()}").status_code == 404


def test_concurrent_near_duplicates_see_each_other(make_user, db):
    """Deux envois simultanés : le verrou sérialise vérification + écriture, le second voit le premier."""
    import threading

    import pytest

    from app.db import SessionLocal, engine
    from app.models import User
    from app.services import contributions

    if engine.dialect.name != "postgresql":
        pytest.skip("verrou transactionnel propre à PostgreSQL")
    ids = [uuid.UUID(make_user().user_id), uuid.UUID(make_user().user_id)]
    barrier = threading.Barrier(2)
    out: dict[int, dict] = {}

    def submit(i: int, text: str):
        s = SessionLocal()
        try:
            user = s.get(User, ids[i])
            barrier.wait()
            out[i] = contributions.submit_text(
                s, user, {"id": str(uuid7()), "copy_ack": True, "genre": "conte", "sentences": [{"ses": text}]}
            )
            s.commit()
        finally:
            s.close()

    threads = [threading.Thread(target=submit, args=(0, BASE)), threading.Thread(target=submit, args=(1, NEAR))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    db.expire_all()
    groups = {s.dup_group_id for s in db.query(Sentence).filter_by(in_pair=False)}
    assert len(groups) == 1 and None not in groups
    assert sum(1 for r in out.values() if r["sentences"][0].get("grouped")) == 1


def test_admin_sets_duplicate_thresholds_and_deletes_user(make_user, make_staff, db):
    from app.models import User
    from app.services.accounts import SYSTEM_USER_ID

    admin = make_staff("admin")
    url = "/admin/settings"
    assert admin.put(url, {"values": {"duplicate_warn_threshold": 1.5}}).status_code == 422
    r = admin.put(url, {"values": {"duplicate_warn_threshold": 0.8, "duplicate_block_threshold": 0.7}})
    assert r.status_code == 422
    r = admin.put(url, {"values": {"duplicate_warn_threshold": 0.6, "duplicate_block_threshold": 0.85}})
    assert r.status_code == 200 and r.json()["values"]["duplicate_block_threshold"] == 0.85
    u = make_user()
    free_text(u, [{"ses": BASE}])
    assert admin.delete(f"/admin/users/{u.user_id}").json() == {"ok": True}
    db.expire_all()
    assert db.get(User, uuid.UUID(u.user_id)) is None
    assert db.query(Sentence).one().created_by == SYSTEM_USER_ID
    # Le compte système n'apparaît pas dans la liste des comptes
    assert all(x["id"] != str(SYSTEM_USER_ID) for x in admin.get("/admin/users").json()["items"])
