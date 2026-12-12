# Spécification fonctionnelle et technique — Système de collecte de données

**Projet :** Traducteur automatique songhay (sonray) ↔ français
**Périmètre :** Étape 1 du document de projet (application mobile et web de collecte, back-office, API)
**Variété cible :** songhay de Gao (songhay senni / koyraboro senni, ISO 639-3 `ses`)
**Version :** 1.1 · 12 décembre 2026 (collecte bénévole, sans paiement) · Préparé par OIS
**Statut :** brouillon à valider

---

## 1. Objet

Ce document définit ce que le système de collecte doit faire (partie fonctionnelle) et comment il est construit (partie technique). Il sert de référence au développement (M1 à M3), à la recette et à l'exploitation jusqu'à M9.

Le système doit permettre d'atteindre, à M9 :

| Indicateur | Cible |
|---|---|
| Paires sonray–français validées | ≥ 50 000 |
| Phrases monolingues sonray validées | ≥ 100 000 |
| Contributeurs actifs (à M6) | ≥ 300 |
| Accord entre validateurs | ≥ 80 % |

### 1.1 Dans le périmètre

- Application Flutter unique pour Android, iOS et web (contributeurs).
- Back-office web (équipe projet, linguistes, modérateurs).
- API back-end, base de données, stockage, exports.
- Contrôles automatiques à la soumission et workflow de validation humaine.

Toutes les contributions sont **bénévoles** : le système ne gère aucune rémunération ni aucun paiement.

### 1.2 Hors périmètre

- Voix (enregistrement, reconnaissance, synthèse) : phase 2.
- Module « Traduire » : spécifié à l'étape 7, mais l'architecture doit permettre son ajout.
- Pipeline de nettoyage par lots (MinHash, DVC) et constitution des jeux de données : étapes 2 et 3. Le système de collecte leur fournit des exports.

### 1.3 Glossaire

| Terme | Définition |
|---|---|
| Phrase | Unité de texte saisie ou validée (une phrase ou un court énoncé). |
| Paire | Phrase sonray et sa traduction française, liées. |
| Phrase source | Phrase proposée par le système pour être traduite. |
| Contribution | Toute soumission d'un contributeur : traduction, saisie libre, correction. |
| Avis | Décision d'un validateur sur une contribution : valider, corriger ou rejeter. |
| Phrase de contrôle | Phrase à réponse connue, insérée à l'insu du contributeur pour mesurer sa fiabilité. |
| Campagne | Ensemble de phrases sources ciblé (domaine, thème, erreur du modèle) ouvert pour une durée donnée. |

---

## 2. Acteurs et rôles

| Rôle | Canal | Droits principaux |
|---|---|---|
| Visiteur | App, web | Consulter la présentation, s'inscrire. |
| Contributeur | App, web | Traduire, saisir, consulter son historique et ses statistiques. |
| Validateur | App, web | Droits du contributeur + valider les contributions des autres. Accès après seuil de fiabilité. |
| Linguiste | Back-office | Auditer, trancher les litiges, gérer le guide orthographique, les phrases de contrôle et le glossaire. |
| Modérateur | Back-office | Gérer les comptes, signalements, contenus, campagnes, phrases sources. |
| Administrateur | Back-office | Tous droits, gestion des rôles, imports, exports, paramètres. |

Un utilisateur peut cumuler plusieurs rôles. Les droits sont contrôlés côté serveur (RBAC).

---

## 3. Exigences fonctionnelles

Priorités : **M** = indispensable à M3 (MVP), **S** = souhaitable à M3, **C** = après M3.

### 3.1 Inscription, consentement et profil

| ID | Exigence | Prio. |
|---|---|---|
| F-INS-01 | Inscription par numéro de téléphone avec code OTP par SMS ; e-mail facultatif. | M |
| F-INS-02 | Choix d'un pseudonyme unique, seul identifiant affiché publiquement. | M |
| F-INS-03 | Profil déclaratif : variété parlée (Gao, Tombouctou, zarma, autre), région ou ville, pays de résidence, niveau en français et en sonray (auto-évaluation 1 à 5), tranche d'âge facultative. | M |
| F-INS-04 | Acceptation obligatoire des conditions d'utilisation, de la licence CC BY 4.0 des contributions et de la politique de données, en français et en sonray. Version et horodatage du consentement enregistrés. | M |
| F-INS-06 | Retrait du consentement et suppression du compte depuis l'application ; les contributions déjà validées restent sous licence, rattachées au pseudonyme anonymisé. | M |
| F-INS-07 | Didacticiel d'accueil : règles d'écriture, exemples, test d'entrée de 10 phrases de contrôle. | M |
| F-INS-08 | Interface disponible en français et en sonray. | S |

