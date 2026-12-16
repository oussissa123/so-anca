"""Export versionné JSONL (§ 8, F-BO-07, EX-01 à EX-05)."""

import hashlib
import io
import json
import zipfile
from collections import Counter

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..constants import ST_EXPORTED, ST_REJECTED, VALIDATED_STATES, VARIETY_EXPORT
from ..ids import iso, utcnow
from ..models import Export, Pair, Review, Sentence, User
from ..security import export_contributor_id
from . import storage

SCHEMA_VERSION = "1.0"


def next_version(db: Session) -> str:
    now = utcnow()
    prefix = f"corpus-v{now:%Y.%m}."
    n = db.scalar(select(func.count()).select_from(Export).where(Export.version.like(prefix + "%"))) or 0
    return f"{prefix}{n + 1}"


def _validators(db: Session, ttype: str, t) -> list[str]:
    reviews = db.scalars(
        select(Review)
        .where(
            Review.target_type == ttype,
            Review.target_id == t.id,
            Review.target_revision == t.revision,
            Review.canceled.is_(False),
            Review.effective == "validate",
        )
        .order_by(Review.created_at)
    )
    return [export_contributor_id(r.reviewer_id) for r in reviews]


def _co_contributors(sentences: list[Sentence], author) -> list[str]:
    ids = []
    for s in sentences:
        for v in s.versions:
            if v.reason == "correction" and v.author_id and v.author_id != author:
                cid = export_contributor_id(v.author_id)
                if cid not in ids:
                    ids.append(cid)
    return ids


def _variety(s: Sentence) -> str:
    return VARIETY_EXPORT.get(s.variety or "gao", "ses-gao")


def pair_record(db: Session, p: Pair, reliab: dict) -> dict:
    return {
        "id": str(p.id),
        "type": "pair",
        "ses": p.ses.current_text,
        "fra": p.fra.current_text,
        "ses_original": p.ses.text_original,
        "origin_lang": p.origin_lang,
        "variety": _variety(p.ses),
        "region": p.ses.region,
        "domain": p.domain,
        "source": {
            "kind": p.source_kind,
            "source_sentence_id": str(p.source_sentence_id) if p.source_sentence_id else None,
            "import_batch_id": str(p.import_batch_id) if p.import_batch_id else None,
            "license": p.ses.license or "CC-BY-4.0",
        },
        "document_id": str(p.ses.document_id) if p.ses.document_id else None,
        "contributor": export_contributor_id(p.created_by),
        "co_contributors": _co_contributors([p.ses, p.fra], p.created_by),
        "validators": _validators(db, "pair", p),
        "quality": {
            "agreement": p.agreement if p.agreement is not None else (1.0 if p.import_batch_id else None),
            "linguist_reviewed": p.linguist_reviewed,
            "contributor_reliability": reliab.get(p.created_by),
        },
        "created_at": iso(p.created_at),
        "validated_at": iso(p.validated_at),
    }


def mono_record(db: Session, s: Sentence, reliab: dict) -> dict:
    return {
        "id": str(s.id),
        "type": "mono",
        "ses": s.current_text,
        "ses_original": s.text_original,
        "origin_lang": "ses",
        "variety": _variety(s),
        "region": s.region,
        "domain": s.domain,
        "source": {
            "kind": s.source_kind,
            "source_sentence_id": None,
            "import_batch_id": str(s.import_batch_id) if s.import_batch_id else None,
            "license": s.license or "CC-BY-4.0",
        },
        "document_id": str(s.document_id) if s.document_id else None,
        "contributor": export_contributor_id(s.created_by),
        "co_contributors": _co_contributors([s], s.created_by),
        "validators": _validators(db, "sentence", s),
        "quality": {
            "agreement": s.agreement,
            "linguist_reviewed": s.linguist_reviewed,
            "contributor_reliability": reliab.get(s.created_by),
        },
        "created_at": iso(s.created_at),
        "validated_at": iso(s.validated_at),
    }


def _apply_filters(q, model, f: dict):
    statuses = f.get("statuses") or sorted(VALIDATED_STATES)
    q = q.where(model.status.in_(statuses))
    if f.get("domains"):
        q = q.where(model.domain.in_(f["domains"]))
    if f.get("since"):
        q = q.where(model.validated_at >= f["since"])
    if f.get("until"):
        q = q.where(model.validated_at <= f["until"])
    if not f.get("include_test"):
        q = q.where(model.reserved_test.is_(False))  # EX-04
    if f.get("corpus_version"):
        q = q.where(model.exported_version == f["corpus_version"])
    return q


