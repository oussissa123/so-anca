"""Textes de référence (version 1.0, guide 1.1, en français) : conditions, licence, données, guide et FAQ.

Installés en base par la migration 0003 et par le jeu de démonstration. Les versions suivantes se publient
depuis le back-office (« Textes légaux ») : ce module n'est pas relu une fois la base initialisée.
La traduction en sonray et la relecture juridique restent à faire (point ouvert n° 5) ; d'ici là,
GET /legal/{type}?lang=ses renvoie le texte français.
"""

VERSION = "1.0"
# Guide orthographique 1.1 : alphabet du sonray de Gao (a … z sans q, v, x ; ɲ ŋ š ž) — migration 0005
GUIDE_VERSION = "1.1"

TERMS = """Gao senni firiji (« la parole de Gao en écriture ») est un projet bénévole et ouvert. Il rassemble des phrases en sonray, le songhay parlé à Gao, et leurs traductions en français, pour construire un traducteur automatique sonray ↔ français librement réutilisable. Chaque phrase que vous écrivez, traduisez ou relisez aide à faire entrer notre langue dans les outils numériques.

En cochant « J'accepte les conditions d'utilisation », vous acceptez les règles ci-dessous.

1. Une participation libre et bénévole
La participation est gratuite et volontaire. Aucune rémunération, aucun cadeau ni aucun avantage n'est promis en échange des contributions. Les badges et l'attestation de participation servent seulement à reconnaître votre engagement. Vous pouvez arrêter à tout moment, sans avoir à vous justifier.

2. Votre compte
- Vous vous connectez avec votre adresse e-mail et un code à usage unique envoyé à cette adresse. Gardez l'accès à votre boîte e-mail pour vous.
- Un seul compte par personne. Les comptes multiples, créés par exemple pour valider ses propres phrases, sont interdits.
- Choisissez un pseudonyme qui ne révèle pas votre nom complet et qui ne soit ni injurieux ni trompeur.
- Les personnes de moins de 18 ans participent avec l'accord d'un parent ou d'un tuteur.

3. Ce que vous pouvez envoyer
- Des phrases que vous écrivez vous-même, des traductions que vous faites vous-même, ou des expressions de la tradition orale (proverbes, contes, chants) qui appartiennent à tous.
- Écrivez le sonray tel qu'on le parle à Gao, en suivant le guide orthographique, et le français correctement.

4. Ce qui est interdit
- Recopier un texte publié (livre, journal, site web, chanson d'un artiste) : il appartient à son auteur.
- Utiliser un traducteur automatique (Google Traduction ou autre). Le projet a besoin de votre langue, pas de celle d'une machine.
- Écrire des informations personnelles : nom complet, numéro de téléphone, adresse, à propos de vous ou de quelqu'un d'autre.
- Les propos injurieux, haineux, violents, à caractère sexuel ou visant une personne, une famille, une ethnie ou une religion.
- Envoyer des phrases au hasard ou en série pour augmenter ses chiffres.

5. Relecture et qualité
Chaque contribution est relue par d'autres bénévoles avant d'entrer dans le corpus. Des phrases de contrôle, dont la réponse est connue, permettent de mesurer la fiabilité de chacun. Une contribution peut être corrigée, rejetée avec un motif, ou signalée. Un plafond quotidien de contributions s'applique pour préserver la qualité. Après un nombre suffisant de contributions validées et une bonne fiabilité, vous pouvez être invité·e à devenir validateur·rice.

6. Respect des règles
En cas de manquement (texte copié, traduction automatique, contenu interdit, comptes multiples, fraude), l'équipe du projet peut rejeter les contributions concernées, suspendre ou fermer le compte. Vous pouvez contester une décision depuis le menu Aide de l'application.

7. Vos contributions
Les contributions sont publiées sous licence libre CC BY 4.0 (voir le document « Licence des contributions »). Vous restez libre de réutiliser vos propres phrases comme vous le souhaitez.

8. Fin de la participation
Vous pouvez supprimer votre compte à tout moment depuis votre profil. Vos données personnelles sont alors effacées ; les contributions déjà validées restent dans le corpus, rattachées à un pseudonyme anonyme.

9. Le service
Le service est fourni par une équipe bénévole, sans garantie de disponibilité permanente. Il peut être interrompu pour maintenance ou évoluer. Le traducteur issu du corpus peut se tromper : ne l'utilisez pas seul pour des usages médicaux, juridiques ou administratifs.

10. Évolution des conditions
Si ces conditions changent, une nouvelle version vous sera présentée dans l'application et vous devrez l'accepter pour continuer à contribuer. La version et la date de votre acceptation sont enregistrées.

Pour toute question : menu Aide de l'application."""

