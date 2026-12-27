import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../../core/countries.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

Future<void> openSignedDownload(
  BuildContext context,
  WidgetRef ref,
  String kind,
) async {
  try {
    final res = await ref.read(apiProvider).post('/me/downloads', null, {
      'kind': kind,
    });
    final url = Uri.parse('${Env.apiOrigin}${res['url']}');
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } on ApiException catch (e) {
    if (context.mounted) {
      showSnack(
        context,
        e.detail,
        icon: Icons.error_outline,
        color: AppColors.danger,
      );
    }
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final pending = ref.read(syncProvider).pending;
    var purge = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(l.logoutTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CheckboxListTile(
                value: purge,
                onChanged: (v) => set(() => purge = v ?? false),
                title: Text(l.logoutPurge),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (purge && pending > 0)
                Text(
                  l.logoutPendingWarning(pending),
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.profileMenuLogout),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await ref.read(syncProvider.notifier).syncNow();
      await ref.read(sessionProvider.notifier).logout(purge: purge);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final me = ref.watch(sessionProvider).me;
    if (me == null) return const SizedBox();
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.edit_outlined,
        l.profileMenuEdit,
        () => context.push('/profile/edit'),
      ),
      (
        Icons.notifications_none_rounded,
        l.profileMenuNotifications,
        () => context.push('/notifications'),
      ),
      (
        Icons.history_rounded,
        l.profileMenuHistory,
        () => context.push('/history'),
      ),
      (
        Icons.military_tech_outlined,
        l.profileMenuBadges,
        () => context.push('/badges'),
      ),
      (
        Icons.campaign_outlined,
        l.profileMenuCampaigns,
        () => context.push('/campaigns'),
      ),
      (
        Icons.picture_as_pdf_outlined,
        l.profileMenuAttestation,
        () => openSignedDownload(context, ref, 'attestation'),
      ),
    ];
    final items2 = <(IconData, String, VoidCallback)>[
      (
        Icons.menu_book_outlined,
        l.profileMenuGuide,
        () => context.push('/guide'),
      ),
      (Icons.quiz_outlined, l.profileMenuFaq, () => context.push('/legal/faq')),
      (
        Icons.gavel_outlined,
        l.profileMenuLegal,
        () => context.push('/legal/terms'),
      ),
      (
        Icons.support_agent_outlined,
        l.profileMenuSupport,
        () => context.push('/support'),
      ),
      (
        Icons.settings_outlined,
        l.profileMenuSettings,
        () => context.push('/settings'),
      ),
      (Icons.shield_outlined, l.profileMenuData, () => context.push('/data')),
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            GradientHeader(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white,
                    child: Text(
                      (me.pseudonym ?? '?').substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: AppColors.banco,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me.pseudonym ?? '',
                          style: const TextStyle(
                            fontFamily: AppFonts.display,
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          [
                            me.region,
                            me.country == null ? null : countryName(me.country),
                          ].whereType<String>().join(' · '),
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final r in me.roles)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  l.role(r),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  RingGauge(
                    value: me.reliability,
                    size: 60,
                    stroke: 6,
                    color: Colors.white,
                    center: Text(
                      '${(me.reliability * 100).round()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _menu(items),
            const SizedBox(height: 12),
            _menu(items2),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: Text(
                  l.profileMenuLogout,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => _logout(context, ref),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                l.settingsVersion(Env.appVersion),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu(List<(IconData, String, VoidCallback)> items) => Card(
    child: Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          ListTile(
            leading: Icon(items[i].$1, color: AppColors.fleuveDeep),
            title: Text(items[i].$2),
            trailing: const Icon(Icons.chevron_right),
            onTap: items[i].$3,
          ),
          if (i < items.length - 1) const Divider(height: 1, indent: 56),
        ],
      ],
    ),
  );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final locale = ref.watch(localeProvider);
    final sync = ref.watch(syncProvider);
    final me = ref.watch(sessionProvider).me;
    final prefs = me?.notifyPrefs ?? {};
    final store = ref.read(storeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (kLanguageChoiceEnabled) ...[
            SectionTitle(l.settingsLanguage),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'fr', label: Text('Français')),
                ButtonSegment(value: 'ses', label: Text('Soŋay senni')),
              ],
              selected: {locale.languageCode},
              onSelectionChanged: (s) =>
                  ref.read(localeProvider.notifier).set(s.first),
            ),
          ],
          if (store.supportsOffline) ...[
            SectionTitle(l.syncTitle),
            Card(
              child: SwitchListTile(
                value: sync.wifiOnly,
                onChanged: (v) =>
                    ref.read(syncProvider.notifier).setWifiOnly(v),
                title: Text(l.settingsWifiOnly),
                subtitle: Text(l.settingsWifiOnlyDesc),
                secondary: const Icon(Icons.wifi),
              ),
            ),
          ],
          SectionTitle(l.settingsNotifications),
          Card(
            child: Column(
              children: [
                for (final k in [
                  'validated',
                  'rejected',
                  'badge',
                  'campaign',
                  'goal',
                ])
                  SwitchListTile(
                    value: prefs[k] != false,
                    title: Text(l.notif(k)),
                    onChanged: (v) async {
                      final raw = await ref.read(apiProvider).patch('/me', {
                        'notify_prefs': {
                          ...prefs.map((a, b) => MapEntry(a, b == true)),
                          k: v,
                        },
                      });
                      ref
                          .read(sessionProvider.notifier)
                          .setMe(Map<String, dynamic>.from(raw));
                    },
                  ),
              ],
            ),
          ),
          if (store.supportsOffline) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              onPressed: () async {
                if (await confirmDialog(
                  context,
                  l.settingsPurge,
                  l.logoutPendingWarning(sync.pending),
                  danger: true,
                )) {
                  await store.wipe();
                  await ref.read(syncProvider.notifier).refreshCounts();
                }
              },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: Text(l.settingsPurge),
            ),
          ],
        ],
      ),
    );
  }
}

