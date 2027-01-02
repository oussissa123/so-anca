import uuid

from app.ids import uuid7
from app.models import AuditItem, ControlResult, Pair, Review, User
from app.services import reliability, settings_store, workflow

from .conftest import add_control, add_sources, ses_text


def make_pair(author, n=1, seed=0):
    add_sources(n)
    tasks = author.get("/tasks/translate").json()["tasks"]
    ids = []
    for i, t in enumerate(tasks[:n]):
        cid = str(uuid7())
        assert (
            author.post(
                "/contributions/translations", {"id": cid, "task_id": t["task_id"], "text": ses_text(seed * 100 + i)}
            ).json()["status"]
            == "accepted"
        )
        ids.append(cid)
    return ids


def review(v, decision="validate", **kw):
    tasks = v.get("/tasks/review").json()["tasks"]
    assert tasks, "aucune tâche de validation"
    t = tasks[0]
    r = v.post("/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": decision, **kw})
    return t, r


def test_review_requires_validator_role(make_user):
    a = make_user()
    assert a.get("/tasks/review").status_code == 403


def test_two_validations_validate_pair_and_show_in_dashboard(make_user, db):
    author = make_user()
    [pid] = make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    t, r = review(v1)
    assert r.json()["target_status"] == "in_review"
    assert "author" not in str(t) and t["ses"]  # identité de l'auteur masquée
    _, r = review(v2)
    assert r.json()["target_status"] == "validated"
    pair = db.get(Pair, uuid.UUID(pid))
    db.refresh(pair)
    assert pair.status == "validated" and pair.agreement == 1.0 and pair.validated_at
    stats = author.get("/me/stats").json()
    assert stats["validated"] == 1 and stats["pending"] == 0
    assert any(b["code"] == "first_step" and b["earned"] for b in stats["badges"])
    notes = author.get("/me/notifications").json()
    assert notes["unread"] >= 1 and any(n["kind"] == "validated" for n in notes["items"])


def test_validator_never_sees_own_contribution(make_user):
    v = make_user(validator=True)
    make_pair(v)
    assert v.get("/tasks/review").json()["tasks"] == []


