import 'package:flutter/foundation.dart';

/// Configuration de compilation : `--dart-define=API_BASE=https://collecte.exemple.org/api/v1`.
class Env {
  static const _apiBase = String.fromEnvironment('API_BASE', defaultValue: '');
  static const appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );

  static String get apiBase {
    var base = _apiBase;
    if (base.isEmpty) {
      if (kIsWeb) {
        // Servi derrière Caddy : même origine. En dev : --dart-define=API_BASE=http://localhost:8700/api/v1
        base = '/api/v1';
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        base = 'http://10.0.2.2:8000/api/v1'; // émulateur Android
      } else {
        base = 'http://localhost:8000/api/v1';
      }
    }
    if (base.startsWith('/')) return Uri.base.resolve(base).toString();
    return base;
  }

  /// Origine de l'API (pour les liens de téléchargement signés renvoyés en chemin relatif).
  static String get apiOrigin {
    final u = Uri.parse(apiBase);
    return '${u.scheme}://${u.authority}';
  }
}

int compareVersions(String a, String b) {
  List<int> parse(String v) => v
      .split('.')
      .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
  final pa = parse(a), pb = parse(b);
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0, y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}
