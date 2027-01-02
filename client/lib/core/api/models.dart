/// Modèles légers (JSON) partagés par l'app contributeur.
class AppConfig {
  final Map<String, dynamic> raw;
  AppConfig(this.raw);

  List<String> get specialChars => List<String>.from(
    raw['special_chars'] ?? const ['ɲ', 'ŋ', 'š', 'ž', 'Ɲ', 'Ŋ', 'Š', 'Ž'],
  );
  String get alphabet => (raw['reference_alphabet'] ?? '') as String;
  Map<String, String> get legalVersions =>
      Map<String, String>.from(raw['legal_versions'] ?? const {});
  String get minAppVersion => (raw['min_app_version'] ?? '1.0.0') as String;
  String get maintenance => (raw['maintenance_message'] ?? '') as String;
  Map<String, dynamic> get limits =>
      Map<String, dynamic>.from(raw['limits'] ?? const {});
  int get maxChars => (limits['max_chars'] ?? 300) as int;
  int get dailyCap => (limits['daily_cap'] ?? 200) as int;
  double get ratioMin => ((limits['ratio_min'] ?? 0.4) as num).toDouble();
  double get ratioMax => ((limits['ratio_max'] ?? 2.5) as num).toDouble();
  int get batchSize => (raw['batch_size'] ?? 10) as int;
  int get reserveBatches => (raw['reserve_batches'] ?? 5) as int;
  List<Map<String, dynamic>> get domains => List<Map<String, dynamic>>.from(
    (raw['domains'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
  );
  List<String> get varieties => List<String>.from(
    raw['varieties'] ?? const ['gao', 'tombouctou', 'zarma', 'other'],
  );
  List<String> get genres => List<String>.from(raw['genres'] ?? const []);
  List<String> get ageRanges =>
      List<String>.from(raw['age_ranges'] ?? const []);
  List<String> get rejectReasons =>
      List<String>.from(raw['reject_reasons'] ?? const []);
  List<String> get reportReasons =>
      List<String>.from(raw['report_reasons'] ?? const []);
  Map<String, dynamic> get badges =>
      Map<String, dynamic>.from(raw['badges'] ?? const {});
  String get whatsapp =>
      ((raw['support'] ?? const {})['whatsapp'] ?? '') as String;
  Set<String> get frenchWords =>
      Set<String>.from(raw['french_words'] ?? const []);

  static AppConfig fallback() => AppConfig({
    'special_chars': ['ɲ', 'ŋ', 'š', 'ž', 'Ɲ', 'Ŋ', 'Š', 'Ž'],
    'legal_versions': {'terms': '1.0', 'license': '1.0', 'privacy': '1.0'},
    'domains': [
      {'code': 'vie_quotidienne', 'label': 'Vie quotidienne'},
      {'code': 'sante', 'label': 'Santé'},
      {'code': 'agriculture_elevage', 'label': 'Agriculture et élevage'},
      {'code': 'education', 'label': 'Éducation'},
      {'code': 'administration', 'label': 'Administration'},
      {'code': 'actualite', 'label': 'Actualité'},
    ],
    'genres': [
      'dialogue',
      'recit',
      'conte',
      'proverbe',
      'actualite_locale',
      'autre',
    ],
    'reject_reasons': [
      'bad_translation',
      'not_gao',
      'spelling',
      'french_in_ses',
      'machine_translation',
      'inappropriate',
      'personal_data',
      'other',
    ],
    'report_reasons': ['incomprehensible', 'offensive', 'erroneous', 'other'],
    'age_ranges': ['<18', '18-24', '25-34', '35-49', '50-64', '65+'],
  });
}

class Me {
  final Map<String, dynamic> raw;
  Me(this.raw);
  String get id => raw['id'] as String;
  String? get pseudonym => raw['pseudonym'] as String?;
  String? get phoneMasked => raw['phone_masked'] as String?;
  String? get email => raw['email'] as String?;
  List<String> get roles => List<String>.from(raw['roles'] ?? const []);
  String? get variety => raw['variety'] as String?;
  String? get region => raw['region'] as String?;
  String? get country => raw['country'] as String?;
  String? get phoneCountry => raw['phone_country'] as String?;
  String? get nativeLang => raw['native_lang'] as String?;
  Map<String, dynamic> get origin =>
      Map<String, dynamic>.from(raw['origin'] ?? const {});
  int? get levelFra => raw['level_fra'] as int?;
  int? get levelSes => raw['level_ses'] as int?;
  String? get ageRange => raw['age_range'] as String?;
  bool get creditOptIn => raw['credit_opt_in'] == true;
  String get uiLang => (raw['ui_lang'] ?? 'fr') as String;
  double get reliability => ((raw['reliability'] ?? 0.5) as num).toDouble();
  String get status => (raw['status'] ?? 'active') as String;
  bool get profileDone => raw['profile_done'] == true;
  bool get consentOk => raw['consent_ok'] == true;
  bool get entryTestDone => raw['entry_test_done'] == true;
  bool get isValidator => raw['is_validator'] == true;
  Map<String, dynamic> get notifyPrefs =>
      Map<String, dynamic>.from(raw['notify_prefs'] ?? const {});
}

/// Tâche de traduction ou de validation (stockée telle quelle dans la réserve hors-ligne).
class Task {
  final Map<String, dynamic> raw;
  Task(this.raw);
  String get id => raw['task_id'] as String;
  String get kind => raw['kind'] as String;
  String? get direction => raw['direction'] as String?;
  Map<String, dynamic> get source =>
      Map<String, dynamic>.from(raw['source'] ?? const {});
  String get sourceText => (source['text'] ?? '') as String;
  String get sourceLang => (source['lang'] ?? 'fra') as String;
  String get targetLang => sourceLang == 'fra' ? 'ses' : 'fra';
  String? get domain => (source['domain'] ?? raw['domain']) as String?;
  List<Map<String, dynamic>> get glossary => List<Map<String, dynamic>>.from(
    (raw['glossary'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
  );
  DateTime? get expiresAt =>
      raw['expires_at'] == null ? null : DateTime.tryParse(raw['expires_at']);
  // Validation
  String? get ses => raw['ses'] as String?;
  String? get fra => raw['fra'] as String?;
  String get targetType => (raw['target_type'] ?? 'pair') as String;
  String get originLang => (raw['origin_lang'] ?? 'fra') as String;
  List<String> get editable =>
      List<String>.from(raw['editable'] ?? const ['ses']);
  List<String> get flags => List<String>.from(raw['flags'] ?? const []);
  String? get declaredVariety => raw['declared_variety'] as String?;
  String? get shownTranslation => raw['shown_translation'] as String?;
}

class OutboxItem {
  final String id;
  final String type; // translation | text | review | report | skip
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final String status; // pending | rejected_auto | conflict
  final String? reason;
  final int attempts;
  OutboxItem({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.status = 'pending',
    this.reason,
    this.attempts = 0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'payload': payload,
    'created_at': createdAt.toIso8601String(),
    'status': status,
    'reason': reason,
    'attempts': attempts,
  };
  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
    id: j['id'],
    type: j['type'],
    payload: Map<String, dynamic>.from(j['payload']),
    createdAt: DateTime.parse(j['created_at']),
    status: j['status'] ?? 'pending',
    reason: j['reason'],
    attempts: j['attempts'] ?? 0,
  );

  String get preview {
    switch (type) {
      case 'translation':
        return (payload['text'] ?? '') as String;
      case 'text':
        final s = payload['sentences'] as List? ?? const [];
        return s.isEmpty ? '' : (s.first['ses'] ?? '') as String;
      default:
        return type;
    }
  }
}