### 3.2 Traduction guidée

| ID | Exigence | Prio. |
|---|---|---|
| F-TRA-01 | Le système présente une phrase source (français ou sonray) et le contributeur saisit sa traduction. | M |
| F-TRA-02 | Le contributeur choisit le sens (fr → ses, ses → fr) et éventuellement un domaine parmi les 6 prioritaires : vie quotidienne, santé, agriculture et élevage, éducation, administration, actualité. | M |
| F-TRA-03 | Le contributeur peut passer une phrase, ou la signaler (incompréhensible, choquante, erronée). | M |
| F-TRA-04 | Une phrase source est distribuée jusqu'à obtenir N traductions (N = 1 par défaut, paramétrable par campagne) ; une phrase n'est jamais proposée deux fois au même contributeur. | M |
| F-TRA-05 | Environ 1 phrase sur 20 est une phrase de contrôle (taux paramétrable). | M |
| F-TRA-06 | Le glossaire affiche, en infobulle, la traduction de référence des termes reconnus dans la phrase source. | S |
| F-TRA-07 | Session par lots de 10 phrases téléchargées à l'avance pour le hors-ligne. | M |

### 3.3 Saisie libre

| ID | Exigence | Prio. |
|---|---|---|
| F-SAI-01 | Saisie d'un texte original en sonray : dialogue, récit, conte, proverbe, actualité locale, autre. | M |
| F-SAI-02 | Le texte est découpé automatiquement en phrases ; le contributeur peut corriger le découpage avant envoi. | M |
| F-SAI-03 | Traduction française facultative, phrase par phrase ; une phrase traduite devient une paire « d'origine sonray ». | M |
| F-SAI-04 | Champs : titre facultatif, genre, domaine, déclaration « texte de ma composition » ou « tradition orale ». | M |
| F-SAI-05 | Interdiction de recopier un texte publié : rappel affiché et case à cocher à chaque envoi. | M |

### 3.4 Validation

| ID | Exigence | Prio. |
|---|---|---|
| F-VAL-01 | Le validateur voit une contribution (et sa source pour une traduction) et choisit : **Valider**, **Corriger** (édite le texte), **Rejeter** (motif obligatoire). | M |
| F-VAL-02 | Motifs de rejet : mauvaise traduction, hors parler de Gao, orthographe non conforme, français dans le champ sonray, traduction automatique suspectée, contenu inapproprié, données personnelles, autre. | M |
| F-VAL-03 | Un validateur ne voit jamais ses propres contributions ; il ne voit pas l'identité de l'auteur ni les avis des autres validateurs. | M |
| F-VAL-04 | Le validateur peut indiquer la variété perçue si elle diffère de la variété déclarée. | M |
| F-VAL-05 | Des phrases de contrôle sont aussi insérées dans la file de validation. | M |
| F-VAL-06 | Le validateur peut demander l'arbitrage d'un linguiste (« je ne sais pas »). | S |

### 3.5 Import (équipe projet)

| ID | Exigence | Prio. |
|---|---|---|
| F-IMP-01 | Import de fichiers CSV, TSV, JSONL ou TXT : monolingue sonray, parallèle sonray–français, phrases sources françaises. | M |
| F-IMP-02 | Saisie obligatoire de la provenance : source, ayant droit, référence de l'accord écrit (document joint), licence. Pas d'import sans ces champs. | M |
| F-IMP-03 | Aperçu avant import, rapport d'erreurs ligne par ligne, import en tâche de fond. | M |
| F-IMP-04 | Choix du circuit : contenu importé validé d'office (source de référence) ou envoyé en validation croisée. | M |
| F-IMP-05 | Annulation d'un lot importé tant qu'il n'a pas été exporté dans un corpus. | S |

### 3.6 Aide à la saisie