LICENSE = """Le but du projet est que la langue sonray dispose d'un corpus ouvert, que tout le monde peut utiliser : chercheurs, écoles, associations, développeurs, médias. C'est pourquoi les contributions sont publiées sous une licence libre.

En cochant « J'accepte que mes contributions soient publiées sous licence CC BY 4.0 », vous acceptez ce qui suit.

1. La licence
Chaque phrase, traduction ou correction que vous envoyez est mise à disposition sous la licence Creative Commons Attribution 4.0 International (CC BY 4.0) :
https://creativecommons.org/licenses/by/4.0/deed.fr

2. Ce que la licence permet
Toute personne peut, sans demander d'autorisation et sans payer :
- copier et redistribuer le corpus ;
- le modifier, le corriger, le compléter, s'en servir pour entraîner un traducteur ou d'autres outils ;
- l'utiliser, y compris dans un produit ou un service commercial.

3. La seule condition : citer la source
Celui qui réutilise le corpus doit citer le projet Gao senni firiji et la licence, et indiquer s'il a apporté des modifications.

4. Ce que vous garantissez
Vous garantissez que vous avez le droit de partager ce que vous envoyez : il s'agit de votre propre texte, de votre propre traduction, ou d'une expression de la tradition orale qui n'appartient à personne en particulier. Vous n'envoyez pas de texte publié par quelqu'un d'autre.

5. Votre nom dans le corpus
Dans les fichiers publiés, les contributions ne portent pas votre pseudonyme : elles sont rattachées à un identifiant anonyme. Si vous le souhaitez, vous pouvez demander dans votre profil que votre pseudonyme figure dans la liste des contributeurs remerciés. Ce choix se modifie à tout moment.

6. Une licence définitive
Une licence CC BY ne peut pas être retirée pour les copies déjà diffusées. Si vous supprimez votre compte, les contributions déjà validées restent dans le corpus, sous la même licence, rattachées à un pseudonyme anonyme. Les contributions encore en attente de relecture sont, elles, annulées.

7. Vos droits sur vos phrases
La licence ne vous retire rien : vous restez l'auteur·rice de vos textes et vous pouvez les réutiliser ailleurs, librement.

8. Les textes importés
Les textes fournis par des partenaires (écoles, radios, associations) ne sont importés qu'avec un accord écrit de leur ayant droit et sous une licence compatible, indiquée dans le corpus."""

