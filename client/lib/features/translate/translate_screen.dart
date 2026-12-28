import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/models.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/text_tools.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/duplicates.dart';
import '../../widgets/sonray_field.dart';
import '../../widgets/sync_badge.dart';

/// Traduction guidée (F-TRA-01 à F-TRA-07) : fonctionne hors connexion sur les lots téléchargés.
class TranslateScreen extends ConsumerStatefulWidget {
  const TranslateScreen({super.key});
  @override
  ConsumerState<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends ConsumerState<TranslateScreen> {
  String _direction = 'fra-ses';
  String? _domain;
  List<Task> _queue = [];
  bool _loading = true;
  int _done = 0;
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  DateTime? _shownAt;
  DateTime? _firstKeyAt;

  @override
  void initState() {
    super.initState();
    _init();
    _ctrl.addListener(_saveDraft);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_saveDraft);
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final store = ref.read(storeProvider);
    _direction = await store.read('direction') ?? 'fra-ses';
    _domain = await store.read('domain');
    await _load();
  }

  Future<void> _load({bool fetch = true}) async {
    setState(() => _loading = true);
    final store = ref.read(storeProvider);
    var tasks = await store.openTasks(
      'translate',
      direction: _direction,
      domain: _domain,
    );
    if (tasks.isEmpty && fetch) {
      try {
        await ref
            .read(syncProvider.notifier)
            .prefetch(direction: _direction, domain: _domain);
      } catch (_) {}
      tasks = await store.openTasks(
        'translate',
        direction: _direction,
        domain: _domain,
      );
    }
    if (!mounted) return;
    setState(() {
      _queue = tasks;
      _loading = false;
    });
    _onShow();
  }

  Future<void> _onShow() async {
    _shownAt = DateTime.now();
    _firstKeyAt = null;
    if (_queue.isEmpty) return;
    final draft = await ref
        .read(storeProvider)
        .read('draft.translate.${_queue.first.id}');
    _ctrl.text = draft ?? '';
  }

  void _saveDraft() {
    if (_queue.isEmpty) return;
    ref
        .read(storeProvider)
        .write(
          'draft.translate.${_queue.first.id}',
          _ctrl.text.isEmpty ? null : _ctrl.text,
        );
  }

  Future<void> _setFilter({
    String? direction,
    String? domain,
    bool clearDomain = false,
  }) async {
    final store = ref.read(storeProvider);
    if (direction != null) {
      _direction = direction;
      await store.write('direction', direction);
    }
    if (clearDomain || domain != null) {
      _domain = clearDomain ? null : domain;
      await store.write('domain', _domain);
    }
    await _load();
  }

  Future<void> _advance() async {
    final t = _queue.first;
    await ref.read(storeProvider).closeTask(t.id);
    await ref.read(storeProvider).write('draft.translate.${t.id}', null);
    setState(() {
      _queue = _queue.sublist(1);
      _ctrl.clear();
    });
    await ref.read(syncProvider.notifier).refreshCounts();
    if (_queue.isEmpty) {
      await _load();
    } else {
      _onShow();
    }
  }

  bool _submitting = false;

  Future<void> _submit() async {
    if (_submitting) return;
    _submitting = true;
    try {
      await _doSubmit();
    } finally {
      _submitting = false;
    }
  }