def build(db: Session, export: Export) -> Export:
    f = dict(export.filters or {})
    types = f.get("types") or ["pair", "mono"]
    varieties = set(f.get("varieties") or [])
    reliab = {u.id: round(u.reliability, 3) for u in db.scalars(select(User))}
    lines: list[str] = []
    counts: Counter = Counter()
    by_domain: Counter = Counter()
    by_variety: Counter = Counter()
    exported_items = []
    if "pair" in types:
        for p in db.scalars(_apply_filters(select(Pair), Pair, f).order_by(Pair.id)):
            if varieties and (p.ses.variety or "gao") not in varieties:
                continue
            rec = pair_record(db, p, reliab)
            lines.append(json.dumps(rec, ensure_ascii=False))
            counts["pair"] += 1
            by_domain[p.domain or "none"] += 1
            by_variety[rec["variety"]] += 1
            exported_items.append(p)
    if "mono" in types:
        q = _apply_filters(select(Sentence), Sentence, f).where(Sentence.lang == "ses", Sentence.in_pair.is_(False))
        for s in db.scalars(q.order_by(Sentence.id)):
            if varieties and (s.variety or "gao") not in varieties:
                continue
            rec = mono_record(db, s, reliab)
            lines.append(json.dumps(rec, ensure_ascii=False))
            counts["mono"] += 1
            by_domain[s.domain or "none"] += 1
            by_variety[rec["variety"]] += 1
            exported_items.append(s)

    body = ("\n".join(lines) + ("\n" if lines else "")).encode()
    checksum = hashlib.sha256(body).hexdigest()
    previous = db.scalar(
        select(Export).where(Export.status == "done", Export.id != export.id).order_by(Export.created_at.desc())
    )
    new_items = sum(1 for i in exported_items if not i.exported_version)
    withdrawn = []
    for model in (Pair, Sentence):
        withdrawn += [
            str(i.id)
            for i in db.scalars(select(model).where(model.status == ST_REJECTED, model.exported_version.is_not(None)))
        ]
    credits = sorted(
        {
            u.pseudonym
            for u in db.scalars(select(User).where(User.credit_opt_in.is_(True), User.status != "deleted"))
            if any(i.created_by == u.id for i in exported_items)
        }
    )
    manifest = {
        "version": export.version,
        "schema_version": SCHEMA_VERSION,
        "created_at": iso(utcnow()),
        "filters": f,
        "counts": {
            "pair": counts["pair"],
            "mono": counts["mono"],
            "total": len(lines),
            "by_domain": dict(by_domain),
            "by_variety": dict(by_variety),
        },
        "files": {"corpus.jsonl": {"sha256": checksum, "bytes": len(body)}},
        "license": "CC-BY-4.0",
        "credits": credits,
        "previous_version": previous.version if previous else None,
    }
    changelog = [
        f"# {export.version}",
        "",
        f"- Date : {manifest['created_at']}",
        f"- Schéma JSONL : {SCHEMA_VERSION}",
        f"- Version précédente : {manifest['previous_version'] or 'aucune'}",
        f"- Paires : {counts['pair']} · Phrases monolingues : {counts['mono']}",
        f"- Nouveaux éléments depuis la version précédente : {new_items}",
        f"- Éléments retirés (invalidés lors d'un audit) : {len(withdrawn)}",
    ]
    if withdrawn:
        changelog += ["", "## Identifiants retirés", *[f"- {w}" for w in withdrawn[:5000]]]
    if export.notes:
        changelog += ["", "## Notes", export.notes]
    credits_md = (
        "# Crédits\n\nMerci aux contributeurs et contributrices bénévoles qui ont accepté d'être cités :\n\n"
        + "\n".join(f"- {c}" for c in credits)
        + "\n"
    )

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("corpus.jsonl", body)
        z.writestr("manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2))
        z.writestr("CHANGELOG.md", "\n".join(changelog) + "\n")
        z.writestr("CREDITS.md", credits_md)
    export.file_uri = storage.put(f"exports/{export.version}.zip", buf.getvalue(), "application/zip")
    export.checksum = checksum
    export.counts = manifest["counts"] | {"new": new_items, "withdrawn": len(withdrawn)}
    export.schema_version = SCHEMA_VERSION
    export.status = "done"
    if not f.get("include_test") and not f.get("dry_run"):
        for i in exported_items:
            if i.exported_version is None:
                i.exported_version = export.version
            if i.status != ST_EXPORTED:
                i.status = ST_EXPORTED
                if isinstance(i, Pair):
                    i.ses.status = ST_EXPORTED
                    i.fra.status = ST_EXPORTED
                    i.ses.exported_version = i.ses.exported_version or export.version
        for model in (Pair, Sentence):  # retraits notifiés une seule fois
            for i in db.scalars(select(model).where(model.status == ST_REJECTED, model.exported_version.is_not(None))):
                i.exported_version = None
    db.flush()
    return export
