import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../bo_core.dart';
import '../download.dart';

// =============================================================================================
// Campagnes et partenaires (F-BO-06)
// =============================================================================================

class CampaignsAdminPage extends ConsumerStatefulWidget {
  const CampaignsAdminPage({super.key});
  @override
  ConsumerState<CampaignsAdminPage> createState() => _CampaignsAdminPageState();
}

class _CampaignsAdminPageState extends ConsumerState<CampaignsAdminPage> {
  late Future _future = _fetch();
  Future _fetch() => ref.read(boApiProvider).get('/admin/campaigns');

  Future<void> _edit([Map<String, dynamic>? c]) async {
    final name = TextEditingController(text: c?['name']),
        desc = TextEditingController(text: c?['description']),
        partner = TextEditingController(text: c?['partner']);
    final code = TextEditingController(text: c?['referral_code']),
        goal = TextEditingController(text: '${c?['goal'] ?? 500}');
    final targetN = TextEditingController(
      text: '${(c?['params'] ?? {})['target_count'] ?? ''}',
    );
    String? kind = c?['partner_kind'], domain = c?['domain'];
    DateTime? ends = c?['ends_at'] == null
        ? null
        : DateTime.parse(c!['ends_at']);
    bool active = c?['active'] ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(c == null ? 'Nouvelle campagne' : 'Modifier la campagne'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nom'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: desc,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: partner,
                          decoration: const InputDecoration(
                            labelText: 'Partenaire',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: kind,
                          decoration: const InputDecoration(
                            labelText: 'Type de partenaire',
                          ),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('—')),
                            DropdownMenuItem(
                              value: 'universite',
                              child: Text('Université'),
                            ),
                            DropdownMenuItem(
                              value: 'association',
                              child: Text('Association'),
                            ),
                            DropdownMenuItem(
                              value: 'radio',
                              child: Text('Radio'),
                            ),
                            DropdownMenuItem(
                              value: 'autre',
                              child: Text('Autre'),
                            ),
                          ],
                          onChanged: (v) => set(() => kind = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: code,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Code de parrainage (auto si vide)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: goal,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Objectif collectif (validées)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: domain,
                          decoration: const InputDecoration(
                            labelText: 'Domaine ciblé',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Tous'),
                            ),
                            for (final e in domainLabels.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (v) => set(() => domain = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: targetN,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'N traductions par phrase (facultatif)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: Text(
                      ends == null
                          ? 'Sans date de fin'
                          : 'Fin : ${fmtDate(ends!.toIso8601String(), time: false)}',
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 730),
                          ),
                          initialDate:
                              ends ??
                              DateTime.now().add(const Duration(days: 30)),
                        );
                        if (d != null) set(() => ends = d);
                      },
                      child: const Text('Choisir'),
                    ),
                  ),
                  SwitchListTile(
                    value: active,
                    onChanged: (v) => set(() => active = v),
                    title: const Text('Active'),
                    contentPadding: EdgeInsets.zero,
                  ),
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
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final body = {
      'name': name.text,
      'description': desc.text.isEmpty ? null : desc.text,
      'partner': partner.text.isEmpty ? null : partner.text,
      'partner_kind': kind,
      'domain': domain,
      'referral_code': code.text.isEmpty ? null : code.text,
      'goal_count': int.tryParse(goal.text) ?? 500,
      'ends_at': ends?.toUtc().toIso8601String(),
      'active': active,
      'params': {
        if (int.tryParse(targetN.text) != null)
          'target_count': int.parse(targetN.text),
      },
    };
    await boGuard(
      context,
      () => c == null
          ? ref.read(boApiProvider).post('/admin/campaigns', body)
          : ref.read(boApiProvider).patch('/admin/campaigns/${c['id']}', body),
      success: 'Campagne enregistrée',
    );
    setState(() => _future = _fetch());
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = ref.watch(boSessionProvider).user!.has('moderator');
    return BoPage(
      title: 'Campagnes et partenaires',
      actions: [
        if (canEdit)
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle campagne'),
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
          if (items.isEmpty) {
            return const BoCard(child: Text('Aucune campagne.'));
          }
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final c in items)
                SizedBox(
                  width: 440,
                  child: BoCard(
                    title: c['name'],
                    actions: [
                      Pill(
                        c['active'] == true ? 'Active' : 'Inactive',
                        color: c['active'] == true
                            ? AppColors.success
                            : AppColors.muted,
                      ),
                      if (canEdit)
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(c),
                        ),
                    ],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['partner'] ?? 'Sans partenaire'} · code ',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        Row(
                          children: [
                            SelectableText(
                              c['referral_code'],
                              style: const TextStyle(
                                fontFamily: AppFonts.display,
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                                letterSpacing: 2,
                                color: AppColors.banco,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.copy, size: 18),
                              onPressed: () => Clipboard.setData(
                                ClipboardData(text: c['referral_code']),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: ((c['progress']['ratio'] ?? 0) as num)
                                .toDouble(),
                            minHeight: 10,
                            color: AppColors.fleuve,
                            backgroundColor: AppColors.fleuve.withValues(
                              alpha: 0.12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${c['progress']['validated']} / ${c['progress']['goal']} validées · ${c['progress']['members']} participants · ${c['sources']} phrases dédiées',
                        ),
                        Text(
                          'Du ${fmtDate(c['starts_at'], time: false)} ${c['ends_at'] == null ? '' : 'au ${fmtDate(c['ends_at'], time: false)}'}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12.5,
                          ),
                        ),
                        if ((c['groups'] as List).isNotEmpty) ...[
                          const Divider(height: 20),
                          const Text(
                            'Classement des groupes',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          for (final g in (c['groups'] as List).take(5))
                            Text(
                              '${g['rank']}. ${g['group']} — ${g['validated']} validées, ${g['members']} membres',
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================================
// Imports (F-IMP-01 à F-IMP-05)
// =============================================================================================

class ImportsPage extends ConsumerStatefulWidget {
  const ImportsPage({super.key});
  @override
  ConsumerState<ImportsPage> createState() => _ImportsPageState();
}

class _ImportsPageState extends ConsumerState<ImportsPage> {
  late Future _future = _fetch();
  Future _fetch() => ref.read(boApiProvider).get('/admin/imports');

  static const kinds = {
    'mono_ses': 'Monolingue sonray',
    'parallel': 'Parallèle sonray–français',
    'source_fra': 'Phrases sources françaises',
    'source_ses': 'Phrases sources sonray',
  };

  @override
  Widget build(BuildContext context) {
    return BoPage(
      title: 'Imports',
      subtitle:
          'CSV, TSV, JSONL ou TXT · provenance et accord écrit obligatoires',
      actions: [
        FilledButton.icon(
          onPressed: () async {
            final done = await showDialog<bool>(
              context: context,
              builder: (_) => const _ImportWizard(),
            );
            if (done == true) setState(() => _future = _fetch());
          },
          icon: const Icon(Icons.upload_file),
          label: const Text('Nouvel import'),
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
                'Fichier',
                'Type',
                'Source / ayant droit',
                'Licence',
                'Circuit',
                'Statut',
                'Lignes',
                'Importées',
                'Erreurs',
                'Date',
                '',
              ],
              rows: [
                for (final b in items)
                  [
                    Text(
                      b['filename'],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(kinds[b['kind']] ?? b['kind']),
                    SizedBox(
                      width: 200,
                      child: Text(
                        '${b['source']}\n${b['rights_holder']} · ${b['agreement_ref']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(b['license']),
                    Text(
                      b['circuit'] == 'validated'
                          ? 'Validé d\'office'
                          : 'Validation croisée',
                    ),
                    Pill(
                      b['status'],
                      color: switch (b['status']) {
                        'done' => AppColors.success,
                        'failed' || 'canceled' => AppColors.danger,
                        _ => AppColors.warning,
                      },
                    ),
                    Text('${b['row_count']}'),
                    Text('${b['imported_count']}'),
                    TextButton(
                      onPressed: b['error_count'] == 0
                          ? null
                          : () => showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Rapport d\'erreurs'),
                                content: SizedBox(
                                  width: 420,
                                  height: 400,
                                  child: ListView(
                                    children: [
                                      for (final e in b['errors'])
                                        Text(
                                          'Ligne ${e['line']} : ${e['error']}',
                                        ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Fermer'),
                                  ),
                                ],
                              ),
                            ),
                      child: Text('${b['error_count']}'),
                    ),
                    Text(fmtDate(b['created_at'])),
                    b['status'] == 'done'
                        ? TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: () async {
                              if (await boConfirm(
                                context,
                                'Annuler le lot',
                                'Les éléments importés seront retirés (impossible si déjà exportés).',
                                danger: true,
                              )) {
                                if (!context.mounted) return;
                                await boGuard(
                                  context,
                                  () => ref
                                      .read(boApiProvider)
                                      .post('/admin/imports/${b['id']}/cancel'),
                                  success: 'Lot annulé',
                                );
                                setState(() => _future = _fetch());
                              }
                            },
                            child: const Text('Annuler'),
                          )
                        : const SizedBox(),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ImportWizard extends ConsumerStatefulWidget {
  const _ImportWizard();
  @override
  ConsumerState<_ImportWizard> createState() => _ImportWizardState();
}

class _ImportWizardState extends ConsumerState<_ImportWizard> {
  int _step = 0;
  String _kind = 'parallel';
  PlatformFile? _file;
  PlatformFile? _agreement;
  List<int>? _fileBytes;
  List<int>? _agreementBytes;
  Map<String, dynamic>? _preview;
  final _source = TextEditingController(),
      _holder = TextEditingController(),
      _ref = TextEditingController(),
      _license = TextEditingController(text: 'CC-BY-4.0');
  String _circuit = 'review';
  String? _domain;
  bool _busy = false;

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['csv', 'tsv', 'jsonl', 'ndjson', 'txt'],
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    setState(() {
      _file = f;
      _fileBytes = bytes;
      _preview = null;
    });
    await _doPreview();
  }

  Future<void> _doPreview() async {
    setState(() => _busy = true);
    final form = FormData.fromMap({
      'kind': _kind,
      'file': MultipartFile.fromBytes(_fileBytes!, filename: _file!.name),
    });
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/imports/preview', form),
    );
    if (mounted) {
      setState(() {
        _preview = r == null ? null : Map<String, dynamic>.from(r);
        _busy = false;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final form = FormData.fromMap({
      'kind': _kind,
      'source': _source.text,
      'rights_holder': _holder.text,
      'agreement_ref': _ref.text,
      'license': _license.text,
      'circuit': _circuit,
      'domain': ?_domain,
      'file': MultipartFile.fromBytes(_fileBytes!, filename: _file!.name),
      'agreement_file': MultipartFile.fromBytes(
        _agreementBytes!,
        filename: _agreement!.name,
      ),
    });
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/imports', form),
      success: 'Import lancé en tâche de fond',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  bool get _provenanceOk =>
      _source.text.trim().isNotEmpty &&
      _holder.text.trim().isNotEmpty &&
      _ref.text.trim().isNotEmpty &&
      _license.text.trim().isNotEmpty &&
      _agreement != null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvel import'),
      content: SizedBox(
        width: 760,
        height: 520,
        child: Stepper(
          currentStep: _step,
          type: StepperType.horizontal,
          controlsBuilder: (_, _) => const SizedBox(),
          steps: [
            Step(
              title: const Text('Fichier et aperçu'),
              isActive: _step >= 0,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in _ImportsPageState.kinds.entries)
                        ChoiceChip(
                          label: Text(e.value),
                          selected: _kind == e.key,
                          onSelected: (_) {
                            setState(() => _kind = e.key);
                            if (_file != null) _doPreview();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.attach_file),
                    label: Text(
                      _file?.name ??
                          'Choisir un fichier (CSV, TSV, JSONL, TXT)',
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Colonnes reconnues : ses, fra, text, domain, priority, mt_output, document. TXT : une phrase par ligne (ou sonray⇥français).',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        Pill('${_preview!['total']} lignes'),
                        Pill(
                          '${_preview!['valid']} valides',
                          color: AppColors.success,
                        ),
                        Pill(
                          '${_preview!['invalid']} en erreur',
                          color: AppColors.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 230,
                      child: ListView(
                        children: [
                          for (final s in _preview!['sample'])
                            ListTile(
                              dense: true,
                              leading: Text('${s['line']}'),
                              title: Text(s['ses'] ?? s['text'] ?? ''),
                              subtitle: s['fra'] == null
                                  ? null
                                  : Text(s['fra']),
                            ),
                          for (final e in _preview!['errors'])
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.error_outline,
                                color: AppColors.danger,
                              ),
                              title: Text('Ligne ${e['line']} : ${e['error']}'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Step(
              title: const Text('Provenance'),
              isActive: _step >= 1,
              content: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _source,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Source *',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _holder,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Ayant droit *',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ref,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Référence de l\'accord écrit *',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _license,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Licence *',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final f = await FilePicker.pickFile();
                      if (f == null) return;
                      final bytes = await f.readAsBytes();
                      setState(() {
                        _agreement = f;
                        _agreementBytes = bytes;
                      });
                    },
                    icon: const Icon(Icons.description_outlined),
                    label: Text(
                      _agreement?.name ?? 'Joindre le document d\'accord *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: _domain,
                    decoration: const InputDecoration(
                      labelText: 'Domaine par défaut',
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('—')),
                      for (final e in domainLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _domain = v),
                  ),
                ],
              ),
            ),
            Step(
              title: const Text('Circuit'),
              isActive: _step >= 2,
              content: RadioGroup<String>(
                groupValue: _circuit,
                onChanged: (v) => setState(() => _circuit = v!),
                child: const Column(
                  children: [
                    RadioListTile(
                      value: 'review',
                      title: Text('Validation croisée'),
                      subtitle: Text(
                        'Les éléments entrent dans la file de validation des bénévoles.',
                      ),
                    ),
                    RadioListTile(
                      value: 'validated',
                      title: Text('Validé d\'office (source de référence)'),
                      subtitle: Text(
                        'À réserver aux corpus de qualité vérifiée.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              _step == 0 ? Navigator.pop(context) : setState(() => _step--),
          child: Text(_step == 0 ? 'Annuler' : 'Retour'),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : switch (_step) {
                  0 =>
                    (_preview != null && _preview!['valid'] > 0)
                        ? () => setState(() => _step = 1)
                        : null,
                  1 => _provenanceOk ? () => setState(() => _step = 2) : null,
                  _ => _submit,
                },
          child: Text(_step < 2 ? 'Suivant' : 'Lancer l\'import'),
        ),
      ],
    );
  }
}

// =============================================================================================
// Exports versionnés (F-BO-07, § 8)
// =============================================================================================

class ExportsPage extends ConsumerStatefulWidget {
  const ExportsPage({super.key});
  @override
  ConsumerState<ExportsPage> createState() => _ExportsPageState();
}

class _ExportsPageState extends ConsumerState<ExportsPage> {
  late Future _future = _fetch();
  Future _fetch() => ref.read(boApiProvider).get('/admin/exports');

  Future<void> _create() async {
    final types = <String>{'pair', 'mono'};
    final domains = <String>{};
    final varieties = <String>{};
    bool includeTest = false;
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nouvel export JSONL'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Seules les contributions validées sont exportées. Identifiants contributeurs hachés (EX-02).',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Types',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in const {
                      'pair': 'Paires',
                      'mono': 'Monolingues',
                    }.entries)
                      FilterChip(
                        label: Text(t.value),
                        selected: types.contains(t.key),
                        onSelected: (s) => set(
                          () => s ? types.add(t.key) : types.remove(t.key),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Domaines (tous si aucun)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final d in domainLabels.entries)
                      FilterChip(
                        label: Text(d.value),
                        selected: domains.contains(d.key),
                        onSelected: (s) => set(
                          () => s ? domains.add(d.key) : domains.remove(d.key),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Variétés (toutes si aucune)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final v in varietyLabels.entries)
                      FilterChip(
                        label: Text(v.value),
                        selected: varieties.contains(v.key),
                        onSelected: (s) => set(
                          () => s
                              ? varieties.add(v.key)
                              : varieties.remove(v.key),
                        ),
                      ),
                  ],
                ),
                CheckboxListTile(
                  value: includeTest,
                  onChanged: (v) => set(() => includeTest = v ?? false),
                  title: const Text(
                    'Inclure les phrases réservées au jeu de test (export d\'évaluation)',
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
                TextField(
                  controller: notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes pour le CHANGELOG',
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
              child: const Text('Générer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/exports', {
        'types': types.toList(),
        if (domains.isNotEmpty) 'domains': domains.toList(),
        if (varieties.isNotEmpty) 'varieties': varieties.toList(),
        'include_test': includeTest,
        if (notes.text.isNotEmpty) 'notes': notes.text,
      }),
      success: 'Export généré',
    );
    setState(() => _future = _fetch());
  }

  @override
  Widget build(BuildContext context) {
    return BoPage(
      title: 'Exports du corpus',
      subtitle: 'Archive : corpus.jsonl, manifest.json (comptes, filtres, SHA-256, schéma), CHANGELOG.md, CREDITS.md',
      actions: [
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Nouvel export'),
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
                'Version',
                'Statut',
                'Paires',
                'Mono',
                'Nouveaux',
                'Retirés',
                'SHA-256',
                'Filtres',
                'Date',
                '',
              ],
              rows: [
                for (final e in items)
                  [
                    Text(
                      e['version'],
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Pill(
                      e['status'],
                      color: e['status'] == 'done'
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                    Text('${e['counts']['pair'] ?? '—'}'),
                    Text('${e['counts']['mono'] ?? '—'}'),
                    Text('${e['counts']['new'] ?? '—'}'),
                    Text('${e['counts']['withdrawn'] ?? '—'}'),
                    Tooltip(
                      message: e['checksum'] ?? '',
                      child: Text(
                        (e['checksum'] ?? '—').toString().substring(
                          0,
                          ((e['checksum'] ?? '—') as String).length.clamp(
                            0,
                            12,
                          ),
                        ),
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: Text(
                        jsonEncode(e['filters']),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    Text(fmtDate(e['created_at'])),
                    e['status'] == 'done'
                        ? IconButton(
                            tooltip: 'Télécharger',
                            icon: const Icon(Icons.download),
                            onPressed: () async {
                              final bytes = await boGuard(
                                context,
                                () => ref
                                    .read(boApiProvider)
                                    .bytes(
                                      '/admin/exports/${e['id']}/download',
                                    ),
                              );
                              if (bytes != null) {
                                saveBytes(
                                  bytes,
                                  '${e['version']}.zip',
                                  'application/zip',
                                );
                              }
                            },
                          )
                        : const SizedBox(),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================================
// Paramètres et textes légaux (F-BO-08)
// =============================================================================================

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  Map<String, dynamic>? _values;
  final _ctrls = <String, TextEditingController>{};

  static const groups = {
    'Validation (RG-01 à RG-03)': {
      'reviews_to_decide': 'Avis concordants pour trancher',
      'reviews_max_before_arbitration': 'Avis avant arbitrage',
      'minor_edit_threshold': 'Seuil de correction mineure (0–1)',
    },
    'Fiabilité (RG-10 à RG-12)': {
      'reliability_window': 'Fenêtre d\'évaluations',
      'reliability_control_weight': 'Poids des contrôles (0–1)',
      'validator_min_validated':
          'Contributions validées pour devenir validateur',
      'validator_grant_score': 'Score d\'accès validateur',
      'validator_revoke_score': 'Score de retrait validateur',
      'suspend_score': 'Score de suspension',
      'suspend_min_controls': 'Contrôles minimum avant suspension',
    },
    'Distribution et contrôles': {
      'control_rate': 'Taux de phrases de contrôle (0–1)',
      'default_target_count': 'Traductions par phrase (N)',
      'batch_size': 'Taille d\'un lot',
      'assignment_days': 'Durée de réservation (jours)',
      'entry_test_size': 'Phrases du test d\'entrée',
      'entry_test_pass_score': 'Score de réussite du test',
      'audit_sample_rate': 'Taux d\'échantillonnage d\'audit',
    },
    'Limites et contrôles automatiques': {
      'daily_cap': 'Plafond quotidien (RG-20)',
      'max_chars': 'Caractères max par phrase',
      'min_words': 'Mots minimum',
      'ratio_min': 'Rapport de longueur min',
      'ratio_max': 'Rapport de longueur max',
      'mt_similarity_threshold': 'Seuil de similarité TA',
      'min_typing_ms_per_sentence': 'Temps de saisie minimum (ms)',
      'burst_window_s': 'Fenêtre de rafale (s)',
      'burst_max': 'Contributions max par rafale',
    },
    'Doublons (part des mots communs, 0–1)': {
      'duplicate_warn_threshold': 'Seuil d\'alerte (avant envoi)',
      'duplicate_block_threshold': 'Seuil de doublon (refus / départage)',
    },
    'Application': {
      'min_app_version': 'Version minimale de l\'application',
      'maintenance_message': 'Message de maintenance (vide = aucun)',
    },
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).get('/admin/settings'),
    );
    if (r == null || !mounted) return;
    final v = Map<String, dynamic>.from(r['values']);
    for (final g in groups.values) {
      for (final k in g.keys) {
        _ctrls[k] = TextEditingController(text: '${v[k] ?? ''}');
      }
    }
    _ctrls['special_chars'] = TextEditingController(
      text: (v['special_chars'] as List).join(' '),
    );
    _ctrls['reference_alphabet'] = TextEditingController(
      text: v['reference_alphabet'],
    );
    setState(() => _values = v);
  }

  Future<void> _save() async {
    final out = <String, dynamic>{};
    for (final g in groups.values) {
      for (final k in g.keys) {
        final orig = _values![k];
        final txt = _ctrls[k]!.text.trim();
        out[k] = orig is int
            ? int.tryParse(txt) ?? orig
            : (orig is double
                  ? double.tryParse(txt.replaceAll(',', '.')) ?? orig
                  : txt);
      }
    }
    out['special_chars'] = _ctrls['special_chars']!.text
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    out['reference_alphabet'] = _ctrls['reference_alphabet']!.text;
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).put('/admin/settings', {'values': out}),
      success: 'Paramètres enregistrés (journalisés)',
    );
    if (r != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(boSessionProvider).user!.has('admin');
    return DefaultTabController(
      length: 2,
      child: BoPage(
        title: 'Paramètres',
        scroll: false,
        actions: [
          if (admin)
            FilledButton.icon(
              onPressed: _values == null ? null : _save,
              icon: const Icon(Icons.save),
              label: const Text('Enregistrer'),
            ),
        ],
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Seuils et alphabet'),
                Tab(text: 'Textes légaux et guide'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                children: [
                  _values == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          children: [
                            BoCard(
                              title: 'Saisie (F-CLA-01) — modifiable sans mise à jour de l\'application',
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _ctrls['special_chars'],
                                    enabled: admin,
                                    style: const TextStyle(fontSize: 20),
                                    decoration: const InputDecoration(
                                      labelText: 'Barre de caractères spéciaux (séparés par des espaces)',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _ctrls['reference_alphabet'],
                                    enabled: admin,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Alphabet de référence (avertissement hors alphabet)',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            for (final g in groups.entries) ...[
                              BoCard(
                                title: g.key,
                                child: Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  children: [
                                    for (final f in g.value.entries)
                                      SizedBox(
                                        width: 300,
                                        child: TextField(
                                          controller: _ctrls[f.key],
                                          enabled: admin,
                                          decoration: InputDecoration(
                                            labelText: f.value,
                                            helperText: f.key,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ],
                        ),
                  _LegalEditor(enabled: admin),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalEditor extends ConsumerStatefulWidget {
  final bool enabled;
  const _LegalEditor({required this.enabled});
  @override
  ConsumerState<_LegalEditor> createState() => _LegalEditorState();
}

class _LegalEditorState extends ConsumerState<_LegalEditor> {
  late Future _future = ref.read(boApiProvider).get('/admin/legal');
  static const types = {
    'terms': 'Conditions d\'utilisation',
    'license': 'Licence',
    'privacy': 'Politique de données',
    'guide': 'Guide orthographique',
    'faq': 'FAQ',
  };

  Future<void> _edit(
    String type,
    String lang,
    Map<String, dynamic>? current,
  ) async {
    final version = TextEditingController(text: current?['version'] ?? '1.0'),
        title = TextEditingController(text: current?['title'] ?? types[type]),
        body = TextEditingController(text: current?['body'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${types[type]} (${lang == 'fr' ? 'français' : 'sonray'})'),
        content: SizedBox(
          width: 720,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: version,
                      decoration: const InputDecoration(labelText: 'Version'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: title,
                      decoration: const InputDecoration(labelText: 'Titre'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: body,
                maxLines: 16,
                decoration: const InputDecoration(labelText: 'Texte'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Une nouvelle version des documents obligatoires impose un nouveau consentement à tous les contributeurs.',
                style: TextStyle(color: AppColors.warning, fontSize: 12.5),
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
            child: const Text('Publier'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/legal', {
        'doc_type': type,
        'version': version.text,
        'lang': lang,
        'title': title.text,
        'body': body.text,
      }),
      success: 'Texte publié',
    );
    setState(() => _future = ref.read(boApiProvider).get('/admin/legal'));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _future,
    builder: (context, snap) {
      if (!snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final docs = List<Map<String, dynamic>>.from(
        (snap.data as List).map((e) => Map<String, dynamic>.from(e)),
      );
      return ListView(
        children: [
          for (final t in types.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: BoCard(
                title: t.value,
                child: Row(
                  children: [
                    for (final lang in ['fr', 'ses']) ...[
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final cur = docs
                                .where(
                                  (d) =>
                                      d['doc_type'] == t.key &&
                                      d['lang'] == lang &&
                                      d['current'] == true,
                                )
                                .firstOrNull;
                            return ListTile(
                              leading: Icon(
                                cur == null
                                    ? Icons.error_outline
                                    : Icons.description_outlined,
                                color: cur == null
                                    ? AppColors.danger
                                    : AppColors.fleuveDeep,
                              ),
                              title: Text(lang == 'fr' ? 'Français' : 'Sonray'),
                              subtitle: Text(
                                cur == null
                                    ? 'Non publié'
                                    : 'v${cur['version']} · ${fmtDate(cur['created_at'], time: false)}',
                              ),
                              trailing: widget.enabled
                                  ? TextButton(
                                      onPressed: () => _edit(t.key, lang, cur),
                                      child: const Text('Modifier'),
                                    )
                                  : null,
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

// =============================================================================================
// Journal d'audit (F-BO-09)
// =============================================================================================

class AuditLogPage extends ConsumerStatefulWidget {
  const AuditLogPage({super.key});
  @override
  ConsumerState<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends ConsumerState<AuditLogPage> {
  String? _action;
  final _items = <Map<String, dynamic>>[];
  String? _cursor;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _items.clear();
      _cursor = null;
    }
    final r = await boGuard(
      context,
      () => ref
          .read(boApiProvider)
          .get(
            '/admin/audit-log',
            query: {'action': ?_action, 'cursor': ?_cursor},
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
  }

  @override
  Widget build(BuildContext context) => BoPage(
    title: 'Journal d\'audit',
    subtitle: 'Actions sensibles : rôles, imports, exports, suppressions, paramètres, connexions',
    actions: [
      DropFilter<String>(
        label: 'Action',
        value: _action,
        options: const {
          'user': 'Utilisateurs',
          'role': 'Rôles auto',
          'import': 'Imports',
          'export': 'Exports',
          'settings': 'Paramètres',
          'legal': 'Textes légaux',
          'audit': 'Audit linguiste',
          'backoffice': 'Connexions',
          'campaign': 'Campagnes',
          'staff': 'Équipe',
        },
        onChanged: (v) {
          _action = v;
          _load(reset: true);
        },
      ),
    ],
    child: BoCard(
      child: Column(
        children: [
          BoTable(
            columns: const ['Date', 'Acteur', 'Action', 'Cible', 'Détail'],
            rows: [
              for (final a in _items)
                [
                  Text(fmtDate(a['created_at'])),
                  Text(a['actor']),
                  Pill(a['action']),
                  Text(a['target'] ?? '—'),
                  SizedBox(
                    width: 420,
                    child: Text(
                      jsonEncode(a['payload']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
            ],
          ),
          if (_cursor != null)
            TextButton(
              onPressed: () => _load(),
              child: const Text('Afficher plus'),
            ),
        ],
      ),
    ),
  );
}
