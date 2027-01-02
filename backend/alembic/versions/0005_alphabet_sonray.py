"""guide orthographique 1.1 : alphabet du sonray de Gao

Revision ID: 0005
Revises: 0004
Create Date: 2027-01-02

L'alphabet du sonray de Gao est : a b c d e f g h i j k l m n ɲ ŋ o p r s š t u w y z ž. Le guide 1.0 présentait
ɛ, ɔ, les voyelles nasales et les accents, et ne citait pas š ni ž. On publie le guide 1.1 (app.legal_texts.GUIDE)
à la place de la version courante, seulement si celle-ci est encore le texte d'origine (le guide 1.0, ou déjà le
1.1 posé en 1.0 par la migration 0003 sur une base neuve) : un guide republié depuis le back-office n'est pas touché.
Les paramètres « special_chars » et « reference_alphabet » ne sont pas en base tant qu'on ne les a pas modifiés
dans le back-office : ils prennent alors les nouvelles valeurs par défaut du code.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op
from app.ids import utcnow, uuid7
from app.legal_texts import GUIDE, GUIDE_VERSION

revision: str = "0005"
down_revision: str | Sequence[str] | None = "0004"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

legal = sa.table(
    "legal_document",
    sa.column("id", sa.Uuid),
    sa.column("doc_type", sa.String),
    sa.column("version", sa.String),
    sa.column("lang", sa.String),
    sa.column("title", sa.String),
    sa.column("body", sa.Text),
    sa.column("current", sa.Boolean),
    sa.column("created_at", sa.DateTime),
)

# Texte du guide 1.0, tel que posé par la migration 0003
OLD_GUIDE = "Ce guide vous aide à écrire le sonray de façon régulière, pour que le traducteur apprenne une seule manière d'écrire chaque mot. Version provisoire : l'orthographe de référence est en cours de fixation avec les linguistes (point ouvert n° 1). En cas de doute, faites au mieux : les relecteurs sont là pour corriger.\n\n1. Écrire le sonray de Gao\n- Écrivez comme on parle à Gao, dans une langue naturelle de tous les jours.\n- N'utilisez pas de mot français quand un mot sonray existe. Si un mot emprunté est vraiment d'usage courant à Gao, écrivez-le comme il se prononce en sonray.\n- Si vous parlez une autre variété (Tombouctou, zarma…), indiquez-la dans votre profil plutôt que de la mélanger avec le parler de Gao.\n\n2. Les lettres spéciales\nLa barre au-dessus du clavier propose les lettres qui n'existent pas en français :\n- ɲ / Ɲ : le son « gn » de « montagne ». Écrivez ɲ, pas « gn » ni « ny ».\n- ŋ / Ŋ : le son « ng » de « parking ». Écrivez ŋ, pas « ng ».\n- ɛ / Ɛ : le « è » ouvert de « mère ».\n- ɔ / Ɔ : le « o » ouvert de « porte ».\n- ã, ẽ, ĩ, õ, ũ : les voyelles nasales (prononcées « par le nez »), comme dans « hõ ».\n- à, á, è, é… : les accents servent seulement quand ils évitent une confusion entre deux mots.\n- ʼ : l'apostrophe sonray, pour marquer une coupure dans un mot.\nL'application vous prévient (sans bloquer) si vous tapez un caractère qui n'est pas dans l'alphabet de référence.\n\n3. Une phrase bien formée\n- Une seule phrase par champ, complète et compréhensible seule.\n- Commencez par une majuscule et terminez par un point, un point d'interrogation ou un point d'exclamation.\n- Au moins deux mots, et pas plus de 300 caractères.\n- Écrivez les nombres en lettres quand c'est possible : le traducteur doit apprendre les mots.\n- Pas d'abréviation ni d'écriture « SMS ».\n\n4. Traduire\n- Traduisez le sens, pas mot à mot. La traduction doit sonner naturelle dans la langue d'arrivée.\n- Gardez le même ton et le même niveau de langue : une phrase familière reste familière, une question reste une question.\n- Ne rajoutez rien et n'oubliez rien : pas d'explication entre parenthèses.\n- Une traduction beaucoup plus longue ou plus courte que la phrase source sera signalée : vérifiez-la.\n- Les noms de lieux connus (Gao, Bamako, le fleuve Niger) s'écrivent comme d'habitude. Remplacez les noms de personnes par des prénoms courants inventés.\n- Si vous ne comprenez pas la phrase source, ou si elle n'a pas de sens, passez-la ou signalez-la.\n\n5. À ne jamais faire\n- Utiliser un traducteur automatique : ces phrases sont repérées et rejetées.\n- Recopier un texte publié (livre, journal, site, chanson d'artiste).\n- Écrire un nom complet, un numéro de téléphone, une adresse ou toute information sur une personne réelle.\n- Écrire des propos injurieux ou blessants.\n\n6. Relire les autres\n- Validez une contribution si elle est correcte, même si vous l'auriez dite autrement.\n- Corrigez les petites fautes (lettre spéciale oubliée, ponctuation) au lieu de rejeter.\n- Rejetez en choisissant le bon motif : mauvaise traduction, hors parler de Gao, orthographe non conforme, français dans le champ sonray, traduction automatique suspectée, contenu inapproprié, données personnelles.\n- En cas de doute, passez : mieux vaut passer que deviner."


def _current_guides(bind) -> list:
    return bind.execute(
        sa.select(legal.c.id, legal.c.lang, legal.c.title, legal.c.body, legal.c.version).where(
            legal.c.doc_type == "guide", legal.c.current.is_(True)
        )
    ).all()


def upgrade() -> None:
    bind = op.get_bind()
    for row in _current_guides(bind):
        if row.version == GUIDE_VERSION:
            continue
        # Le texte d'origine peut être précédé d'un avertissement (version sonray du jeu de démonstration).
        if row.body.endswith(OLD_GUIDE):
            prefix = row.body[: len(row.body) - len(OLD_GUIDE)]
        elif row.body.endswith(GUIDE):
            prefix = row.body[: len(row.body) - len(GUIDE)]
        else:
            continue  # guide republié depuis le back-office : on n'y touche pas
        taken = bind.scalar(
            sa.select(sa.func.count())
            .select_from(legal)
            .where(legal.c.doc_type == "guide", legal.c.lang == row.lang, legal.c.version == GUIDE_VERSION)
        )
        if taken:
            continue
        bind.execute(legal.update().where(legal.c.id == row.id).values(current=False))
        bind.execute(
            legal.insert().values(
                id=uuid7(),
                doc_type="guide",
                version=GUIDE_VERSION,
                lang=row.lang,
                title=row.title,
                body=prefix + GUIDE,
                current=True,
                created_at=utcnow(),
            )
        )


def downgrade() -> None:
    bind = op.get_bind()
    for row in _current_guides(bind):
        if row.version != GUIDE_VERSION or not row.body.endswith(GUIDE):
            continue
        bind.execute(legal.delete().where(legal.c.id == row.id))
        bind.execute(
            legal.update()
            .where(legal.c.doc_type == "guide", legal.c.lang == row.lang, legal.c.version == "1.0")
            .values(current=True)
        )
