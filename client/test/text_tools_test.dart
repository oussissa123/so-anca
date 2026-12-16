import 'package:flutter_test/flutter_test.dart';
import 'package:gao_senni/core/config.dart';
import 'package:gao_senni/core/text_tools.dart';

void main() {
  test('normalisation identique au serveur', () {
    expect(normalizeText('ay  ga ’habu’ ñaa'), "ay ga 'habu' ɲaa");
    expect(normalizeText('  a \n b '), 'a b');
  });

  test('découpage en phrases', () {
    expect(splitSentences('Ay ga koy. Ni ga kaa !\nBoro go'), [
      'Ay ga koy.',
      'Ni ga kaa !',
      'Boro go',
    ]);
  });

  test('blocages à l\'envoi (F-CLA-03)', () {
    expect(liveCheck('', lang: 'ses').blocking, Blocking.empty);
    expect(
      liveCheck('Je vais.', lang: 'fra', source: 'je vais.').blocking,
      Blocking.identical,
    );
    expect(liveCheck('a ' * 200, lang: 'ses').blocking, Blocking.tooLong);
    expect(liveCheck('ay ga koy', lang: 'ses').ok, isTrue);
  });

  test('avertissements en direct (F-CLA-02)', () {
    final r = liveCheck(
      'ay ga koy le marché 70 12 34 56',
      lang: 'ses',
      alphabet: 'abcdefghijklmnopqrstuvwxyz',
      frenchWords: {'le'},
    );
    expect(
      r.warnings,
      containsAll([
        Warning.frenchWords,
        Warning.outsideAlphabet,
        Warning.personalData,
      ]),
    );
    expect(liveCheck('ay', lang: 'ses').warnings, contains(Warning.tooShort));
    expect(
      liveCheck('ay ga koy habu ni boro', lang: 'ses', source: 'Oui.').warnings,
      contains(Warning.lengthRatio),
    );
  });

  test('UUID v7 triables', () {
    final a = newId(), b = newId();
    expect(a[14], '7');
    expect(a.compareTo(b) <= 0, isTrue);
  });

  test('comparaison de versions', () {
    expect(compareVersions('1.0.0', '1.2.0'), lessThan(0));
    expect(compareVersions('2.0', '1.9.9'), greaterThan(0));
  });
}
