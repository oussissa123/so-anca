"""Import de fichiers (F-IMP-01 à F-IMP-05) : CSV, TSV, JSONL, TXT."""

import csv
import io
import json

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..constants import DOMAINS, ST_CANCELED, ST_VALIDATED
from ..errors import ApiError
from ..ids import utcnow
from ..models import Document, ImportBatch, Pair, Sentence, SourceSentence
from . import audit, checks, settings_store, storage
from .contributions import import_validated_status, new_sentence
from .text import norm_key, normalize

KINDS = {"mono_ses", "parallel", "source_fra", "source_ses"}
ALIASES = {
    "ses": ["ses", "sonray", "songhay", "son", "text_ses"],
    "fra": ["fra", "fr", "french", "francais", "français", "text_fra"],
    "text": ["text", "texte", "sentence", "phrase"],
}


def _pick(row: dict, key: str) -> str | None:
    lower = {k.lower().strip(): v for k, v in row.items() if k}
    for alias in ALIASES.get(key, [key]):
        if alias in lower and lower[alias] is not None:
            return str(lower[alias]).strip()
    return None


def read_rows(data: bytes, filename: str) -> list[dict]:
    text = data.decode("utf-8-sig", errors="replace")
    name = filename.lower()
    if name.endswith(".jsonl") or name.endswith(".ndjson"):
        rows = []
        for line in text.splitlines():
            if not line.strip():
                continue
            try:
                obj = json.loads(line)
                rows.append(obj if isinstance(obj, dict) else {"__error": "not_an_object"})
            except json.JSONDecodeError:
                rows.append({"__error": "invalid_json"})
        return rows
    if name.endswith(".csv") or name.endswith(".tsv"):
        delim = "\t" if name.endswith(".tsv") else ","
        if name.endswith(".csv") and text.count(";") > text.count(","):
            delim = ";"
        return list(csv.DictReader(io.StringIO(text), delimiter=delim))
    if name.endswith(".txt"):
        rows = []
        for line in text.splitlines():
            if not line.strip():
                continue
            if "\t" in line:
                a, b = line.split("\t", 1)
                rows.append({"ses": a, "fra": b})
            else:
                rows.append({"text": line})
        return rows
    raise ApiError(422, "unsupported_format", "Formats acceptés : CSV, TSV, JSONL, TXT.")


def validate_row(db: Session, kind: str, row: dict, cfg: dict) -> tuple[dict | None, str | None]:
    if "__error" in row:
        return None, row["__error"]
    domain = _pick(row, "domain") or None
    if domain and domain not in DOMAINS:
        return None, f"invalid_domain:{domain}"
    max_chars = cfg["max_chars"]
    if kind == "mono_ses":
        ses = _pick(row, "ses") or _pick(row, "text")
        if not ses:
            return None, "missing_ses"
        if len(normalize(ses)) > max_chars:
            return None, "too_long"
        if checks.looks_french(ses):
            return None, "french_in_ses"
        return {"ses": ses, "domain": domain, "document": _pick(row, "document")}, None
    if kind == "parallel":
        ses, fra = _pick(row, "ses"), _pick(row, "fra")
        if not ses or not fra:
            return None, "missing_ses_or_fra"
        if len(normalize(ses)) > max_chars or len(fra) > max_chars:
            return None, "too_long"
        if checks.looks_french(ses):
            return None, "french_in_ses"
        return {"ses": ses, "fra": fra, "domain": domain, "document": _pick(row, "document")}, None
    lang = "fra" if kind == "source_fra" else "ses"
    text = _pick(row, lang) or _pick(row, "text")
    if not text:
        return None, f"missing_{lang}"
    if len(text) > max_chars:
        return None, "too_long"
    try:
        priority = int(_pick(row, "priority") or 0)
    except ValueError:
        return None, "invalid_priority"
    return {"text": text, "domain": domain, "priority": priority, "mt_output": _pick(row, "mt_output")}, None


def preview(db: Session, data: bytes, filename: str, kind: str, limit: int = 20) -> dict:
    if kind not in KINDS:
        raise ApiError(422, "invalid_kind")
    rows = read_rows(data, filename)
    cfg = settings_store.get_all(db)
    ok, errors, sample = 0, [], []
    for i, row in enumerate(rows, 1):
        parsed, err = validate_row(db, kind, row, cfg)
        if err:
            errors.append({"line": i, "error": err})
        else:
            ok += 1
            if len(sample) < limit:
                sample.append({"line": i, **parsed})
    return {"total": len(rows), "valid": ok, "invalid": len(errors), "errors": errors[:500], "sample": sample}


