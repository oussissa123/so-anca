import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../bo_core.dart';

// =============================================================================================
// Contributions : navigation et traçabilité complète (NF-10)
// =============================================================================================

class ContributionsPage extends ConsumerStatefulWidget {
  const ContributionsPage({super.key});
  @override
  ConsumerState<ContributionsPage> createState() => _ContributionsPageState();
}

class _ContributionsPageState extends ConsumerState<ContributionsPage> {
  String _type = 'pair';
  String? _status;
  String? _domain;
  String _q = '';
  final _items = <Map<String, dynamic>>[];
  final _selected = <String>{};
  String? _cursor;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _items.clear();
      _selected.clear();
      _cursor = null;
    }
    setState(() => _loading = true);
    final r = await boGuard(
      context,
      () => ref
          .read(boApiProvider)
          .get(
            '/admin/contributions',
            query: {
              'type': _type,
              'status': ?_status,
              'domain': ?_domain,
              'q': _q,
              'cursor': ?_cursor,
            },
          ),
    );
    if (r != null && mounted) {
      setState(() {
        _items.addAll(
          List<Map<String, dynamic>>.from(
            (r['items'] as List).map((e) => Map<String, dynamic>.from(e)),
          ),
        );
        _cursor = r['next_cursor'];
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _markTest(bool reserved) async {
    await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/contributions/mark-test', {
        'target_type': _type == 'pair' ? 'pair' : 'sentence',
        'ids': _selected.toList(),
        'reserved': reserved,
      }),
      success: reserved
          ? 'Réservées au jeu de test (exclues des exports d\'entraînement)'
          : 'Réserve levée',
    );
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(boSessionProvider).user!;
    return BoPage(
      title: 'Contributions',
      subtitle: 'Historique complet des versions, avis et statuts',
      actions: [
        if (_selected.isNotEmpty && me.has('linguist')) ...[
          OutlinedButton.icon(
            onPressed: () => _markTest(false),
            icon: const Icon(Icons.lock_open),
            label: const Text('Lever la réserve'),
          ),
          FilledButton.icon(
            onPressed: () => _markTest(true),
            icon: const Icon(Icons.science_outlined),
            label: Text('Réserver au test (${_selected.length})'),
          ),
        ],
      ],
      child: BoCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'pair', label: Text('Paires')),
                    ButtonSegment(value: 'mono', label: Text('Monolingues')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) {
                    _type = s.first;
                    _load(reset: true);
                  },
                ),
                SearchField(
                  hint: 'Texte…',
                  onSubmitted: (v) {
                    _q = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Statut',
                  value: _status,
                  options: statusLabels,
                  onChanged: (v) {
                    _status = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Domaine',
                  value: _domain,
                  options: domainLabels,
                  onChanged: (v) {
                    _domain = v;
                    _load(reset: true);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_items.isNotEmpty)
              LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: c.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(
                        AppColors.sableDark.withValues(alpha: 0.6),
                      ),
                      dataRowMaxHeight: 76,
                      onSelectAll: (v) => setState(
                        () => v == true
                            ? _selected.addAll(
                                _items.map((e) => e['id'] as String),
                              )
                            : _selected.clear(),
                      ),
                      columns: const [
                        DataColumn(label: Text('Sonray')),
                        DataColumn(label: Text('Français')),
                        DataColumn(label: Text('Statut')),
                        DataColumn(label: Text('Domaine')),
                        DataColumn(label: Text('Signaux')),
                        DataColumn(label: Text('Date')),
                        DataColumn(label: Text('')),
                      ],
                      rows: [
                        for (final it in _items)
                          DataRow(
                            selected: _selected.contains(it['id']),
                            onSelectChanged: (v) => setState(
                              () => v == true
                                  ? _selected.add(it['id'])
                                  : _selected.remove(it['id']),
                            ),
                            cells: [
                              DataCell(
                                SizedBox(
                                  width: 300,
                                  child: Text(
                                    it['ses'] ?? '',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 260,
                                  child: Text(
                                    it['fra'] ?? '—',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(StatusPill(it['status'])),
                              DataCell(Text(domainLabels[it['domain']] ?? '—')),
                              DataCell(
                                Wrap(
                                  spacing: 4,
                                  children: [
                                    for (final f in List<String>.from(
                                      it['flags'] ?? const [],
                                    ))
                                      Pill(f, color: AppColors.warning),
                                    if (it['reserved_test'] == true)
                                      const Pill(
                                        'test',
                                        color: AppColors.fleuveDeep,
                                      ),
                                  ],
                                ),
                              ),
                              DataCell(Text(fmtDate(it['created_at']))),
                              DataCell(
                                IconButton(
                                  icon: const Icon(Icons.open_in_full),
                                  onPressed: () => showContribution(
                                    context,
                                    ref,
                                    _type == 'pair' ? 'pair' : 'sentence',
                                    it['id'],
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              )
            else if (!_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Aucune contribution.')),
              ),
            if (_cursor != null)
              TextButton(
                onPressed: _loading ? null : () => _load(),
                child: const Text('Afficher plus'),
              ),
            if (_loading) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

Future<void> showContribution(
  BuildContext context,
  WidgetRef ref,
  String type,
  String id,
) => showDialog(
  context: context,
  builder: (_) => Dialog(
    insetPadding: const EdgeInsets.all(32),
    child: SizedBox(
      width: 900,
      height: 680,
      child: FutureBuilder(
        future: ref.read(boApiProvider).get('/admin/contributions/$type/$id'),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ContributionDetail(
            Map<String, dynamic>.from(snap.data as Map),
          );
        },
      ),
    ),
  ),
);

/// Détail d'une contribution : texte, versions, avis (visibles des linguistes).
class ContributionDetail extends StatelessWidget {
  final Map<String, dynamic> d;
  final Widget? footer;
  const ContributionDetail(this.d, {super.key, this.footer});

  @override
  Widget build(BuildContext context) {
    final versions = List<Map<String, dynamic>>.from(
      (d['versions'] as List).map((e) => Map<String, dynamic>.from(e)),
    );
    final reviews = List<Map<String, dynamic>>.from(
      (d['reviews'] as List).map((e) => Map<String, dynamic>.from(e)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 12, 6),
          child: Row(
            children: [
              StatusPill(d['status']),
              const SizedBox(width: 8),
              Pill(
                d['type'] == 'pair'
                    ? 'Paire · ${d['kind']}'
                    : 'Monolingue · ${d['kind']}',
              ),
              const SizedBox(width: 8),
              if (d['domain'] != null)
                Pill(
                  domainLabels[d['domain']] ?? d['domain'],
                  color: AppColors.fleuve,
                ),
              if (d['linguist_reviewed'] == true)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Pill(
                    'revue linguiste',
                    color: AppColors.success,
                    icon: Icons.verified,
                  ),
                ),
              if (d['exported_version'] != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Pill(
                    d['exported_version'],
                    color: AppColors.fleuveDeep,
                  ),
                ),
              const Spacer(),
              if (Navigator.of(context).canPop())
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              _textBlock('Sonray', d['ses'], AppColors.banco),
              if (d['fra'] != null) ...[
                const SizedBox(height: 8),
                _textBlock('Français', d['fra'], AppColors.fleuveDeep),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  Text('Auteur : ${d['author'] ?? 'import'}'),
                  Text(
                    'Variété déclarée : ${varietyLabels[d['declared_variety']] ?? '—'}',
                  ),
                  if ((d['perceived_varieties'] as List).isNotEmpty)
                    Text(
                      'Variétés perçues : ${(d['perceived_varieties'] as List).map((v) => varietyLabels[v] ?? v).join(', ')}',
                    ),
                  Text('Accord : ${fmtPct(d['agreement'], digits: 0)}'),
                  Text('Révision : ${d['revision']}'),
                  Text('Créée : ${fmtDate(d['created_at'])}'),
                  if (d['reason'] != null)
                    Text(
                      'Motif : ${reasonLabels[d['reason']] ?? d['reason']}',
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              if ((d['flags'] as List).isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final f in d['flags'])
                      Pill(
                        '$f',
                        color: AppColors.warning,
                        icon: Icons.warning_amber,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Text('Versions', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              for (final v in versions)
                ListTile(
                  dense: true,
                  leading: Icon(
                    v['current'] == true
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: v['current'] == true
                        ? AppColors.success
                        : AppColors.muted,
                  ),
                  title: Text('[${v['lang']}] ${v['text']}'),
                  subtitle: Text(
                    '${v['reason']} · ${v['author'] ?? 'système'} · ${fmtDate(v['created_at'])}',
                  ),
                ),
              const SizedBox(height: 12),
              Text('Avis', style: Theme.of(context).textTheme.titleSmall),
              if (reviews.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                    'Aucun avis.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              for (final r in reviews)
                ListTile(
                  dense: true,
                  leading: Icon(
                    r['effective'] == 'validate'
                        ? Icons.thumb_up_alt_outlined
                        : (r['effective'] == 'reject'
                              ? Icons.thumb_down_alt_outlined
                              : Icons.help_outline),
                    color: r['canceled'] == true
                        ? AppColors.muted
                        : (r['effective'] == 'validate'
                              ? AppColors.success
                              : AppColors.danger),
                  ),
                  title: Text(
                    '${r['reviewer']} — ${r['decision']}${r['reason'] != null ? ' (${reasonLabels[r['reason']] ?? r['reason']})' : ''}${r['edit_distance'] != null ? ' · distance ${(r['edit_distance'] * 100).toStringAsFixed(0)} %' : ''}',
                    style: TextStyle(
                      decoration: r['canceled'] == true
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    'Révision ${r['revision']} · ${r['counted'] == true ? 'compté' : 'non compté'}${r['canceled'] == true ? ' · annulé (RG-13)' : ''}${r['comment'] != null ? ' · « ${r['comment']} »' : ''} · ${fmtDate(r['created_at'])}',
                  ),
                ),
            ],
          ),
        ),
        ?footer,
      ],
    );
  }

  Widget _textBlock(String label, String text, Color c) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: c.withValues(alpha: 0.2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12),
        ),
        const SizedBox(height: 4),
        SelectableText(
          text,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

// =============================================================================================
// Phrases sources (F-BO-02)
// =============================================================================================

class SourcesPage extends ConsumerStatefulWidget {
  const SourcesPage({super.key});
  @override
  ConsumerState<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends ConsumerState<SourcesPage> {
  String _q = '';
  String? _lang;
  String? _domain;
  String? _campaign;
  bool? _active;
  bool _reported = false;
  final _items = <Map<String, dynamic>>[];
  final _selected = <String>{};
  String? _cursor;
  int _total = 0, _open = 0;
  bool _loading = false;
  List<Map<String, dynamic>> _campaigns = [];

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    ref
        .read(boApiProvider)
        .get('/admin/campaigns')
        .then(
          (r) => mounted
              ? setState(
                  () => _campaigns = List<Map<String, dynamic>>.from(
                    (r as List).map((e) => Map<String, dynamic>.from(e)),
                  ),
                )
              : null,
        );
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _items.clear();
      _selected.clear();
      _cursor = null;
    }
    setState(() => _loading = true);
    final r = await boGuard(
      context,
      () => ref
          .read(boApiProvider)
          .get(
            '/admin/sources',
            query: {
              'q': _q,
              'lang': ?_lang,
              'domain': ?_domain,
              'campaign_id': ?_campaign,
              'active': ?_active,
              'reported': _reported,
              'cursor': ?_cursor,
            },
          ),
    );
    if (r != null && mounted) {
      setState(() {
        _items.addAll(
          List<Map<String, dynamic>>.from(
            (r['items'] as List).map((e) => Map<String, dynamic>.from(e)),
          ),
        );
        _cursor = r['next_cursor'];
        _total = r['total'];
        _open = r['open'];
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit([Map<String, dynamic>? s]) async {
    final text = TextEditingController(text: s?['text']);
    final mt = TextEditingController(text: s?['mt_output']);
    String lang = s?['lang'] ?? 'fra';
    String? domain = s?['domain'];
    String? campaign = s?['campaign_id'];
    double priority = ((s?['priority'] ?? 0) as num).toDouble();
    double target = ((s?['target_count'] ?? 1) as num).toDouble();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(
            s == null ? 'Nouvelle phrase source' : 'Modifier la phrase source',
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s == null)
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'fra', label: Text('Français')),
                      ButtonSegment(value: 'ses', label: Text('Sonray')),
                    ],
                    selected: {lang},
                    onSelectionChanged: (v) => set(() => lang = v.first),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: text,
                  maxLines: 3,
                  maxLength: 300,
                  decoration: const InputDecoration(labelText: 'Texte'),
                ),
                DropdownButtonFormField<String?>(
                  initialValue: domain,
                  decoration: const InputDecoration(labelText: 'Domaine'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('—')),
                    for (final e in domainLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => set(() => domain = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: campaign,
                  decoration: const InputDecoration(labelText: 'Campagne'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Aucune')),
                    for (final c in _campaigns)
                      DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text(c['name']),
                      ),
                  ],
                  onChanged: (v) => set(() => campaign = v),
                ),
                const SizedBox(height: 12),
                Text('Priorité : ${priority.round()}'),
                Slider(
                  value: priority,
                  min: 0,
                  max: 10,
                  divisions: 10,
                  onChanged: (v) => set(() => priority = v),
                ),
                Text('Traductions souhaitées (N) : ${target.round()}'),
                Slider(
                  value: target,
                  min: 1,
                  max: 5,
                  divisions: 4,
                  onChanged: (v) => set(() => target = v),
                ),
                TextField(
                  controller: mt,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Sortie d\'un traducteur automatique connu (détection TA, facultatif)',
                  ),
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
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final body = {
      'text': text.text.trim(),
      'domain': domain,
      'priority': priority.round(),
      'target_count': target.round(),
      'campaign_id': campaign,
      if (mt.text.isNotEmpty) 'mt_output': mt.text,
    };
    if (s == null) {
      await boGuard(
        context,
        () => ref.read(boApiProvider).post('/admin/sources', {
          ...body,
          'lang': lang,
        }),
        success: 'Phrase ajoutée',
      );
    } else {
      body.remove('mt_output');
      await boGuard(
        context,
        () => ref.read(boApiProvider).patch('/admin/sources/${s['id']}', body),
        success: 'Phrase modifiée',
      );
    }
    _load(reset: true);
  }

  Future<void> _bulk(Map<String, dynamic> change, String msg) async {
    await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/sources/bulk', {
        'ids': _selected.toList(),
        ...change,
      }),
      success: msg,
    );
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(boSessionProvider).user!;
    final canEdit = me.has('moderator');
    return BoPage(
      title: 'Phrases sources',
      subtitle: '$_total phrases · $_open encore ouvertes à la traduction',
      actions: [
        if (_selected.isNotEmpty && canEdit) ...[
          OutlinedButton(
            onPressed: () => _bulk({'active': false}, 'Désactivées'),
            child: Text('Désactiver (${_selected.length})'),
          ),
          OutlinedButton(
            onPressed: () => _bulk({'active': true}, 'Activées'),
            child: const Text('Activer'),
          ),
          OutlinedButton(
            onPressed: () => _bulk({'priority': 5}, 'Priorité relevée'),
            child: const Text('Priorité 5'),
          ),
        ],
        if (canEdit)
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          ),
      ],
      child: BoCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SearchField(
                  onSubmitted: (v) {
                    _q = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Langue',
                  value: _lang,
                  options: const {'fra': 'Français', 'ses': 'Sonray'},
                  onChanged: (v) {
                    _lang = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Domaine',
                  value: _domain,
                  options: domainLabels,
                  onChanged: (v) {
                    _domain = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Campagne',
                  value: _campaign,
                  options: {
                    for (final c in _campaigns)
                      c['id'] as String: c['name'] as String,
                  },
                  onChanged: (v) {
                    _campaign = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<bool>(
                  label: 'État',
                  value: _active,
                  options: const {true: 'Actives', false: 'Désactivées'},
                  onChanged: (v) {
                    _active = v;
                    _load(reset: true);
                  },
                ),
                FilterChip(
                  label: const Text('Signalées'),
                  selected: _reported,
                  onSelected: (v) {
                    _reported = v;
                    _load(reset: true);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth),
                  child: DataTable(
                    headingRowColor: WidgetStatePropertyAll(
                      AppColors.sableDark.withValues(alpha: 0.6),
                    ),
                    onSelectAll: (v) => setState(
                      () => v == true
                          ? _selected.addAll(
                              _items.map((e) => e['id'] as String),
                            )
                          : _selected.clear(),
                    ),
                    columns: const [
                      DataColumn(label: Text('Texte')),
                      DataColumn(label: Text('Langue')),
                      DataColumn(label: Text('Domaine')),
                      DataColumn(label: Text('Origine')),
                      DataColumn(label: Text('Prio.'), numeric: true),
                      DataColumn(label: Text('Traduites')),
                      DataColumn(label: Text('Signal.'), numeric: true),
                      DataColumn(label: Text('Active')),
                      DataColumn(label: Text('')),
                    ],
                    rows: [
                      for (final s in _items)
                        DataRow(
                          selected: _selected.contains(s['id']),
                          onSelectChanged: (v) => setState(
                            () => v == true
                                ? _selected.add(s['id'])
                                : _selected.remove(s['id']),
                          ),
                          cells: [
                            DataCell(
                              SizedBox(
                                width: 380,
                                child: Text(
                                  s['text'],
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(Text(s['lang'])),
                            DataCell(Text(domainLabels[s['domain']] ?? '—')),
                            DataCell(Text(s['origin'])),
                            DataCell(Text('${s['priority']}')),
                            DataCell(
                              Text(
                                '${s['completed_count']} / ${s['target_count']}',
                              ),
                            ),
                            DataCell(
                              Text(
                                '${s['report_count']}',
                                style: TextStyle(
                                  color: s['report_count'] > 0
                                      ? AppColors.danger
                                      : null,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(
                              Switch(
                                value: s['active'],
                                onChanged: canEdit
                                    ? (v) async {
                                        await boGuard(
                                          context,
                                          () => ref.read(boApiProvider).patch(
                                            '/admin/sources/${s['id']}',
                                            {'active': v},
                                          ),
                                        );
                                        setState(() => s['active'] = v);
                                      }
                                    : null,
                              ),
                            ),
                            DataCell(
                              canEdit
                                  ? IconButton(
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => _edit(s),
                                    )
                                  : const SizedBox(),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_cursor != null)
              TextButton(
                onPressed: _loading ? null : () => _load(),
                child: const Text('Afficher plus'),
              ),
            if (_loading) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

// =============================================================================================
// Phrases de contrôle et glossaire (F-BO-03)
// =============================================================================================

class ControlsPage extends ConsumerStatefulWidget {
  const ControlsPage({super.key});
  @override
  ConsumerState<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends ConsumerState<ControlsPage> {
  late Future _future = _fetch();
  Future _fetch() => ref.read(boApiProvider).get('/admin/controls');

  Future<void> _create() async {
    String kind = 'translate', lang = 'fra';
    String? domain;
    String decision = 'validate';
    bool entry = false;
    double tolerance = 0.25;
    final source = TextEditingController(),
        answers = TextEditingController(),
        shown = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nouvelle phrase de contrôle'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'translate',
                        label: Text('Traduction'),
                        icon: Icon(Icons.translate),
                      ),
                      ButtonSegment(
                        value: 'review',
                        label: Text('Validation'),
                        icon: Icon(Icons.fact_check),
                      ),
                    ],
                    selected: {kind},
                    onSelectionChanged: (v) => set(() => kind = v.first),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'fra',
                        label: Text('Source française'),
                      ),
                      ButtonSegment(value: 'ses', label: Text('Source sonray')),
                    ],
                    selected: {lang},
                    onSelectionChanged: (v) => set(() => lang = v.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: source,
                    decoration: const InputDecoration(
                      labelText: 'Phrase source',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: domain,
                    decoration: const InputDecoration(labelText: 'Domaine'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('—')),
                      for (final e in domainLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => set(() => domain = v),
                  ),
                  const SizedBox(height: 12),
                  if (kind == 'translate') ...[
                    TextField(
                      controller: answers,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Réponses attendues (une par ligne)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tolérance (distance d\'édition admise) : ${(tolerance * 100).round()} %',
                    ),
                    Slider(
                      value: tolerance,
                      max: 0.6,
                      divisions: 12,
                      onChanged: (v) => set(() => tolerance = v),
                    ),
                    CheckboxListTile(
                      value: entry,
                      onChanged: (v) => set(() => entry = v ?? false),
                      title: const Text('Utiliser au test d\'entrée'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ] else ...[
                    TextField(
                      controller: shown,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Traduction présentée au validateur',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'validate',
                          label: Text('À valider'),
                        ),
                        ButtonSegment(
                          value: 'reject',
                          label: Text('À rejeter'),
                        ),
                      ],
                      selected: {decision},
                      onSelectionChanged: (v) => set(() => decision = v.first),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/controls', {
        'kind': kind,
        'source_lang': lang,
        'source_text': source.text,
        'domain': domain,
        'expected_answers': answers.text
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'tolerance': tolerance,
        'entry_test': entry,
        if (kind == 'review') 'shown_translation': shown.text,
        if (kind == 'review') 'expected_decision': decision,
      }),
      success: 'Phrase de contrôle créée',
    );
    setState(() => _future = _fetch());
  }

  @override
  Widget build(BuildContext context) {
    return BoPage(
      title: 'Phrases de contrôle',
      subtitle: 'Réponses connues, insérées à l\'insu des contributeurs (≈ 1 sur 20) pour mesurer la fiabilité',
      actions: [
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.add),
          label: const Text('Ajouter'),
        ),
      ],
      child: FutureBuilder(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = List<Map<String, dynamic>>.from(
            (snap.data as List).map((e) => Map<String, dynamic>.from(e)),
          );
          return BoCard(
            child: BoTable(
              columns: const [
                'Type',
                'Source',
                'Attendu',
                'Tolérance',
                'Test d\'entrée',
                'Réponses',
                'Score moyen',
                'Active',
              ],
              rows: [
                for (final c in items)
                  [
                    Pill(
                      c['kind'] == 'translate' ? 'Traduction' : 'Validation',
                      color: c['kind'] == 'translate'
                          ? AppColors.banco
                          : AppColors.fleuveDeep,
                    ),
                    SizedBox(
                      width: 260,
                      child: Text(
                        c['source_text'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: Text(
                        c['kind'] == 'translate'
                            ? (c['expected_answers'] as List).join(' | ')
                            : '${c['shown_translation']} › ${c['expected_decision'] == 'validate' ? 'valider' : 'rejeter'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      c['kind'] == 'translate'
                          ? '${((c['tolerance'] as num) * 100).round()} %'
                          : '—',
                    ),
                    Icon(
                      c['entry_test'] == true ? Icons.check : Icons.remove,
                      color: c['entry_test'] == true
                          ? AppColors.success
                          : AppColors.muted,
                    ),
                    Text('${c['answers']}'),
                    Text(
                      c['avg_score'] == null
                          ? '—'
                          : fmtPct(c['avg_score'], digits: 0),
                    ),
                    Switch(
                      value: c['active'],
                      onChanged: (v) async {
                        await boGuard(
                          context,
                          () => ref.read(boApiProvider).patch(
                            '/admin/controls/${c['id']}',
                            {'active': v},
                          ),
                        );
                        setState(() => _future = _fetch());
                      },
                    ),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class GlossaryPage extends ConsumerStatefulWidget {
  const GlossaryPage({super.key});
  @override
  ConsumerState<GlossaryPage> createState() => _GlossaryPageState();
}

class _GlossaryPageState extends ConsumerState<GlossaryPage> {
  String _q = '';
  late Future _future = _fetch();
  Future _fetch() =>
      ref.read(boApiProvider).get('/admin/glossary', query: {'q': _q});

  Future<void> _edit([Map<String, dynamic>? g]) async {
    final ses = TextEditingController(text: g?['ses_term']),
        fra = TextEditingController(text: g?['fra_term']),
        note = TextEditingController(text: g?['note']);
    String? domain = g?['domain'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(g == null ? 'Nouvelle entrée' : 'Modifier l\'entrée'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: fra,
                  decoration: const InputDecoration(
                    labelText: 'Terme français',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ses,
                  decoration: const InputDecoration(
                    labelText: 'Traduction de référence (sonray)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: domain,
                  decoration: const InputDecoration(labelText: 'Domaine'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('—')),
                    for (final e in domainLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => set(() => domain = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note (affichée dans l\'infobulle)',
                  ),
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
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final body = {
      'ses_term': ses.text,
      'fra_term': fra.text,
      'domain': domain,
      'note': note.text.isEmpty ? null : note.text,
    };
    await boGuard(
      context,
      () => g == null
          ? ref.read(boApiProvider).post('/admin/glossary', body)
          : ref.read(boApiProvider).patch('/admin/glossary/${g['id']}', body),
      success: 'Glossaire mis à jour',
    );
    setState(() => _future = _fetch());
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = ref.watch(boSessionProvider).user!.has('linguist');
    return BoPage(
      title: 'Glossaire',
      subtitle: 'Traductions de référence affichées en infobulle pendant la traduction',
      actions: [
        SearchField(
          onSubmitted: (v) => setState(() {
            _q = v;
            _future = _fetch();
          }),
        ),
        if (canEdit)
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          ),
      ],
      child: FutureBuilder(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = List<Map<String, dynamic>>.from(
            (snap.data as List).map((e) => Map<String, dynamic>.from(e)),
          );
          return BoCard(
            child: BoTable(
              columns: const ['Français', 'Sonray', 'Domaine', 'Note', ''],
              rows: [
                for (final g in items)
                  [
                    Text(
                      g['fra_term'],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(g['ses_term']),
                    Text(domainLabels[g['domain']] ?? '—'),
                    SizedBox(
                      width: 300,
                      child: Text(
                        g['note'] ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (canEdit)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _edit(g),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              if (await boConfirm(
                                context,
                                'Supprimer',
                                'Supprimer « ${g['fra_term']} » ?',
                                danger: true,
                              )) {
                                if (!context.mounted) return;
                                await boGuard(
                                  context,
                                  () => ref
                                      .read(boApiProvider)
                                      .delete('/admin/glossary/${g['id']}'),
                                );
                                setState(() => _future = _fetch());
                              }
                            },
                          ),
                        ],
                      )
                    else
                      const SizedBox(),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}
