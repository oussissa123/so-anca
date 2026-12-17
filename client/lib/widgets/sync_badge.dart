import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

/// Indicateur visible : éléments en attente et dernière synchronisation (F-OFF-03).
class SyncBadge extends ConsumerWidget {
  final bool light;
  const SyncBadge({super.key, this.light = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(syncProvider);
    final l = context.l;
    final (icon, label, color) = s.syncing
        ? (Icons.sync, l.syncing, AppColors.fleuve)
        : !s.online
        ? (
            Icons.cloud_off,
            s.pending > 0 ? '${s.pending} · ${l.syncOffline}' : l.syncOffline,
            AppColors.muted,
          )
        : s.blockedByWifi && s.pending > 0
        ? (
            Icons.wifi_off,
            '${s.pending} · ${l.syncWifiOnly}',
            AppColors.warning,
          )
        : s.pending > 0
        ? (Icons.cloud_upload_outlined, '${s.pending}', AppColors.warning)
        : (Icons.cloud_done_outlined, '', AppColors.success);
    final fg = light ? Colors.white : color;
    return Tooltip(
      message: l.syncPending(s.pending),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showSyncSheet(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: light
                ? Colors.white.withValues(alpha: 0.18)
                : color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              s.syncing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    )
                  : Icon(icon, size: 18, color: fg),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

void showSyncSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _SyncSheet(),
  );
}

class _SyncSheet extends ConsumerWidget {
  const _SyncSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(syncProvider);
    final l = context.l;
    final store = ref.read(storeProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.syncTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _row(Icons.cloud_upload_outlined, l.syncPending(s.pending)),
            _row(
              Icons.history,
              s.lastSync == null
                  ? l.syncNever
                  : l.syncLast(relativeTime(context, s.lastSync!)),
            ),
            if (store.supportsOffline)
              _row(
                Icons.download_done_outlined,
                l.syncReserve(s.reserve + s.reviewReserve),
              ),
            if (!s.online)
              _row(Icons.cloud_off, l.syncOffline, color: AppColors.muted),
            if (s.blockedByWifi)
              _row(Icons.wifi_off, l.syncWifiOnly, color: AppColors.warning),
            if (s.failures.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l.syncFailures,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final f in s.failures)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.error_outline,
                          color: AppColors.danger,
                        ),
                        title: Text(
                          f.preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(l.reason(f.reason)),
                        trailing: TextButton(
                          onPressed: () => ref
                              .read(syncProvider.notifier)
                              .dismissFailure(f.id),
                          child: Text(l.syncDismiss),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: s.syncing
                  ? null
                  : () async {
                      final r = await ref
                          .read(syncProvider.notifier)
                          .syncNow(force: true);
                      if (context.mounted && r != null) {
                        r.networkError
                            ? showSnack(
                                context,
                                l.errorNetwork,
                                icon: Icons.cloud_off,
                              )
                            : showSnack(context, l.syncDone(r.accepted));
                      }
                    },
              icon: const Icon(Icons.sync),
              label: Text(s.syncing ? l.syncing : l.syncNow),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text, {Color color = AppColors.ink}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: TextStyle(color: color, fontSize: 15)),
            ),
          ],
        ),
      );
}
