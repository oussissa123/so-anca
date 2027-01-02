// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Koyraboro Senni Songhai (`ses`).
class AppLocalizationsSes extends AppLocalizations {
  AppLocalizationsSes([String locale = 'ses']) : super(locale);

  @override
  String get appName => 'Gao senni firiji';

  @override
  String get appTagline => 'Faisons vivre le sonray';

  @override
  String get languageName => 'Soŋay senni';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get close => 'Fermer';

  @override
  String get confirm => 'Confirmer';

  @override
  String get retry => 'Réessayer';

  @override
  String get next => 'Suivant';

  @override
  String get back => 'Retour';

  @override
  String get send => 'Envoyer';

  @override
  String get done => 'Terminé';

  @override
  String get yes => 'Oui';

  @override
  String get no => 'Non';

  @override
  String get loading => 'Chargement…';

  @override
  String get errorGeneric => 'Une erreur est survenue.';

  @override
  String get errorNetwork =>
      'Pas de connexion. Vos contributions sont gardées et seront envoyées plus tard.';

  @override
  String get optional => 'facultatif';

  @override
  String get welcomeSlide1Title => 'Faisons vivre le sonray';

  @override
  String get welcomeSlide1Body =>
      'Aidez à créer le premier traducteur automatique entre le songhay de Gao et le français.';

  @override
  String get welcomeSlide2Title => 'Traduisez, écrivez, validez';

  @override
  String get welcomeSlide2Body =>
      'Quelques minutes par jour suffisent : traduisez des phrases, partagez contes et proverbes, relisez les autres.';

  @override
  String get welcomeSlide3Title => 'Bénévole et ouvert à tous';

  @override
  String get welcomeSlide3Body =>
      'Toutes les contributions sont bénévoles et publiées sous licence libre CC BY 4.0, au service de la communauté.';

  @override
  String get welcomeStart => 'Commencer';

  @override
  String get welcomeHaveAccount => 'J\'ai déjà un compte';

  @override
  String get emailTitle => 'Votre adresse e-mail';

  @override
  String get emailSubtitle =>
      'Nous vous envoyons un code de connexion par e-mail. Aucun mot de passe à retenir.';

  @override
  String get emailLabel => 'Adresse e-mail';

  @override
  String get emailHint => 'Ex. awa.maiga@exemple.org';

  @override
  String get emailInvalid => 'Adresse e-mail non valide';

  @override
  String get loginNote => 'Aucune pièce d\'identité n\'est demandée.';

  @override
  String get emailSendCode => 'Recevoir le code';

  @override
  String get otpTitle => 'Code de vérification';

  @override
  String otpSubtitle(String email) {
    return 'Entrez le code à 6 chiffres envoyé à $email. Pensez à regarder dans les courriers indésirables.';
  }

  @override
  String get otpResend => 'Renvoyer le code';

  @override
  String otpResendIn(int seconds) {
    return 'Renvoyer dans $seconds s';
  }

  @override
  String otpDevCode(String code) {
    return 'Code de développement : $code';
  }

  @override
  String get otpWrong => 'Code incorrect.';

  @override
  String get otpVerify => 'Vérifier';

  @override
  String get profileTitle => 'Votre profil';

  @override
  String get profileSubtitle =>
      'Ces informations aident à décrire le corpus. Seul votre pseudonyme est public.';

  @override
  String get pseudonym => 'Pseudonyme';

  @override
  String get pseudonymHelp => '3 à 30 caractères : lettres, chiffres, . _ -';

  @override
  String get pseudonymAvailable => 'Disponible';

  @override
  String get pseudonymTaken => 'Déjà pris';

  @override
  String get pseudonymInvalid => 'Format non valide';

  @override
  String get email => 'E-mail';

  @override
  String get varietyLabel => 'Quelle variété parlez-vous ?';

  @override
  String get variety_gao => 'Gao (koyraboro senni)';

  @override
  String get variety_tombouctou => 'Tombouctou (koyra chiini)';

  @override
  String get variety_zarma => 'Zarma';

  @override
  String get variety_other => 'Autre';

  @override
  String get regionLabel => 'Région ou ville';

  @override
  String get countryLabel => 'Pays de résidence';

  @override
  String get countrySearch => 'Rechercher un pays';