def test_two_rejections_reject_with_reason(make_user, db):
    author = make_user()
    [pid] = make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    t = v1.get("/tasks/review").json()["tasks"][0]
    r = v1.post("/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "reject"})
    assert r.status_code == 422  # motif obligatoire
    v1.post("/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "reject", "reason": "spelling"})
    _, r = review(v2, "reject", reason="spelling")
    assert r.json()["target_status"] == "rejected"
    assert db.get(Pair, uuid.UUID(pid)).reject_reason == "spelling"
    hist = author.get("/me/contributions?status=rejected").json()["items"]
    assert hist[0]["reason"] == "spelling"


def test_disagreement_needs_third_review(make_user):
    author = make_user()
    make_pair(author)
    v1, v2, v3 = (make_user(validator=True) for _ in range(3))
    review(v1, "validate")
    _, r = review(v2, "reject", reason="bad_translation")
    assert r.json()["target_status"] == "in_review"
    _, r = review(v3, "validate")
    assert r.json()["target_status"] == "validated"


def test_minor_correction_counts_as_validation(make_user, db):
    author = make_user()
    [pid] = make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    t = v1.get("/tasks/review").json()["tasks"][0]
    edited = t["ses"][:-1] + ("x" if t["ses"][-1] != "x" else "y")
    r = v1.post(
        "/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "correct", "edits": {"ses": edited}}
    )
    assert r.json()["target_status"] == "in_review"
    pair = db.get(Pair, uuid.UUID(pid))
    db.refresh(pair)
    assert pair.revision == 1 and pair.ses.current_text == edited
    _, r = review(v2)
    assert r.json()["target_status"] == "validated"


def test_substantial_correction_creates_new_version(make_user, db):
    author = make_user()
    [pid] = make_pair(author)
    v1, v2, v3 = (make_user(validator=True) for _ in range(3))
    review(v1, "validate")
    t = v2.get("/tasks/review").json()["tasks"][0]
    assert t["editable"] == ["ses"]  # seule la traduction est modifiable
    r = v2.post(
        "/reviews",
        {
            "id": str(uuid7()),
            "task_id": t["task_id"],
            "decision": "correct",
            "edits": {"ses": "Tondi wayna kuuru goy bon."},
        },
    )
    assert r.json()["target_status"] == "in_review"
    pair = db.get(Pair, uuid.UUID(pid))
    db.refresh(pair)
    assert pair.revision == 2
    assert [v.reason for v in pair.ses.versions][-1] == "correction"
    assert pair.ses.text_original != pair.ses.current_text  # RG-07
    # v1 peut revoir la nouvelle version ; le correcteur v2, non
    assert v2.get("/tasks/review").json()["tasks"] == []
    review(v1, "validate")
    _, r = review(v3, "validate")
    assert r.json()["target_status"] == "validated"
    # export : auteur et correcteur crédités
    from app.services.exporter import pair_record

    rec = pair_record(db, db.get(Pair, uuid.UUID(pid)), {})
    assert len(rec["co_contributors"]) == 1 and len(rec["validators"]) == 2


def test_dont_know_sends_to_arbitration_and_linguist_decides(make_user, make_staff, db):
    author = make_user()
    [pid] = make_pair(author)
    v1 = make_user(validator=True)
    _, r = review(v1, "dont_know")
    assert r.json()["target_status"] == "arbitration"
    ling = make_staff("linguist")
    q = ling.get("/admin/audit?kind=arbitration").json()
    assert q["counts"]["arbitration"] == 1
    item = q["items"][0]
    assert item["target"]["reviews"][0]["decision"] == "dont_know"
    r = ling.post(
        f"/admin/audit/{item['id']}/decide", {"decision": "validate", "edits": {"ses": "Ay ga koy habu hoo."}}
    )
    assert r.json()["target_status"] == "validated"
    pair = db.get(Pair, uuid.UUID(pid))
    db.refresh(pair)
    assert pair.linguist_reviewed and pair.ses.versions[-1].reason == "arbitrage"


def test_late_review_recorded_not_counted(make_user, db):
    author = make_user()
    [pid] = make_pair(author)
    v1, v2, v3 = (make_user(validator=True) for _ in range(3))
    t3 = v3.get("/tasks/review").json()["tasks"][0]  # réservée hors-ligne
    review(v1)
    review(v2)
    r = v3.post("/reviews", {"id": str(uuid7()), "task_id": t3["task_id"], "decision": "reject", "reason": "other"})
    assert r.json()["conflict"] is True
    assert db.get(Pair, uuid.UUID(pid)).status == "validated"
    assert db.query(Review).filter_by(counted=False).count() == 1


def test_review_control_in_queue(make_user, db):
    settings_store.set_many(db, {"control_rate": 1.0})
    db.commit()
    add_control(kind="review", expected=(), decision="reject", shown="Le marché est grand.")
    author = make_user()
    make_pair(author)
    v = make_user(validator=True)
    tasks = v.get("/tasks/review").json()["tasks"]
    assert len(tasks) == 2
    for t in tasks:
        v.post(
            "/reviews", {"id": str(uuid7()), "task_id": t["task_id"], "decision": "reject", "reason": "french_in_ses"}
        )
    res = db.query(ControlResult).one()
    assert res.passed and res.context == "review"


def test_audit_invalidation_recomputes(make_user, make_staff, db):
    author = make_user()
    [_pid] = make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    ling = make_staff("linguist")
    assert ling.post("/admin/audit/sample").json()["sampled"] == 1
    item = ling.get("/admin/audit?kind=sample").json()["items"][0]
    r = ling.post(f"/admin/audit/{item['id']}/decide", {"decision": "reject", "reason": "not_gao"})
    assert r.json()["target_status"] == "rejected"  # RG-06
    v1_user = db.get(User, uuid.UUID(v1.user_id))
    db.refresh(v1_user)
    assert v1_user.reliability == 0.0  # son seul avis est désormais en désaccord


def test_reliability_formula_and_validator_grant(db):
    from app.models import ControlItem, SourceSentence

    settings_store.set_many(db, {"validator_min_validated": 0})
    u = User(pseudonym="fiable", roles=["contributor"], reliability=0.5)
    src = SourceSentence(lang="fra", text="x y", text_normalized="x y", is_control=True)
    db.add_all([u, src])
    db.flush()
    item = ControlItem(kind="translate", source_sentence_id=src.id, expected_answers=["ay ga koy"], tolerance=0.2)
    db.add(item)
    db.flush()
    for _ in range(9):
        reliability.record_control(db, u, item, "ay ga koy")
    reliability.record_control(db, u, item, "tout autre chose")
    score = reliability.recompute(db, u.id)
    assert score == 0.9
    assert "validator" in u.roles  # RG-11
    for _ in range(10):
        reliability.record_control(db, u, item, "faux faux faux")
    reliability.recompute(db, u.id)
    assert u.reliability == 0.45
    assert "validator" not in u.roles  # retiré sous 0,70


def test_suspension_cancels_reviews(make_user, db):
    from app.models import ControlItem, SourceSentence

    author = make_user()
    [pid] = make_pair(author)
    v1, v2 = make_user(validator=True), make_user(validator=True)
    review(v1)
    review(v2)
    assert db.get(Pair, uuid.UUID(pid)).status == "validated"
    bad = db.get(User, uuid.UUID(v1.user_id))
    src = SourceSentence(lang="fra", text="x y", text_normalized="x y", is_control=True)
    db.add(src)
    db.flush()
    item = ControlItem(kind="translate", source_sentence_id=src.id, expected_answers=["ay ga koy"], tolerance=0.1)
    db.add(item)
    db.flush()
    for _ in range(30):
        reliability.record_control(db, bad, item, "nimporte quoi")
    reliability.recompute(db, bad.id)  # RG-12
    db.commit()
    assert bad.status == "suspended"
    pair = db.get(Pair, uuid.UUID(pid))
    db.refresh(pair)
    assert pair.status == "in_review"  # RG-13
    assert all(r.canceled for r in db.query(Review).filter_by(reviewer_id=bad.id))
    assert v1.get("/tasks/translate").status_code == 403


def test_workflow_evaluate_arbitration_after_three(db):
    """Avec 3 avis et un seuil de décision à 3, le désaccord part en arbitrage."""
    settings_store.set_many(db, {"reviews_to_decide": 3})
    from app.services.contributions import new_sentence

    author = User(pseudonym="aut", reliability=0.9)
    db.add(author)
    db.flush()
    s = new_sentence(db, text="ay ga koy habu", lang="ses", user=author, status="in_review", domain=None)
    for i, d in enumerate(["validate", "reject", "validate"]):
        v = User(pseudonym=f"v{i}", roles=["validator"])
        db.add(v)
        db.flush()
        workflow.submit_review(db, v, s, review_id=uuid7(), decision=d, reason="other" if d == "reject" else None)
    assert s.status == "arbitration"
    assert db.query(AuditItem).filter_by(kind="arbitration").count() == 1