/// Droits des personnes : export, consentements, retrait, suppression (SEC-08, F-INS-06).
class DataScreen extends ConsumerWidget {
  const DataScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.dataTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.download_rounded,
                color: AppColors.fleuveDeep,
              ),
              title: Text(l.dataExport),
              subtitle: Text(l.dataExportDesc),
              onTap: () => openSignedDownload(context, ref, 'export'),
            ),
          ),
          SectionTitle(l.dataConsents),
          FutureBuilder(
            future: ref.read(apiProvider).get('/me/consents'),
            builder: (context, snap) {
              final list = (snap.data as List?) ?? const [];
              return Card(
                child: Column(
                  children: [
                    for (final c in list)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          c['revoked_at'] == null
                              ? Icons.check_circle
                              : Icons.remove_circle_outline,
                          color: c['revoked_at'] == null
                              ? AppColors.success
                              : AppColors.muted,
                        ),
                        title: Text(
                          '${c['doc_type']} · v${c['doc_version']} (${c['lang']})',
                        ),
                        subtitle: Text(
                          formatDate(
                            context,
                            DateTime.parse(c['accepted_at']),
                            withTime: true,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.undo_rounded, color: AppColors.warning),
              title: Text(l.dataRevoke),
              subtitle: Text(l.dataRevokeDesc),
              onTap: () async {
                if (await confirmDialog(
                  context,
                  l.dataRevoke,
                  '${l.dataRevokeDesc}\n\n${l.dataDeleteDesc}',
                  danger: true,
                )) {
                  if (!context.mounted) return;
                  await _deleteAccount(context, ref, viaConsent: true);
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.delete_forever_rounded,
                color: AppColors.danger,
              ),
              title: Text(
                l.dataDelete,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(l.dataDeleteDesc),
              onTap: () async {
                if (await confirmDialog(
                  context,
                  l.dataDelete,
                  l.dataDeleteConfirm,
                  confirm: l.dataDelete,
                  danger: true,
                )) {
                  if (!context.mounted) return;
                  await _deleteAccount(context, ref);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Suppression du compte (app et site web) : message de confirmation ou d'erreur.
Future<void> _deleteAccount(
  BuildContext context,
  WidgetRef ref, {
  bool viaConsent = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l;
  try {
    await ref
        .read(sessionProvider.notifier)
        .deleteAccount(viaConsent: viaConsent);
    messenger.showSnackBar(SnackBar(content: Text(l.dataDeleted)));
  } on ApiException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(e.detail), backgroundColor: AppColors.danger),
    );
  }
}

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});
  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _msg = TextEditingController();
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final wa = ref.watch(configProvider).whatsapp;
    return Scaffold(
      appBar: AppBar(title: Text(l.supportTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (wa.isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.whatsapp,
              ),
              onPressed: () => launchUrl(
                Uri.parse(wa),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.chat_rounded),
              label: Text(l.supportWhatsapp),
            ),
          SectionTitle(l.supportForm),
          TextField(
            controller: _msg,
            maxLines: 6,
            decoration: InputDecoration(hintText: l.supportMessage),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    if (_msg.text.trim().isEmpty) return;
                    setState(() => _busy = true);
                    try {
                      await ref.read(apiProvider).post('/support', {
                        'message': _msg.text.trim(),
                      });
                      _msg.clear();
                      if (context.mounted) {
                        showSnack(
                          context,
                          l.supportSent,
                          color: AppColors.success,
                        );
                      }
                    } on ApiException catch (e) {
                      if (context.mounted) {
                        showSnack(
                          context,
                          e.detail,
                          icon: Icons.error_outline,
                          color: AppColors.danger,
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            icon: const Icon(Icons.send),
            label: Text(l.send),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => context.push('/legal/faq'),
            icon: const Icon(Icons.quiz_outlined),
            label: Text(l.profileMenuFaq),
          ),
        ],
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final data = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notificationsTitle),
        actions: [
          IconButton(
            tooltip: l.notificationsMarkRead,
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              await ref.read(apiProvider).post('/me/notifications/read');
              ref.invalidate(notificationsProvider);
            },
          ),
        ],
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (d) {
          final items = List<Map<String, dynamic>>.from(
            (d['items'] as List).map((e) => Map<String, dynamic>.from(e)),
          );
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.notifications_none_rounded,
              title: l.notificationsEmpty,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final n = items[i];
              final (icon, color) = switch (n['kind']) {
                'validated' => (Icons.check_circle, AppColors.success),
                'rejected' => (Icons.cancel, AppColors.danger),
                'badge' => (Icons.military_tech, AppColors.mil),
                'campaign' || 'goal' => (Icons.campaign, AppColors.fleuve),
                _ => (Icons.notifications, AppColors.fleuveDeep),
              };
              return FadeSlideIn(
                index: i,
                child: Card(
                  color: n['read'] == true
                      ? null
                      : AppColors.banco.withValues(alpha: 0.05),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.12),
                      child: Icon(icon, color: color),
                    ),
                    title: Text(
                      n['title'],
                      style: TextStyle(
                        fontWeight: n['read'] == true
                            ? FontWeight.w600
                            : FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      '${n['body']}\n${relativeTime(context, DateTime.parse(n['created_at']))}',
                    ),
                    isThreeLine: true,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
