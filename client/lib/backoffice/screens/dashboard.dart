import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../bo_core.dart';

final dashboardProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, days) async {
      return Map<String, dynamic>.from(
        await ref
            .read(boApiProvider)
            .get('/admin/dashboard', query: {'days': days}),
      );
    });

/// Tableaux de bord : volumes, avancement vers les cibles, qualité, couverture, variété, rétention (F-BO-05).
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dashboardProvider(_days));
    return BoPage(
      title: 'Tableau de bord',
      subtitle: data.value == null
          ? null
          : 'Mis à jour le ${fmtDate(data.value!['generated_at'])} · données rafraîchies toutes les 5 minutes',
      actions: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('7 j')),
            ButtonSegment(value: 30, label: Text('30 j')),
            ButtonSegment(value: 90, label: Text('90 j')),
          ],
          selected: {_days},
          onSelectionChanged: (s) => setState(() => _days = s.first),
        ),
        IconButton.filledTonal(
          tooltip: 'Actualiser',
          onPressed: () async {
            await ref
                .read(boApiProvider)
                .get('/admin/dashboard', query: {'days': _days, 'fresh': true});
            ref.invalidate(dashboardProvider(_days));
          },
          icon: const Icon(Icons.refresh),
        ),
      ],
      child: AsyncView(
        data,
        (d) => _content(context, d),
        onRetry: () => ref.invalidate(dashboardProvider(_days)),
      ),
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> d) {
    final p = Map<String, dynamic>.from(d['progress']);
    final t = Map<String, dynamic>.from(d['targets']);
    final q = Map<String, dynamic>.from(d['quality']);
    final queues = Map<String, dynamic>.from(d['queues']);
    final vol = Map<String, dynamic>.from(d['volumes']);
    final cov = Map<String, dynamic>.from(d['coverage']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth > 1100 ? 4 : (c.maxWidth > 700 ? 2 : 1);
            final cards = [
              KpiCard(
                label: 'Paires validées',
                value: fmtNum(p['pairs_validated']),
                sub: 'Cible M9 : ${fmtNum(t['pairs'])}',
                icon: Icons.compare_arrows_rounded,
                progress: (p['pairs_validated'] ?? 0) / t['pairs'],
              ),
              KpiCard(
                label: 'Phrases monolingues validées',
                value: fmtNum(p['mono_validated']),
                sub: 'Cible M9 : ${fmtNum(t['mono'])}',
                icon: Icons.short_text_rounded,
                color: AppColors.indigo,
                progress: (p['mono_validated'] ?? 0) / t['mono'],
              ),
              KpiCard(
                label: 'Contributeurs actifs (30 j)',
                value: fmtNum(p['active_contributors_30d']),
                sub:
                    '${fmtNum(p['active_contributors_7d'])} sur 7 jours · cible M6 : ${t['active_contributors']}',
                icon: Icons.groups_rounded,
                color: AppColors.river,
                progress:
                    (p['active_contributors_30d'] ?? 0) /
                    t['active_contributors'],
              ),
              KpiCard(
                label: 'Accord entre validateurs',
                value: fmtPct(p['agreement']),
                sub: 'Cible : ≥ ${fmtPct(t['agreement'], digits: 0)}',
                icon: Icons.handshake_rounded,
                color: (p['agreement'] ?? 0) >= t['agreement']
                    ? AppColors.success
                    : AppColors.warning,
                progress: (p['agreement'] ?? 0).toDouble(),
              ),
            ];
            return GridView.count(
              crossAxisCount: cols,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: cols == 1 ? 2.6 : (cols == 2 ? 2.8 : 1.75),
              children: cards,
            );
          },
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _queue(
              'En validation',
              queues['in_review'],
              Icons.hourglass_top,
              AppColors.warning,
            ),
            _queue(
              'En arbitrage',
              queues['arbitration'],
              Icons.gavel,
              AppColors.indigo,
            ),
            _queue(
              "File d'audit",
              queues['audit_open'],
              Icons.fact_check,
              AppColors.river,
            ),
            _queue(
              'Signalements',
              queues['reports_open'],
              Icons.flag,
              AppColors.danger,
            ),
            _queue(
              'Alertes modération',
              queues['flags_open'],
              Icons.shield,
              AppColors.terracotta,
            ),
            _queue(
              'Comptes',
              d['users']['total'],
              Icons.person,
              AppColors.muted,
            ),
            _queue(
              'Validateurs',
              d['users']['validators'],
              Icons.verified_user,
              AppColors.success,
            ),
          ],
        ),
        const SizedBox(height: 16),
        BoCard(
          title: 'Volumes par jour et par type',
          child: SizedBox(height: 280, child: _VolumeChart(vol)),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 1000;
            final quality = BoCard(
              title: 'Qualité',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _metric(
                    'Accord (2 premiers avis concordants)',
                    fmtPct(q['agreement']),
                  ),
                  _metric(
                    'Taux de rejet (validation humaine)',
                    fmtPct(q['rejection_rate']),
                  ),
                  _metric(
                    'Taux d\'écart automatique',
                    fmtPct(q['auto_rejection_rate']),
                  ),
                  _metric(
                    'Part des phrases hors parler de Gao',
                    fmtPct(d['non_gao_share']),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Motifs de rejet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final e
                      in (Map<String, dynamic>.from(q['reject_reasons']))
                          .entries
                          .toList()
                        ..sort(
                          (a, b) => (b.value as int).compareTo(a.value as int),
                        ))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(child: Text(reasonLabels[e.key] ?? e.key)),
                          Text(
                            '${e.value}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
            final coverage = BoCard(
              title: 'Couverture par domaine (validées)',
              child: SizedBox(
                height: 300,
                child: _CoverageChart(
                  Map<String, dynamic>.from(cov['pairs']),
                  Map<String, dynamic>.from(cov['mono']),
                ),
              ),
            );
            return wide
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: quality),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: coverage),
                      ],
                    ),
                  )
                : Column(
                    children: [quality, const SizedBox(height: 16), coverage],
                  );
          },
        ),
        const SizedBox(height: 16),
        BoCard(
          title: 'Rétention par cohorte hebdomadaire d\'inscription',
          child: BoTable(
            columns: const [
              'Semaine',
              'Inscrits',
              'Actifs après 7 j',
              'Actifs après 30 j',
            ],
            rows: [
              for (final r in List<Map<String, dynamic>>.from(
                (d['retention'] as List).map(
                  (e) => Map<String, dynamic>.from(e),
                ),
              ))
                [
                  Text(fmtDate(r['week'], time: false)),
                  Text('${r['size']}'),
                  Text(fmtPct(r['d7'], digits: 0)),
                  Text(fmtPct(r['d30'], digits: 0)),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _queue(String label, dynamic value, IconData icon, Color color) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x14000000)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Text(
              fmtNum(value as num?),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      );

  Widget _metric(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ],
    ),
  );
}

