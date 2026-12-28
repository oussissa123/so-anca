import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sonray_field.dart';
import '../../widgets/sync_badge.dart';

/// Validation (F-VAL-01 à F-VAL-06) : l'auteur et les avis des autres ne sont jamais montrés.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});
  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  List<Task> _queue = [];
  bool _loading = true;
  String? _perceived;
  DateTime _shownAt = DateTime.now();
  int _done = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final me = ref.read(sessionProvider).me;
    if (me == null || !me.isValidator) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final store = ref.read(storeProvider);
    var tasks = await store.openTasks('review');
    if (tasks.isEmpty) {
      try {
        await ref.read(syncProvider.notifier).prefetch();
      } catch (_) {}
      tasks = await store.openTasks('review');
    }
    if (!mounted) return;
    setState(() {
      _queue = tasks;
      _loading = false;
      _perceived = null;
      _shownAt = DateTime.now();
    });
  }

  Future<void> _decide(
    String decision, {
    String? reason,
    Map<String, String>? edits,
    String? comment,
  }) async {
    final t = _queue.first;
    await ref.read(syncProvider.notifier).enqueue('review', {
      'task_id': t.id,
      'decision': decision,
      'reason': ?reason,
      'edits': ?edits,
      'comment': ?comment,
      'perceived_variety': ?_perceived,
      'duration_ms': DateTime.now().difference(_shownAt).inMilliseconds,
    });
    await ref.read(storeProvider).closeTask(t.id);
    HapticFeedback.lightImpact();
    _done++;
    if (!mounted) return;
    showSnack(
      context,
      context.l.reviewDone,
      color: decision == 'reject'
          ? AppColors.danger
          : (decision == 'dont_know'
                ? AppColors.fleuveDeep
                : AppColors.success),
    );
    setState(() {
      _queue = _queue.sublist(1);
      _perceived = null;
      _shownAt = DateTime.now();
    });
    await ref.read(syncProvider.notifier).refreshCounts();
    if (_queue.isEmpty) _load();
  }

  /// Groupe de doublons présumés : le validateur garde une, plusieurs ou toutes les contributions.
  Future<void> _decideDuplicates(List<String> keep) async {
    final t = _queue.first;
    await ref.read(syncProvider.notifier).enqueue('review', {
      'task_id': t.id,
      'decision': 'duplicates',
      'keep': keep,
      'duration_ms': DateTime.now().difference(_shownAt).inMilliseconds,
    });
    await ref.read(storeProvider).closeTask(t.id);
    HapticFeedback.lightImpact();
    _done++;
    if (!mounted) return;
    showSnack(context, context.l.reviewDone, color: AppColors.success);
    setState(() {
      _queue = _queue.sublist(1);
      _perceived = null;
      _shownAt = DateTime.now();
    });
    await ref.read(syncProvider.notifier).refreshCounts();
    if (_queue.isEmpty) _load();
  }

  Future<void> _reject() async {
    final l = context.l;
    final cfg = ref.read(configProvider);
    final comment = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                l.reviewRejectTitle,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final r in cfg.rejectReasons)
                    ListTile(
                      leading: const Icon(
                        Icons.radio_button_unchecked,
                        color: AppColors.danger,
                      ),
                      title: Text(l.reason(r)),
                      onTap: () => Navigator.pop(ctx, r),
                    ),
                ],
              ),
            ),
            TextField(
              controller: comment,
              decoration: InputDecoration(labelText: l.reportComment),
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
    if (reason != null) {
      await _decide(
        'reject',
        reason: reason,
        comment: comment.text.isEmpty ? null : comment.text,
      );
    }
  }

  Future<void> _correct() async {
    final l = context.l;
    final t = _queue.first;
    final ctrls = {
      for (final side in t.editable)
        side: TextEditingController(text: side == 'ses' ? t.ses : t.fra),
    };
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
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
                l.reviewCorrectTitle,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                l.reviewCorrectHelp,
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              for (final e in ctrls.entries) ...[
                SonrayField(
                  controller: e.value,
                  lang: e.key,
                  label: e.key == 'ses' ? l.langSes : l.langFra,
                  minLines: 2,
                  autofocus: true,
                  source: e.key == 'ses' ? t.fra : t.ses,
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
    if (ok == true) {
      await _decide(
        'correct',
        edits: {for (final e in ctrls.entries) e.key: e.value.text},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = ref.watch(sessionProvider).me;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.reviewTitle),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 12), child: SyncBadge()),
        ],
      ),
      body: me?.isValidator != true
          ? EmptyState(
              icon: Icons.lock_outline_rounded,
              title: l.actionReview,
              body: l.reviewLocked,
            )
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _queue.isEmpty
          ? EmptyState(
              icon: Icons.task_alt_rounded,
              title: l.reviewEmpty,
              body: l.reviewEmptyBody,
              action: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: Text(l.retry),
              ),
            )
          : _queue.first.raw['target_type'] == 'duplicates'
          ? _DuplicatesCard(
              key: ValueKey(_queue.first.id),
              task: _queue.first,
              done: _done,
              remaining: _queue.length,
              onDecide: _decideDuplicates,
            )
          : Column(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.96, end: 1.0).animate(a),
                        child: c,
                      ),
                    ),
                    child: _ReviewCard(
                      key: ValueKey(_queue.first.id),
                      task: _queue.first,
                      perceived: _perceived,
                      onPerceived: (v) => setState(() => _perceived = v),
                      done: _done,
                      remaining: _queue.length,
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.success,
                            ),
                            onPressed: () => _decide('validate'),
                            icon: const Icon(Icons.check_rounded),
                            label: Text(l.reviewValidate),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: const BorderSide(
                                    color: AppColors.danger,
                                  ),
                                ),
                                onPressed: _reject,
                                icon: const Icon(Icons.close_rounded),
                                label: Text(l.reviewReject, maxLines: 1),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _correct,
                                icon: const Icon(Icons.edit_rounded),
                                label: Text(l.reviewCorrect, maxLines: 1),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => _decide('dont_know'),
                          icon: const Icon(Icons.help_outline_rounded),
                          label: Text(
                            '${l.reviewDontKnow} · ${l.reviewDontKnowDesc}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ReviewCard extends ConsumerWidget {
  final Task task;
  final String? perceived;
  final ValueChanged<String?> onPerceived;
  final int done;
  final int remaining;
  const _ReviewCard({
    super.key,
    required this.task,
    required this.perceived,
    required this.onPerceived,
    required this.done,
    required this.remaining,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final cfg = ref.watch(configProvider);
    final isMono = task.fra == null;
    final source = task.originLang == 'fra' ? task.fra : task.ses;
    final translation = task.originLang == 'fra' ? task.ses : task.fra;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isMono ? l.reviewMonoIntro : l.reviewIntro,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(
              l.translateProgress(done + 1, done + remaining),
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (task.flags.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in task.flags)
                Chip(
                  avatar: const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  label: Text(l.flag(f), style: const TextStyle(fontSize: 12)),
                  backgroundColor: AppColors.warning.withValues(alpha: 0.1),
                  side: BorderSide.none,
                ),
            ],
          ),
        const SizedBox(height: 8),
        if (!isMono)
          _bubble(
            context,
            l.reviewSource,
            source ?? '',
            task.originLang,
            AppColors.fleuveDeep.withValues(alpha: 0.06),
            AppColors.fleuveDeep,
          ),
        const SizedBox(height: 10),
        _bubble(
          context,
          isMono ? l.langSes : l.reviewTranslation,
          isMono ? (task.ses ?? '') : (translation ?? ''),
          isMono ? 'ses' : (task.originLang == 'fra' ? 'ses' : 'fra'),
          AppColors.banco.withValues(alpha: 0.07),
          AppColors.banco,
          big: true,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.place_outlined, color: AppColors.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.reviewPerceived,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (task.declaredVariety != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 34),
                    child: Text(
                      l.reviewDeclared(l.variety(task.declaredVariety)),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 26),
                  child: DropdownButton<String?>(
                    value: perceived,
                    isExpanded: true,
                    underline: const SizedBox(),
                    borderRadius: BorderRadius.circular(14),
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(l.reviewPerceivedSame),
                      ),
                      for (final v in cfg.varieties)
                        DropdownMenuItem(value: v, child: Text(l.variety(v))),
                    ],
                    onChanged: onPerceived,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bubble(
    BuildContext context,
    String label,
    String text,
    String lang,
    Color bg,
    Color fg, {
    bool big = false,
  }) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: fg.withValues(alpha: 0.15)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              lang.toUpperCase(),
              style: TextStyle(
                color: fg.withValues(alpha: 0.6),
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SelectableText(
          text,
          style: TextStyle(
            fontSize: big ? 22 : 18,
            fontWeight: big ? FontWeight.w700 : FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    ),
  );
}

class _DuplicatesCard extends StatefulWidget {
  final Task task;
  final int done;
  final int remaining;
  final Future<void> Function(List<String> keep) onDecide;
  const _DuplicatesCard({
    super.key,
    required this.task,
    required this.done,
    required this.remaining,
    required this.onDecide,
  });
  @override
  State<_DuplicatesCard> createState() => _DuplicatesCardState();
}

class _DuplicatesCardState extends State<_DuplicatesCard> {
  late final List<Map<String, dynamic>> _members =
      List<Map<String, dynamic>>.from(
        (widget.task.raw['members'] ?? const []).map(
          (e) => Map<String, dynamic>.from(e),
        ),
      );
  late final Set<String> _keep = {
    for (final m in _members)
      if (m['validated'] == true) m['id'] as String,
  };
  bool _busy = false;

  Future<void> _submit(List<String> keep) async {
    if (keep.isEmpty) {
      showSnack(
        context,
        context.l.reviewDupNeedOne,
        icon: Icons.block,
        color: AppColors.danger,
      );
      return;
    }
    setState(() => _busy = true);
    await widget.onDecide(keep);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Row(
                children: [
                  const Icon(Icons.copy_all_rounded, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.reviewDupIntro,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    l.translateProgress(
                      widget.done + 1,
                      widget.done + widget.remaining,
                    ),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l.reviewDupHelp,
                style: const TextStyle(color: AppColors.muted, height: 1.35),
              ),
              const SizedBox(height: 12),
              for (final m in _members)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _member(context, m),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                    ),
                    onPressed: _busy ? null : () => _submit(_keep.toList()),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l.reviewDupConfirm),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _submit([
                          for (final m in _members) m['id'] as String,
                        ]),
                  icon: const Icon(Icons.done_all_rounded),
                  label: Text(l.reviewDupKeepAll),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _member(BuildContext context, Map<String, dynamic> m) {
    final l = context.l;
    final id = m['id'] as String;
    final locked = m['validated'] == true;
    final kept = _keep.contains(id);
    return Material(
      color: kept
          ? AppColors.success.withValues(alpha: 0.07)
          : AppColors.danger.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: (kept ? AppColors.success : AppColors.danger).withValues(
            alpha: 0.25,
          ),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: locked
            ? null
            : () => setState(() => kept ? _keep.remove(id) : _keep.add(id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: kept,
                onChanged: locked
                    ? null
                    : (v) => setState(
                        () => v == true ? _keep.add(id) : _keep.remove(id),
                      ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          kept ? l.reviewDupKeep : l.reason('duplicate'),
                          style: TextStyle(
                            color: kept ? AppColors.success : AppColors.danger,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        const Spacer(),
                        StatusChip(m['status'] ?? 'in_review'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      m['ses'] ?? '',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (m['fra'] != null) ...[
                      const SizedBox(height: 4),
                      SelectableText(
                        m['fra'],
                        style: const TextStyle(
                          color: AppColors.fleuveDeep,
                          fontSize: 15,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
