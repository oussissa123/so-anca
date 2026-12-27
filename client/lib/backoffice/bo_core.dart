import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/api/api_client.dart';
import '../core/api/token_store.dart';
import '../core/theme.dart';

final boTokensProvider = Provider<TokenStore>(
  (ref) => TokenStore(prefix: 'gsf.bo'),
);
final boApiProvider = Provider<ApiClient>((ref) {
  final api = ApiClient(ref.watch(boTokensProvider), scope: 'backoffice');
  api.onSessionExpired = () => ref.read(boSessionProvider.notifier).logout();
  return api;
});

class BoUser {
  final String id;
  final String pseudonym;
  final List<String> roles;
  BoUser(this.id, this.pseudonym, this.roles);
  bool has(String role) => roles.contains('admin') || roles.contains(role);
  bool any(List<String> r) => roles.contains('admin') || r.any(roles.contains);
}

class BoSession {
  final bool ready;
  final BoUser? user;
  const BoSession(this.ready, [this.user]);
}

class BoSessionController extends Notifier<BoSession> {
  @override
  BoSession build() {
    _restore();
    return const BoSession(false);
  }

  /// Session relue localement : l'interface s'affiche aussitôt avec le compte mémorisé, puis le compte est
  /// vérifié auprès du serveur en arrière-plan (sans écran d'attente).
  Future<void> _restore() async {
    final tokens = ref.read(boTokensProvider);
    if (!await tokens.hasSession()) {
      state = const BoSession(true);
      return;
    }
    BoUser? cached;
    try {
      final raw = await tokens.readValue('user');
      if (raw != null && raw.isNotEmpty) cached = _userFrom(jsonDecode(raw));
    } catch (_) {}
    if (cached != null) state = BoSession(true, cached);
    try {
      final me = Map<String, dynamic>.from(
        await ref.read(boApiProvider).get('/admin/me'),
      );
      await _remember(me);
      state = BoSession(true, _userFrom(me));
    } on ApiException catch (e) {
      // Réseau ou serveur indisponible : on garde le compte mémorisé ; refus du serveur : déconnexion
      if (cached != null && e.status != 401 && e.status != 403) return;
      await _forget();
      state = const BoSession(true);
    } catch (_) {
      await _forget();
      state = const BoSession(true);
    }
  }

  BoUser _userFrom(dynamic u) =>
      BoUser(u['id'], u['pseudonym'], List<String>.from(u['roles']));

  Future<void> _remember(Map<String, dynamic> u) => ref
      .read(boTokensProvider)
      .writeValue(
        'user',
        jsonEncode({
          'id': u['id'],
          'pseudonym': u['pseudonym'],
          'roles': u['roles'],
        }),
      );

  Future<void> _forget() async {
    final tokens = ref.read(boTokensProvider);
    await tokens.clear();
    try {
      await tokens.writeValue('user', '');
    } catch (_) {}
  }

  Future<void> login(String login, String password, String totp) async {
    final res = await ref.read(boApiProvider).postPublic('/admin/auth/login', {
      'login': login,
      'password': password,
      'totp': totp,
    });
    await ref
        .read(boTokensProvider)
        .save(res['access_token'], res['refresh_token']);
    final u = Map<String, dynamic>.from(res['user']);
    await _remember(u);
    state = BoSession(true, _userFrom(u));
  }

  Future<void> logout() async {
    final rt = await ref.read(boTokensProvider).refresh();
    if (rt != null) {
      try {
        await ref.read(boApiProvider).postPublic('/auth/logout', {
          'refresh_token': rt,
        });
      } catch (_) {}
    }
    await _forget();
    state = const BoSession(true);
  }
}

final boSessionProvider = NotifierProvider<BoSessionController, BoSession>(
  BoSessionController.new,
);

// --- Libellés --------------------------------------------------------------------------------

const domainLabels = {
  'vie_quotidienne': 'Vie quotidienne',
  'sante': 'Santé',
  'agriculture_elevage': 'Agriculture et élevage',
  'education': 'Éducation',
  'administration': 'Administration',
  'actualite': 'Actualité',
};
const statusLabels = {
  'submitted': 'Envoyée',
  'in_review': 'En validation',
  'validated': 'Validée',
  'rejected': 'Rejetée',
  'arbitration': 'En arbitrage',
  'auto_rejected': 'Écartée auto',
  'exported': 'Exportée',
  'canceled': 'Annulée',
};
const reasonLabels = {
  'bad_translation': 'Mauvaise traduction',
  'not_gao': 'Hors parler de Gao',
  'spelling': 'Orthographe non conforme',
  'french_in_ses': 'Français dans le champ sonray',
  'machine_translation': 'Traduction automatique suspectée',
  'inappropriate': 'Contenu inapproprié',
  'personal_data': 'Données personnelles',
  'other': 'Autre',
  'duplicate': 'Doublon',
  'too_short': 'Trop court',
  'too_long': 'Trop long',
  'empty': 'Vide',
  'identical_to_source': 'Identique à la source',
};
const roleLabels = {
  'contributor': 'Contributeur',
  'validator': 'Validateur',
  'linguist': 'Linguiste',
  'moderator': 'Modérateur',
  'admin': 'Administrateur',
};
const varietyLabels = {
  'gao': 'Gao',
  'tombouctou': 'Tombouctou',
  'zarma': 'Zarma',
  'other': 'Autre',
};

