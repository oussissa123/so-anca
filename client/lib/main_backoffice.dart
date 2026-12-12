import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'backoffice/bo_app.dart';

/// Back-office (Flutter web) : `flutter build web -t lib/main_backoffice.dart -o build/backoffice`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  runApp(const ProviderScope(child: BackofficeApp()));
}
