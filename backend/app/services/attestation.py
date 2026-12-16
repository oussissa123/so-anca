"""Attestation de contribution en PDF (F-MOT-05)."""

from fpdf import FPDF

from ..ids import utcnow
from ..models import User


def _latin(s: str) -> str:
    return s.encode("latin-1", "replace").decode("latin-1")


def build(user: User, stats: dict) -> bytes:
    pdf = FPDF(format="A4")
    pdf.set_auto_page_break(True, 20)
    pdf.add_page()
    pdf.set_fill_color(196, 98, 45)
    pdf.rect(0, 0, 210, 38, "F")
    pdf.set_text_color(255, 255, 255)
    pdf.set_font("Helvetica", "B", 22)
    pdf.set_xy(15, 11)
    pdf.cell(0, 10, "Gao senni firiji")
    pdf.set_font("Helvetica", "", 11)
    pdf.set_xy(15, 22)
    pdf.cell(0, 8, _latin("Corpus ouvert sonray (songhay de Gao) - français"))

    pdf.set_text_color(30, 30, 30)
    pdf.set_xy(15, 55)
    pdf.set_font("Helvetica", "B", 18)
    pdf.cell(0, 10, "Attestation de contribution", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(4)
    pdf.set_font("Helvetica", "", 12)
    today = utcnow().strftime("%d/%m/%Y")
    pdf.multi_cell(
        0,
        7,
        _latin(
            f"L'équipe du projet « Traducteur automatique songhay (sonray) - français » atteste que la personne "
            f"inscrite sous le pseudonyme « {user.pseudonym} » contribue bénévolement, depuis le "
            f"{user.created_at:%d/%m/%Y}, à la constitution d'un corpus ouvert de la langue sonray, publié sous licence CC BY 4.0."
        ),
    )
    pdf.ln(6)
    rows = [
        ("Contributions envoyées", stats["sent"]),
        ("Contributions validées", stats["validated"]),
        ("Paires sonray-français", stats["pairs"]),
        ("Phrases sonray monolingues", stats["mono"]),
        ("Avis de validation donnés", stats["reviews"]),
        ("Jours d'activité", stats["active_days"]),
        ("Score de fiabilité", f"{stats['reliability']:.2f}"),
        ("Badges obtenus", sum(1 for b in stats["badges"] if b["earned"])),
    ]
    pdf.set_font("Helvetica", "", 12)
    for label, value in rows:
        pdf.set_fill_color(248, 240, 230)
        pdf.cell(120, 10, _latin("  " + label), border=0, fill=True)
        pdf.set_font("Helvetica", "B", 12)
        pdf.cell(50, 10, str(value), border=0, fill=True, align="R", new_x="LMARGIN", new_y="NEXT")
        pdf.set_font("Helvetica", "", 12)
        pdf.ln(2)
    pdf.ln(10)
    pdf.multi_cell(0, 7, _latin(f"Fait le {today}, pour servir et valoir ce que de droit."))
    pdf.ln(16)
    pdf.set_font("Helvetica", "I", 9)
    pdf.set_text_color(110, 110, 110)
    pdf.multi_cell(
        0,
        5,
        _latin("Document généré automatiquement. Aucune rémunération n'est associée à ces contributions bénévoles."),
    )
    return bytes(pdf.output())
