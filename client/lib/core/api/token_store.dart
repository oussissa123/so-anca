import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Jetons dans le stockage sécurisé du téléphone (Keychain / Keystore) — SEC-02.
class TokenStore {
  final String prefix;
  final FlutterSecureStorage _s;
  String? _access;
  String? _refresh;
  bool _loaded = false;

  TokenStore({this.prefix = 'gsf'}) : _s = const FlutterSecureStorage();

  Future<void> _load() async {
    if (_loaded) return;
    try {
      _access = await _s.read(key: '$prefix.access');
      _refresh = await _s.read(key: '$prefix.refresh');
    } catch (_) {}
    _loaded = true;
  }

  Future<String?> access() async {
    await _load();
    return _access;
  }

  Future<String?> refresh() async {
    await _load();
    return _refresh;
  }

  Future<bool> hasSession() async => (await refresh()) != null;

  Future<void> save(String access, String refresh) async {
    _access = access;
    _refresh = refresh;
    _loaded = true;
    await _s.write(key: '$prefix.access', value: access);
    await _s.write(key: '$prefix.refresh', value: refresh);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _loaded = true;
    await _s.delete(key: '$prefix.access');
    await _s.delete(key: '$prefix.refresh');
  }

  Future<String?> readValue(String key) => _s.read(key: '$prefix.$key');
  Future<void> writeValue(String key, String value) =>
      _s.write(key: '$prefix.$key', value: value);
}
