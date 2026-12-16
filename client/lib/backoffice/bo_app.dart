import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import 'bo_core.dart';
import 'screens/content.dart';
import 'screens/dashboard.dart';
import 'screens/ops.dart';
import 'screens/quality.dart';
import 'screens/users.dart';

class _Section {
  final String label;
  final IconData icon;
  final List<String> roles; // vide = tous les rôles back-office
  final Widget Function() page;
  const _Section(this.label, this.icon, this.roles, this.page);
}

final _sections = <_Section>[
  _Section(
    'Tableau de bord',
    Icons.space_dashboard_rounded,
    const [],
    () => const DashboardPage(),
  ),
  _Section('Contributions', Icons.translate_rounded, const [
    'linguist',
    'moderator',
  ], () => const ContributionsPage()),
  _Section('Audit linguiste', Icons.gavel_rounded, const [
    'linguist',
  ], () => const AuditPage()),
  _Section('Modération', Icons.shield_rounded, const [
    'linguist',
    'moderator',
  ], () => const ModerationPage()),
  _Section('Utilisateurs', Icons.people_alt_rounded, const [
    'linguist',
    'moderator',
  ], () => const UsersPage()),
  _Section('Phrases sources', Icons.format_quote_rounded, const [
    'linguist',
    'moderator',
  ], () => const SourcesPage()),
  _Section('Phrases de contrôle', Icons.rule_rounded, const [
    'linguist',
  ], () => const ControlsPage()),
  _Section('Glossaire', Icons.menu_book_rounded, const [
    'linguist',
    'moderator',
  ], () => const GlossaryPage()),
  _Section(
    'Campagnes',
    Icons.campaign_rounded,
    const [],
    () => const CampaignsAdminPage(),
  ),
  _Section('Imports', Icons.upload_file_rounded, const [
    'admin',
  ], () => const ImportsPage()),
  _Section('Exports', Icons.inventory_2_rounded, const [
    'admin',
  ], () => const ExportsPage()),
  _Section(
    'Paramètres',
    Icons.tune_rounded,
    const [],
    () => const SettingsPage(),
  ),
  _Section('Journal d\'audit', Icons.receipt_long_rounded, const [
    'admin',
  ], () => const AuditLogPage()),
];

class BackofficeApp extends ConsumerWidget {
  const BackofficeApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(boSessionProvider);
    return MaterialApp(
      title: 'Gao senni firiji — back-office',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: !s.ready
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : s.user == null
            ? const LoginPage()
            : const BoShell(),
      ),
    );
  }
}

/// Authentification renforcée : mot de passe + code TOTP (SEC-03).
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _login = TextEditingController(),
      _pwd = TextEditingController(),
      _totp = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(boSessionProvider.notifier)
          .login(_login.text.trim(), _pwd.text, _totp.text.trim());
    } on ApiException catch (e) {
      setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          if (MediaQuery.of(context).size.width > 900)
            Expanded(
              child: Container(
                decoration: const BoxDecoration(gradient: kGradientRiver),
                padding: const EdgeInsets.all(56),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.water_rounded, color: Colors.white, size: 56),
                    SizedBox(height: 24),
                    Text(
                      'Gao senni firiji',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Back-office de la collecte sonray – français\nLinguistes · modération · administration',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 18,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: AutofillGroup(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Connexion équipe',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Mot de passe et code à usage unique (TOTP).',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 28),
                        TextField(
                          controller: _login,
                          autofillHints: const [AutofillHints.username],
                          decoration: const InputDecoration(
                            labelText: 'Pseudonyme ou e-mail',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _pwd,
                          obscureText: _hide,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: 'Mot de passe',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _hide
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(() => _hide = !_hide),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _totp,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: const TextStyle(
                            letterSpacing: 6,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Code TOTP',
                            prefixIcon: Icon(Icons.pin_outlined),
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Se connecter'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BoShell extends ConsumerStatefulWidget {
  const BoShell({super.key});
  @override
  ConsumerState<BoShell> createState() => _BoShellState();
}

class _BoShellState extends ConsumerState<BoShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(boSessionProvider).user!;
    final visible = _sections
        .where((s) => s.roles.isEmpty || user.any(s.roles))
        .toList();
    if (_index >= visible.length) _index = 0;
    final wide = MediaQuery.of(context).size.width > 1100;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: wide,
            minExtendedWidth: 232,
            backgroundColor: Colors.white,
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            indicatorColor: AppColors.terracotta.withValues(alpha: 0.14),
            selectedIconTheme: const IconThemeData(color: AppColors.terracotta),
            selectedLabelTextStyle: const TextStyle(
              color: AppColors.terracotta,
              fontWeight: FontWeight.w800,
            ),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: wide
                  ? const Row(
                      children: [
                        Icon(
                          Icons.water_rounded,
                          color: AppColors.terracotta,
                          size: 30,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Gao senni',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    )
                  : const Icon(
                      Icons.water_rounded,
                      color: AppColors.terracotta,
                      size: 30,
                    ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (wide) ...[
                        Text(
                          user.pseudonym,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          user.roles
                              .where((r) => r != 'contributor')
                              .map((r) => roleLabels[r] ?? r)
                              .join(', '),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      IconButton(
                        tooltip: 'Se déconnecter',
                        onPressed: () =>
                            ref.read(boSessionProvider.notifier).logout(),
                        icon: const Icon(Icons.logout),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            destinations: [
              for (final s in visible)
                NavigationRailDestination(
                  icon: Icon(s.icon),
                  label: Text(s.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
              child: KeyedSubtree(
                key: ValueKey(visible[_index].label),
                child: visible[_index].page(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