  Future<void> _doSubmit() async {
    final l = context.l;
    final t = _queue.first;
    final cfg = ref.read(configProvider);
    final check = liveCheck(
      _ctrl.text,
      lang: t.targetLang,
      source: t.sourceText,
      maxChars: cfg.maxChars,
    );
    if (!check.ok) {
      HapticFeedback.heavyImpact();
      showSnack(
        context,
        switch (check.blocking!) {
          Blocking.empty => l.blockEmpty,
          Blocking.identical => l.blockIdentical,
          Blocking.tooLong => l.blockTooLong,
        },
        icon: Icons.block,
        color: AppColors.danger,
      );
      return;
    }
    final typingMs = DateTime.now()
        .difference(_firstKeyAt ?? _shownAt ?? DateTime.now())
        .inMilliseconds;
    final text = _ctrl.text.trim();
    final dup = await checkDuplicates(
      ref,
      taskId: t.id,
      ses: t.targetLang == 'ses' ? text : null,
      fra: t.targetLang == 'fra' ? text : null,
    );
    if (!mounted) return;
    if (dup != null && dup.any) {
      final choice = await showDuplicatesDialog(context, {'': (text, dup)});
      if (choice != DupChoice.send || !mounted) return;
    }
    await ref.read(syncProvider.notifier).enqueue('translation', {
      'task_id': t.id,
      'text': _ctrl.text.trim(),
      'typing_ms': typingMs,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    HapticFeedback.lightImpact();
    _done++;
    if (!mounted) return;
    final online = ref.read(syncProvider).online;
    showSnack(
      context,
      online ? l.translateThanks : l.translateQueued,
      icon: online ? Icons.check_circle : Icons.cloud_queue,
      color: online ? AppColors.success : AppColors.fleuveDeep,
    );
    await _advance();
    if (_done % 10 == 0 && mounted && _queue.isNotEmpty) _batchDone();
  }

  Future<void> _skip() async {
    await ref.read(syncProvider.notifier).enqueue('skip', {
      'task_id': _queue.first.id,
    });
    await _advance();
  }

  Future<void> _report() async {
    final l = context.l;
    final cfg = ref.read(configProvider);
    String reason = cfg.reportReasons.first;
    final comment = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.reportTitle, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: reason,
                onChanged: (v) => set(() => reason = v!),
                child: Column(
                  children: [
                    for (final r in cfg.reportReasons)
                      RadioListTile<String>(
                        value: r,
                        title: Text(l.report(r)),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              TextField(
                controller: comment,
                decoration: InputDecoration(labelText: l.reportComment),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.send),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(syncProvider.notifier).enqueue('report', {
      'task_id': _queue.first.id,
      'reason': reason,
      if (comment.text.isNotEmpty) 'comment': comment.text,
    });
    if (mounted) showSnack(context, l.reportSent, icon: Icons.flag);
    await _advance();
  }

  void _batchDone() {
    final l = context.l;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.celebration_rounded,
          size: 48,
          color: AppColors.mil,
        ),
        title: Text(l.translateBatchDone),
        content: Text(
          l.translateBatchDoneBody(_done),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.pop();
            },
            child: Text(l.translateStop),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.translateContinue),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final cfg = ref.watch(configProvider);
    final online = ref.watch(syncProvider.select((s) => s.online));
    return Scaffold(
      appBar: AppBar(
        title: Text(l.translateTitle),
        actions: [
          const SyncBadge(),
          IconButton(
            tooltip: l.guideOpen,
            onPressed: () => context.push('/guide'),
            icon: const Icon(Icons.menu_book_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 'fra-ses',
                      label: Text(l.dirFraSes),
                      icon: const Icon(Icons.translate, size: 16),
                    ),
                    ButtonSegment(value: 'ses-fra', label: Text(l.dirSesFra)),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) => _setFilter(direction: s.first),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: Text(l.allDomains),
                  selected: _domain == null,
                  onSelected: (_) => _setFilter(clearDomain: true),
                ),
                for (final d in cfg.domains) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(l.domain(d['code'])),
                    selected: _domain == d['code'],
                    onSelected: (_) => _setFilter(domain: d['code']),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _queue.isEmpty
                ? EmptyState(
                    icon: online
                        ? Icons.inbox_rounded
                        : Icons.cloud_off_rounded,
                    title: online ? l.translateEmpty : l.syncOffline,
                    body: online
                        ? l.translateEmptyBody
                        : l.translateOfflineEmpty,
                    action: OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: Text(l.retry),
                    ),
                  )
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0.15, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: _TaskView(
                      key: ValueKey(_queue.first.id),
                      task: _queue.first,
                      controller: _ctrl,
                      focusNode: _focus,
                      remaining: _queue.length,
                      done: _done,
                      onFirstKey: () => _firstKeyAt ??= DateTime.now(),
                    ),
                  ),
          ),
          if (!_loading && _queue.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    IconButton.outlined(
                      tooltip: l.translateReport,
                      onPressed: _report,
                      icon: const Icon(Icons.flag_outlined),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _skip,
                        child: Text(l.translateSkip, maxLines: 1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.send_rounded),
                        label: Text(l.translateSubmit),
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

class _TaskView extends StatelessWidget {
  final Task task;
  final TextEditingController controller;
  final FocusNode focusNode;
  final int remaining;
  final int done;
  final VoidCallback onFirstKey;
  const _TaskView({
    super.key,
    required this.task,
    required this.controller,
    required this.focusNode,
    required this.remaining,
    required this.done,
    required this.onFirstKey,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Row(
          children: [
            if (task.domain != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.fleuveDeep.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l.domain(task.domain),
                  style: const TextStyle(
                    color: AppColors.fleuveDeep,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            const Spacer(),
            Text(
              l.translateProgress(done + 1, done + remaining),
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: kGradientFleuve,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.fleuveDeep.withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.format_quote_rounded, color: AppColors.mil),
                  const SizedBox(width: 6),
                  Text(
                    l.translateSource,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.copy_rounded,
                      color: Colors.white54,
                      size: 18,
                    ),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: task.sourceText)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _GlossaryText(text: task.sourceText, glossary: task.glossary),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SonrayField(
          controller: controller,
          focusNode: focusNode,
          lang: task.targetLang,
          source: task.sourceText,
          label: l.translateYour(
            task.targetLang == 'ses' ? l.langSes : l.langFra,
          ),
          onFirstKey: onFirstKey,
        ),
      ],
    );
  }
}

/// Termes du glossaire soulignés ; infobulle avec la traduction de référence (F-TRA-06).
class _GlossaryText extends StatelessWidget {
  final String text;
  final List<Map<String, dynamic>> glossary;
  const _GlossaryText({required this.text, required this.glossary});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: AppFonts.display,
      color: Colors.white,
      fontSize: 23,
      fontWeight: FontWeight.w700,
      height: 1.35,
    );
    if (glossary.isEmpty) return SelectableText(text, style: style);
    final spans = <InlineSpan>[];
    final lower = text.toLowerCase();
    var i = 0;
    while (i < text.length) {
      Map<String, dynamic>? hit;
      for (final g in glossary) {
        final term = (g['term'] as String).toLowerCase();
        if (term.isNotEmpty &&
            lower.startsWith(term, i) &&
            (i == 0 || !RegExp(r'\w', unicode: true).hasMatch(text[i - 1])) &&
            (i + term.length >= text.length ||
                !RegExp(
                  r'\w',
                  unicode: true,
                ).hasMatch(text[i + term.length]))) {
          hit = g;
          break;
        }
      }
      if (hit != null) {
        final len = (hit['term'] as String).length;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Tooltip(
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 4),
              richMessage: TextSpan(
                children: [
                  TextSpan(
                    text: '${hit['translation']}\n',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  TextSpan(
                    text: hit['note'] ?? context.l.glossaryHint,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              child: Text(
                text.substring(i, i + len),
                style: style.copyWith(
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationColor: AppColors.mil,
                  decorationThickness: 2,
                ),
              ),
            ),
          ),
        );
        i += len;
      } else {
        spans.add(TextSpan(text: text[i]));
        i++;
      }
    }
    return Text.rich(TextSpan(style: style, children: spans));
  }
}
