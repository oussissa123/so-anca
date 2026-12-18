import 'package:flutter_test/flutter_test.dart';
import 'package:gao_senni/core/countries.dart';
import 'package:gao_senni/features/onboarding/auth_screens.dart';

void main() {
  test('numéro validé selon le pays choisi (mêmes règles que l\'API)', () {
    expect(isValidPhoneFor('70 11 22 33', 'ML'), isTrue);
    expect(isValidPhoneFor('+223 70 11 22 33', 'ML'), isTrue);
    expect(isValidPhoneFor('7011223', 'ML'), isFalse); // trop court
    expect(isValidPhoneFor('+33 6 12 34 56 78', 'ML'), isFalse); // autre pays
    expect(isValidPhoneFor('06 12 34 56 78', 'FR'), isTrue);
    expect(isValidPhoneFor('90 12 34 56', 'NE'), isTrue);
    expect(isValidPhoneFor('70112233', null), isFalse);
    expect(isValidPhoneFor('70112233', 'XX'), isFalse);
  });

  test('liste des pays : noms français, indicatifs, codes inconnus', () {
    expect(countryName('ML'), 'Mali');
    expect(countryName('ne'), 'Niger');
    expect(dialCode('ML'), 223);
    expect(countryName('Mali'), 'Mali'); // ancienne saisie libre
    expect(isKnownCountry('BF'), isTrue);
    for (final c in kPreferredCountries) {
      expect(isKnownCountry(c), isTrue);
    }
    expect(kCountries.map((c) => c.$1).toSet().length, kCountries.length);
  });

  test('format de l\'adresse e-mail', () {
    expect(isValidEmail(' awa.maiga@exemple.org '), isTrue);
    expect(isValidEmail('awa@exemple'), isFalse);
    expect(isValidEmail('pas un email'), isFalse);
  });
}