PRIVACY = """Nous collectons le moins de données possible, uniquement ce qui sert au projet. Vos données ne sont jamais vendues ni utilisées pour de la publicité.

1. Les données que nous collectons
Pour votre compte :
- votre adresse e-mail, pour vous envoyer le code de connexion ;
- votre numéro de téléphone et son pays, pour vous contacter en cas de besoin ; il est chiffré et n'est jamais affiché ;
- votre pseudonyme.
Pour décrire le corpus (profil déclaratif) :
- la variété de sonray que vous parlez, votre langue natale, votre région ou ville, votre pays de résidence, votre origine (pays, région, cercle, commune, village) ;
- votre niveau en sonray et en français (auto-évaluation) ;
- votre tranche d'âge, si vous choisissez de l'indiquer.
Pendant que vous contribuez :
- vos contributions, vos relectures et leur historique ;
- des indicateurs de qualité : score de fiabilité, résultats aux phrases de contrôle, durée de saisie (pour repérer les copier-coller et les traductions automatiques) ;
- des données techniques : identifiant de l'appareil pour les notifications, version de l'application, journaux de connexion.
Nous ne demandons jamais de pièce d'identité, de photo ni de localisation GPS.

2. À quoi elles servent
- Vous connecter et sécuriser votre compte.
- Faire fonctionner la collecte : vous proposer des phrases, organiser la relecture, calculer votre fiabilité, vous envoyer des notifications.
- Décrire le corpus de façon globale (par exemple : « 60 % des phrases viennent de locuteurs de Gao »), pour savoir quelles variétés et quelles régions sont représentées.
- Prévenir la fraude : comptes multiples, envois en série, plafond quotidien.
- Établir votre attestation de participation, si vous la demandez.

3. Ce qui est publié
Le corpus publié contient les phrases et traductions validées. Chaque contribution y est rattachée à un identifiant anonyme, impossible à relier à vous. Votre adresse e-mail, votre numéro, votre pseudonyme et votre origine détaillée n'y figurent jamais. Votre pseudonyme n'apparaît dans la liste des contributeurs remerciés que si vous l'avez demandé dans votre profil.

4. Qui y a accès
Seule l'équipe du projet (administrateurs, linguistes, modérateurs) accède aux données, chacun selon son rôle ; les actions sensibles sont enregistrées dans un journal d'audit. Les autres bénévoles voient seulement votre pseudonyme et vos contributions à relire. Nous faisons appel à des prestataires techniques (hébergement, envoi des e-mails, notifications), qui ne traitent les données que pour notre compte. Les données ne sont transmises à aucune autre personne, sauf obligation légale.

5. Sécurité
Connexions chiffrées (HTTPS), numéro de téléphone chiffré, base de données et sauvegardes chiffrées, accès au back-office protégé par mot de passe et double authentification. L'hébergement se fait dans un pays offrant un niveau de protection suffisant.

6. Durée de conservation
- Vos données de compte sont conservées tant que votre compte existe.
- À la suppression du compte, l'e-mail, le téléphone, l'origine, la région et la tranche d'âge sont effacés immédiatement ; votre pseudonyme est remplacé par un pseudonyme anonyme. Elles disparaissent des sauvegardes au fil de leur renouvellement.
- Les journaux techniques, qui ne contiennent pas de données personnelles en clair, sont conservés 12 mois.
- Les contributions validées restent dans le corpus, de façon anonyme (voir la licence).

7. Vos droits
Depuis votre profil, à tout moment, vous pouvez :
- consulter et corriger vos informations ;
- télécharger une copie de toutes vos données ;
- retirer votre consentement et supprimer votre compte.
Pour toute autre demande, ou pour une réclamation, écrivez-nous depuis le menu Aide de l'application. Vous pouvez aussi vous adresser à l'Autorité de protection des données à caractère personnel du Mali (APDP) ou, si vous résidez dans l'Union européenne, à l'autorité de protection des données de votre pays.

8. Cadre légal
Le traitement respecte la loi malienne n° 2013-015 du 21 mai 2013 sur la protection des données à caractère personnel et, pour les personnes résidant dans l'Union européenne, le Règlement général sur la protection des données (RGPD). Il repose sur votre consentement, donné sur cet écran.

9. Changements
Si cette politique change, la nouvelle version vous sera présentée dans l'application avant que vous puissiez continuer à contribuer."""