def run(db: Session, batch: ImportBatch) -> ImportBatch:
    """Exécuté en tâche de fond (Celery)."""
    batch.status = "running"
    db.flush()
    rows = read_rows(storage.get(batch.file_uri), batch.filename)
    cfg = settings_store.get_all(db)
    errors = []
    imported = 0
    status = import_validated_status(batch.circuit)
    docs: dict[str, Document] = {}

    def doc_for(name: str | None) -> Document:
        key = name or "__default__"
        if key not in docs:
            d = Document(kind="import", title=name or batch.source, domain=batch.domain, import_batch_id=batch.id)
            db.add(d)
            db.flush()
            docs[key] = d
        return docs[key]

    seen: set[str] = set()
    for i, row in enumerate(rows, 1):
        parsed, err = validate_row(db, batch.kind, row, cfg)
        if err:
            errors.append({"line": i, "error": err})
            continue
        domain = parsed.get("domain") or batch.domain
        if batch.kind in ("source_fra", "source_ses"):
            lang = "fra" if batch.kind == "source_fra" else "ses"
            key = norm_key(parsed["text"], lang)
            if key in seen:
                errors.append({"line": i, "error": "duplicate_in_file"})
                continue
            seen.add(key)
            db.add(
                SourceSentence(
                    lang=lang,
                    text=normalize(parsed["text"], lang),
                    text_normalized=normalize(parsed["text"], lang),
                    domain=domain,
                    origin="import",
                    license=batch.license,
                    campaign_id=batch.campaign_id,
                    import_batch_id=batch.id,
                    priority=parsed["priority"],
                    mt_output=parsed.get("mt_output"),
                    target_count=(settings_store.get(db, "default_target_count")),
                )
            )
            imported += 1
            continue
        key = norm_key(parsed["ses"], "ses")
        if key in seen or checks.is_duplicate_ses(db, parsed["ses"]):
            errors.append({"line": i, "error": "duplicate"})
            continue
        seen.add(key)
        doc = doc_for(parsed.get("document"))
        ses_s = new_sentence(
            db,
            text=parsed["ses"],
            lang="ses",
            user=None,
            status=status,
            domain=domain,
            document_id=doc.id,
            position=i,
            in_pair=batch.kind == "parallel",
            source_kind="import",
            license=batch.license,
            import_batch_id=batch.id,
        )
        ses_s.variety = "gao"
        if status == ST_VALIDATED:
            ses_s.validated_at = ses_s.decided_at = utcnow()
        if batch.kind == "parallel":
            fra_s = new_sentence(
                db,
                text=parsed["fra"],
                lang="fra",
                user=None,
                status=status,
                domain=domain,
                document_id=doc.id,
                position=i,
                in_pair=True,
                source_kind="import",
                license=batch.license,
                import_batch_id=batch.id,
            )
            p = Pair(
                ses_sentence_id=ses_s.id,
                fra_sentence_id=fra_s.id,
                origin_lang="ses",
                domain=domain,
                status=status,
                source_kind="import",
                import_batch_id=batch.id,
            )
            if status == ST_VALIDATED:
                p.validated_at = p.decided_at = utcnow()
                p.agreement = 1.0
            db.add(p)
        imported += 1
        if imported % 500 == 0:
            db.flush()
    batch.row_count = len(rows)
    batch.imported_count = imported
    batch.error_count = len(errors)
    batch.errors = errors[:2000]
    batch.status = "done"
    batch.finished_at = utcnow()
    db.flush()
    return batch


def cancel(db: Session, batch: ImportBatch, actor_id) -> ImportBatch:
    """F-IMP-05 : annulation tant qu'aucun élément n'a été exporté."""
    for model in (Pair, Sentence):
        exported = db.scalar(
            select(model.id).where(model.import_batch_id == batch.id, model.exported_version.is_not(None)).limit(1)
        )
        if exported:
            raise ApiError(409, "already_exported", "Des éléments de ce lot figurent déjà dans un export.")
    for model in (Pair, Sentence):
        for item in db.scalars(select(model).where(model.import_batch_id == batch.id)):
            item.status = ST_CANCELED
    for src in db.scalars(select(SourceSentence).where(SourceSentence.import_batch_id == batch.id)):
        src.active = False
    batch.status = "canceled"
    audit.log(db, actor_id, "import.cancel", f"import:{batch.id}")
    db.flush()
    return batch
