import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

final leaderboardProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, period) async {
      return Map<String, dynamic>.from(
        await ref
            .read(apiProvider)
            .get('/leaderboard', query: {'period': period}),
      );
    });

/// Classements hebdomadaires et globaux par pseudonyme (F-MOT-02).
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  String _period = 'week';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final data = ref.watch(leaderboardProvider(_period));
    final me = ref.watch(sessionProvider).me;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.rankingTitle),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/badges'),
            icon: const Icon(Icons.military_tech_rounded),
            label: Text(l.badgesTitle),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(leaderboardProvider(_period)),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'week', label: Text(l.rankingWeek)),
                ButtonSegment(value: 'all', label: Text(l.rankingAll)),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
            const SizedBox(height: 8),
            Text(
              l.rankingHow,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            ...data.when(
              data: (d) {
                final rows = List<Map<String, dynamic>>.from(
                  (d['rows'] as List).map((e) => Map<String, dynamic>.from(e)),
                );
                final mine = d['me'] as Map?;
                if (rows.isEmpty) {
                  return [
                    EmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: l.rankingEmpty,
                    ),
                  ];
                }
                return [
                  _Podium(rows.take(3).toList()),
                  const SizedBox(height: 16),
                  if (mine != null)
                    Card(
                      color: AppColors.banco.withValues(alpha: 0.08),
                      child: ListTile(
                        leading: const Icon(
                          Icons.person_pin_circle_rounded,
                          color: AppColors.banco,
                        ),
                        title: Text(
                          l.rankingMe(mine['rank']),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        trailing: Text(
                          l.rankingPoints(mine['points']),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.banco,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  for (var i = 3; i < rows.length; i++)
                    FadeSlideIn(
                      index: i - 3,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          color: rows[i]['pseudonym'] == me?.pseudonym
                              ? AppColors.banco.withValues(alpha: 0.08)
                              : null,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.sableDark,
                              child: Text(
                                '${rows[i]['rank']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            title: Text(
                              rows[i]['pseudonym'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${rows[i]['validated']} validées · ${rows[i]['reviews']} avis',
                            ),
                            trailing: Text(
                              l.rankingPoints(rows[i]['points']),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ];
              },
              loading: () => [
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                ErrorView(
                  error: e,
                  onRetry: () => ref.invalidate(leaderboardProvider(_period)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<Map<String, dynamic>> top;
  const _Podium(this.top);
  @override
  Widget build(BuildContext context) {
    const heights = [130.0, 100.0, 80.0];
    const colors = [AppColors.mil, AppColors.silver, AppColors.bronze];
    final order = [1, 0, 2];
    return SizedBox(
      height: 230,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final i in order)
            Expanded(
              child: i >= top.length
                  ? const SizedBox()
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        CircleAvatar(
                          radius: i == 0 ? 30 : 24,
                          backgroundColor: colors[i],
                          child: Text(
                            (top[i]['pseudonym'] as String)
                                .substring(0, 1)
                                .toUpperCase(),
                            style: const TextStyle(
                              fontFamily: AppFonts.display,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          top[i]['pseudonym'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          context.l.rankingPoints(top[i]['points']),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: heights[i]),
                          duration: Duration(milliseconds: 700 + i * 150),
                          curve: Curves.easeOutBack,
                          builder: (_, h, _) => Container(
                            height: h,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  colors[i],
                                  colors[i].withValues(alpha: 0.7),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(16),
                              ),
                            ),
                            alignment: Alignment.topCenter,
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontFamily: AppFonts.display,
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

/// Badges : paliers de volume, fiabilité, domaines (F-MOT-02).
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final stats = ref.watch(statsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.badgesTitle)),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(error: e, onRetry: () => ref.invalidate(statsProvider)),
        data: (s) {
          final badges = List<Map<String, dynamic>>.from(
            (s['badges'] as List).map((e) => Map<String, dynamic>.from(e)),
          );
          final earned = badges.where((b) => b['earned'] == true).length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: RingGauge(
                  value: earned / badges.length,
                  size: 110,
                  stroke: 10,
                  color: AppColors.mil,
                  center: Text(
                    '$earned',
                    style: const TextStyle(
                      fontFamily: AppFonts.display,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l.badgesEarned(earned, badges.length),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: badges.length,
                itemBuilder: (_, i) {
                  final b = badges[i];
                  final on = b['earned'] == true;
                  return FadeSlideIn(
                    index: i,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: on
                                    ? const LinearGradient(
                                        colors: [
                                          AppColors.mil,
                                          AppColors.banco,
                                        ],
                                      )
                                    : null,
                                color: on ? null : AppColors.sableDark,
                              ),
                              child: Icon(
                                _icon(b['code']),
                                color: on ? Colors.white : AppColors.muted,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              b['label'],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: on ? AppColors.ink : AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              b['desc'],
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              on
                                  ? l.badge_unlocked(
                                      formatDate(
                                        context,
                                        DateTime.parse(b['awarded_at']),
                                      ),
                                    )
                                  : l.badge_locked,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: on ? AppColors.success : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  IconData _icon(String code) {
    if (code.startsWith('vol_') || code == 'first_step') {
      return Icons.auto_awesome;
    }
    if (code.startsWith('domain_')) return Icons.school_rounded;
    if (code.startsWith('streak_')) return Icons.local_fire_department_rounded;
    return switch (code) {
      'reliable' => Icons.verified_rounded,
      'validator' => Icons.fact_check_rounded,
      'reviewer_100' => Icons.visibility_rounded,
      _ => Icons.star_rounded,
    };
  }
}
