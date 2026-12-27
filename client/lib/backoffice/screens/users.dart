import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/countries.dart';
import '../../core/theme.dart';
import '../bo_core.dart';

/// Gestion des utilisateurs : recherche, rôles, suspension, historique, fiabilité (F-BO-01).
class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});
  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  String _q = '';
  String? _role;
  String? _status;
  final _items = <Map<String, dynamic>>[];
  String? _cursor;
  int _total = 0;
  bool _loading = false;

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
    setState(() => _loading = true);
    final res = await boGuard(
      context,
      () => ref
          .read(boApiProvider)
          .get(
            '/admin/users',
            query: {
              'q': _q,
              'role': ?_role,
              'status': ?_status,
              'cursor': ?_cursor,
              'limit': 50,
            },
          ),
    );
    if (res != null) {
      setState(() {
        _items.addAll(
          List<Map<String, dynamic>>.from(
            (res['items'] as List).map((e) => Map<String, dynamic>.from(e)),
          ),
        );
        _cursor = res['next_cursor'];
        _total = res['total'];
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _createStaff() async {
    final pseudo = TextEditingController(),
        email = TextEditingController(),
        pwd = TextEditingController();
    final roles = <String>{'linguist'};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text("Ajouter un membre de l'équipe"),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pseudo,
                  decoration: const InputDecoration(labelText: 'Pseudonyme'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(
                    labelText: 'E-mail (facultatif)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pwd,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mot de passe initial (≥ 10 caractères)',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final r in [
                      'linguist',
                      'moderator',
                      'admin',
                      'validator',
                    ])
                      FilterChip(
                        label: Text(roleLabels[r]!),
                        selected: roles.contains(r),
                        onSelected: (s) =>
                            set(() => s ? roles.add(r) : roles.remove(r)),
                      ),
                  ],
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
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final res = await boGuard(
      context,
      () => ref.read(boApiProvider).post('/admin/staff', {
        'pseudonym': pseudo.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'password': pwd.text,
        'roles': roles.toList(),
      }),
    );
    if (res != null && mounted) {
      await _showTotp(context, res['totp_secret'], res['totp_uri']);
      _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(boSessionProvider).user!;
    return BoPage(
      title: 'Utilisateurs',
      subtitle: '$_total comptes',
      actions: [
        if (me.has('admin'))
          FilledButton.icon(
            onPressed: _createStaff,
            icon: const Icon(Icons.person_add_alt),
            label: const Text("Membre de l'équipe"),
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
                  hint: 'Pseudonyme…',
                  onSubmitted: (v) {
                    _q = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Rôle',
                  value: _role,
                  options: roleLabels,
                  onChanged: (v) {
                    _role = v;
                    _load(reset: true);
                  },
                ),
                DropFilter<String>(
                  label: 'Statut',
                  value: _status,
                  options: const {
                    'active': 'Actif',
                    'suspended': 'Suspendu',
                    'deleted': 'Supprimé',
                  },
                  onChanged: (v) {
                    _status = v;
                    _load(reset: true);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            BoTable(
              columns: const [
                'Pseudonyme',
                'Rôles',
                'Statut',
                'Fiabilité',
                'Variété / région',
                'Inscription',
                'Dernière activité',
              ],
              onTap: (i) => showUserDetail(
                context,
                ref,
                _items[i]['id'],
              ).then((_) => _load(reset: true)),
              rows: [
                for (final u in _items)
                  [
                    Text(
                      u['pseudonym'],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final r in List<String>.from(
                          u['roles'],
                        ).where((r) => r != 'contributor'))
                          Pill(roleLabels[r] ?? r),
                      ],
                    ),
                    Pill(
                      u['status'] == 'active'
                          ? 'Actif'
                          : (u['status'] == 'suspended'
                                ? 'Suspendu'
                                : 'Supprimé'),
                      color: u['status'] == 'active'
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                    _ReliabilityBar(
                      ((u['reliability'] ?? 0) as num).toDouble(),
                    ),
                    Text(
                      '${varietyLabels[u['variety']] ?? '—'} · ${u['region'] ?? '—'}',
                    ),
                    Text(fmtDate(u['created_at'], time: false)),
                    Text(fmtDate(u['last_active_at'])),
                  ],
              ],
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

class _ReliabilityBar extends StatelessWidget {
  final double v;
  const _ReliabilityBar(this.v);
  @override
  Widget build(BuildContext context) {
    final c = v >= 0.8
        ? AppColors.success
        : (v >= 0.5 ? AppColors.warning : AppColors.danger);
    return SizedBox(
      width: 120,
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 6,
                color: c,
                backgroundColor: c.withValues(alpha: 0.15),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            v.toStringAsFixed(2),
            style: TextStyle(color: c, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

Future<void> _showTotp(BuildContext context, String secret, String uri) =>
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Secret TOTP à enregistrer'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Ajoutez ce secret dans une application d'authentification (Aegis, Google Authenticator…). Il ne sera plus affiché.",
              ),
              const SizedBox(height: 12),
              SelectableText(
                secret,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                uri,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Clipboard.setData(ClipboardData(text: uri)),
            icon: const Icon(Icons.copy),
            label: const Text("Copier l'URI"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("C'est noté"),
          ),
        ],
      ),
    );

Future<void> showUserDetail(BuildContext context, WidgetRef ref, String id) =>
    showDialog(
      context: context,
      builder: (_) => _UserDialog(id: id),
    );

class _UserDialog extends ConsumerStatefulWidget {
  final String id;
  const _UserDialog({required this.id});
  @override
  ConsumerState<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends ConsumerState<_UserDialog> {
  Map<String, dynamic>? _u;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).get('/admin/users/${widget.id}'),
    );
    if (r != null && mounted) setState(() => _u = Map<String, dynamic>.from(r));
  }

  Future<void> _patch(Map<String, dynamic> body, String ok) async {
    final r = await boGuard(
      context,
      () => ref.read(boApiProvider).patch('/admin/users/${widget.id}', body),
      success: ok,
    );
    if (r != null && mounted) setState(() => _u = Map<String, dynamic>.from(r));
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(boSessionProvider).user!;
    final u = _u;
    return Dialog(
      insetPadding: const EdgeInsets.all(32),
      child: SizedBox(
        width: 980,
        height: 720,
        child: u == null
            ? const Center(child: CircularProgressIndicator())
            : DefaultTabController(
                length: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 12, 0),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.banco,
                            child: Text(
                              u['pseudonym'][0].toUpperCase(),
                              style: const TextStyle(
                                fontFamily: AppFonts.display,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u['pseudonym'],
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                Text(
                                  '${u['email'] ?? 'pas d\'e-mail'} · ${u['phone_masked'] ?? 'pas de téléphone'}${u['phone_country'] != null ? ' (${countryName(u['phone_country'])})' : ''} · ${varietyLabels[u['variety']] ?? '—'}, ${u['region'] ?? '—'} (${u['country'] == null ? '—' : countryName(u['country'])})',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                  ),
                                ),
                                Text(
                                  'Langue natale : ${u['native_lang'] ?? '—'} · Origine : ${_originText(u['origin'])}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _ReliabilityBar(
                            ((u['reliability'] ?? 0) as num).toDouble(),
                          ),
                          IconButton(
                            tooltip: 'Recalculer la fiabilité',
                            onPressed: () async {
                              await boGuard(
                                context,
                                () => ref
                                    .read(boApiProvider)
                                    .post(
                                      '/admin/users/${widget.id}/recompute',
                                    ),
                                success: 'Score recalculé',
                              );
                              _load();
                            },
                            icon: const Icon(Icons.calculate_outlined),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Rôles :',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          for (final r in [
                            'validator',
                            'linguist',
                            'moderator',
                            'admin',
                          ])
                            FilterChip(
                              label: Text(roleLabels[r]!),
                              selected: List<String>.from(u['roles'])
                                  .contains(r),
                              onSelected:
                                  me.has('admin') && u['status'] != 'deleted'
                                  ? (s) {
                                      final roles = List<String>.from(
                                        u['roles'],
                                      );
                                      s ? roles.add(r) : roles.remove(r);
                                      _patch({
                                        'roles': roles,
                                      }, 'Rôles mis à jour');
                                    }
                                  : null,
                            ),
                          const SizedBox(width: 16),
                          if (u['status'] == 'active')
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.danger,
                              ),
                              onPressed: () async {
                                final reason = TextEditingController();
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Suspendre le compte'),
                                    content: TextField(
                                      controller: reason,
                                      decoration: const InputDecoration(
                                        labelText: 'Motif',
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Annuler'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Suspendre'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  _patch(
                                    {
                                      'status': 'suspended',
                                      'reason': reason.text,
                                    },
                                    'Compte suspendu — ses avis sont annulés (RG-13)',
                                  );
                                }
                              },
                              icon: const Icon(Icons.block),
                              label: const Text('Suspendre'),
                            )
                          else if (u['status'] == 'suspended')
                            FilledButton.icon(
                              onPressed: () => _patch({
                                'status': 'active',
                              }, 'Compte réactivé'),
                              icon: const Icon(Icons.check),
                              label: Text(
                                'Réactiver (${u['suspended_reason'] ?? ''})',
                              ),
                            ),
                          if (u['has_password'] == true && me.has('admin'))
                            TextButton.icon(
                              onPressed: () async {
                                final r = await boGuard(
                                  context,
                                  () => ref
                                      .read(boApiProvider)
                                      .post(
                                        '/admin/users/${widget.id}/reset-totp',
                                      ),
                                );
                                if (r != null && context.mounted) {
                                  _showTotp(
                                    context,
                                    r['totp_secret'],
                                    r['totp_uri'],
                                  );
                                }
                              },
                              icon: const Icon(Icons.key),
                              label: const Text('Réinitialiser le TOTP'),
                            ),
                          if (me.has('admin') && u['status'] != 'deleted')
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger,
                              ),
                              onPressed: () async {
                                if (await boConfirm(
                                  context,
                                  'Supprimer le compte',
                                  'Le compte et ses données personnelles seront effacés définitivement. '
                                      'Ses textes restent dans le corpus, rattachés au compte « système ».',
                                  danger: true,
                                )) {
                                  if (!context.mounted) return;
                                  final r = await boGuard(
                                    context,
                                    () => ref
                                        .read(boApiProvider)
                                        .delete('/admin/users/${widget.id}'),
                                    success: 'Compte supprimé',
                                  );
                                  if (r != null && context.mounted) {
                                    Navigator.pop(context);
                                  }
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Supprimer'),
                            ),
                        ],
                      ),
                    ),
                    const TabBar(
                      tabs: [
                        Tab(text: 'Statistiques'),
                        Tab(text: 'Contributions'),
                        Tab(text: 'Avis'),
                        Tab(text: 'Contrôles et alertes'),
                        Tab(text: 'Historique'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _stats(u),
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              BoTable(
                                columns: const [
                                  'Texte',
                                  'Type',
                                  'Statut',
                                  'Motif',
                                  'Date',
                                ],
                                rows: [
                                  for (final c
                                      in List<Map<String, dynamic>>.from(
                                        (u['contributions'] as List).map(
                                          (e) => Map<String, dynamic>.from(e),
                                        ),
                                      ))
                                    [
                                      SizedBox(
                                        width: 380,
                                        child: Text(
                                          '${c['ses']}${c['fra'] != null ? '\n${c['fra']}' : ''}',
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        c['type'] == 'pair' ? 'Paire' : 'Mono',
                                      ),
                                      StatusPill(c['status']),
                                      Text(
                                        reasonLabels[c['reason']] ??
                                            (c['reason'] ?? ''),
                                      ),
                                      Text(fmtDate(c['created_at'])),
                                    ],
                                ],
                              ),
                            ],
                          ),
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              BoTable(
                                columns: const [
                                  'Décision',
                                  'Effet',
                                  'Motif',
                                  'Annulé',
                                  'Date',
                                ],
                                rows: [
                                  for (final r
                                      in List<Map<String, dynamic>>.from(
                                        (u['reviews'] as List).map(
                                          (e) => Map<String, dynamic>.from(e),
                                        ),
                                      ))
                                    [
                                      Text(r['decision']),
                                      Text(r['effective']),
                                      Text(reasonLabels[r['reason']] ?? '—'),
                                      Text(
                                        r['canceled'] == true ? 'oui' : 'non',
                                      ),
                                      Text(fmtDate(r['created_at'])),
                                    ],
                                ],
                              ),
                            ],
                          ),
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              const Text(
                                'Phrases de contrôle',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              BoTable(
                                columns: const [
                                  'Score',
                                  'Réussi',
                                  'Contexte',
                                  'Date',
                                ],
                                rows: [
                                  for (final c
                                      in List<Map<String, dynamic>>.from(
                                        (u['controls'] as List).map(
                                          (e) => Map<String, dynamic>.from(e),
                                        ),
                                      ))
                                    [
                                      Text('${c['score']}'),
                                      Icon(
                                        c['passed'] == true
                                            ? Icons.check
                                            : Icons.close,
                                        color: c['passed'] == true
                                            ? AppColors.success
                                            : AppColors.danger,
                                      ),
                                      Text(c['context']),
                                      Text(fmtDate(c['created_at'])),
                                    ],
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Alertes de modération',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              BoTable(
                                columns: const [
                                  'Type',
                                  'Détail',
                                  'Statut',
                                  'Date',
                                ],
                                rows: [
                                  for (final f
                                      in List<Map<String, dynamic>>.from(
                                        (u['flags'] as List).map(
                                          (e) => Map<String, dynamic>.from(e),
                                        ),
                                      ))
                                    [
                                      Text(f['kind']),
                                      Text('${f['detail']}'),
                                      Text(f['status']),
                                      Text(fmtDate(f['created_at'])),
                                    ],
                                ],
                              ),
                            ],
                          ),
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              BoTable(
                                columns: const ['Action', 'Détail', 'Date'],
                                rows: [
                                  for (final h
                                      in List<Map<String, dynamic>>.from(
                                        (u['history'] as List).map(
                                          (e) => Map<String, dynamic>.from(e),
                                        ),
                                      ))
                                    [
                                      Text(h['action']),
                                      SizedBox(
                                        width: 420,
                                        child: Text(
                                          '${h['payload']}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(fmtDate(h['created_at'])),
                                    ],
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _stats(Map<String, dynamic> u) {
    final s = Map<String, dynamic>.from(u['stats']);
    final items = [
      ('Envoyées', s['sent']),
      ('Validées', s['validated']),
      ('En attente', s['pending']),
      ('Rejetées', s['rejected']),
      ('Avis donnés', s['reviews']),
      ('Contrôles', s['controls']),
      ('Série actuelle', s['streak']),
      ('Jours actifs', s['active_days']),
      ('Points', s['points']),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, value) in items)
              Container(
                width: 170,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.sable,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$value',
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(label, style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Motifs de rejet : ${(Map<String, dynamic>.from(s['rejected_reasons'])).entries.map((e) => '${reasonLabels[e.key] ?? e.key} (${e.value})').join(', ')}',
        ),
        const SizedBox(height: 8),
        Text(
          'Badges : ${List<Map<String, dynamic>>.from((s['badges'] as List).map((e) => Map<String, dynamic>.from(e))).where((b) => b['earned'] == true).map((b) => b['label']).join(', ')}',
        ),
      ],
    );
  }
}

String _originText(dynamic origin) {
  final o = Map<String, dynamic>.from(origin ?? const {});
  final parts = [
    o['village'],
    o['commune'],
    o['cercle'],
    o['region'],
    if (o['country'] != null) countryName(o['country']),
  ].whereType<String>().where((s) => s.isNotEmpty).toList();
  return parts.isEmpty ? '—' : parts.join(', ');
}
