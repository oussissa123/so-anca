import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../bo_core.dart';
import 'content.dart';
import 'users.dart';

/// File d'audit linguiste : échantillon hebdomadaire de 5 %, arbitrages, signalements (F-BO-04, RG-05, RG-06).
class AuditPage extends ConsumerStatefulWidget {
  const AuditPage({super.key});
  @override
  ConsumerState<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<AuditPage> {
  String? _kind = 'arbitration';
  Map<String, dynamic>? _data;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await boGuard(
      context,
      () => ref
          .read(boApiProvider)
          .get('/admin/audit', query: {'kind': ?_kind, 'limit': 50}),
    );
    if (r != null && mounted) {
      setState(() {
        _data = Map<String, dynamic>.from(r);
        _index = 0;
      });
    }
  }

  Future<void> _decide(Map<String, dynamic> item, String decision) async {
    final target = Map<String, dynamic>.from(item['target']);
    final editable = List<String>.from(target['editable'] ?? const ['ses']);
    final ctrls = {
      for (final s in editable) s: TextEditingController(text: target[s]),
    };
    final note = TextEditingController();
    String? reason = decision == 'reject' ? 'bad_translation' : null;
    bool reserve = target['reserved_test'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(switch (decision) {
            'validate' => 'Valider (décision définitive)',
            'reject' => 'Rejeter (décision définitive)',
            _ => 'Confirmer la validation',
          }),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (decision != 'reject')
                  for (final e in ctrls.entries) ...[
                    TextField(
                      controller: e.value,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText:
                            'Texte ${e.key == 'ses' ? 'sonray' : 'français'} (modifiable)',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                if (decision == 'reject')
                  DropdownButtonFormField<String>(
                    initialValue: reason,
                    decoration: const InputDecoration(labelText: 'Motif'),
                    items: [
                      for (final e in reasonLabels.entries.take(8))
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => set(() => reason = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Note interne (facultative)',
                  ),
                ),
                CheckboxListTile(
                  value: reserve,
                  onChanged: (v) => set(() => reserve = v ?? false),
                  title: const Text('Réserver au jeu de test'),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final edits = <String, String>{};
    for (final e in ctrls.entries) {
      if (e.value.text.trim() != (target[e.key] ?? '')) {
        edits[e.key] = e.value.text.trim();
      }
    }
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/audit/${item['id']}/decide', {
        'decision': decision,
        'reason': ?reason,
        if (note.text.isNotEmpty) 'note': note.text,
        if (edits.isNotEmpty) 'edits': edits,
        'reserved_test': reserve,
      }),
      success: 'Décision enregistrée',
    );
    if (r != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final counts = Map<String, dynamic>.from(_data?['counts'] ?? const {});
    final items = List<Map<String, dynamic>>.from(
      (_data?['items'] as List? ?? const []).map(
        (e) => Map<String, dynamic>.from(e),
      ),
    );
    final item = _index < items.length ? items[_index] : null;
    return BoPage(
      title: 'File d\'audit linguiste',
      subtitle: 'La décision d\'un·e linguiste est définitive et prévaut sur les avis (RG-05)',
      scroll: false,
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            final r = await boGuard(
              context,
              () => ref.read(boApiProvider).post('/admin/audit/sample'),
            );
            if (r != null && context.mounted) {
              boSnack(
                context,
                '${r['sampled']} éléments ajoutés à l\'échantillon de la semaine',
              );
            }
            _load();
          },
          icon: const Icon(Icons.shuffle),
          label: const Text('Tirer l\'échantillon hebdomadaire (5 %)'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String?>(
            segments: [
              ButtonSegment(
                value: 'arbitration',
                label: Text('Arbitrages (${counts['arbitration'] ?? 0})'),
                icon: const Icon(Icons.gavel),
              ),
              ButtonSegment(
                value: 'sample',
                label: Text('Échantillon (${counts['sample'] ?? 0})'),
                icon: const Icon(Icons.fact_check),
              ),
              ButtonSegment(
                value: 'report',
                label: Text('Signalements (${counts['report'] ?? 0})'),
                icon: const Icon(Icons.flag),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (s) {
              _kind = s.first;
              _load();
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _data == null
                ? const Center(child: CircularProgressIndicator())
                : item == null
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.task_alt,
                          size: 56,
                          color: AppColors.success,
                        ),
                        SizedBox(height: 8),
                        Text('File vide, merci !'),
                      ],
                    ),
                  )
                : Card(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: ContributionDetail(
                        Map<String, dynamic>.from(item['target']),
                        key: ValueKey(item['id']),
                        footer: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Text(
                                '${_index + 1} / ${items.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                onPressed: _index > 0
                                    ? () => setState(() => _index--)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              IconButton(
                                onPressed: _index < items.length - 1
                                    ? () => setState(() => _index++)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                              const Spacer(),
                              if (item['kind'] == 'sample')
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: OutlinedButton.icon(
                                    onPressed: () => _decide(item, 'confirm'),
                                    icon: const Icon(Icons.verified_outlined),
                                    label: const Text('Confirmer'),
                                  ),
                                ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: const BorderSide(
                                    color: AppColors.danger,
                                  ),
                                ),
                                onPressed: () => _decide(item, 'reject'),
                                icon: const Icon(Icons.close),
                                label: Text(
                                  item['kind'] == 'sample'
                                      ? 'Invalider (RG-06)'
                                      : 'Rejeter',
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (item['kind'] != 'sample')
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.success,
                                  ),
                                  onPressed: () => _decide(item, 'validate'),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Valider'),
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

/// Modération : signalements des contributeurs, messages de support et alertes automatiques.
class ModerationPage extends ConsumerStatefulWidget {
  const ModerationPage({super.key});
  @override
  ConsumerState<ModerationPage> createState() => _ModerationPageState();
}

class _ModerationPageState extends ConsumerState<ModerationPage> {
  String _status = 'open';
  late Future _reports = _fetchReports();
  late Future _flags = _fetchFlags();
  Future _fetchReports() =>
      ref.read(boApiProvider).get('/admin/reports', query: {'status': _status});
  Future _fetchFlags() => ref.read(boSessionProvider).user!.has('moderator')
      ? ref.read(boApiProvider).get('/admin/flags', query: {'status': _status})
      : Future.value([]);

  void _refresh() => setState(() {
    _reports = _fetchReports();
    _flags = _fetchFlags();
  });

  static const _flagLabels = {
    'fast_typing': 'Saisie anormalement rapide',
    'burst': 'Rafale de contributions',
    'multi_account': 'Comptes multiples (même appareil)',
    'shared_phone': 'Numéro de téléphone partagé',
    'mt_suspected': 'Traduction automatique suspectée',
  };

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: BoPage(
        title: 'Modération',
        scroll: false,
        actions: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'open', label: Text('Ouverts')),
              ButtonSegment(value: 'resolved', label: Text('Traités')),
              ButtonSegment(value: 'dismissed', label: Text('Classés')),
            ],
            selected: {_status},
            onSelectionChanged: (s) {
              _status = s.first;
              _refresh();
            },
          ),
        ],
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Signalements et support'),
                Tab(text: 'Alertes automatiques'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                children: [
                  FutureBuilder(
                    future: _reports,
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final items = List<Map<String, dynamic>>.from(
                        (snap.data as List).map(
                          (e) => Map<String, dynamic>.from(e),
                        ),
                      );
                      return SingleChildScrollView(
                        child: BoCard(
                          child: BoTable(
                            columns: const [
                              'Type',
                              'Contenu',
                              'Motif',
                              'Commentaire',
                              'Par',
                              'Date',
                              'Actions',
                            ],
                            rows: [
                              for (final r in items)
                                [
                                  Pill(
                                    r['target_type'] == 'support'
                                        ? 'Support'
                                        : r['target_type'],
                                    color: r['target_type'] == 'support'
                                        ? AppColors.fleuve
                                        : AppColors.danger,
                                  ),
                                  SizedBox(
                                    width: 280,
                                    child: Text(
                                      r['text'] ?? '—',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    const {
                                          'incomprehensible':
                                              'Incompréhensible',
                                          'offensive': 'Choquante',
                                          'erroneous': 'Erronée',
                                        }[r['reason']] ??
                                        'Autre',
                                  ),
                                  SizedBox(
                                    width: 220,
                                    child: Text(
                                      r['comment'] ?? '',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(r['reporter'] ?? '—'),
                                  Text(fmtDate(r['created_at'])),
                                  _status != 'open'
                                      ? Text(r['resolution'] ?? r['status'])
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (r['target_type'] != 'support')
                                              TextButton(
                                                onPressed: () async {
                                                  await boGuard(
                                                    context,
                                                    () => ref.read(boApiProvider).post(
                                                      '/admin/reports/${r['id']}/resolve',
                                                      {
                                                        'status': 'resolved',
                                                        'deactivate_source':
                                                            true,
                                                        'resolution':
                                                            r['target_type'] ==
                                                                'source'
                                                            ? 'Phrase désactivée'
                                                            : 'Envoyé en audit',
                                                      },
                                                    ),
                                                    success:
                                                        'Signalement traité',
                                                  );
                                                  _refresh();
                                                },
                                                child: Text(
                                                  r['target_type'] == 'source'
                                                      ? 'Désactiver la phrase'
                                                      : 'Envoyer en audit',
                                                ),
                                              ),
                                            TextButton(
                                              onPressed: () async {
                                                await boGuard(
                                                  context,
                                                  () => ref.read(boApiProvider).post(
                                                    '/admin/reports/${r['id']}/resolve',
                                                    {
                                                      'status':
                                                          r['target_type'] ==
                                                              'support'
                                                          ? 'resolved'
                                                          : 'dismissed',
                                                    },
                                                  ),
                                                  success: 'Classé',
                                                );
                                                _refresh();
                                              },
                                              child: Text(
                                                r['target_type'] == 'support'
                                                    ? 'Traité'
                                                    : 'Classer',
                                              ),
                                            ),
                                          ],
                                        ),
                                ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  FutureBuilder(
                    future: _flags,
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final items = List<Map<String, dynamic>>.from(
                        (snap.data as List).map(
                          (e) => Map<String, dynamic>.from(e),
                        ),
                      );
                      return SingleChildScrollView(
                        child: BoCard(
                          child: BoTable(
                            columns: const [
                              'Alerte',
                              'Contributeur',
                              'Fiabilité',
                              'Détail',
                              'Date',
                              'Actions',
                            ],
                            rows: [
                              for (final f in items)
                                [
                                  Pill(
                                    _flagLabels[f['kind']] ?? f['kind'],
                                    color: AppColors.warning,
                                    icon: Icons.warning_amber,
                                  ),
                                  InkWell(
                                    onTap: f['user_id'] == null
                                        ? null
                                        : () => showUserDetail(
                                            context,
                                            ref,
                                            f['user_id'],
                                          ),
                                    child: Text(
                                      f['pseudonym'] ?? '—',
                                      style: const TextStyle(
                                        color: AppColors.fleuve,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    f['reliability']?.toStringAsFixed(2) ?? '—',
                                  ),
                                  SizedBox(
                                    width: 260,
                                    child: Text(
                                      '${f['detail']}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(fmtDate(f['created_at'])),
                                  _status != 'open'
                                      ? Text(f['status'])
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TextButton(
                                              onPressed: () async {
                                                await boGuard(
                                                  context,
                                                  () => ref
                                                      .read(boApiProvider)
                                                      .post(
                                                        '/admin/flags/${f['id']}/resolve',
                                                        {'status': 'dismissed'},
                                                      ),
                                                  success: 'Alerte classée',
                                                );
                                                _refresh();
                                              },
                                              child: const Text('Classer'),
                                            ),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.danger,
                                              ),
                                              onPressed: () async {
                                                if (await boConfirm(
                                                  context,
                                                  'Suspendre',
                                                  'Suspendre ${f['pseudonym']} en attendant une revue ? Ses avis seront annulés (RG-13).',
                                                  danger: true,
                                                )) {
                                                  if (!context.mounted) return;
                                                  await boGuard(
                                                    context,
                                                    () => ref
                                                        .read(boApiProvider)
                                                        .post(
                                                          '/admin/flags/${f['id']}/resolve',
                                                          {
                                                            'status':
                                                                'resolved',
                                                            'suspend_user':
                                                                true,
                                                          },
                                                        ),
                                                    success: 'Compte suspendu',
                                                  );
                                                  _refresh();
                                                }
                                              },
                                              child: const Text('Suspendre'),
                                            ),
                                          ],
                                        ),
                                ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