GUIDE = """Ce guide vous aide à écrire le sonray de façon régulière, pour que le traducteur apprenne une seule manière d'écrire chaque mot. Version provisoire : l'orthographe de référence est en cours de fixation avec les linguistes (point ouvert n° 1). En cas de doute, faites au mieux : les relecteurs sont là pour corriger.

1. Écrire le sonray de Gao
- Écrivez comme on parle à Gao, dans une langue naturelle de tous les jours.
- N'utilisez pas de mot français quand un mot sonray existe. Si un mot emprunté est vraiment d'usage courant à Gao, écrivez-le comme il se prononce en sonray.
- Si vous parlez une autre variété (Tombouctou, zarma…), indiquez-la dans votre profil plutôt que de la mélanger avec le parler de Gao.

2. L'alphabet
Le sonray de Gao s'écrit avec ces lettres : a b c d e f g h i j k l m n ɲ ŋ o p r s š t u w y z ž.
- Les lettres q, v et x ne sont pas utilisées. La lettre c se prononce « tch » et j « dj ».
- Pas d'accents (à, é, è…), ni de voyelles nasales (ã, õ…), ni de ɛ ou ɔ : écrivez a, e, i, o, u.
- Une voyelle longue s'écrit doublée : « aa », « ee », « ii », « oo », « uu ».
La barre au-dessus du clavier propose les lettres qui n'existent pas en français :
- ɲ / Ɲ : le son « gn » de « montagne ». Écrivez ɲ, pas « gn » ni « ny ».
- ŋ / Ŋ : le son « ng » de « parking ». Écrivez ŋ, pas « ng ».
- š / Š : le son « ch » de « chat ». Écrivez š, pas « ch » ni « sh ».
- ž / Ž : le son « j » de « jour ». Écrivez ž, pas « j » (la lettre j se prononce « dj »).
L'application vous prévient (sans bloquer) si vous tapez un caractère qui n'est pas dans cet alphabet.

3. Une phrase bien formée
- Une seule phrase par champ, complète et compréhensible seule.
- Commencez par une majuscule et terminez par un point, un point d'interrogation ou un point d'exclamation.
- Au moins deux mots, et pas plus de 300 caractères.
- Écrivez les nombres en lettres quand c'est possible : le traducteur doit apprendre les mots.
- Pas d'abréviation ni d'écriture « SMS ».

4. Traduire
- Traduisez le sens, pas mot à mot. La traduction doit sonner naturelle dans la langue d'arrivée.
- Gardez le même ton et le même niveau de langue : une phrase familière reste familière, une question reste une question.
- Ne rajoutez rien et n'oubliez rien : pas d'explication entre parenthèses.
- Une traduction beaucoup plus longue ou plus courte que la phrase source sera signalée : vérifiez-la.
- Les noms de lieux connus (Gao, Bamako, le fleuve Niger) s'écrivent comme d'habitude. Remplacez les noms de personnes par des prénoms courants inventés.
- Si vous ne comprenez pas la phrase source, ou si elle n'a pas de sens, passez-la ou signalez-la.

5. À ne jamais faire
- Utiliser un traducteur automatique : ces phrases sont repérées et rejetées.
- Recopier un texte publié (livre, journal, site, chanson d'artiste).
- Écrire un nom complet, un numéro de téléphone, une adresse ou toute information sur une personne réelle.
- Écrire des propos injurieux ou blessants.

6. Relire les autres
- Validez une contribution si elle est correcte, même si vous l'auriez dite autrement.
- Corrigez les petites fautes (lettre spéciale oubliée, accent en trop, ponctuation) au lieu de rejeter.
- Rejetez en choisissant le bon motif : mauvaise traduction, hors parler de Gao, orthographe non conforme, français dans le champ sonray, traduction automatique suspectée, contenu inapproprié, données personnelles.
- En cas de doute, passez : mieux vaut passer que deviner."""

FAQ = """Est-ce que je suis payé·e ? Non, toutes les contributions sont bénévoles.

Que deviennent mes phrases ? Elles sont relues par d'autres bénévoles puis intégrées à un corpus ouvert (licence CC BY 4.0) qui servira à entraîner un traducteur sonray–français.

Mon nom apparaîtra-t-il ? Non : dans le corpus publié, vos contributions sont anonymes. Vous pouvez demander dans votre profil que votre pseudonyme figure dans la liste des contributeurs remerciés.

Puis-je contribuer sans internet ? Oui, sur mobile : téléchargez des lots de phrases, travaillez hors connexion, l'envoi se fait au retour du réseau.

Comment devenir validateur·rice ? Après 100 contributions validées et un score de fiabilité d'au moins 0,80.

Comment supprimer mon compte ? Depuis votre profil. Vos données personnelles sont effacées ; vos contributions validées restent dans le corpus, de façon anonyme."""

# doc_type -> (titre, texte)
LEGAL: dict[str, tuple[str, str]] = {
    "terms": ("Conditions d'utilisation", TERMS),
    "license": ("Licence des contributions (CC BY 4.0)", LICENSE),
    "privacy": ("Politique de données", PRIVACY),
    "guide": ("Guide orthographique", GUIDE),
    "faq": ("Questions fréquentes", FAQ),
}
