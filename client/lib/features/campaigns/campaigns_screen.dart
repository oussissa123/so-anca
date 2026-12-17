import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

final campaignsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final res = await ref.read(apiProvider).get('/campaigns');
      return List<Map<String, dynamic>>.from(
        (res as List).map((e) => Map<String, dynamic>.from(e)),
      );
    });

final campaignProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
      return Map<String, dynamic>.from(
        await ref.read(apiProvider).get('/campaigns/$id'),
      );
    });

/// Bandeau des campagnes sur l'accueil.
class CampaignStrip extends ConsumerWidget {
  const CampaignStrip({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(campaignsProvider).value ?? const [];
    if (data.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          context.l.homeCampaigns,
          trailing: TextButton(
            onPressed: () => context.push('/campaigns'),
            child: Text(context.l.campaignJoin),
          ),
        ),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: data.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 280,
              child: CampaignCard(data[i], compact: true),
            ),
          ),
        ),
      ],
    );
  }
}

class CampaignCard extends StatelessWidget {
  final Map<String, dynamic> c;
  final bool compact;
  const CampaignCard(this.c, {super.key, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final p = Map<String, dynamic>.from(c['progress'] ?? const {});
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/campaigns/${c['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: kGradientFleuve,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _icon(c['partner_kind']),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['name'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (c['partner'] != null)
                          Text(
                            c['partner'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (c['joined'] == true)
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.success,
                      size: 20,
                    ),
                ],
              ),
              if (!compact && c['description'] != null) ...[
                const SizedBox(height: 10),
                Text(c['description'], style: const TextStyle(height: 1.35)),
              ],
              const Spacer(),
              AnimatedProgressBar(
                value: ((p['ratio'] ?? 0) as num).toDouble(),
                color: AppColors.fleuve,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p['goal_reached_at'] != null
                          ? l.campaignReached
                          : l.campaignGoal(p['validated'] ?? 0, p['goal'] ?? 0),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    l.campaignMembers(p['members'] ?? 0),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(String? kind) => switch (kind) {
    'universite' => Icons.school_rounded,
    'radio' => Icons.radio_rounded,
    'association' => Icons.groups_rounded,
    _ => Icons.campaign_rounded,
  };
}

/// Campagnes partenaires : code de parrainage, objectif collectif, classement par groupe (F-MOT-04).
class CampaignsScreen extends ConsumerWidget {
  const CampaignsScreen({super.key});

  Future<void> _join(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final code = TextEditingController();
    final group = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.campaignJoin),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: code,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: l.campaignCode,
                prefixIcon: const Icon(Icons.qr_code_2),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: group,
              decoration: InputDecoration(
                labelText: '${l.campaignGroup} (${l.optional})',
                prefixIcon: const Icon(Icons.groups_outlined),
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
            child: Text(l.confirm),
          ),
        ],
      ),
    );
    if (ok != true || code.text.trim().isEmpty) return;
    try {
      final res = await ref.read(apiProvider).post('/campaigns/join', {
        'code': code.text.trim(),
        if (group.text.trim().isNotEmpty) 'group_name': group.text.trim(),
      });
      ref.invalidate(campaignsProvider);
      if (context.mounted) {
        showSnack(context, l.campaignJoined, color: AppColors.success);
        context.push('/campaigns/${res['id']}');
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
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final data = ref.watch(campaignsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.campaignsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _join(context, ref),
        icon: const Icon(Icons.qr_code_2),
        label: Text(l.campaignJoin),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(campaignsProvider),
        ),
        data: (list) => list.isEmpty
            ? EmptyState(icon: Icons.campaign_outlined, title: l.campaignEmpty)
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => FadeSlideIn(
                  index: i,
                  child: SizedBox(height: 210, child: CampaignCard(list[i])),
                ),
              ),
      ),
    );
  }
}

class CampaignDetailScreen extends ConsumerWidget {
  final String id;
  const CampaignDetailScreen({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final data = ref.watch(campaignProvider(id));
    return Scaffold(
      appBar: AppBar(),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(campaignProvider(id)),
        ),
        data: (c) {
          final p = Map<String, dynamic>.from(c['progress']);
          final groups = List<Map<String, dynamic>>.from(
            (c['groups'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
          );
          final top = List<Map<String, dynamic>>.from(
            (c['top'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              GradientHeader(
                gradient: kGradientFleuve,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c['name'],
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (c['partner'] != null)
                      Text(
                        c['partner'],
                        style: const TextStyle(color: Colors.white70),
                      ),
                    if (c['ends_at'] != null)
                      Text(
                        l.campaignEnds(
                          formatDate(context, DateTime.parse(c['ends_at'])),
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        RingGauge(
                          value: ((p['ratio'] ?? 0) as num).toDouble(),
                          size: 92,
                          color: Colors.white,
                          center: Text(
                            '${(((p['ratio'] ?? 0) as num) * 100).round()} %',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p['goal_reached_at'] != null
                                    ? l.campaignReached
                                    : l.campaignGoal(
                                        p['validated'] ?? 0,
                                        p['goal'] ?? 0,
                                      ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l.campaignMembers(p['members'] ?? 0),
                                style: const TextStyle(color: Colors.white70),
                              ),
                              if (c['joined'] == true) ...[
                                const SizedBox(height: 8),
                                Chip(
                                  avatar: const Icon(Icons.check, size: 16),
                                  label: Text(
                                    '${l.campaignJoined}${c['my_group'] != null ? ' · ${c['my_group']}' : ''}',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (c['description'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    c['description'],
                    style: const TextStyle(height: 1.45, fontSize: 15),
                  ),
                ),
              if (groups.isNotEmpty) ...[
                SectionTitle(l.campaignGroups),
                for (final g in groups)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: g['rank'] == 1
                              ? AppColors.mil
                              : AppColors.sableDark,
                          child: Text(
                            '${g['rank']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        title: Text(
                          g['group'],
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${l.campaignMembers(g['members'])} · ${g['validated']} validées',
                        ),
                        trailing: Text(
                          l.rankingPoints(g['points']),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
              ],
              if (top.isNotEmpty) ...[
                SectionTitle(l.campaignTop),
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < top.length; i++)
                        ListTile(
                          dense: true,
                          leading: Text(
                            '${i + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          title: Text(top[i]['pseudonym']),
                          trailing: Text(l.rankingPoints(top[i]['points'])),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
