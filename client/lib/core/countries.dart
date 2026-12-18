import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import 'countries_data.dart';

export 'countries_data.dart' show kCountries;

/// Pays proposés en tête de liste (zone sonray et diaspora).
const kPreferredCountries = ['ML', 'NE', 'BF', 'FR'];

final Map<String, (String, String, int)> _byCode = {
  for (final c in kCountries) c.$1: c,
};

/// Nom français du pays ; une valeur inconnue (ancienne saisie libre) est renvoyée telle quelle.
String countryName(String? code) {
  if (code == null || code.isEmpty) return '';
  return _byCode[code.toUpperCase()]?.$2 ?? code;
}

int? dialCode(String? code) => code == null ? null : _byCode[code]?.$3;

bool isKnownCountry(String? code) =>
    code != null && _byCode.containsKey(code.toUpperCase());

/// Le numéro doit être valide pour le pays choisi (même règle que l'API : libphonenumber).
bool isValidPhoneFor(String raw, String? country) {
  if (country == null || raw.trim().isEmpty) return false;
  final iso = IsoCode.values.asNameMap()[country.toUpperCase()];
  if (iso == null) return false;
  try {
    final p = PhoneNumber.parse(raw, callerCountry: iso);
    return p.isoCode == iso && p.isValid();
  } catch (_) {
    return false;
  }
}
