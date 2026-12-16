import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gao_senni/core/local/db.dart';

/// § 11.7 : la base locale doit être chiffrée (schéma SQLCipher via SQLite3MultipleCiphers).
void main() {
  test('la base locale est chiffrée et illisible sans la clé', () async {
    final dir = await Directory.systemTemp.createTemp('gsf');
    final file = File('${dir.path}/t.db');
    const key =
        '00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff';
    final db = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.select('select sqlite3mc_version()');
          raw.execute("pragma cipher = 'sqlcipher'");
          raw.execute('pragma legacy = 4');
          raw.execute("pragma key = \"x'$key'\"");
        },
      ),
    );
    await db
        .into(db.kvEntries)
        .insert(
          KvEntriesCompanion.insert(key: 'secret', value: 'ay ga koy habu'),
        );
    await db.close();

    final bytes = await file.readAsBytes();
    expect(String.fromCharCodes(bytes.take(15)), isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes).contains('ay ga koy habu'), isFalse);

    final wrong = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute("pragma cipher = 'sqlcipher'");
          raw.execute('pragma legacy = 4');
          raw.execute("pragma key = 'mauvaise-cle'");
        },
      ),
    );
    await expectLater(wrong.select(wrong.kvEntries).get(), throwsA(anything));
    await wrong.close();

    final again = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute("pragma cipher = 'sqlcipher'");
          raw.execute('pragma legacy = 4');
          raw.execute("pragma key = \"x'$key'\"");
        },
      ),
    );
    expect(
      (await again.select(again.kvEntries).getSingle()).value,
      'ay ga koy habu',
    );
    await again.close();
  });
}
