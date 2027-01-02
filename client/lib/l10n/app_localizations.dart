import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_fr.dart';
import 'app_localizations_ses.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('fr'),
    Locale('ses'),
  ];

  /// No description provided for @appName.
  ///
  /// In fr, this message translates to:
  /// **'Gao senni firiji'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In fr, this message translates to:
  /// **'Faisons vivre le sonray'**
  String get appTagline;

  /// No description provided for @languageName.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get languageName;

  /// No description provided for @continueLabel.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueLabel;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @next.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get next;

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @send.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get send;

  /// No description provided for @done.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get done;

  /// No description provided for @yes.
  ///
  /// In fr, this message translates to:
  /// **'Oui'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In fr, this message translates to:
  /// **'Non'**
  String get no;

  /// No description provided for @loading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement…'**
  String get loading;

  /// No description provided for @errorGeneric.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion. Vos contributions sont gardées et seront envoyées plus tard.'**
  String get errorNetwork;

  /// No description provided for @optional.
  ///
  /// In fr, this message translates to:
  /// **'facultatif'**
  String get optional;

  /// No description provided for @welcomeSlide1Title.
  ///
  /// In fr, this message translates to:
  /// **'Faisons vivre le sonray'**
  String get welcomeSlide1Title;

  /// No description provided for @welcomeSlide1Body.
  ///
  /// In fr, this message translates to:
  /// **'Aidez à créer le premier traducteur automatique entre le songhay de Gao et le français.'**
  String get welcomeSlide1Body;

  /// No description provided for @welcomeSlide2Title.
  ///
  /// In fr, this message translates to:
  /// **'Traduisez, écrivez, validez'**
  String get welcomeSlide2Title;

  /// No description provided for @welcomeSlide2Body.
  ///
  /// In fr, this message translates to:
  /// **'Quelques minutes par jour suffisent : traduisez des phrases, partagez contes et proverbes, relisez les autres.'**
  String get welcomeSlide2Body;

  /// No description provided for @welcomeSlide3Title.
  ///
  /// In fr, this message translates to:
  /// **'Bénévole et ouvert à tous'**
  String get welcomeSlide3Title;

  /// No description provided for @welcomeSlide3Body.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les contributions sont bénévoles et publiées sous licence libre CC BY 4.0, au service de la communauté.'**
  String get welcomeSlide3Body;

  /// No description provided for @welcomeStart.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get welcomeStart;

  /// No description provided for @welcomeHaveAccount.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai déjà un compte'**
  String get welcomeHaveAccount;

  /// No description provided for @emailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre adresse e-mail'**
  String get emailTitle;

  /// No description provided for @emailSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Nous vous envoyons un code de connexion par e-mail. Aucun mot de passe à retenir.'**
  String get emailSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get emailLabel;

  /// No description provided for @emailHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. awa.maiga@exemple.org'**
  String get emailHint;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail non valide'**
  String get emailInvalid;

  /// No description provided for @loginNote.
  ///
  /// In fr, this message translates to:
  /// **'Aucune pièce d\'identité n\'est demandée.'**
  String get loginNote;

  /// No description provided for @emailSendCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir le code'**
  String get emailSendCode;

  /// No description provided for @otpTitle.
  ///
  /// In fr, this message translates to:
  /// **'Code de vérification'**
  String get otpTitle;

  /// No description provided for @otpSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code à 6 chiffres envoyé à {email}. Pensez à regarder dans les courriers indésirables.'**
  String otpSubtitle(String email);

  /// No description provided for @otpResend.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get otpResend;

  /// No description provided for @otpResendIn.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer dans {seconds} s'**
  String otpResendIn(int seconds);

  /// No description provided for @otpDevCode.
  ///
  /// In fr, this message translates to:
  /// **'Code de développement : {code}'**
  String otpDevCode(String code);

  /// No description provided for @otpWrong.
  ///
  /// In fr, this message translates to:
  /// **'Code incorrect.'**
  String get otpWrong;

  /// No description provided for @otpVerify.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get otpVerify;

  /// No description provided for @profileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil'**
  String get profileTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Ces informations aident à décrire le corpus. Seul votre pseudonyme est public.'**
  String get profileSubtitle;

  /// No description provided for @pseudonym.
  ///
  /// In fr, this message translates to:
  /// **'Pseudonyme'**
  String get pseudonym;

  /// No description provided for @pseudonymHelp.
  ///
  /// In fr, this message translates to:
  /// **'3 à 30 caractères : lettres, chiffres, . _ -'**
  String get pseudonymHelp;

  /// No description provided for @pseudonymAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Disponible'**
  String get pseudonymAvailable;

  /// No description provided for @pseudonymTaken.
  ///
  /// In fr, this message translates to:
  /// **'Déjà pris'**
  String get pseudonymTaken;

  /// No description provided for @pseudonymInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Format non valide'**
  String get pseudonymInvalid;

  /// No description provided for @email.
  ///
  /// In fr, this message translates to:
  /// **'E-mail'**
  String get email;

  /// No description provided for @varietyLabel.
  ///
  /// In fr, this message translates to:
  /// **'Quelle variété parlez-vous ?'**
  String get varietyLabel;

  /// No description provided for @variety_gao.
  ///
  /// In fr, this message translates to:
  /// **'Gao (koyraboro senni)'**
  String get variety_gao;

  /// No description provided for @variety_tombouctou.
  ///
  /// In fr, this message translates to:
  /// **'Tombouctou (koyra chiini)'**
  String get variety_tombouctou;

  /// No description provided for @variety_zarma.
  ///
  /// In fr, this message translates to:
  /// **'Zarma'**
  String get variety_zarma;

  /// No description provided for @variety_other.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get variety_other;

  /// No description provided for @regionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Région ou ville'**
  String get regionLabel;

  /// No description provided for @countryLabel.
  ///
  /// In fr, this message translates to:
  /// **'Pays de résidence'**
  String get countryLabel;

  /// No description provided for @countrySearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un pays'**
  String get countrySearch;

  /// No description provided for @countryChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un pays'**
  String get countryChoose;

  /// No description provided for @loginEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail de connexion'**
  String get loginEmail;

  /// No description provided for @phoneCountryLabel.
  ///
  /// In fr, this message translates to:
  /// **'Pays du numéro'**
  String get phoneCountryLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get phoneLabel;

  /// No description provided for @phoneHelp.
  ///
  /// In fr, this message translates to:
  /// **'Obligatoire. Il n\'est pas vérifié : aucun SMS n\'est envoyé.'**
  String get phoneHelp;

  /// No description provided for @phoneInvalidFor.
  ///
  /// In fr, this message translates to:
  /// **'Numéro non valide pour : {country}'**
  String phoneInvalidFor(String country);

  /// No description provided for @nativeLangLabel.
  ///
  /// In fr, this message translates to:
  /// **'Langue natale'**
  String get nativeLangLabel;

  /// No description provided for @nativeLang_ses.
  ///
  /// In fr, this message translates to:
  /// **'Sonray de Gao (koyraboro senni)'**
  String get nativeLang_ses;

  /// No description provided for @nativeLang_khq.
  ///
  /// In fr, this message translates to:
  /// **'Sonray de Tombouctou (koyra chiini)'**
  String get nativeLang_khq;

  /// No description provided for @nativeLang_dje.
  ///
  /// In fr, this message translates to:
  /// **'Zarma'**
  String get nativeLang_dje;

  /// No description provided for @nativeLang_bam.
  ///
  /// In fr, this message translates to:
  /// **'Bambara'**
  String get nativeLang_bam;

  /// No description provided for @nativeLang_ffm.
  ///
  /// In fr, this message translates to:
  /// **'Peul (fulfulde)'**
  String get nativeLang_ffm;

  /// No description provided for @nativeLang_taq.
  ///
  /// In fr, this message translates to:
  /// **'Tamasheq'**
  String get nativeLang_taq;

  /// No description provided for @nativeLang_ara.
  ///
  /// In fr, this message translates to:
  /// **'Arabe'**
  String get nativeLang_ara;

  /// No description provided for @nativeLang_fra.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get nativeLang_fra;

  /// No description provided for @nativeLangOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get nativeLangOther;

  /// No description provided for @nativeLangOtherHint.
  ///
  /// In fr, this message translates to:
  /// **'Précisez votre langue natale'**
  String get nativeLangOtherHint;

  /// No description provided for @originTitle.
  ///
  /// In fr, this message translates to:
  /// **'Origine'**
  String get originTitle;

  /// No description provided for @originHelp.
  ///
  /// In fr, this message translates to:
  /// **'D\'où êtes-vous originaire ? Tous ces champs sont facultatifs.'**
  String get originHelp;

  /// No description provided for @originCountry.
  ///
  /// In fr, this message translates to:
  /// **'Pays d\'origine'**
  String get originCountry;

  /// No description provided for @originRegion.
  ///
  /// In fr, this message translates to:
  /// **'Région'**
  String get originRegion;

  /// No description provided for @originCercle.
  ///
  /// In fr, this message translates to:
  /// **'Département / cercle'**
  String get originCercle;

  /// No description provided for @originCommune.
  ///
  /// In fr, this message translates to:
  /// **'Commune'**
  String get originCommune;

  /// No description provided for @originVillage.
  ///
  /// In fr, this message translates to:
  /// **'Village'**
  String get originVillage;

  /// No description provided for @levelFra.
  ///
  /// In fr, this message translates to:
  /// **'Niveau en français'**
  String get levelFra;

  /// No description provided for @levelSes.
  ///
  /// In fr, this message translates to:
  /// **'Niveau en sonray'**
  String get levelSes;

  /// No description provided for @level1.
  ///
  /// In fr, this message translates to:
  /// **'Débutant'**
  String get level1;

  /// No description provided for @level5.
  ///
  /// In fr, this message translates to:
  /// **'Courant'**
  String get level5;

  /// No description provided for @ageRange.
  ///
  /// In fr, this message translates to:
  /// **'Tranche d\'âge'**
  String get ageRange;

  /// No description provided for @creditOptIn.
  ///
  /// In fr, this message translates to:
  /// **'Afficher mon pseudonyme dans les crédits du corpus publié'**
  String get creditOptIn;

  /// No description provided for @profileSaved.
  ///
  /// In fr, this message translates to:
  /// **'Profil enregistré'**
  String get profileSaved;

  /// No description provided for @consentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Conditions de participation'**
  String get consentTitle;

  /// No description provided for @consentSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Lisez et acceptez les trois documents pour participer.'**
  String get consentSubtitle;

  /// No description provided for @consentTerms.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte les conditions d\'utilisation'**
  String get consentTerms;

  /// No description provided for @consentLicense.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte que mes contributions soient publiées sous licence CC BY 4.0'**
  String get consentLicense;

  /// No description provided for @consentPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai lu la politique de données'**
  String get consentPrivacy;

  /// No description provided for @consentRead.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get consentRead;

  /// No description provided for @consentAccept.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte et je continue'**
  String get consentAccept;

  /// No description provided for @consentLangFr.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get consentLangFr;

  /// No description provided for @consentLangSes.
  ///
  /// In fr, this message translates to:
  /// **'Sonray'**
  String get consentLangSes;

  /// No description provided for @tutorialTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bien écrire en sonray'**
  String get tutorialTitle;

  /// No description provided for @tutorialRule1.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez comme on parle à Gao, sans mots français.'**
  String get tutorialRule1;

  /// No description provided for @tutorialRule2.
  ///
  /// In fr, this message translates to:
  /// **'Utilisez les lettres ɲ, ŋ, š et ž (pas d\'accents) : la barre au-dessus du clavier les propose.'**
  String get tutorialRule2;

  /// No description provided for @tutorialRule3.
  ///
  /// In fr, this message translates to:
  /// **'Une phrase par ligne, avec une majuscule et un point.'**
  String get tutorialRule3;

  /// No description provided for @tutorialRule4.
  ///
  /// In fr, this message translates to:
  /// **'Jamais de nom complet, de numéro ni d\'adresse.'**
  String get tutorialRule4;

  /// No description provided for @tutorialRule5.
  ///
  /// In fr, this message translates to:
  /// **'En cas de doute, passez la phrase. N\'utilisez jamais de traducteur automatique.'**
  String get tutorialRule5;

  /// No description provided for @tutorialExample.
  ///
  /// In fr, this message translates to:
  /// **'Exemple'**
  String get tutorialExample;

  /// No description provided for @tutorialTestIntro.
  ///
  /// In fr, this message translates to:
  /// **'Petit test d\'entrée : traduisez {count} phrases. Il ne s\'agit pas d\'un examen, il nous aide à connaître votre niveau.'**
  String tutorialTestIntro(int count);

  /// No description provided for @tutorialStartTest.
  ///
  /// In fr, this message translates to:
  /// **'Commencer le test'**
  String get tutorialStartTest;

  /// No description provided for @tutorialNoTest.
  ///
  /// In fr, this message translates to:
  /// **'Aucun test n\'est configuré pour l\'instant.'**
  String get tutorialNoTest;

  /// No description provided for @tutorialFinish.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get tutorialFinish;

  /// No description provided for @testQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Phrase {current} sur {total}'**
  String testQuestion(int current, int total);

  /// No description provided for @testResultTitle.
  ///
  /// In fr, this message translates to:
  /// **'Test terminé !'**
  String get testResultTitle;

  /// No description provided for @testResultBody.
  ///
  /// In fr, this message translates to:
  /// **'{passed} réponses conformes sur {total}. Merci, vous pouvez commencer à contribuer.'**
  String testResultBody(int passed, int total);

  /// No description provided for @testExpected.
  ///
  /// In fr, this message translates to:
  /// **'Réponse attendue : {answer}'**
  String testExpected(String answer);

  /// No description provided for @testReviewQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Cette traduction est-elle correcte ?'**
  String get testReviewQuestion;

  /// No description provided for @navHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get navHome;

  /// No description provided for @navContribute.
  ///
  /// In fr, this message translates to:
  /// **'Contribuer'**
  String get navContribute;

  /// No description provided for @navRanking.
  ///
  /// In fr, this message translates to:
  /// **'Classement'**
  String get navRanking;

  /// No description provided for @navProfile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @homeHello.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {name}'**
  String homeHello(String name);

  /// No description provided for @homeStreak.
  ///
  /// In fr, this message translates to:
  /// **'{days, plural, =0{Commencez votre série aujourd\'hui} =1{1 jour d\'affilée} other{{days} jours d\'affilée}}'**
  String homeStreak(int days);

  /// No description provided for @homeToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui : {count} / {cap}'**
  String homeToday(int count, int cap);

  /// No description provided for @statSent.
  ///
  /// In fr, this message translates to:
  /// **'Envoyées'**
  String get statSent;

  /// No description provided for @statPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get statPending;

  /// No description provided for @statValidated.
  ///
  /// In fr, this message translates to:
  /// **'Validées'**
  String get statValidated;

  /// No description provided for @statRejected.
  ///
  /// In fr, this message translates to:
  /// **'Rejetées'**
  String get statRejected;

  /// No description provided for @statReviews.
  ///
  /// In fr, this message translates to:
  /// **'Avis donnés'**
  String get statReviews;

  /// No description provided for @statReliability.
  ///
  /// In fr, this message translates to:
  /// **'Fiabilité'**
  String get statReliability;

  /// No description provided for @statShare.
  ///
  /// In fr, this message translates to:
  /// **'Votre part du corpus'**
  String get statShare;

  /// No description provided for @statShareValue.
  ///
  /// In fr, this message translates to:
  /// **'{share} % de {total} phrases validées'**
  String statShareValue(String share, int total);

  /// No description provided for @homeLast7.
  ///
  /// In fr, this message translates to:
  /// **'Vos 7 derniers jours'**
  String get homeLast7;

  /// No description provided for @homeActions.
  ///
  /// In fr, this message translates to:
  /// **'Que voulez-vous faire ?'**
  String get homeActions;

  /// No description provided for @actionTranslate.
  ///
  /// In fr, this message translates to:
  /// **'Traduire'**
  String get actionTranslate;

  /// No description provided for @actionTranslateDesc.
  ///
  /// In fr, this message translates to:
  /// **'Des phrases courtes, une à une'**
  String get actionTranslateDesc;

  /// No description provided for @actionWrite.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un texte'**
  String get actionWrite;

  /// No description provided for @actionWriteDesc.
  ///
  /// In fr, this message translates to:
  /// **'Conte, proverbe, dialogue…'**
  String get actionWriteDesc;

  /// No description provided for @actionReview.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get actionReview;

  /// No description provided for @actionReviewDesc.
  ///
  /// In fr, this message translates to:
  /// **'Relire les contributions des autres'**
  String get actionReviewDesc;

  /// No description provided for @actionReviewLocked.
  ///
  /// In fr, this message translates to:
  /// **'Accessible après 100 contributions validées'**
  String get actionReviewLocked;

  /// No description provided for @homeCampaigns.
  ///
  /// In fr, this message translates to:
  /// **'Campagnes en cours'**
  String get homeCampaigns;

  /// No description provided for @homeRejectedReasons.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi certaines phrases ont été rejetées'**
  String get homeRejectedReasons;

  /// No description provided for @homeSeeHistory.
  ///
  /// In fr, this message translates to:
  /// **'Voir mon historique'**
  String get homeSeeHistory;

  /// No description provided for @syncPending.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Tout est envoyé} =1{1 élément en attente d\'envoi} other{{count} éléments en attente d\'envoi}}'**
  String syncPending(int count);

  /// No description provided for @syncLast.
  ///
  /// In fr, this message translates to:
  /// **'Dernière synchronisation : {when}'**
  String syncLast(String when);

  /// No description provided for @syncNever.
  ///
  /// In fr, this message translates to:
  /// **'Jamais synchronisé'**
  String get syncNever;

  /// No description provided for @syncNow.
  ///
  /// In fr, this message translates to:
  /// **'Synchroniser maintenant'**
  String get syncNow;

  /// No description provided for @syncOffline.
  ///
  /// In fr, this message translates to:
  /// **'Hors connexion'**
  String get syncOffline;

  /// No description provided for @syncWifiOnly.
  ///
  /// In fr, this message translates to:
  /// **'En attente du Wi-Fi'**
  String get syncWifiOnly;

  /// No description provided for @syncing.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisation…'**
  String get syncing;

  /// No description provided for @syncTitle.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisation'**
  String get syncTitle;

  /// No description provided for @syncReserve.
  ///
  /// In fr, this message translates to:
  /// **'{count} phrases prêtes hors connexion'**
  String syncReserve(int count);

  /// No description provided for @syncFailures.
  ///
  /// In fr, this message translates to:
  /// **'Non envoyées'**
  String get syncFailures;

  /// No description provided for @syncDismiss.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer'**
  String get syncDismiss;

  /// No description provided for @syncDone.
  ///
  /// In fr, this message translates to:
  /// **'{count} contributions envoyées'**
  String syncDone(int count);

  /// No description provided for @translateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Traduire'**
  String get translateTitle;

  /// No description provided for @dirFraSes.
  ///
  /// In fr, this message translates to:
  /// **'FR › SES'**
  String get dirFraSes;

  /// No description provided for @dirSesFra.
  ///
  /// In fr, this message translates to:
  /// **'SES › FR'**
  String get dirSesFra;

  /// No description provided for @allDomains.
  ///
  /// In fr, this message translates to:
  /// **'Tous les domaines'**
  String get allDomains;

  /// No description provided for @domain_vie_quotidienne.
  ///
  /// In fr, this message translates to:
  /// **'Vie quotidienne'**
  String get domain_vie_quotidienne;

  /// No description provided for @domain_sante.
  ///
  /// In fr, this message translates to:
  /// **'Santé'**
  String get domain_sante;

  /// No description provided for @domain_agriculture_elevage.
  ///
  /// In fr, this message translates to:
  /// **'Agriculture et élevage'**
  String get domain_agriculture_elevage;

  /// No description provided for @domain_education.
  ///
  /// In fr, this message translates to:
  /// **'Éducation'**
  String get domain_education;

  /// No description provided for @domain_administration.
  ///
  /// In fr, this message translates to:
  /// **'Administration'**
  String get domain_administration;

  /// No description provided for @domain_actualite.
  ///
  /// In fr, this message translates to:
  /// **'Actualité'**
  String get domain_actualite;

  /// No description provided for @translateSource.
  ///
  /// In fr, this message translates to:
  /// **'Phrase à traduire'**
  String get translateSource;

  /// No description provided for @translateYour.
  ///
  /// In fr, this message translates to:
  /// **'Votre traduction en {lang}'**
  String translateYour(String lang);

  /// No description provided for @langSes.
  ///
  /// In fr, this message translates to:
  /// **'sonray'**
  String get langSes;

  /// No description provided for @langFra.
  ///
  /// In fr, this message translates to:
  /// **'français'**
  String get langFra;

  /// No description provided for @translateSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get translateSkip;

  /// No description provided for @translateReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get translateReport;

  /// No description provided for @translateSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get translateSubmit;

  /// No description provided for @translateProgress.
  ///
  /// In fr, this message translates to:
  /// **'{current} / {total}'**
  String translateProgress(int current, int total);

  /// No description provided for @translateEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Plus de phrases pour le moment'**
  String get translateEmpty;

  /// No description provided for @translateEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Revenez plus tard, changez de domaine ou essayez l\'autre sens de traduction.'**
  String get translateEmptyBody;

  /// No description provided for @translateOfflineEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune phrase téléchargée. Connectez-vous pour en récupérer.'**
  String get translateOfflineEmpty;

  /// No description provided for @translateThanks.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Envoyée.'**
  String get translateThanks;

  /// No description provided for @translateQueued.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrée, envoi au retour du réseau'**
  String get translateQueued;

  /// No description provided for @translateBatchDone.
  ///
  /// In fr, this message translates to:
  /// **'Lot terminé, bravo !'**
  String get translateBatchDone;

  /// No description provided for @translateBatchDoneBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez traduit {count} phrases. Une petite pause ou on continue ?'**
  String translateBatchDoneBody(int count);

  /// No description provided for @translateContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get translateContinue;

  /// No description provided for @translateStop.
  ///
  /// In fr, this message translates to:
  /// **'Revenir à l\'accueil'**
  String get translateStop;

  /// No description provided for @glossaryHint.
  ///
  /// In fr, this message translates to:
  /// **'Mot du glossaire'**
  String get glossaryHint;

  /// No description provided for @guideOpen.
  ///
  /// In fr, this message translates to:
  /// **'Guide d\'écriture'**
  String get guideOpen;

  /// No description provided for @reportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler cette phrase'**
  String get reportTitle;

  /// No description provided for @report_incomprehensible.
  ///
  /// In fr, this message translates to:
  /// **'Incompréhensible'**
  String get report_incomprehensible;

  /// No description provided for @report_offensive.
  ///
  /// In fr, this message translates to:
  /// **'Choquante'**
  String get report_offensive;

  /// No description provided for @report_erroneous.
  ///
  /// In fr, this message translates to:
  /// **'Erronée'**
  String get report_erroneous;

  /// No description provided for @report_other.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get report_other;

  /// No description provided for @reportComment.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire (facultatif)'**
  String get reportComment;

  /// No description provided for @reportSent.
  ///
  /// In fr, this message translates to:
  /// **'Merci, la phrase a été signalée.'**
  String get reportSent;

  /// No description provided for @blockEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le champ est vide.'**
  String get blockEmpty;

  /// No description provided for @blockIdentical.
  ///
  /// In fr, this message translates to:
  /// **'La traduction est identique à la phrase source.'**
  String get blockIdentical;

  /// No description provided for @blockTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Trop long : 300 caractères maximum par phrase.'**
  String get blockTooLong;

  /// No description provided for @warnOutsideAlphabet.
  ///
  /// In fr, this message translates to:
  /// **'Caractères inhabituels : {chars}'**
  String warnOutsideAlphabet(String chars);

  /// No description provided for @warnFrenchWords.
  ///
  /// In fr, this message translates to:
  /// **'Des mots français semblent présents.'**
  String get warnFrenchWords;

  /// No description provided for @warnTooShort.
  ///
  /// In fr, this message translates to:
  /// **'Phrase très courte (au moins 2 mots).'**
  String get warnTooShort;

  /// No description provided for @warnUnusualLength.
  ///
  /// In fr, this message translates to:
  /// **'Longueur inhabituelle.'**
  String get warnUnusualLength;

  /// No description provided for @warnLengthRatio.
  ///
  /// In fr, this message translates to:
  /// **'La longueur diffère beaucoup de la phrase source.'**
  String get warnLengthRatio;

  /// No description provided for @warnPersonalData.
  ///
  /// In fr, this message translates to:
  /// **'Évitez les numéros de téléphone et adresses e-mail.'**
  String get warnPersonalData;

  /// No description provided for @charsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} / {max}'**
  String charsCount(int count, int max);

  /// No description provided for @writeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un texte'**
  String get writeTitle;

  /// No description provided for @writeStep1.
  ///
  /// In fr, this message translates to:
  /// **'Texte'**
  String get writeStep1;

  /// No description provided for @writeStep2.
  ///
  /// In fr, this message translates to:
  /// **'Phrases'**
  String get writeStep2;

  /// No description provided for @writeStep3.
  ///
  /// In fr, this message translates to:
  /// **'Envoi'**
  String get writeStep3;

  /// No description provided for @writeTitleField.
  ///
  /// In fr, this message translates to:
  /// **'Titre'**
  String get writeTitleField;

  /// No description provided for @writeGenre.
  ///
  /// In fr, this message translates to:
  /// **'Genre'**
  String get writeGenre;

  /// No description provided for @genre_dialogue.
  ///
  /// In fr, this message translates to:
  /// **'Dialogue'**
  String get genre_dialogue;

  /// No description provided for @genre_recit.
  ///
  /// In fr, this message translates to:
  /// **'Récit'**
  String get genre_recit;

  /// No description provided for @genre_conte.
  ///
  /// In fr, this message translates to:
  /// **'Conte'**
  String get genre_conte;

  /// No description provided for @genre_proverbe.
  ///
  /// In fr, this message translates to:
  /// **'Proverbe'**
  String get genre_proverbe;

  /// No description provided for @genre_actualite_locale.
  ///
  /// In fr, this message translates to:
  /// **'Actualité locale'**
  String get genre_actualite_locale;

  /// No description provided for @genre_autre.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get genre_autre;

  /// No description provided for @writeDomain.
  ///
  /// In fr, this message translates to:
  /// **'Domaine'**
  String get writeDomain;

  /// No description provided for @writeAuthorship.
  ///
  /// In fr, this message translates to:
  /// **'Origine du texte'**
  String get writeAuthorship;

  /// No description provided for @authorship_own_composition.
  ///
  /// In fr, this message translates to:
  /// **'Texte de ma composition'**
  String get authorship_own_composition;

  /// No description provided for @authorship_oral_tradition.
  ///
  /// In fr, this message translates to:
  /// **'Tradition orale'**
  String get authorship_oral_tradition;

  /// No description provided for @writeTextLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre texte en sonray'**
  String get writeTextLabel;

  /// No description provided for @writeTextHint.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez librement. Le texte sera découpé en phrases à l\'étape suivante.'**
  String get writeTextHint;

  /// No description provided for @writeSplit.
  ///
  /// In fr, this message translates to:
  /// **'Découper en phrases'**
  String get writeSplit;

  /// No description provided for @writeSentencesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez le découpage. Ajoutez si vous le souhaitez la traduction française de chaque phrase.'**
  String get writeSentencesHelp;

  /// No description provided for @writeSentence.
  ///
  /// In fr, this message translates to:
  /// **'Phrase {n}'**
  String writeSentence(int n);

  /// No description provided for @writeAddTranslation.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter la traduction française'**
  String get writeAddTranslation;

  /// No description provided for @writeTranslationLabel.
  ///
  /// In fr, this message translates to:
  /// **'Traduction française (facultative)'**
  String get writeTranslationLabel;

  /// No description provided for @writeMergeUp.
  ///
  /// In fr, this message translates to:
  /// **'Fusionner avec la précédente'**
  String get writeMergeUp;

  /// No description provided for @writeSplitHere.
  ///
  /// In fr, this message translates to:
  /// **'Couper au curseur'**
  String get writeSplitHere;

  /// No description provided for @writeDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get writeDelete;

  /// No description provided for @writeAddSentence.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une phrase'**
  String get writeAddSentence;

  /// No description provided for @writeCopyWarning.
  ///
  /// In fr, this message translates to:
  /// **'Il est interdit de recopier un texte publié (livre, journal, site…). Seuls vos textes et la tradition orale sont acceptés.'**
  String get writeCopyWarning;

  /// No description provided for @writeCopyAck.
  ///
  /// In fr, this message translates to:
  /// **'Je certifie que ce texte n\'est pas recopié d\'une publication.'**
  String get writeCopyAck;

  /// No description provided for @writeSummary.
  ///
  /// In fr, this message translates to:
  /// **'{sentences} phrases · {translated} traduites'**
  String writeSummary(int sentences, int translated);

  /// No description provided for @writeSent.
  ///
  /// In fr, this message translates to:
  /// **'Texte envoyé, merci !'**
  String get writeSent;

  /// No description provided for @writeDraftRestored.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon restauré'**
  String get writeDraftRestored;

  /// No description provided for @writeDiscard.
  ///
  /// In fr, this message translates to:
  /// **'Effacer le brouillon'**
  String get writeDiscard;

  /// No description provided for @reviewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get reviewTitle;

  /// No description provided for @reviewIntro.
  ///
  /// In fr, this message translates to:
  /// **'Cette traduction est-elle correcte et dans le parler de Gao ?'**
  String get reviewIntro;

  /// No description provided for @reviewMonoIntro.
  ///
  /// In fr, this message translates to:
  /// **'Cette phrase est-elle correcte et dans le parler de Gao ?'**
  String get reviewMonoIntro;

  /// No description provided for @reviewSource.
  ///
  /// In fr, this message translates to:
  /// **'Source'**
  String get reviewSource;

  /// No description provided for @reviewTranslation.
  ///
  /// In fr, this message translates to:
  /// **'Traduction'**
  String get reviewTranslation;

  /// No description provided for @reviewValidate.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get reviewValidate;

  /// No description provided for @reviewCorrect.
  ///
  /// In fr, this message translates to:
  /// **'Corriger'**
  String get reviewCorrect;

  /// No description provided for @reviewReject.
  ///
  /// In fr, this message translates to:
  /// **'Rejeter'**
  String get reviewReject;

  /// No description provided for @reviewDontKnow.
  ///
  /// In fr, this message translates to:
  /// **'Je ne sais pas'**
  String get reviewDontKnow;

  /// No description provided for @reviewDontKnowDesc.
  ///
  /// In fr, this message translates to:
  /// **'Un·e linguiste tranchera.'**
  String get reviewDontKnowDesc;

  /// No description provided for @reviewRejectTitle.
  ///
  /// In fr, this message translates to:
  /// **'Motif du rejet'**
  String get reviewRejectTitle;

  /// No description provided for @reason_bad_translation.
  ///
  /// In fr, this message translates to:
  /// **'Mauvaise traduction'**
  String get reason_bad_translation;

  /// No description provided for @reason_not_gao.
  ///
  /// In fr, this message translates to:
  /// **'Hors parler de Gao'**
  String get reason_not_gao;

  /// No description provided for @reason_spelling.
  ///
  /// In fr, this message translates to:
  /// **'Orthographe non conforme'**
  String get reason_spelling;

  /// No description provided for @reason_french_in_ses.
  ///
  /// In fr, this message translates to:
  /// **'Français dans le champ sonray'**
  String get reason_french_in_ses;

  /// No description provided for @reason_machine_translation.
  ///
  /// In fr, this message translates to:
  /// **'Traduction automatique suspectée'**
  String get reason_machine_translation;

  /// No description provided for @reason_inappropriate.
  ///
  /// In fr, this message translates to:
  /// **'Contenu inapproprié'**
  String get reason_inappropriate;

  /// No description provided for @reason_personal_data.
  ///
  /// In fr, this message translates to:
  /// **'Données personnelles'**
  String get reason_personal_data;

  /// No description provided for @reason_other.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get reason_other;

  /// No description provided for @reason_duplicate.
  ///
  /// In fr, this message translates to:
  /// **'Doublon d\'une phrase existante'**
  String get reason_duplicate;

  /// No description provided for @reason_empty.
  ///
  /// In fr, this message translates to:
  /// **'Champ vide'**
  String get reason_empty;

  /// No description provided for @reason_too_short.
  ///
  /// In fr, this message translates to:
  /// **'Trop court (moins de 2 mots)'**
  String get reason_too_short;

  /// No description provided for @reason_too_long.
  ///
  /// In fr, this message translates to:
  /// **'Trop long (plus de 300 caractères)'**
  String get reason_too_long;

  /// No description provided for @reason_identical_to_source.
  ///
  /// In fr, this message translates to:
  /// **'Identique à la phrase source'**
  String get reason_identical_to_source;

  /// No description provided for @reason_daily_cap.
  ///
  /// In fr, this message translates to:
  /// **'Plafond quotidien atteint'**
  String get reason_daily_cap;

  /// No description provided for @reviewCorrectTitle.
  ///
  /// In fr, this message translates to:
  /// **'Corriger le texte'**
  String get reviewCorrectTitle;

  /// No description provided for @reviewCorrectHelp.
  ///
  /// In fr, this message translates to:
  /// **'Une petite correction compte comme une validation ; une correction importante crée une nouvelle version, relue à son tour.'**
  String get reviewCorrectHelp;

  /// No description provided for @reviewPerceived.
  ///
  /// In fr, this message translates to:
  /// **'Variété perçue'**
  String get reviewPerceived;

  /// No description provided for @reviewPerceivedSame.
  ///
  /// In fr, this message translates to:
  /// **'Comme déclarée'**
  String get reviewPerceivedSame;

  /// No description provided for @reviewDeclared.
  ///
  /// In fr, this message translates to:
  /// **'Déclarée : {variety}'**
  String reviewDeclared(String variety);

  /// No description provided for @flag_length_ratio.
  ///
  /// In fr, this message translates to:
  /// **'Longueurs très différentes'**
  String get flag_length_ratio;

  /// No description provided for @flag_personal_data.
  ///
  /// In fr, this message translates to:
  /// **'Données personnelles possibles'**
  String get flag_personal_data;

  /// No description provided for @flag_mt_suspected.
  ///
  /// In fr, this message translates to:
  /// **'Traduction automatique suspectée'**
  String get flag_mt_suspected;

  /// No description provided for @reviewEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Rien à valider pour le moment'**
  String get reviewEmpty;

  /// No description provided for @reviewEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Merci ! Revenez plus tard pour relire de nouvelles contributions.'**
  String get reviewEmptyBody;

  /// No description provided for @reviewLocked.
  ///
  /// In fr, this message translates to:
  /// **'La validation s\'ouvre après 100 contributions validées et un score de fiabilité d\'au moins 0,80.'**
  String get reviewLocked;

  /// No description provided for @reviewDone.
  ///
  /// In fr, this message translates to:
  /// **'Avis enregistré'**
  String get reviewDone;

  /// No description provided for @historyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon historique'**
  String get historyTitle;

  /// No description provided for @historyAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get historyAll;

  /// No description provided for @historyPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get historyPending;

  /// No description provided for @historyValidated.
  ///
  /// In fr, this message translates to:
  /// **'Validées'**
  String get historyValidated;

  /// No description provided for @historyRejected.
  ///
  /// In fr, this message translates to:
  /// **'Rejetées'**
  String get historyRejected;

  /// No description provided for @historyEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune contribution ici pour l\'instant.'**
  String get historyEmpty;

  /// No description provided for @historyLocal.
  ///
  /// In fr, this message translates to:
  /// **'En attente d\'envoi (sur cet appareil)'**
  String get historyLocal;

  /// No description provided for @status_submitted.
  ///
  /// In fr, this message translates to:
  /// **'Envoyée'**
  String get status_submitted;

  /// No description provided for @status_in_review.
  ///
  /// In fr, this message translates to:
  /// **'En validation'**
  String get status_in_review;

  /// No description provided for @status_validated.
  ///
  /// In fr, this message translates to:
  /// **'Validée'**
  String get status_validated;

  /// No description provided for @status_rejected.
  ///
  /// In fr, this message translates to:
  /// **'Rejetée'**
  String get status_rejected;

  /// No description provided for @status_arbitration.
  ///
  /// In fr, this message translates to:
  /// **'En arbitrage'**
  String get status_arbitration;

  /// No description provided for @status_auto_rejected.
  ///
  /// In fr, this message translates to:
  /// **'Écartée automatiquement'**
  String get status_auto_rejected;

  /// No description provided for @status_exported.
  ///
  /// In fr, this message translates to:
  /// **'Dans le corpus'**
  String get status_exported;

  /// No description provided for @status_canceled.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get status_canceled;

  /// No description provided for @status_pending.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore envoyée'**
  String get status_pending;

  /// No description provided for @status_conflict.
  ///
  /// In fr, this message translates to:
  /// **'Non retenue'**
  String get status_conflict;

  /// No description provided for @historyKindPair.
  ///
  /// In fr, this message translates to:
  /// **'Traduction'**
  String get historyKindPair;

  /// No description provided for @historyKindMono.
  ///
  /// In fr, this message translates to:
  /// **'Phrase sonray'**
  String get historyKindMono;

  /// No description provided for @loadMore.
  ///
  /// In fr, this message translates to:
  /// **'Afficher plus'**
  String get loadMore;

  /// No description provided for @rankingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Classement'**
  String get rankingTitle;

  /// No description provided for @rankingWeek.
  ///
  /// In fr, this message translates to:
  /// **'Cette semaine'**
  String get rankingWeek;

  /// No description provided for @rankingAll.
  ///
  /// In fr, this message translates to:
  /// **'Depuis le début'**
  String get rankingAll;

  /// No description provided for @rankingPoints.
  ///
  /// In fr, this message translates to:
  /// **'{points} pts'**
  String rankingPoints(int points);

  /// No description provided for @rankingMe.
  ///
  /// In fr, this message translates to:
  /// **'Votre rang : {rank}'**
  String rankingMe(int rank);

  /// No description provided for @rankingEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le classement se remplira avec les premières validations.'**
  String get rankingEmpty;

  /// No description provided for @rankingHow.
  ///
  /// In fr, this message translates to:
  /// **'10 points par contribution validée, 2 points par avis donné.'**
  String get rankingHow;

  /// No description provided for @badgesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Badges'**
  String get badgesTitle;

  /// No description provided for @badgesEarned.
  ///
  /// In fr, this message translates to:
  /// **'{earned} sur {total} obtenus'**
  String badgesEarned(int earned, int total);

  /// No description provided for @campaignsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Campagnes'**
  String get campaignsTitle;

  /// No description provided for @campaignJoin.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre avec un code'**
  String get campaignJoin;

  /// No description provided for @campaignCode.
  ///
  /// In fr, this message translates to:
  /// **'Code de parrainage'**
  String get campaignCode;

  /// No description provided for @campaignGroup.
  ///
  /// In fr, this message translates to:
  /// **'Groupe (classe, antenne…)'**
  String get campaignGroup;

  /// No description provided for @campaignJoined.
  ///
  /// In fr, this message translates to:
  /// **'Vous participez'**
  String get campaignJoined;

  /// No description provided for @campaignGoal.
  ///
  /// In fr, this message translates to:
  /// **'{validated} / {goal} phrases validées'**
  String campaignGoal(int validated, int goal);

  /// No description provided for @campaignMembers.
  ///
  /// In fr, this message translates to:
  /// **'{count} participants'**
  String campaignMembers(int count);

  /// No description provided for @campaignGroups.
  ///
  /// In fr, this message translates to:
  /// **'Classement des groupes'**
  String get campaignGroups;

  /// No description provided for @campaignTop.
  ///
  /// In fr, this message translates to:
  /// **'Meilleurs contributeurs'**
  String get campaignTop;

  /// No description provided for @campaignEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune campagne en cours.'**
  String get campaignEmpty;

  /// No description provided for @campaignReached.
  ///
  /// In fr, this message translates to:
  /// **'Objectif atteint !'**
  String get campaignReached;

  /// No description provided for @campaignEnds.
  ///
  /// In fr, this message translates to:
  /// **'Jusqu\'au {date}'**
  String campaignEnds(String date);

  /// No description provided for @profileMenuEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon profil'**
  String get profileMenuEdit;

  /// No description provided for @profileMenuNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get profileMenuNotifications;

  /// No description provided for @profileMenuHistory.
  ///
  /// In fr, this message translates to:
  /// **'Mon historique'**
  String get profileMenuHistory;

  /// No description provided for @profileMenuBadges.
  ///
  /// In fr, this message translates to:
  /// **'Mes badges'**
  String get profileMenuBadges;

  /// No description provided for @profileMenuCampaigns.
  ///
  /// In fr, this message translates to:
  /// **'Campagnes'**
  String get profileMenuCampaigns;

  /// No description provided for @profileMenuAttestation.
  ///
  /// In fr, this message translates to:
  /// **'Attestation de contribution (PDF)'**
  String get profileMenuAttestation;

  /// No description provided for @profileMenuGuide.
  ///
  /// In fr, this message translates to:
  /// **'Guide d\'écriture'**
  String get profileMenuGuide;

  /// No description provided for @profileMenuFaq.
  ///
  /// In fr, this message translates to:
  /// **'Questions fréquentes'**
  String get profileMenuFaq;

  /// No description provided for @profileMenuLegal.
  ///
  /// In fr, this message translates to:
  /// **'Conditions et politique de données'**
  String get profileMenuLegal;

  /// No description provided for @profileMenuSupport.
  ///
  /// In fr, this message translates to:
  /// **'Aide et contact'**
  String get profileMenuSupport;

  /// No description provided for @profileMenuSettings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get profileMenuSettings;

  /// No description provided for @profileMenuData.
  ///
  /// In fr, this message translates to:
  /// **'Mes données et suppression du compte'**
  String get profileMenuData;

  /// No description provided for @profileMenuLogout.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get profileMenuLogout;

  /// No description provided for @roleContributor.
  ///
  /// In fr, this message translates to:
  /// **'Contributeur·rice'**
  String get roleContributor;

  /// No description provided for @roleValidator.
  ///
  /// In fr, this message translates to:
  /// **'Validateur·rice'**
  String get roleValidator;

  /// No description provided for @roleLinguist.
  ///
  /// In fr, this message translates to:
  /// **'Linguiste'**
  String get roleLinguist;

  /// No description provided for @roleModerator.
  ///
  /// In fr, this message translates to:
  /// **'Modérateur·rice'**
  String get roleModerator;

  /// No description provided for @roleAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Administrateur·rice'**
  String get roleAdmin;

  /// No description provided for @attestationReady.
  ///
  /// In fr, this message translates to:
  /// **'Attestation prête'**
  String get attestationReady;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue de l\'interface'**
  String get settingsLanguage;

  /// No description provided for @settingsWifiOnly.
  ///
  /// In fr, this message translates to:
  /// **'Synchroniser uniquement en Wi-Fi'**
  String get settingsWifiOnly;

  /// No description provided for @settingsWifiOnlyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Économise vos données mobiles'**
  String get settingsWifiOnlyDesc;

  /// No description provided for @settingsNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Me prévenir quand…'**
  String get settingsNotifications;

  /// No description provided for @notif_validated.
  ///
  /// In fr, this message translates to:
  /// **'une contribution est validée'**
  String get notif_validated;

  /// No description provided for @notif_rejected.
  ///
  /// In fr, this message translates to:
  /// **'une contribution est rejetée'**
  String get notif_rejected;

  /// No description provided for @notif_badge.
  ///
  /// In fr, this message translates to:
  /// **'j\'obtiens un badge'**
  String get notif_badge;

  /// No description provided for @notif_campaign.
  ///
  /// In fr, this message translates to:
  /// **'une nouvelle campagne commence'**
  String get notif_campaign;

  /// No description provided for @notif_goal.
  ///
  /// In fr, this message translates to:
  /// **'un objectif collectif est atteint'**
  String get notif_goal;

  /// No description provided for @settingsPurge.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les données de cet appareil'**
  String get settingsPurge;

  /// No description provided for @settingsVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @dataTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes données'**
  String get dataTitle;

  /// No description provided for @dataExport.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger mes données'**
  String get dataExport;

  /// No description provided for @dataExportDesc.
  ///
  /// In fr, this message translates to:
  /// **'Profil, consentements et contributions au format JSON'**
  String get dataExportDesc;

  /// No description provided for @dataConsents.
  ///
  /// In fr, this message translates to:
  /// **'Consentements enregistrés'**
  String get dataConsents;

  /// No description provided for @dataRevoke.
  ///
  /// In fr, this message translates to:
  /// **'Retirer mon consentement'**
  String get dataRevoke;

  /// No description provided for @dataRevokeDesc.
  ///
  /// In fr, this message translates to:
  /// **'Le retrait entraîne la suppression du compte.'**
  String get dataRevokeDesc;

  /// No description provided for @dataDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get dataDelete;

  /// No description provided for @dataDeleteDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte et vos données personnelles (e-mail, téléphone, profil, consentements, badges, notifications) sont effacés. Les textes que vous avez produits restent dans le corpus au nom du système, sans aucun lien avec vous.'**
  String get dataDeleteDesc;

  /// No description provided for @dataDeleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement votre compte ? Vos données personnelles seront effacées et vous ne pourrez plus vous connecter avec ce compte. Vos textes restent dans le corpus au nom du système. Cette action est irréversible.'**
  String get dataDeleteConfirm;

  /// No description provided for @dataDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Compte supprimé. Merci pour votre participation.'**
  String get dataDeleted;

  /// No description provided for @logoutTitle.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get logoutTitle;

  /// No description provided for @logoutPurge.
  ///
  /// In fr, this message translates to:
  /// **'Effacer aussi les données de cet appareil'**
  String get logoutPurge;

  /// No description provided for @logoutPendingWarning.
  ///
  /// In fr, this message translates to:
  /// **'{count} contributions ne sont pas encore envoyées et seront perdues si vous effacez les données.'**
  String logoutPendingWarning(int count);

  /// No description provided for @supportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aide et contact'**
  String get supportTitle;

  /// No description provided for @supportWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Écrire sur WhatsApp'**
  String get supportWhatsapp;

  /// No description provided for @supportForm.
  ///
  /// In fr, this message translates to:
  /// **'Ou envoyez-nous un message'**
  String get supportForm;

  /// No description provided for @supportMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre message'**
  String get supportMessage;

  /// No description provided for @supportSent.
  ///
  /// In fr, this message translates to:
  /// **'Message envoyé, merci !'**
  String get supportSent;

  /// No description provided for @notificationsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune notification.'**
  String get notificationsEmpty;

  /// No description provided for @notificationsMarkRead.
  ///
  /// In fr, this message translates to:
  /// **'Tout marquer comme lu'**
  String get notificationsMarkRead;

  /// No description provided for @suspendedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Compte en pause'**
  String get suspendedTitle;

  /// No description provided for @suspendedBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte est suspendu en attendant une revue humaine. L\'équipe vous recontactera. Vous pouvez nous écrire depuis l\'aide.'**
  String get suspendedBody;

  /// No description provided for @updateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour nécessaire'**
  String get updateTitle;

  /// No description provided for @updateBody.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle version de l\'application est nécessaire pour continuer.'**
  String get updateBody;

  /// No description provided for @maintenance.
  ///
  /// In fr, this message translates to:
  /// **'Maintenance : {message}'**
  String maintenance(String message);

  /// No description provided for @badge_unlocked.
  ///
  /// In fr, this message translates to:
  /// **'Obtenu le {date}'**
  String badge_unlocked(String date);

  /// No description provided for @badge_locked.
  ///
  /// In fr, this message translates to:
  /// **'À débloquer'**
  String get badge_locked;

  /// No description provided for @newBadge.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau badge !'**
  String get newBadge;

  /// No description provided for @contribEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get contribEdit;

  /// No description provided for @contribDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get contribDelete;

  /// No description provided for @contribEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la contribution'**
  String get contribEditTitle;

  /// No description provided for @contribEditHelp.
  ///
  /// In fr, this message translates to:
  /// **'Elle repartira en validation depuis le début.'**
  String get contribEditHelp;

  /// No description provided for @contribEdited.
  ///
  /// In fr, this message translates to:
  /// **'Contribution modifiée, elle repart en validation.'**
  String get contribEdited;

  /// No description provided for @contribDeleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement cette contribution ? Elle n\'a pas encore été validée.'**
  String get contribDeleteConfirm;

  /// No description provided for @contribDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Contribution supprimée.'**
  String get contribDeleted;

  /// No description provided for @contribDupGroup.
  ///
  /// In fr, this message translates to:
  /// **'Doublon présumé : en attente d\'un départage'**
  String get contribDupGroup;

  /// No description provided for @dupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Textes similaires'**
  String get dupTitle;

  /// No description provided for @dupIntro.
  ///
  /// In fr, this message translates to:
  /// **'Des textes proches existent déjà. Vérifiez s\'il s\'agit du même avant d\'envoyer.'**
  String get dupIntro;

  /// No description provided for @dupBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Un texte très proche est déjà validé : cet envoi serait refusé comme doublon. Modifiez votre texte ou retirez-le.'**
  String get dupBlocked;

  /// No description provided for @dupGrouped.
  ///
  /// In fr, this message translates to:
  /// **'Très proche d\'un texte encore en validation : les deux seront présentés ensemble à un validateur, qui gardera l\'un, l\'autre ou les deux.'**
  String get dupGrouped;

  /// No description provided for @dupScore.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % de mots communs'**
  String dupScore(int percent);

  /// No description provided for @dupValidated.
  ///
  /// In fr, this message translates to:
  /// **'Déjà validé'**
  String get dupValidated;

  /// No description provided for @dupPending.
  ///
  /// In fr, this message translates to:
  /// **'En validation'**
  String get dupPending;

  /// No description provided for @dupYours.
  ///
  /// In fr, this message translates to:
  /// **'Votre texte'**
  String get dupYours;

  /// No description provided for @dupSendAnyway.
  ///
  /// In fr, this message translates to:
  /// **'Ce n\'est pas le même, envoyer'**
  String get dupSendAnyway;

  /// No description provided for @dupEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon texte'**
  String get dupEdit;

  /// No description provided for @dupSendWithout.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer sans les phrases refusées'**
  String get dupSendWithout;

  /// No description provided for @dupSentenceN.
  ///
  /// In fr, this message translates to:
  /// **'Phrase {n}'**
  String dupSentenceN(int n);

  /// No description provided for @reviewDupIntro.
  ///
  /// In fr, this message translates to:
  /// **'Doublons présumés'**
  String get reviewDupIntro;

  /// No description provided for @reviewDupHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ces contributions se ressemblent beaucoup. Cochez celles à garder : les autres seront rejetées comme doublons. Les contributions gardées passeront ensuite en validation normale.'**
  String get reviewDupHelp;

  /// No description provided for @reviewDupKeep.
  ///
  /// In fr, this message translates to:
  /// **'Garder'**
  String get reviewDupKeep;

  /// No description provided for @reviewDupConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Valider ma décision'**
  String get reviewDupConfirm;

  /// No description provided for @reviewDupKeepAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes différentes : tout garder'**
  String get reviewDupKeepAll;

  /// No description provided for @reviewDupNeedOne.
  ///
  /// In fr, this message translates to:
  /// **'Gardez au moins une contribution.'**
  String get reviewDupNeedOne;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['fr', 'ses'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'fr':
      return AppLocalizationsFr();
    case 'ses':
      return AppLocalizationsSes();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