| ID | Exigence | Prio. |
|---|---|---|
| F-CLA-01 | Barre de caractères spéciaux au-dessus du clavier système dans tous les champs sonray : ɲ, ŋ, Ɲ, Ŋ, et les autres lettres fixées par le guide orthographique (liste paramétrable sans mise à jour de l'app). | M |
| F-CLA-02 | Vérifications simples en direct (avertissement, non bloquant) : caractères hors alphabet de référence, mots français fréquents dans le champ sonray, longueur anormale, écart de longueur source/traduction. | M |
| F-CLA-03 | Blocage à l'envoi : champ vide, texte identique à la source, plus de 300 caractères par phrase. | M |
| F-CLA-04 | Accès au guide orthographique depuis l'écran de saisie. | M |

### 3.7 Hors-ligne

| ID | Exigence | Prio. |
|---|---|---|
| F-OFF-01 | Sur mobile, traduction, saisie libre et validation fonctionnent sans connexion sur les lots déjà téléchargés. | M |
| F-OFF-02 | Les contributions sont stockées localement et envoyées automatiquement au retour du réseau, en arrière-plan. | M |
| F-OFF-03 | Indicateur visible du nombre d'éléments en attente d'envoi et de la dernière synchronisation. | M |
| F-OFF-04 | Option « synchroniser uniquement en Wi-Fi ». | S |
| F-OFF-05 | Le web nécessite une connexion ; les brouillons sont conservés dans le navigateur. | M |

### 3.8 Motivation des bénévoles

| ID | Exigence | Prio. |
|---|---|---|
| F-MOT-01 | Tableau de bord personnel : contributions envoyées, en attente, validées, rejetées (avec motif), part dans le corpus, série de jours actifs. | M |
| F-MOT-02 | Classements hebdomadaires et globaux (pseudonymes), badges (paliers de volume, fiabilité, domaines). | M |
| F-MOT-03 | Crédit public : les pseudonymes des contributeurs qui l'acceptent figurent dans la fiche du corpus publié. | M |
| F-MOT-04 | Campagnes avec partenaires (universités, associations, radios) : code de parrainage, objectif collectif et classement par groupe. | S |
| F-MOT-05 | Attestation de contribution téléchargeable (PDF), utile aux étudiants et aux bénévoles associatifs. | S |
| F-MOT-06 | Notifications : contribution validée ou rejetée, badge obtenu, nouvelle campagne, objectif collectif atteint. | S |

### 3.9 Back-office

| ID | Exigence | Prio. |
|---|---|---|
| F-BO-01 | Gestion des utilisateurs : recherche, rôles, suspension, historique, score de fiabilité. | M |
| F-BO-02 | Gestion des phrases sources : import, domaine, priorité, campagne, désactivation. | M |
| F-BO-03 | Gestion des phrases de contrôle (réponse attendue, tolérance) et du glossaire. | M |
| F-BO-04 | File d'audit linguiste : échantillon aléatoire de 5 % des phrases validées chaque semaine, litiges, signalements. | M |
| F-BO-05 | Tableaux de bord : volumes par jour et par type, avancement vers les cibles, qualité (accord, taux de rejet), couverture par domaine, part des phrases hors parler de Gao, contributeurs actifs et rétention. | M |
| F-BO-06 | Gestion des campagnes et des partenaires : objectifs, période, classement, suivi de la participation. | S |
| F-BO-07 | Export versionné JSONL (voir § 8). | M |
| F-BO-08 | Paramètres : seuils de validation, taux de phrases de contrôle, alphabet de référence, textes légaux. | M |
| F-BO-09 | Journal d'audit des actions sensibles (rôles, imports, exports, suppressions). | M |

---

## 4. Règles de gestion

### 4.1 Cycle de vie d'une contribution

```
brouillon ──► soumise ──► en_validation ──► validée ──► exportée
                 │              │
                 │              ├──► rejetée
                 │              └──► en_arbitrage ──► validée | rejetée
                 └──► écartée_auto (contrôles automatiques)
```

| Règle | Énoncé |
|---|---|
| RG-01 | Une contribution est **validée** après 2 avis concordants « Valider » (une correction compte comme un avis concordant si la distance d'édition au texte reçu est < 10 %). |
| RG-02 | Une contribution est **rejetée** après 2 avis « Rejeter ». |
| RG-03 | En cas de désaccord après 2 avis, un 3ᵉ avis est demandé ; si le désaccord persiste après 3 avis, la contribution part en arbitrage linguiste. |
| RG-04 | Une correction substantielle (distance ≥ 10 %) crée une nouvelle version du texte, qui repart en validation ; l'auteur initial et le correcteur sont tous deux crédités. |
| RG-05 | La décision d'un linguiste est définitive et prévaut sur les avis. |
| RG-06 | Une phrase validée puis invalidée lors d'un audit passe à « rejetée » ; le score de fiabilité de l'auteur et des validateurs concernés est recalculé. |
| RG-07 | Le texte d'origine saisi n'est jamais modifié : normalisations et corrections sont stockées comme versions distinctes. |

### 4.2 Fiabilité des contributeurs

| Règle | Énoncé |
|---|---|
| RG-10 | Score de fiabilité (0 à 1) = taux de réussite sur les phrases de contrôle, pondéré par le taux d'accord avec les décisions finales, sur les 200 dernières évaluations. |
| RG-11 | Le rôle Validateur est accordé automatiquement après 100 contributions validées et un score ≥ 0,80 ; il est retiré si le score passe sous 0,70. |
| RG-12 | Sous un score de 0,50 sur au moins 30 phrases de contrôle, le compte est suspendu en attendant une revue humaine. |
| RG-13 | Les avis d'un validateur suspendu sont annulés et les contributions concernées repassent en validation. |

### 4.3 Limites d'usage

| Règle | Énoncé |
|---|---|
| RG-20 | Plafond quotidien par contributeur (200 contributions par défaut, paramétrable) pour préserver la qualité et limiter les abus. |

### 4.4 Contrôles automatiques à la soumission

Exécutés côté serveur avant l'entrée en validation. Un échec bloquant donne « écartée_auto » avec motif visible par l'auteur.

| Contrôle | Effet |
|---|---|
| Normalisation Unicode NFC, unification des apostrophes et des variantes de ɲ et ŋ, espaces | Version normalisée stockée à côté de l'original |
| Doublon exact (après normalisation) d'une phrase existante | Bloquant |
| Longueur hors bornes (< 2 mots ou > 300 caractères) | Bloquant |
| Rapport de longueur sonray/français hors [0,4 ; 2,5] | Signalement au validateur |
| Langue détectée : français dans le champ sonray | Bloquant |
| Similarité élevée avec la sortie d'un traducteur automatique connu sur la phrase source | Signalement et pénalité de fiabilité si confirmé |
| Données personnelles probables (numéro de téléphone, e-mail) | Signalement au validateur |
| Rythme anormal (temps de saisie < 3 s par phrase, rafales) | Signalement modérateur |

Les quasi-doublons (MinHash) sont traités par le pipeline de l'étape 2.

---

## 5. Exigences non fonctionnelles

| ID | Catégorie | Exigence |
|---|---|---|
| NF-01 | Compatibilité | Android 8.0 (API 26) et plus, iOS 14 et plus ; navigateurs Chrome, Firefox, Safari, Edge des 2 dernières versions. |
| NF-02 | Légèreté | APK < 25 Mo ; < 50 Ko échangés par lot de 10 phrases ; fonctionnement correct en 2G/EDGE. |
| NF-03 | Performance | API : 95ᵉ centile < 500 ms hors réseau mobile ; 300 utilisateurs simultanés sans dégradation. |
| NF-04 | Disponibilité | 99 % mensuel pour l'API ; maintenance annoncée 48 h à l'avance. |
| NF-05 | Données | Aucune perte de contribution acceptée par le serveur ; sauvegarde quotidienne, rétention 30 jours, restauration testée chaque trimestre. RPO 24 h, RTO 8 h. |
| NF-06 | Sécurité | Voir § 9. |
| NF-07 | Accessibilité | Tailles de police système respectées, contrastes WCAG AA, textes courts et icônes pour les utilisateurs peu à l'aise avec l'écrit. |
| NF-08 | Localisation | Tous les textes d'interface externalisés (fichiers ARB) ; ajout d'une langue d'interface sans développement. |
| NF-09 | Maintenabilité | Couverture de tests ≥ 70 % sur le back-end ; intégration continue ; code documenté. |
| NF-10 | Traçabilité | Chaque phrase garde l'historique complet de ses versions, avis et statuts. |

---

## 6. Architecture technique

### 6.1 Vue d'ensemble

```
┌────────────────────────┐        HTTPS / JSON         ┌──────────────────────────────┐
│ App Flutter            │ ◄─────────────────────────► │ API FastAPI (Docker)         │
│ Android · iOS · web    │                             │  - auth, contributions       │
│ SQLite local (drift)   │                             │  - validation, campagnes     │
└────────────────────────┘                             │  - back-office, exports      │
┌────────────────────────┐                             └──────┬──────────┬────────────┘
│ Back-office web        │ ◄──────────────────────────────────┘          │
│ (Flutter web)          │                                    ┌──────────▼──────────┐
└────────────────────────┘                                    │ Workers (Celery)    │
                                                              │ contrôles, exports, │
     ┌──────────────┐   ┌──────────────┐   ┌──────────────┐   │ scores, stats       │
     │ PostgreSQL   │   │ Redis        │   │ Stockage S3  │   └──────────┬──────────┘
     │ (données)    │   │ (file, cache)│   │ (imports,    │              │
     └──────────────┘   └──────────────┘   │  exports)    │   ┌──────────▼──────────┐
                                           └──────────────┘   │ Fournisseur SMS OTP │
                                                              └─────────────────────┘
```

### 6.2 Choix technologiques

| Composant | Choix | Justification |
|---|---|---|
| Client | Flutter 3 (Dart), une base de code pour Android, iOS, web | Imposé par le document de projet ; coût de développement réduit. |
| État et navigation | Riverpod, go_router | Standards Flutter, testables. |
| Stockage local | SQLite via drift | Requêtes typées, migrations, compatible hors-ligne. |
| Back-office | Flutter web, même dépôt, module séparé | Réutilise les composants et le client API. |
| API | Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2, Alembic | Imposé ; même langage que le pipeline ML des étapes 2 à 7. |
| Tâches de fond | Celery + Redis | Contrôles automatiques, exports, recalcul des scores et des classements. |
| Base de données | PostgreSQL 16 | Imposé ; transactions, JSONB pour les métadonnées, extension `pg_trgm` pour la recherche. |
| Fichiers | Stockage objet compatible S3 | Imports, exports, pièces justificatives des ayants droit. |
| Détection de langue | fastText `lid.176` (fr) + liste de mots français fréquents | Léger, hors API externe. |
| Notifications | Firebase Cloud Messaging | Android, iOS et web. |
| SMS OTP | Fournisseur couvrant les opérateurs du Mali et des pays de la diaspora (choix à arrêter, § 15) | Envoi fiable des codes de connexion. |
| Déploiement | Docker Compose sur VM cloud (M1 à M9), Caddy en reverse proxy (TLS automatique) | Simple à opérer pour une petite équipe. |
| CI/CD | GitHub Actions ; Fastlane pour les publications sur les stores | Builds reproductibles. |
| Supervision | Sentry (erreurs), Prometheus + Grafana (métriques), alertes e-mail | Couvre client et serveur. |

### 6.3 Environnements

| Environnement | Usage | Données |
|---|---|---|
| dev | Développement local (Docker Compose) | Jeu fictif |
| staging | Recette, tests des contributeurs pilotes | Copie anonymisée |
| prod | Production | Réelles, sauvegardées |

---

## 7. Modèle de données

### 7.1 Entités principales

| Table | Champs clés | Remarques |
|---|---|---|
| `user` | id (UUID), pseudonym, phone_hash, phone_enc, roles[], credit_opt_in, variety, region, country, lang_levels, reliability, status, created_at | Téléphone chiffré (AES-256) ; `phone_hash` pour l'unicité. |
| `consent` | id, user_id, doc_type, doc_version, lang, accepted_at, revoked_at | Un enregistrement par document accepté. |
| `source_sentence` | id, lang (`fra`/`ses`), text, domain, origin, license, campaign_id, priority, target_count, active | Phrases à traduire. |
| `document` | id, contributor_id, kind (libre/import), genre, title, domain, import_batch_id | Regroupe les phrases d'un même texte (utile au découpage étanche de l'étape 3). |
| `sentence` | id, document_id, lang, text_original, text_normalized, current_version_id, variety, region, domain, status, created_by, created_at | Phrase sonray ou française. |
| `sentence_version` | id, sentence_id, text, author_id, reason (saisie/normalisation/correction/arbitrage), created_at | Historique immuable. |
| `pair` | id, ses_sentence_id, fra_sentence_id, source_sentence_id, origin_lang, status, created_by | `origin_lang` = langue écrite en premier. |
| `review` | id, target_type (sentence/pair), target_id, target_version_id, reviewer_id, decision, reason, edited_version_id, perceived_variety, duration_ms, created_at | Avis de validation. |
| `control_item` | id, source_sentence_id, expected_answers[], tolerance | Phrases de contrôle. |
| `control_result` | id, user_id, control_item_id, answer, score, created_at | Alimente la fiabilité. |
| `assignment` | id, user_id, item_type, item_id, batch_id, expires_at, status | Lots distribués (hors-ligne compris). |
| `badge_award` | id, user_id, badge_code, awarded_at | Badges obtenus. |
| `glossary_entry` | id, ses_term, fra_term, domain, note, validated_by | Glossaire. |
| `campaign` | id, name, partner, domain, starts_at, ends_at, params | Campagnes ciblées. |
| `import_batch` | id, source, rights_holder, agreement_file, license, status, created_by | Provenance des imports. |
| `export` | id, version, filters, counts, checksum, file_uri, created_by, created_at | Exports versionnés. |
| `audit_log` | id, actor_id, action, target, payload, created_at | Actions sensibles. |

### 7.2 Identifiants et horodatage

- Identifiants UUID v7 générés **côté client** pour les contributions, ce qui rend la synchronisation idempotente.
- Toutes les dates en UTC (ISO 8601) ; affichage en heure locale.

---

## 8. Formats d'échange et export

### 8.1 Export JSONL (une ligne par élément)

Paire validée :

```json
{
  "id": "0193b2c4-7f1e-7a3b-9c2d-4e5f6a7b8c9d",
  "type": "pair",
  "ses": "<phrase en sonray>",
  "fra": "Je veux aller au marché.",
  "ses_original": "<texte saisi avant normalisation>",
  "origin_lang": "fra",
  "variety": "ses-gao",
  "region": "Gao",
  "domain": "vie_quotidienne",
  "source": {"kind": "guided_translation", "source_sentence_id": "…", "license": "CC-BY-4.0"},
  "document_id": "…",
  "contributor": "c_7f3a9e",
  "validators": ["c_12bd04", "c_a9e771"],
  "quality": {"agreement": 1.0, "linguist_reviewed": false, "contributor_reliability": 0.91},
  "created_at": "2027-03-14T10:22:05Z",
  "validated_at": "2027-03-15T08:01:44Z"
}
```

*(Valeurs illustratives.)*

Phrase monolingue : mêmes champs, `type: "mono"`, champ `ses` seul.

### 8.2 Règles d'export

| Règle | Énoncé |
|---|---|
| EX-01 | Seules les contributions validées sont exportées par défaut ; filtres possibles par statut, variété, domaine, période, version de corpus. |
| EX-02 | Les contributeurs apparaissent sous un identifiant d'export stable et non réversible (hachage salé du UUID), jamais par pseudonyme ni téléphone. |
| EX-03 | Chaque export porte un numéro de version (`corpus-vAAAA.MM.N`), un fichier `manifest.json` (comptes, filtres, somme SHA-256, version du schéma) et un `CHANGELOG`. |
| EX-04 | Les phrases réservées au jeu de test (marquées à l'étape 3) sont exclues des exports d'entraînement. |
| EX-05 | Le schéma JSONL est versionné ; toute modification incompatible incrémente sa version majeure. |

---

## 9. Sécurité et données personnelles

| ID | Exigence |
|---|---|
| SEC-01 | HTTPS (TLS 1.2+) partout ; HSTS sur le web. |
| SEC-02 | Authentification par OTP SMS (6 chiffres, validité 5 min, 5 essais, limitation par numéro et par IP), puis jeton d'accès JWT (15 min) et jeton de rafraîchissement rotatif (30 jours) stocké dans le stockage sécurisé du téléphone. |
| SEC-03 | Back-office : authentification renforcée (mot de passe + TOTP) et liste d'IP facultative. |
| SEC-04 | Contrôle d'accès par rôle vérifié côté serveur sur chaque point d'API. |
| SEC-05 | Numéros de téléphone chiffrés au repos ; base et sauvegardes chiffrées. |
| SEC-06 | Minimisation : seuls pseudonyme, région et téléphone sont collectés ; aucune pièce d'identité. |
| SEC-07 | Conformité à la loi malienne n° 2013-015 (déclaration auprès de l'APDP avant l'ouverture) ; RGPD pour les contributeurs résidant dans l'UE. Hébergement hors du Mali uniquement vers un pays offrant une protection suffisante. |
| SEC-08 | Droits des personnes : accès, rectification, export de ses données et suppression du compte depuis l'application. |
| SEC-09 | Journalisation sans données personnelles en clair ; journaux conservés 12 mois. |
| SEC-10 | Dépendances analysées automatiquement (Dependabot), secrets hors du code. |
| SEC-11 | Anti-fraude : limitation de débit, détection des comptes multiples (même appareil), plafond quotidien (RG-20). |

---

## 10. API (extrait)

Base : `/api/v1`. Format JSON. Pagination par curseur. Erreurs au format RFC 9457 (`application/problem+json`).

| Méthode et chemin | Rôle | Usage |
|---|---|---|
| `POST /auth/otp/request` | public | Demande d'un code OTP. |
| `POST /auth/otp/verify` | public | Vérification, émission des jetons. |
| `POST /auth/refresh` | connecté | Renouvellement du jeton. |
| `GET /me` · `PATCH /me` · `DELETE /me` | contributeur | Profil, modification, suppression. |
| `POST /me/consents` | contributeur | Enregistrement d'un consentement. |
| `GET /tasks/translate?dir=fra-ses&domain=&n=10` | contributeur | Lot de phrases à traduire. |
| `GET /tasks/review?n=10` | validateur | Lot de contributions à valider. |
| `POST /sync` | contributeur | Envoi groupé hors-ligne (voir § 11). |
| `POST /contributions/translations` | contributeur | Envoi d'une traduction. |
| `POST /contributions/texts` | contributeur | Envoi d'un texte libre (phrases et traductions facultatives). |
| `POST /reviews` | validateur | Envoi d'un avis. |
| `POST /reports` | contributeur | Signalement. |
| `GET /me/stats` · `GET /leaderboard` | contributeur | Tableau de bord, badges et classements. |
| `GET /config` | public | Alphabet, paramètres, versions des textes légaux. |
| `GET /glossary?q=` | contributeur | Glossaire. |
| `/admin/*` | rôles back-office | Utilisateurs, sources, contrôles, audits, imports, campagnes, exports, tableaux de bord. |

Le contrat complet est publié automatiquement en OpenAPI 3.1 par FastAPI et versionné avec le code.

---

## 11. Synchronisation hors-ligne

1. **Téléchargement.** À chaque connexion, l'app récupère `GET /config` puis remplit sa réserve locale (par défaut 5 lots de 10 tâches). Chaque tâche a une réservation (`assignment`) valable 7 jours ; au-delà, elle est remise en circulation côté serveur.
2. **Saisie.** Chaque contribution reçoit un UUID v7 local et est enregistrée en SQLite dans une file `outbox` avec l'état `pending`.
3. **Envoi.** Au retour du réseau (ou par tâche périodique : WorkManager sur Android, BGTaskScheduler sur iOS), l'app envoie la file par paquets de 50 via `POST /sync`.
4. **Idempotence.** Le serveur ignore un UUID déjà reçu et renvoie son statut ; un renvoi n'entraîne donc jamais de doublon.
5. **Réponse.** Le serveur renvoie, pour chaque élément, `accepted`, `rejected_auto` (avec motif) ou `conflict` ; l'app met à jour l'`outbox` et purge les éléments acquittés.
6. **Conflits.** Tâche expirée ou déjà complétée ailleurs : la contribution est acceptée quand même si elle est valide (une traduction supplémentaire n'est pas une erreur) ; un avis sur une contribution déjà tranchée est enregistré mais ne compte pas dans la décision.
7. **Sécurité locale.** La base SQLite est chiffrée (SQLCipher) ; la purge des données locales est proposée à la déconnexion.

---

## 12. Exploitation

| Sujet | Disposition |
|---|---|
| Hébergement | VM cloud (4 vCPU, 8 Go RAM, 100 Go SSD) suffisante jusqu'à M9 ; base PostgreSQL managée de préférence. |
| Sauvegardes | Dump PostgreSQL quotidien + journaux WAL, copie chiffrée dans une autre région ; stockage objet versionné. |
| Supervision | Alertes sur : API indisponible, taux d'erreur > 2 %, latence p95 > 1 s, file Celery > 1 000 tâches, échec de sauvegarde, échec d'envoi des SMS. |
| Mises à jour de l'app | Version minimale imposée par `GET /config` ; mise à jour forcée seulement en cas de rupture de l'API. |
| Support | Formulaire et lien WhatsApp dans l'app ; FAQ en français et en sonray. |

---

## 13. Recette

### 13.1 Stratégie de tests

| Niveau | Outils | Contenu |
|---|---|---|
| Unitaire | pytest, `flutter test` | Règles de gestion (RG-01 à RG-20), contrôles automatiques, normalisation. |
| Intégration | pytest + PostgreSQL de test | API, synchronisation, OTP avec bouchon du fournisseur SMS. |
| Bout en bout | `integration_test` Flutter | Parcours inscription, traduction hors-ligne puis synchro, validation, badges et classements. |
| Charge | Locust | 300 utilisateurs simultanés, synchronisation de 10 000 éléments. |
| Terrain | Pilote de 20 contributeurs à Gao et dans la diaspora | Ergonomie, clavier, réseau réel, compréhension des règles. |

### 13.2 Critères d'acceptation du MVP (M3)

1. Un nouvel utilisateur s'inscrit, accepte les conditions et passe le didacticiel en moins de 5 minutes.
2. Un contributeur traduit 10 phrases en mode avion ; elles sont reçues sans doublon au retour du réseau.
3. Une paire reçoit 2 avis concordants et passe automatiquement à « validée » ; elle apparaît dans le tableau de bord du contributeur.
4. Une campagne partenaire est créée ; son classement et son objectif collectif se mettent à jour.
5. Un export JSONL est produit, conforme au schéma § 8, avec son manifeste.
6. Le tableau de bord affiche volumes, qualité et couverture par domaine à jour (délai < 1 h).
7. Les applications sont publiées sur Google Play, l'App Store et le web.
8. Aucune vulnérabilité critique ou élevée ouverte (analyse des dépendances et revue de sécurité).

---

## 14. Planning de réalisation (M1 à M3)

| Période | Lot | Contenu |
|---|---|---|
| M1 S1–S2 | Cadrage | Validation de cette spécification, maquettes, choix du fournisseur SMS et de l'hébergeur, déclaration APDP. |
| M1 S3–S4 | Socle | Dépôt, CI/CD, schéma de base, authentification OTP, configuration. |
| M2 S1–S2 | Collecte | Traduction guidée, saisie libre, clavier, contrôles, hors-ligne. |
| M2 S3–S4 | Qualité | Validation, phrases de contrôle, fiabilité, back-office (utilisateurs, sources, audits). |
| M3 S1 | Motivation | Badges, classements, campagnes, tableaux de bord, exports. |
| M3 S2 | Pilote | Test terrain avec 20 contributeurs, corrections. |
| M3 S3–S4 | Lancement | Recette, publication sur les stores, ouverture au public. |

---

## 15. Points ouverts

| N° | Sujet | Décision attendue | Échéance |
|---|---|---|---|
| 1 | Orthographe de référence et alphabet complet | Liste des caractères et règles, fixée avec les linguistes | M1 S2 |
| 2 | Mobilisation des bénévoles | Partenaires, campagnes de lancement et plafond quotidien (§ 4.3) | M1 S4 |
| 3 | Fournisseur SMS | Choix selon couverture, coût et API | M1 S2 |
| 4 | Hébergeur et pays d'hébergement | Choix compatible avec la loi n° 2013-015 | M1 S2 |
| 5 | Texte des conditions et de la politique de données | Rédaction, traduction en sonray, relecture juridique | M1 S4 |
| 6 | Seuils de validation (2 avis, 10 % d'édition, scores 0,80 / 0,70 / 0,50) | Confirmation, puis ajustement après le pilote | M3 S2 |
| 7 | Corpus de phrases sources françaises | Constitution d'au moins 30 000 phrases libres de droits sur les 6 domaines | M2 S4 |

---

*Document dérivé du document de projet « Traducteur automatique songhay (sonray) ↔ français », version 1.0 du 11 décembre 2026, étape 1 et sections Gouvernance des données et Risques.*