class _VolumeChart extends StatelessWidget {
  final Map<String, dynamic> vol;
  const _VolumeChart(this.vol);

  static const _series = {
    'translations': ('Traductions guidées', AppColors.terracotta),
    'free_pairs': ('Paires d\'origine sonray', AppColors.gold),
    'mono': ('Phrases monolingues', AppColors.indigo),
    'reviews': ('Avis', AppColors.success),
    'imports': ('Imports', AppColors.muted),
  };

  @override
  Widget build(BuildContext context) {
    final labels = List<String>.from(vol['labels']);
    final series = Map<String, dynamic>.from(vol['series']);
    final lines = <LineChartBarData>[];
    for (final e in _series.entries) {
      final values = List<num>.from(series[e.key] ?? const []);
      lines.add(
        LineChartBarData(
          spots: [
            for (var i = 0; i < values.length; i++)
              FlSpot(i.toDouble(), values[i].toDouble()),
          ],
          isCurved: true,
          preventCurveOverShooting: true,
          color: e.value.$2,
          barWidth: 2.6,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: e.key == 'translations',
            color: e.value.$2.withValues(alpha: 0.08),
          ),
        ),
      );
    }
    final step = (labels.length / 6).ceil().clamp(1, 100);
    return Column(
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final e in _series.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: e.$2,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(e.$1, style: const TextStyle(fontSize: 12.5)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: LineChart(
            LineChartData(
              lineBarsData: lines,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: Color(0x14000000), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${_series.values.elementAt(s.barIndex).$1} : ${s.y.toInt()}',
                        TextStyle(
                          color:
                              _series.values.elementAt(s.barIndex).$2 ==
                                  AppColors.gold
                              ? Colors.white
                              : Colors.white,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: step.toDouble(),
                    getTitlesWidget: (v, _) {
                      final i = v.toInt();
                      if (i < 0 || i >= labels.length) return const SizedBox();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          labels[i].substring(5),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CoverageChart extends StatelessWidget {
  final Map<String, dynamic> pairs;
  final Map<String, dynamic> mono;
  const _CoverageChart(this.pairs, this.mono);
  @override
  Widget build(BuildContext context) {
    final keys = domainLabels.keys.toList();
    final maxY = [
      ...pairs.values,
      ...mono.values,
    ].fold<num>(1, (m, v) => (v as num) > m ? v : m).toDouble();
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _legend('Paires', AppColors.terracotta),
            const SizedBox(width: 16),
            _legend('Monolingues', AppColors.indigo),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: BarChart(
            BarChartData(
              maxY: maxY * 1.15,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: Color(0x14000000), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    getTitlesWidget: (v, _) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        domainLabels[keys[v.toInt()]]!.split(' ').first,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < keys.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: ((pairs[keys[i]] ?? 0) as num).toDouble(),
                        color: AppColors.terracotta,
                        width: 16,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      BarChartRodData(
                        toY: ((mono[keys[i]] ?? 0) as num).toDouble(),
                        color: AppColors.indigo,
                        width: 16,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _legend(String t, Color c) => Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(t, style: const TextStyle(fontSize: 12.5)),
    ],
  );
}
