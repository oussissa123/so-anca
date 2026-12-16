import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// UUID v7 généré côté client : rend la synchronisation idempotente (§ 7.2).
String newId() => _uuid.v7();

const _apostrophes = ['’', '‘', 'ʼ', 'ʻ', '`', '´', '′'];
const _sesVariants = {
  'ñ': 'ɲ',
  'Ñ': 'Ɲ',
  'ɳ': 'ɲ',
  'ƞ': 'ŋ',
  'Ƞ': 'Ŋ',
  'η': 'ŋ',
  'ǹ': 'ŋ',
};

/// Même normalisation que le serveur (aperçu uniquement : le serveur fait foi).
String normalizeText(String text, {String lang = 'ses'}) {
  var t = text;
  for (final a in _apostrophes) {
    t = t.replaceAll(a, "'");
  }
  if (lang == 'ses') {
    _sesVariants.forEach((k, v) => t = t.replaceAll(k, v));
  }
  t = t.replaceAll(' ', ' ').replaceAll('\t', ' ');
  t = t.replaceAll(RegExp(r' {2,}'), ' ').replaceAll(RegExp(r'\s*\n\s*'), ' ');
  return t.trim();
}

/// Découpage automatique en phrases (F-SAI-02).
List<String> splitSentences(String text) => text
    .split(RegExp(r'(?<=[.!?…])\s+|\n+'))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();

int wordCount(String text) => text
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => RegExp(r'\w', unicode: true).hasMatch(w))
    .length;

enum Blocking { empty, identical, tooLong }

enum Warning {
  outsideAlphabet,
  frenchWords,
  tooShort,
  unusualLength,
  lengthRatio,
  personalData,
}

class LiveCheck {
  final Blocking? blocking;
  final List<Warning> warnings;
  final String badChars;
  const LiveCheck(this.blocking, this.warnings, {this.badChars = ''});
  bool get ok => blocking == null;
}

final _phone = RegExp(r'(?<!\d)(?:\+|00)?\d(?:[\s.\-]?\d){7,13}(?!\d)');
final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');

/// Vérifications en direct (F-CLA-02, avertissements) et blocages à l'envoi (F-CLA-03).
LiveCheck liveCheck(
  String text, {
  required String lang,
  String? source,
  int maxChars = 300,
  String alphabet = '',
  Set<String> frenchWords = const {},
  double ratioMin = 0.4,
  double ratioMax = 2.5,
}) {
  final norm = normalizeText(text, lang: lang);
  final warnings = <Warning>[];
  var bad = '';
  if (norm.isEmpty) return const LiveCheck(Blocking.empty, []);
  if (source != null &&
      normalizeText(source, lang: lang).toLowerCase() == norm.toLowerCase()) {
    return const LiveCheck(Blocking.identical, []);
  }
  if (norm.length > maxChars) return const LiveCheck(Blocking.tooLong, []);
  if (wordCount(norm) < 2) warnings.add(Warning.tooShort);
  if (lang == 'ses') {
    if (alphabet.isNotEmpty) {
      final allowed = alphabet.split('').toSet();
      final chars = norm
          .split('')
          .where(
            (c) =>
                RegExp(r'\p{L}', unicode: true).hasMatch(c) &&
                !allowed.contains(c),
          )
          .toSet();
      if (chars.isNotEmpty) {
        bad = chars.join(' ');
        warnings.add(Warning.outsideAlphabet);
      }
    }
    final words = norm
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'''[.,;:!?…"'()«»]'''), ''));
    if (words.any(frenchWords.contains)) warnings.add(Warning.frenchWords);
  }
  if (source != null && source.isNotEmpty) {
    final ses = lang == 'ses' ? norm : source;
    final fra = lang == 'ses' ? source : norm;
    final r = ses.length / (fra.isEmpty ? 1 : fra.length);
    if (r < ratioMin || r > ratioMax) warnings.add(Warning.lengthRatio);
  } else if (norm.length > maxChars * 0.8) {
    warnings.add(Warning.unusualLength);
  }
  if (_phone.hasMatch(norm) || _email.hasMatch(norm)) {
    warnings.add(Warning.personalData);
  }
  return LiveCheck(null, warnings, badChars: bad);
}