  @override
  String get countryChoose => 'Choisir un pays';

  @override
  String get loginEmail => 'E-mail de connexion';

  @override
  String get phoneCountryLabel => 'Pays du numéro';

  @override
  String get phoneLabel => 'Numéro de téléphone';

  @override
  String get phoneHelp =>
      'Obligatoire. Il n\'est pas vérifié : aucun SMS n\'est envoyé.';

  @override
  String phoneInvalidFor(String country) {
    return 'Numéro non valide pour : $country';
  }

  @override
  String get nativeLangLabel => 'Langue natale';

  @override
  String get nativeLang_ses => 'Sonray de Gao (koyraboro senni)';

  @override
  String get nativeLang_khq => 'Sonray de Tombouctou (koyra chiini)';

  @override
  String get nativeLang_dje => 'Zarma';

  @override
  String get nativeLang_bam => 'Bambara';

  @override
  String get nativeLang_ffm => 'Peul (fulfulde)';

  @override
  String get nativeLang_taq => 'Tamasheq';

  @override
  String get nativeLang_ara => 'Arabe';

  @override
  String get nativeLang_fra => 'Français';

  @override
  String get nativeLangOther => 'Autre';

  @override
  String get nativeLangOtherHint => 'Précisez votre langue natale';

  @override
  String get originTitle => 'Origine';

  @override
  String get originHelp =>
      'D\'où êtes-vous originaire ? Tous ces champs sont facultatifs.';

  @override
  String get originCountry => 'Pays d\'origine';

  @override
  String get originRegion => 'Région';

  @override
  String get originCercle => 'Département / cercle';

  @override
  String get originCommune => 'Commune';

  @override
  String get originVillage => 'Village';

  @override
  String get levelFra => 'Niveau en français';

  @override
  String get levelSes => 'Niveau en sonray';

  @override
  String get level1 => 'Débutant';

  @override
  String get level5 => 'Courant';

  @override
  String get ageRange => 'Tranche d\'âge';

  @override
  String get creditOptIn =>
      'Afficher mon pseudonyme dans les crédits du corpus publié';

  @override
  String get profileSaved => 'Profil enregistré';

  @override
  String get consentTitle => 'Conditions de participation';

  @override
  String get consentSubtitle =>
      'Lisez et acceptez les trois documents pour participer.';

  @override
  String get consentTerms => 'J\'accepte les conditions d\'utilisation';

  @override
  String get consentLicense =>
      'J\'accepte que mes contributions soient publiées sous licence CC BY 4.0';

  @override
  String get consentPrivacy => 'J\'ai lu la politique de données';

  @override
  String get consentRead => 'Lire';

  @override
  String get consentAccept => 'J\'accepte et je continue';

  @override
  String get consentLangFr => 'Français';

  @override
  String get consentLangSes => 'Sonray';

  @override
  String get tutorialTitle => 'Bien écrire en sonray';

  @override
  String get tutorialRule1 =>
      'Écrivez comme on parle à Gao, sans mots français.';

  @override
  String get tutorialRule2 =>
      'Utilisez les lettres ɲ, ŋ, š et ž (pas d\'accents) : la barre au-dessus du clavier les propose.';

  @override
  String get tutorialRule3 =>
      'Une phrase par ligne, avec une majuscule et un point.';

  @override
  String get tutorialRule4 => 'Jamais de nom complet, de numéro ni d\'adresse.';

  @override
  String get tutorialRule5 =>
      'En cas de doute, passez la phrase. N\'utilisez jamais de traducteur automatique.';

  @override
  String get tutorialExample => 'Exemple';

  @override
  String tutorialTestIntro(int count) {
    return 'Petit test d\'entrée : traduisez $count phrases. Il ne s\'agit pas d\'un examen, il nous aide à connaître votre niveau.';
  }

  @override
  String get tutorialStartTest => 'Commencer le test';

  @override
  String get tutorialNoTest => 'Aucun test n\'est configuré pour l\'instant.';

  @override
  String get tutorialFinish => 'Terminer';

  @override
  String testQuestion(int current, int total) {
    return 'Phrase $current sur $total';
  }

  @override
  String get testResultTitle => 'Test terminé !';

  @override
  String testResultBody(int passed, int total) {
    return '$passed réponses conformes sur $total. Merci, vous pouvez commencer à contribuer.';
  }

