import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/sync_badge.dart';
import '../campaigns/campaigns_screen.dart';

/// Coquille principale : barre de navigation basse (accueil, contribuer, classement, profil).
class MainShell extends ConsumerWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final cfg = ref.watch(configProvider);
    return Scaffold(
      body: Column(
        children: [
          if (cfg.maintenance.isNotEmpty)
            MaterialBanner(
              content: Text(l.maintenance(cfg.maintenance)),
              leading: const Icon(Icons.construction, color: AppColors.warning),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.edit_note_outlined),
            selectedIcon: const Icon(Icons.edit_note_rounded),
            label: l.navContribute,
          ),
          NavigationDestination(
            icon: const Icon(Icons.emoji_events_outlined),
            selectedIcon: const Icon(Icons.emoji_events_rounded),
            label: l.navRanking,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person_rounded),
            label: l.navProfile,
          ),
        ],
      ),
    );
  }
}

/// Tableau de bord personnel (F-MOT-01).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final me = ref.watch(sessionProvider).me;
    final stats = ref.watch(statsProvider);
    final cfg = ref.watch(configProvider);
    final notif = ref.watch(notificationsProvider).value;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(statsProvider);
          ref.invalidate(notificationsProvider);
          await ref.read(syncProvider.notifier).syncNow();
          await ref.read(sessionProvider.notifier).refreshMe();
        },
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: SonrayLogo(size: 40),
              ),
              GradientHeader(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.homeHello(me?.pseudonym ?? ''),
                            style: AppTheme.display(24, color: Colors.white),
                          ),
                        ),
                        const SyncBadge(light: true),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: () => context.push('/notifications'),
                          icon: Badge(
                            isLabelVisible: (notif?['unread'] ?? 0) > 0,
                            label: Text('${notif?['unread'] ?? ''}'),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    stats.when(
                      data: (s) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.homeStreak(s['streak'] ?? 0),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.homeToday(
                                        s['today'] ?? 0,
                                        cfg.dailyCap,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    AnimatedProgressBar(
                                      value: (s['today'] ?? 0) / cfg.dailyCap,
                                      color: Colors.white,
                                      height: 8,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              RingGauge(
                                value: ((s['reliability'] ?? 0) as num)
                                    .toDouble(),
                                size: 64,
                                stroke: 6,
                                color: Colors.white,
                                center: Text(
                                  '${(((s['reliability'] ?? 0) as num) * 100).round()}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              l.statReliability,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      loading: () => const SizedBox(
                        height: 80,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
                      error: (_, _) => const SizedBox(height: 20),
                    ),
                  ],
                ),
              ),
              SectionTitle(l.homeActions),
              _ActionCard(
                icon: Icons.translate_rounded,
                title: l.actionTranslate,
                subtitle: l.actionTranslateDesc,
                gradient: kGradientBanco,
                onTap: () => context.push('/translate'),
                index: 0,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.auto_stories_rounded,
                      title: l.actionWrite,
                      subtitle: l.actionWriteDesc,
                      color: AppColors.fleuveDeep,
                      onTap: () => context.push('/write'),
                      compact: true,
                      index: 1,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionCard(
                      icon: me?.isValidator == true
                          ? Icons.fact_check_rounded
                          : Icons.lock_outline_rounded,
                      title: l.actionReview,
                      subtitle: me?.isValidator == true
                          ? l.actionReviewDesc
                          : l.actionReviewLocked,
                      color: me?.isValidator == true
                          ? AppColors.success
                          : AppColors.muted,
                      onTap: () => context.push('/review'),
                      compact: true,
                      index: 2,
                    ),
                  ),
                ],
              ),
              ...stats.when(
                data: (s) => _statsSection(context, s),
                loading: () => [
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (e, _) => [
                  ErrorView(
                    error: e,
                    onRetry: () => ref.invalidate(statsProvider),
                  ),
                ],
              ),
              const CampaignStrip(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _statsSection(BuildContext context, Map<String, dynamic> s) {
    final l = context.l;
    final reasons = Map<String, dynamic>.from(
      s['rejected_reasons'] ?? const {},
    );
    final last7 = List<Map<String, dynamic>>.from(
      (s['last7'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
    );
    final share = ((s['corpus_share'] ?? 0) as num) * 100;
    return [
      SectionTitle(
        l.statSent,
        trailing: TextButton(
          onPressed: () => context.push('/history'),
          child: Text(l.homeSeeHistory),
        ),
      ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.55,
        children: [
          StatTile(
            label: l.statValidated,
            value: s['validated'] ?? 0,
            icon: Icons.check_circle_rounded,
            color: AppColors.success,
            onTap: () => context.push('/history?status=validated'),
          ),
          StatTile(
            label: l.statPending,
            value: s['pending'] ?? 0,
            icon: Icons.hourglass_top_rounded,
            color: AppColors.warning,
            onTap: () => context.push('/history?status=pending'),
          ),
          StatTile(
            label: l.statRejected,
            value: s['rejected'] ?? 0,
            icon: Icons.cancel_rounded,
            color: AppColors.danger,
            onTap: () => context.push('/history?status=rejected'),
          ),
          StatTile(
            label: l.statReviews,
            value: s['reviews'] ?? 0,
            icon: Icons.fact_check_rounded,
            color: AppColors.fleuveDeep,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.statShare, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                l.statShareValue(
                  share < 0.01 && share > 0
                      ? '< 0,01'
                      : share.toStringAsFixed(2),
                  s['corpus_total'] ?? 0,
                ),
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 18),
              Text(l.homeLast7, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 12),
              SizedBox(height: 120, child: _WeekChart(last7)),
            ],
          ),
        ),
      ),
      if (reasons.isNotEmpty) ...[
        SectionTitle(l.homeRejectedReasons),
        Card(
          child: Column(
            children: [
              for (final e in reasons.entries)
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.info_outline,
                    color: AppColors.danger,
                  ),
                  title: Text(l.reason(e.key)),
                  trailing: Text(
                    '${e.value}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _WeekChart extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const _WeekChart(this.days);
  @override
  Widget build(BuildContext context) {
    final maxY = days
        .fold<num>(0, (m, d) => (d['count'] as num) > m ? d['count'] as num : m)
        .toDouble();
    const names = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return BarChart(
      BarChartData(
        maxY: maxY < 4 ? 4 : maxY * 1.2,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= days.length) return const SizedBox();
                final d = DateTime.tryParse(days[i]['date'] ?? '');
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    d == null ? '' : names[d.weekday - 1],
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (g, _, r, _) => BarTooltipItem(
              '${r.toY.toInt()}',
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < days.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: (days[i]['count'] as num).toDouble(),
                  width: 22,
                  borderRadius: BorderRadius.circular(8),
                  gradient: i == days.length - 1
                      ? kGradientBanco
                      : const LinearGradient(
                          colors: [AppColors.sableDark, AppColors.sable],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                ),
              ],
            ),
        ],
      ),
      duration: const Duration(milliseconds: 600),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Gradient? gradient;
  final Color? color;
  final VoidCallback onTap;
  final bool compact;
  final int index;
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.gradient,
    this.color,
    this.compact = false,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final light = gradient != null;
    return FadeSlideIn(
      index: index,
      child: Material(
        borderRadius: BorderRadius.circular(22),
        color: light ? null : Colors.white,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(22),
            border: light ? null : Border.all(color: AppColors.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(compact ? 16 : 20),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: (color ?? AppColors.banco).withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(icon, color: color),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(icon, color: Colors.white, size: 30),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: AppFonts.display,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 20,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Onglet « Contribuer » : accès aux trois activités et à l'historique.
class ContributeHub extends ConsumerWidget {
  const ContributeHub({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final me = ref.watch(sessionProvider).me;
    final sync = ref.watch(syncProvider);
    final store = ref.read(storeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.navContribute),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 12), child: SyncBadge()),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _ActionCard(
            icon: Icons.translate_rounded,
            title: l.actionTranslate,
            subtitle: l.actionTranslateDesc,
            gradient: kGradientBanco,
            onTap: () => context.push('/translate'),
          ),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.auto_stories_rounded,
            title: l.actionWrite,
            subtitle: l.actionWriteDesc,
            gradient: kGradientFleuve,
            onTap: () => context.push('/write'),
            index: 1,
          ),
          const SizedBox(height: 12),
          _ActionCard(
            icon: me?.isValidator == true
                ? Icons.fact_check_rounded
                : Icons.lock_outline_rounded,
            title: l.actionReview,
            subtitle: me?.isValidator == true
                ? l.actionReviewDesc
                : l.actionReviewLocked,
            gradient: me?.isValidator == true
                ? const LinearGradient(
                    colors: [AppColors.bourgou, AppColors.bourgouLight],
                  )
                : const LinearGradient(
                    colors: [AppColors.muted, AppColors.sableDark],
                  ),
            onTap: () => context.push('/review'),
            index: 2,
          ),
          if (store.supportsOffline) ...[
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.download_done_rounded,
                  color: AppColors.fleuve,
                ),
                title: Text(l.syncReserve(sync.reserve + sync.reviewReserve)),
                subtitle: Text(
                  sync.lastSync == null
                      ? l.syncNever
                      : l.syncLast(relativeTime(context, sync.lastSync!)),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.sync),
                  onPressed: () =>
                      ref.read(syncProvider.notifier).syncNow(force: true),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: Text(l.profileMenuHistory),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/history'),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: Text(l.profileMenuGuide),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/guide'),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.campaign_rounded),
                  title: Text(l.profileMenuCampaigns),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/campaigns'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
