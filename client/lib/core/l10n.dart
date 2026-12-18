import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

/// Choix de la langue d'interface proposé à l'utilisateur.
///
/// Le sonray (`ses`) reste câblé (ARB, délégués, préférence `ui_lang`) mais
/// ses traductions sont incomplètes : tant que ce drapeau est faux, l'interface
/// est forcée en français et les sélecteurs de langue sont masqués.
const kLanguageChoiceEnabled = false;

extension L10nX on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);
}

/// Le sonray (« ses ») n'a pas de traductions Material/Cupertino : on retombe sur le français.
class FallbackMaterialDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ses';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('fr'));
  @override
  bool shouldReload(covariant LocalizationsDelegate old) => false;
}

class FallbackCupertinoDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ses';
  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('fr'));
  @override
  bool shouldReload(covariant LocalizationsDelegate old) => false;
}

class FallbackWidgetsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const FallbackWidgetsDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ses';
  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      GlobalWidgetsLocalizations.delegate.load(const Locale('fr'));
  @override
  bool shouldReload(covariant LocalizationsDelegate old) => false;
}

const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  FallbackMaterialDelegate(),
  FallbackCupertinoDelegate(),
  FallbackWidgetsDelegate(),
  GlobalMaterialLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

/// Libellés dynamiques (codes serveur → textes ARB).
extension Labels on AppLocalizations {
  String domain(String? code) => switch (code) {
    'vie_quotidienne' => domain_vie_quotidienne,
    'sante' => domain_sante,
    'agriculture_elevage' => domain_agriculture_elevage,
    'education' => domain_education,
    'administration' => domain_administration,
    'actualite' => domain_actualite,
    _ => allDomains,
  };

  String nativeLang(String code) => switch (code) {
    'ses' => nativeLang_ses,
    'khq' => nativeLang_khq,
    'dje' => nativeLang_dje,
    'bam' => nativeLang_bam,
    'ffm' => nativeLang_ffm,
    'taq' => nativeLang_taq,
    'ara' => nativeLang_ara,
    'fra' => nativeLang_fra,
    _ => code,
  };

  String variety(String? code) => switch (code) {
    'gao' => variety_gao,
    'tombouctou' => variety_tombouctou,
    'zarma' => variety_zarma,
    _ => variety_other,
  };

  String genre(String code) => switch (code) {
    'dialogue' => genre_dialogue,
    'recit' => genre_recit,
    'conte' => genre_conte,
    'proverbe' => genre_proverbe,
    'actualite_locale' => genre_actualite_locale,
    _ => genre_autre,
  };

  String reason(String? code) {
    final c = (code ?? 'other').replaceFirst('fra_', '');
    return switch (c) {
      'bad_translation' => reason_bad_translation,
      'not_gao' => reason_not_gao,
      'spelling' => reason_spelling,
      'french_in_ses' => reason_french_in_ses,
      'machine_translation' => reason_machine_translation,
      'inappropriate' => reason_inappropriate,
      'personal_data' => reason_personal_data,
      'duplicate' => reason_duplicate,
      'empty' => reason_empty,
      'too_short' => reason_too_short,
      'too_long' => reason_too_long,
      'identical_to_source' => reason_identical_to_source,
      'daily_cap' => reason_daily_cap,
      _ => reason_other,
    };
  }

  String report(String code) => switch (code) {
    'incomprehensible' => report_incomprehensible,
    'offensive' => report_offensive,
    'erroneous' => report_erroneous,
    _ => report_other,
  };

  String status(String code) => switch (code) {
    'submitted' => status_submitted,
    'in_review' => status_in_review,
    'validated' => status_validated,
    'rejected' => status_rejected,
    'arbitration' => status_arbitration,
    'auto_rejected' => status_auto_rejected,
    'exported' => status_exported,
    'canceled' => status_canceled,
    'pending' => status_pending,
    'rejected_auto' => status_auto_rejected,
    _ => status_conflict,
  };

  String flag(String code) => switch (code) {
    'length_ratio' => flag_length_ratio,
    'personal_data' => flag_personal_data,
    'mt_suspected' => flag_mt_suspected,
    _ => code,
  };

  String role(String code) => switch (code) {
    'validator' => roleValidator,
    'linguist' => roleLinguist,
    'moderator' => roleModerator,
    'admin' => roleAdmin,
    _ => roleContributor,
  };

  String notif(String code) => switch (code) {
    'validated' => notif_validated,
    'rejected' => notif_rejected,
    'badge' => notif_badge,
    'campaign' => notif_campaign,
    _ => notif_goal,
  };
}

String formatDate(BuildContext context, DateTime d, {bool withTime = false}) {
  final loc = Localizations.localeOf(context).languageCode == 'ses'
      ? 'fr'
      : Localizations.localeOf(context).languageCode;
  final local = d.toLocal();
  return withTime
      ? DateFormat.yMMMd(loc).add_Hm().format(local)
      : DateFormat.yMMMd(loc).format(local);
}

String relativeTime(BuildContext context, DateTime d) {
  final diff = DateTime.now().difference(d.toLocal());
  if (diff.inMinutes < 1) return "à l'instant";
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
  return formatDate(context, d, withTime: true);
}