  @override
  String testExpected(String answer) {
    return 'Réponse attendue : $answer';
  }

  @override
  String get testReviewQuestion => 'Cette traduction est-elle correcte ?';

  @override
  String get navHome => 'Accueil';

  @override
  String get navContribute => 'Contribuer';

  @override
  String get navRanking => 'Classement';

  @override
  String get navProfile => 'Profil';

  @override
  String homeHello(String name) {
    return 'Bonjour $name';
  }

  @override
  String homeStreak(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days jours d\'affilée',
      one: '1 jour d\'affilée',
      zero: 'Commencez votre série aujourd\'hui',
    );
    return '$_temp0';
  }

  @override
  String homeToday(int count, int cap) {
    return 'Aujourd\'hui : $count / $cap';
  }

  @override
  String get statSent => 'Envoyées';

  @override
  String get statPending => 'En attente';

  @override
  String get statValidated => 'Validées';

  @override
  String get statRejected => 'Rejetées';

  @override
  String get statReviews => 'Avis donnés';

  @override
  String get statReliability => 'Fiabilité';

  @override
  String get statShare => 'Votre part du corpus';

  @override
  String statShareValue(String share, int total) {
    return '$share % de $total phrases validées';
  }

  @override
  String get homeLast7 => 'Vos 7 derniers jours';

  @override
  String get homeActions => 'Que voulez-vous faire ?';

  @override
  String get actionTranslate => 'Traduire';

  @override
  String get actionTranslateDesc => 'Des phrases courtes, une à une';

  @override
  String get actionWrite => 'Écrire un texte';

  @override
  String get actionWriteDesc => 'Conte, proverbe, dialogue…';

  @override
  String get actionReview => 'Valider';

  @override
  String get actionReviewDesc => 'Relire les contributions des autres';

  @override
  String get actionReviewLocked =>
      'Accessible après 100 contributions validées';

  @override
  String get homeCampaigns => 'Campagnes en cours';

  @override
  String get homeRejectedReasons =>
      'Pourquoi certaines phrases ont été rejetées';

  @override
  String get homeSeeHistory => 'Voir mon historique';

  @override
  String syncPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments en attente d\'envoi',
      one: '1 élément en attente d\'envoi',
      zero: 'Tout est envoyé',
    );
    return '$_temp0';
  }

  @override
  String syncLast(String when) {
    return 'Dernière synchronisation : $when';
  }

  @override
  String get syncNever => 'Jamais synchronisé';

  @override
  String get syncNow => 'Synchroniser maintenant';

  @override
  String get syncOffline => 'Hors connexion';

  @override
  String get syncWifiOnly => 'En attente du Wi-Fi';

  @override
  String get syncing => 'Synchronisation…';

  @override
  String get syncTitle => 'Synchronisation';

  @override
  String syncReserve(int count) {
    return '$count phrases prêtes hors connexion';
  }

  @override
  String get syncFailures => 'Non envoyées';

  @override
  String get syncDismiss => 'Ignorer';

  @override
  String syncDone(int count) {
    return '$count contributions envoyées';
  }

  @override
  String get translateTitle => 'Traduire';

  @override
  String get dirFraSes => 'FR › SES';

  @override
  String get dirSesFra => 'SES › FR';

  @override
  String get allDomains => 'Tous les domaines';

  @override
  String get domain_vie_quotidienne => 'Vie quotidienne';

  @override
  String get domain_sante => 'Santé';

  @override
  String get domain_agriculture_elevage => 'Agriculture et élevage';

  @override
  String get domain_education => 'Éducation';

  @override
  String get domain_administration => 'Administration';

  @override
  String get domain_actualite => 'Actualité';

  @override
  String get translateSource => 'Phrase à traduire';

  @override
  String translateYour(String lang) {
    return 'Votre traduction en $lang';
  }

  @override
  String get langSes => 'sonray';

  @override
  String get langFra => 'français';

  @override
  String get translateSkip => 'Passer';

  @override
  String get translateReport => 'Signaler';

  @override
  String get translateSubmit => 'Envoyer';

  @override
  String translateProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get translateEmpty => 'Plus de phrases pour le moment';

  @override
  String get translateEmptyBody =>
      'Revenez plus tard, changez de domaine ou essayez l\'autre sens de traduction.';

  @override
  String get translateOfflineEmpty =>
      'Aucune phrase téléchargée. Connectez-vous pour en récupérer.';

  @override
  String get translateThanks => 'Merci ! Envoyée.';

  @override
  String get translateQueued => 'Enregistrée, envoi au retour du réseau';

  @override
  String get translateBatchDone => 'Lot terminé, bravo !';

  @override
  String translateBatchDoneBody(int count) {
    return 'Vous avez traduit $count phrases. Une petite pause ou on continue ?';
  }

  @override
  String get translateContinue => 'Continuer';

  @override
  String get translateStop => 'Revenir à l\'accueil';

  @override
  String get glossaryHint => 'Mot du glossaire';

  @override
  String get guideOpen => 'Guide d\'écriture';

  @override
  String get reportTitle => 'Signaler cette phrase';

  @override
  String get report_incomprehensible => 'Incompréhensible';

  @override
  String get report_offensive => 'Choquante';

  @override
  String get report_erroneous => 'Erronée';

  @override
  String get report_other => 'Autre';

  @override
  String get reportComment => 'Commentaire (facultatif)';

  @override
  String get reportSent => 'Merci, la phrase a été signalée.';

  @override
  String get blockEmpty => 'Le champ est vide.';

  @override
  String get blockIdentical =>
      'La traduction est identique à la phrase source.';

  @override
  String get blockTooLong => 'Trop long : 300 caractères maximum par phrase.';

  @override
  String warnOutsideAlphabet(String chars) {
    return 'Caractères inhabituels : $chars';
  }

  @override
  String get warnFrenchWords => 'Des mots français semblent présents.';

  @override
  String get warnTooShort => 'Phrase très courte (au moins 2 mots).';

  @override
  String get warnUnusualLength => 'Longueur inhabituelle.';

  @override
  String get warnLengthRatio =>
      'La longueur diffère beaucoup de la phrase source.';

  @override
  String get warnPersonalData =>
      'Évitez les numéros de téléphone et adresses e-mail.';

  @override
  String charsCount(int count, int max) {
    return '$count / $max';
  }

  @override
  String get writeTitle => 'Écrire un texte';

  @override
  String get writeStep1 => 'Texte';

  @override
  String get writeStep2 => 'Phrases';

  @override
  String get writeStep3 => 'Envoi';

  @override
  String get writeTitleField => 'Titre';

  @override
  String get writeGenre => 'Genre';

  @override
  String get genre_dialogue => 'Dialogue';

  @override
  String get genre_recit => 'Récit';

  @override
  String get genre_conte => 'Conte';

  @override
  String get genre_proverbe => 'Proverbe';

  @override
  String get genre_actualite_locale => 'Actualité locale';

  @override
  String get genre_autre => 'Autre';

  @override
  String get writeDomain => 'Domaine';

  @override
  String get writeAuthorship => 'Origine du texte';

  @override
  String get authorship_own_composition => 'Texte de ma composition';

  @override
  String get authorship_oral_tradition => 'Tradition orale';

  @override
  String get writeTextLabel => 'Votre texte en sonray';

  @override
  String get writeTextHint =>
      'Écrivez librement. Le texte sera découpé en phrases à l\'étape suivante.';

  @override
  String get writeSplit => 'Découper en phrases';

  @override
  String get writeSentencesHelp =>
      'Vérifiez le découpage. Ajoutez si vous le souhaitez la traduction française de chaque phrase.';

  @override
  String writeSentence(int n) {
    return 'Phrase $n';
  }

  @override
  String get writeAddTranslation => 'Ajouter la traduction française';

  @override
  String get writeTranslationLabel => 'Traduction française (facultative)';

  @override
  String get writeMergeUp => 'Fusionner avec la précédente';

  @override
  String get writeSplitHere => 'Couper au curseur';

  @override
  String get writeDelete => 'Supprimer';

  @override
  String get writeAddSentence => 'Ajouter une phrase';

  @override
  String get writeCopyWarning =>
      'Il est interdit de recopier un texte publié (livre, journal, site…). Seuls vos textes et la tradition orale sont acceptés.';

  @override
  String get writeCopyAck =>
      'Je certifie que ce texte n\'est pas recopié d\'une publication.';

  @override
  String writeSummary(int sentences, int translated) {
    return '$sentences phrases · $translated traduites';
  }

  @override
  String get writeSent => 'Texte envoyé, merci !';

  @override
  String get writeDraftRestored => 'Brouillon restauré';

  @override
  String get writeDiscard => 'Effacer le brouillon';

  @override
  String get reviewTitle => 'Valider';

  @override
  String get reviewIntro =>
      'Cette traduction est-elle correcte et dans le parler de Gao ?';

  @override
  String get reviewMonoIntro =>
      'Cette phrase est-elle correcte et dans le parler de Gao ?';

  @override
  String get reviewSource => 'Source';

  @override
  String get reviewTranslation => 'Traduction';

  @override
  String get reviewValidate => 'Valider';

  @override
  String get reviewCorrect => 'Corriger';

  @override
  String get reviewReject => 'Rejeter';

  @override
  String get reviewDontKnow => 'Je ne sais pas';

  @override
  String get reviewDontKnowDesc => 'Un·e linguiste tranchera.';

  @override
  String get reviewRejectTitle => 'Motif du rejet';

  @override
  String get reason_bad_translation => 'Mauvaise traduction';

  @override
  String get reason_not_gao => 'Hors parler de Gao';

  @override
  String get reason_spelling => 'Orthographe non conforme';

  @override
  String get reason_french_in_ses => 'Français dans le champ sonray';

  @override
  String get reason_machine_translation => 'Traduction automatique suspectée';

  @override
  String get reason_inappropriate => 'Contenu inapproprié';

  @override
  String get reason_personal_data => 'Données personnelles';

  @override
  String get reason_other => 'Autre';

  @override
  String get reason_duplicate => 'Doublon d\'une phrase existante';

  @override
  String get reason_empty => 'Champ vide';

  @override
  String get reason_too_short => 'Trop court (moins de 2 mots)';

  @override
  String get reason_too_long => 'Trop long (plus de 300 caractères)';

  @override
  String get reason_identical_to_source => 'Identique à la phrase source';

  @override
  String get reason_daily_cap => 'Plafond quotidien atteint';

  @override
  String get reviewCorrectTitle => 'Corriger le texte';

  @override
  String get reviewCorrectHelp =>
      'Une petite correction compte comme une validation ; une correction importante crée une nouvelle version, relue à son tour.';

  @override
  String get reviewPerceived => 'Variété perçue';

  @override
  String get reviewPerceivedSame => 'Comme déclarée';

  @override
  String reviewDeclared(String variety) {
    return 'Déclarée : $variety';
  }

  @override
  String get flag_length_ratio => 'Longueurs très différentes';

  @override
  String get flag_personal_data => 'Données personnelles possibles';

  @override
  String get flag_mt_suspected => 'Traduction automatique suspectée';

  @override
  String get reviewEmpty => 'Rien à valider pour le moment';

  @override
  String get reviewEmptyBody =>
      'Merci ! Revenez plus tard pour relire de nouvelles contributions.';

  @override
  String get reviewLocked =>
      'La validation s\'ouvre après 100 contributions validées et un score de fiabilité d\'au moins 0,80.';

  @override
  String get reviewDone => 'Avis enregistré';

  @override
  String get historyTitle => 'Mon historique';

  @override
  String get historyAll => 'Tout';

  @override
  String get historyPending => 'En attente';

  @override
  String get historyValidated => 'Validées';

  @override
  String get historyRejected => 'Rejetées';

  @override
  String get historyEmpty => 'Aucune contribution ici pour l\'instant.';

  @override
  String get historyLocal => 'En attente d\'envoi (sur cet appareil)';

  @override
  String get status_submitted => 'Envoyée';

  @override
  String get status_in_review => 'En validation';

  @override
  String get status_validated => 'Validée';

  @override
  String get status_rejected => 'Rejetée';

  @override
  String get status_arbitration => 'En arbitrage';

  @override
  String get status_auto_rejected => 'Écartée automatiquement';

  @override
  String get status_exported => 'Dans le corpus';

  @override
  String get status_canceled => 'Annulée';

  @override
  String get status_pending => 'Pas encore envoyée';

  @override
  String get status_conflict => 'Non retenue';

  @override
  String get historyKindPair => 'Traduction';

  @override
  String get historyKindMono => 'Phrase sonray';

  @override
  String get loadMore => 'Afficher plus';

  @override
  String get rankingTitle => 'Classement';

  @override
  String get rankingWeek => 'Cette semaine';

  @override
  String get rankingAll => 'Depuis le début';

  @override
  String rankingPoints(int points) {
    return '$points pts';
  }

  @override
  String rankingMe(int rank) {
    return 'Votre rang : $rank';
  }

  @override
  String get rankingEmpty =>
      'Le classement se remplira avec les premières validations.';

  @override
  String get rankingHow =>
      '10 points par contribution validée, 2 points par avis donné.';

  @override
  String get badgesTitle => 'Badges';

  @override
  String badgesEarned(int earned, int total) {
    return '$earned sur $total obtenus';
  }

  @override
  String get campaignsTitle => 'Campagnes';

  @override
  String get campaignJoin => 'Rejoindre avec un code';

  @override
  String get campaignCode => 'Code de parrainage';

  @override
  String get campaignGroup => 'Groupe (classe, antenne…)';

  @override
  String get campaignJoined => 'Vous participez';

  @override
  String campaignGoal(int validated, int goal) {
    return '$validated / $goal phrases validées';
  }

  @override
  String campaignMembers(int count) {
    return '$count participants';
  }

  @override
  String get campaignGroups => 'Classement des groupes';

  @override
  String get campaignTop => 'Meilleurs contributeurs';

  @override
  String get campaignEmpty => 'Aucune campagne en cours.';

  @override
  String get campaignReached => 'Objectif atteint !';

  @override
  String campaignEnds(String date) {
    return 'Jusqu\'au $date';
  }

  @override
  String get profileMenuEdit => 'Modifier mon profil';

  @override
  String get profileMenuNotifications => 'Notifications';

  @override
  String get profileMenuHistory => 'Mon historique';

  @override
  String get profileMenuBadges => 'Mes badges';

  @override
  String get profileMenuCampaigns => 'Campagnes';

  @override
  String get profileMenuAttestation => 'Attestation de contribution (PDF)';

  @override
  String get profileMenuGuide => 'Guide d\'écriture';

  @override
  String get profileMenuFaq => 'Questions fréquentes';

  @override
  String get profileMenuLegal => 'Conditions et politique de données';

  @override
  String get profileMenuSupport => 'Aide et contact';

  @override
  String get profileMenuSettings => 'Paramètres';

  @override
  String get profileMenuData => 'Mes données et suppression du compte';

  @override
  String get profileMenuLogout => 'Se déconnecter';

  @override
  String get roleContributor => 'Contributeur·rice';

  @override
  String get roleValidator => 'Validateur·rice';

  @override
  String get roleLinguist => 'Linguiste';

  @override
  String get roleModerator => 'Modérateur·rice';

  @override
  String get roleAdmin => 'Administrateur·rice';

  @override
  String get attestationReady => 'Attestation prête';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsLanguage => 'Langue de l\'interface';

  @override
  String get settingsWifiOnly => 'Synchroniser uniquement en Wi-Fi';

  @override
  String get settingsWifiOnlyDesc => 'Économise vos données mobiles';

  @override
  String get settingsNotifications => 'Me prévenir quand…';

  @override
  String get notif_validated => 'une contribution est validée';

  @override
  String get notif_rejected => 'une contribution est rejetée';

  @override
  String get notif_badge => 'j\'obtiens un badge';

  @override
  String get notif_campaign => 'une nouvelle campagne commence';

  @override
  String get notif_goal => 'un objectif collectif est atteint';

  @override
  String get settingsPurge => 'Effacer les données de cet appareil';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get dataTitle => 'Mes données';

  @override
  String get dataExport => 'Télécharger mes données';

  @override
  String get dataExportDesc =>
      'Profil, consentements et contributions au format JSON';

  @override
  String get dataConsents => 'Consentements enregistrés';

  @override
  String get dataRevoke => 'Retirer mon consentement';

  @override
  String get dataRevokeDesc => 'Le retrait entraîne la suppression du compte.';

  @override
  String get dataDelete => 'Supprimer mon compte';

  @override
  String get dataDeleteDesc =>
      'Votre compte et vos données personnelles (e-mail, téléphone, profil, consentements, badges, notifications) sont effacés. Les textes que vous avez produits restent dans le corpus au nom du système, sans aucun lien avec vous.';

  @override
  String get dataDeleteConfirm =>
      'Supprimer définitivement votre compte ? Vos données personnelles seront effacées et vous ne pourrez plus vous connecter avec ce compte. Vos textes restent dans le corpus au nom du système. Cette action est irréversible.';

  @override
  String get dataDeleted => 'Compte supprimé. Merci pour votre participation.';

  @override
  String get logoutTitle => 'Se déconnecter';

  @override
  String get logoutPurge => 'Effacer aussi les données de cet appareil';

  @override
  String logoutPendingWarning(int count) {
    return '$count contributions ne sont pas encore envoyées et seront perdues si vous effacez les données.';
  }

  @override
  String get supportTitle => 'Aide et contact';

  @override
  String get supportWhatsapp => 'Écrire sur WhatsApp';

  @override
  String get supportForm => 'Ou envoyez-nous un message';

  @override
  String get supportMessage => 'Votre message';

  @override
  String get supportSent => 'Message envoyé, merci !';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'Aucune notification.';

  @override
  String get notificationsMarkRead => 'Tout marquer comme lu';

  @override
  String get suspendedTitle => 'Compte en pause';

  @override
  String get suspendedBody =>
      'Votre compte est suspendu en attendant une revue humaine. L\'équipe vous recontactera. Vous pouvez nous écrire depuis l\'aide.';

  @override
  String get updateTitle => 'Mise à jour nécessaire';

  @override
  String get updateBody =>
      'Une nouvelle version de l\'application est nécessaire pour continuer.';

  @override
  String maintenance(String message) {
    return 'Maintenance : $message';
  }

  @override
  String badge_unlocked(String date) {
    return 'Obtenu le $date';
  }

  @override
  String get badge_locked => 'À débloquer';

  @override
  String get newBadge => 'Nouveau badge !';

  @override
  String get contribEdit => 'Modifier';

  @override
  String get contribDelete => 'Supprimer';

  @override
  String get contribEditTitle => 'Modifier la contribution';

  @override
  String get contribEditHelp => 'Elle repartira en validation depuis le début.';

  @override
  String get contribEdited =>
      'Contribution modifiée, elle repart en validation.';

  @override
  String get contribDeleteConfirm =>
      'Supprimer définitivement cette contribution ? Elle n\'a pas encore été validée.';

  @override
  String get contribDeleted => 'Contribution supprimée.';

  @override
  String get contribDupGroup => 'Doublon présumé : en attente d\'un départage';

  @override
  String get dupTitle => 'Textes similaires';

  @override
  String get dupIntro =>
      'Des textes proches existent déjà. Vérifiez s\'il s\'agit du même avant d\'envoyer.';

  @override
  String get dupBlocked =>
      'Un texte très proche est déjà validé : cet envoi serait refusé comme doublon. Modifiez votre texte ou retirez-le.';

  @override
  String get dupGrouped =>
      'Très proche d\'un texte encore en validation : les deux seront présentés ensemble à un validateur, qui gardera l\'un, l\'autre ou les deux.';

  @override
  String dupScore(int percent) {
    return '$percent % de mots communs';
  }

  @override
  String get dupValidated => 'Déjà validé';

  @override
  String get dupPending => 'En validation';

  @override
  String get dupYours => 'Votre texte';

  @override
  String get dupSendAnyway => 'Ce n\'est pas le même, envoyer';

  @override
  String get dupEdit => 'Modifier mon texte';

  @override
  String get dupSendWithout => 'Envoyer sans les phrases refusées';

  @override
  String dupSentenceN(int n) {
    return 'Phrase $n';
  }

  @override
  String get reviewDupIntro => 'Doublons présumés';

  @override
  String get reviewDupHelp =>
      'Ces contributions se ressemblent beaucoup. Cochez celles à garder : les autres seront rejetées comme doublons. Les contributions gardées passeront ensuite en validation normale.';

  @override
  String get reviewDupKeep => 'Garder';

  @override
  String get reviewDupConfirm => 'Valider ma décision';

  @override
  String get reviewDupKeepAll => 'Toutes différentes : tout garder';

  @override
  String get reviewDupNeedOne => 'Gardez au moins une contribution.';
}
