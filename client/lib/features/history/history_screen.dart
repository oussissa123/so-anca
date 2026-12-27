import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/duplicates.dart';
import '../../widgets/sonray_field.dart';

/// Historique : contributions envoyées, en attente, validées, rejetées avec motif (F-MOT-01).
class HistoryScreen extends ConsumerStatefulWidget {
  final String? initialStatus;
  const HistoryScreen({super.key, this.initialStatus});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen>
    with SingleTickerProviderStateMixin {
  static const _filters = [null, 'pending', 'validated', 'rejected'];
  late final TabController _tabs = TabController(
    length: 4,
    vsync: this,
    initialIndex: _filters.indexOf(widget.initialStatus).clamp(0, 3),
  );
  final _items = <Map<String, dynamic>>[];
  List<OutboxItem> _local = [];
  String? _cursor;
  bool _loading = false;
  bool _end = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) _reload();
    });
    _reload();
  }

  Future<void> _reload() async {
    _items.clear();
    _cursor = null;
    _end = false;
    final store = ref.read(storeProvider);
    _local = [...await store.pending(limit: 200), ...await store.failures()];
    await _more();
  }

  Future<void> _more() async {
    if (_loading || _end) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiProvider)
          .get(
            '/me/contributions',
            query: {
              'status': ?_filters[_tabs.index],
              'cursor': ?_cursor,
              'limit': 30,
            },
          );
      final items = List<Map<String, dynamic>>.from(
        (res['items'] as List).map((e) => Map<String, dynamic>.from(e)),
      );
      setState(() {
        _items.addAll(items);
        _cursor = res['next_cursor'];
        _end = _cursor == null;
      });
    } on ApiException catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<String> _editable(Map<String, dynamic> item) =>
      List<String>.from(item['editable'] ?? const []);

  String _path(Map<String, dynamic> item) =>
      '/me/contributions/${item['type']}/${item['id']}';

  void _replace(Map<String, dynamic> item, Map<String, dynamic>? updated) {
    final i = _items.indexWhere((e) => e['id'] == item['id']);
    if (i < 0) return;
    setState(() {
      if (updated == null) {
        _items.removeAt(i);
      } else {
        _items[i] = updated;
      }
    });
  }

  /// Modification d'une contribution non validée : contrôles et doublons, puis nouvelle validation.
  Future<void> _edit(Map<String, dynamic> item) async {
    final l = context.l;
    final sides = _editable(item);
    final ctrls = {
      for (final side in sides)
        side: TextEditingController(text: item[side] ?? ''),
    };
    while (true) {
      final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.contribEditTitle,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  l.contribEditHelp,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 16),
                for (final side in ['ses', 'fra'])
                  if (ctrls.containsKey(side)) ...[
                    SonrayField(
                      controller: ctrls[side]!,
                      lang: side,
                      label: side == 'ses' ? l.langSes : l.langFra,
                      minLines: 2,
                      source: side == 'ses' ? item['fra'] : item['ses'],
                    ),
                    const SizedBox(height: 12),
                  ] else if (item[side] != null) ...[
                    Text(
                      item[side],
                      style: const TextStyle(color: AppColors.fleuveDeep),
                    ),
                    const SizedBox(height: 12),
                  ],
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.save),
                ),
              ],
            ),
          ),
        ),
      );
      if (ok != true || !mounted) return;
      final edits = {for (final e in ctrls.entries) e.key: e.value.text.trim()};
      final dup = await checkDuplicates(
        ref,
        ses: edits['ses'] ?? item['ses'],
        fra: edits.containsKey('fra') || item['type'] == 'pair'
            ? (edits['fra'] ?? item['fra'])
            : null,
        excludeType: item['type'],
        excludeId: item['id'],
      );
      if (!mounted) return;
      if (dup != null && dup.any) {
        final choice = await showDuplicatesDialog(context, {
          '': (edits['ses'] ?? item['ses'] ?? '', dup),
        });
        if (!mounted) return;
        if (choice != DupChoice.send) continue;
      }
      try {
        final res = await ref.read(apiProvider).patch(_path(item), edits);
        if (!mounted) return;
        _replace(item, Map<String, dynamic>.from(res));
        showSnack(context, l.contribEdited, color: AppColors.success);
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.code == 'duplicate' && e.body['duplicates'] is Map) {
          await showDuplicatesDialog(context, {
            '': (
              edits['ses'] ?? item['ses'] ?? '',
              DupCheck(Map<String, dynamic>.from(e.body['duplicates'])),
            ),
          });
          if (!mounted) return;
          continue;
        }
        showSnack(
          context,
          e.status == 422 ? l.reason(e.code) : e.detail,
          icon: Icons.block,
          color: AppColors.danger,
        );
        if (e.status != 422) return;
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final l = context.l;
    if (!await confirmDialog(
      context,
      l.contribDelete,
      l.contribDeleteConfirm,
      confirm: l.contribDelete,
      danger: true,
    )) {
      return;
    }
    try {
      await ref.read(apiProvider).delete(_path(item));
      if (!mounted) return;
      _replace(item, null);
      showSnack(context, l.contribDeleted);
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(
          context,
          e.detail,
          icon: Icons.block,
          color: AppColors.danger,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final showLocal = _tabs.index == 0 || _tabs.index == 1;
    final local = showLocal
        ? _local
              .where((e) => e.type == 'translation' || e.type == 'text')
              .toList()
        : <OutboxItem>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(l.historyTitle),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: l.historyAll),
            Tab(text: l.historyPending),
            Tab(text: l.historyValidated),
            Tab(text: l.historyRejected),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
            return false;
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (local.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, left: 4),
                  child: Text(
                    l.historyLocal,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final o in local)
                  _Tile(
                    title: o.preview,
                    subtitle: o.type == 'text'
                        ? l.historyKindMono
                        : l.historyKindPair,
                    status: o.status,
                    reason: o.status == 'pending' ? null : l.reason(o.reason),
                  ),
                const SizedBox(height: 12),
              ],
              if (_error != null && _items.isEmpty)
                ErrorView(error: _error!, onRetry: _reload),
              if (_items.isEmpty &&
                  !_loading &&
                  _error == null &&
                  local.isEmpty)
                EmptyState(icon: Icons.history_rounded, title: l.historyEmpty),
              for (var i = 0; i < _items.length; i++)
                FadeSlideIn(
                  index: i % 10,
                  child: _Tile(
                    title: _items[i]['ses'] ?? '',
                    secondary: _items[i]['fra'],
                    subtitle:
                        '${_items[i]['type'] == 'pair' ? l.historyKindPair : l.historyKindMono} · ${formatDate(context, DateTime.parse(_items[i]['created_at']))}${_items[i]['domain'] != null ? ' · ${l.domain(_items[i]['domain'])}' : ''}',
                    status: _items[i]['status'],
                    reason: _items[i]['reason'] == null
                        ? null
                        : l.reason(_items[i]['reason']),
                    note: _items[i]['dup_group'] == true
                        ? l.contribDupGroup
                        : null,
                    onEdit: _editable(_items[i]).isEmpty
                        ? null
                        : () => _edit(_items[i]),
                    onDelete: _editable(_items[i]).isEmpty
                        ? null
                        : () => _delete(_items[i]),
                  ),
                ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String title;
  final String? secondary;
  final String subtitle;
  final String status;
  final String? reason;
  final String? note;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _Tile({
    required this.title,
    this.secondary,
    required this.subtitle,
    required this.status,
    this.reason,
    this.note,
    this.onEdit,
    this.onDelete,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(status),
                if (onEdit != null || onDelete != null)
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_vert, color: AppColors.muted),
                    onSelected: (v) =>
                        v == 'edit' ? onEdit?.call() : onDelete?.call(),
                    itemBuilder: (ctx) => [
                      if (onEdit != null)
                        PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.edit_rounded),
                            title: Text(ctx.l.contribEdit),
                          ),
                        ),
                      if (onDelete != null)
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            title: Text(
                              ctx.l.contribDelete,
                              style: const TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            if (secondary != null) ...[
              const SizedBox(height: 4),
              Text(
                secondary!,
                style: const TextStyle(
                  color: AppColors.fleuveDeep,
                  height: 1.3,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            if (note != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.copy_all_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      note!,
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (reason != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        reason!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