String fmtDate(String? iso, {bool time = true}) {
  if (iso == null) return '—';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso;
  return time
      ? DateFormat('dd/MM/yyyy HH:mm').format(d)
      : DateFormat('dd/MM/yyyy').format(d);
}

String fmtNum(num? n) =>
    n == null ? '—' : NumberFormat.decimalPattern('fr').format(n);
String fmtPct(num? n, {int digits = 1}) =>
    n == null ? '—' : '${(n * 100).toStringAsFixed(digits)} %';

Color statusColor(String s) => switch (s) {
  'validated' || 'exported' => AppColors.success,
  'rejected' || 'auto_rejected' || 'canceled' => AppColors.danger,
  'arbitration' => AppColors.fleuveDeep,
  _ => AppColors.warning,
};

// --- Composants ------------------------------------------------------------------------------

class BoPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool scroll;
  const BoPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.child,
    this.scroll = true,
  });

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      subtitle!,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
              ],
            ),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
    if (!scroll) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
              child: child,
            ),
          ),
        ],
      );
    }
    return ListView(
      children: [
        header,
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
          child: child,
        ),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(
    this.text, {
    super.key,
    this.color = AppColors.fleuveDeep,
    this.icon,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) =>
      Pill(statusLabels[status] ?? status, color: statusColor(status));
}

class KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final IconData icon;
  final Color color;
  final double? progress;
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    required this.icon,
    this.color = AppColors.banco,
    this.progress,
  });
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontFamily: AppFonts.display,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress!.clamp(0, 1)),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.12),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class BoCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final List<Widget> actions;
  final EdgeInsets padding;
  const BoCard({
    super.key,
    this.title,
    required this.child,
    this.actions = const [],
    this.padding = const EdgeInsets.all(18),
  });
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          child,
        ],
      ),
    ),
  );
}

/// Tableau de données avec en-tête collant et défilement horizontal.
class BoTable extends StatelessWidget {
  final List<String> columns;
  final List<List<Widget>> rows;
  final void Function(int)? onTap;
  final String empty;
  const BoTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.empty = 'Aucun élément.',
  });
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(empty, style: const TextStyle(color: AppColors.muted)),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: DataTable(
            showCheckboxColumn: false,
            headingRowColor: WidgetStatePropertyAll(
              AppColors.sableDark.withValues(alpha: 0.6),
            ),
            headingTextStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
            dataRowMinHeight: 48,
            dataRowMaxHeight: 72,
            columns: [for (final col in columns) DataColumn(label: Text(col))],
            rows: [
              for (var i = 0; i < rows.length; i++)
                DataRow(
                  onSelectChanged: onTap == null ? null : (_) => onTap!(i),
                  cells: [for (final cell in rows[i]) DataCell(cell)],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AsyncView<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T) builder;
  final VoidCallback? onRetry;
  const AsyncView(this.value, this.builder, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => value.when(
    data: builder,
    loading: () => const Padding(
      padding: EdgeInsets.all(48),
      child: Center(child: CircularProgressIndicator()),
    ),
    error: (e, _) => Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 40),
          const SizedBox(height: 8),
          Text(e.toString(), textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    ),
  );
}

void boSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.danger : AppColors.ink,
      behavior: SnackBarBehavior.floating,
      width: 480,
    ),
  );
}

Future<T?> boGuard<T>(
  BuildContext context,
  Future<T> Function() action, {
  String? success,
}) async {
  try {
    final r = await action();
    if (success != null && context.mounted) boSnack(context, success);
    return r;
  } on ApiException catch (e) {
    if (context.mounted) boSnack(context, e.detail, error: true);
    return null;
  }
}

Future<bool> boConfirm(
  BuildContext context,
  String title,
  String body, {
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    ) ==
    true;

class SearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onSubmitted;
  const SearchField({
    super.key,
    this.hint = 'Rechercher…',
    required this.onSubmitted,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 280,
    child: TextField(
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
      onSubmitted: onSubmitted,
    ),
  );
}

class DropFilter<T> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  const DropFilter({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => DropdownMenu<T?>(
    label: Text(label),
    initialSelection: value,
    width: 210,
    inputDecorationTheme: const InputDecorationTheme(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    dropdownMenuEntries: [
      const DropdownMenuEntry(value: null, label: 'Tous'),
      for (final e in options.entries)
        DropdownMenuEntry(value: e.key, label: e.value),
    ],
    onSelected: onChanged,
  );
}
