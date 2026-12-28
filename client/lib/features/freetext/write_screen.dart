import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/text_tools.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/duplicates.dart';
import '../../widgets/sonray_field.dart';

class _Sentence {
  final String id = newId();
  final TextEditingController ses;
  final TextEditingController fra;
  bool showFra;
  _Sentence(String s, [String f = ''])
    : ses = TextEditingController(text: s),
      fra = TextEditingController(text: f),
      showFra = f.isNotEmpty;
}

/// Saisie libre (F-SAI-01 à F-SAI-05) avec brouillon conservé localement.
class WriteScreen extends ConsumerStatefulWidget {
  const WriteScreen({super.key});
  @override
  ConsumerState<WriteScreen> createState() => _WriteScreenState();
}

class _WriteScreenState extends ConsumerState<WriteScreen> {
  int _step = 0;
  final _title = TextEditingController();
  final _text = TextEditingController();
  String _genre = 'conte';
  String? _domain;
  String _authorship = 'oral_tradition';
  List<_Sentence> _sentences = [];
  bool _copyAck = false;
  DateTime? _startedAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restore();
    _text.addListener(() => _startedAt ??= DateTime.now());
  }

  Future<void> _restore() async {
    final raw = await ref.read(storeProvider).read('draft.freetext');
    if (raw == null) return;
    final d = jsonDecode(raw);
    setState(() {
      _title.text = d['title'] ?? '';
      _text.text = d['text'] ?? '';
      _genre = d['genre'] ?? 'conte';
      _domain = d['domain'];
      _authorship = d['authorship'] ?? 'oral_tradition';
    });
    if (mounted && _text.text.isNotEmpty) {
      showSnack(context, context.l.writeDraftRestored, icon: Icons.restore);
    }
  }

  void _saveDraft() {
    ref
        .read(storeProvider)
        .write(
          'draft.freetext',
          jsonEncode({
            'title': _title.text,
            'text': _text.text,
            'genre': _genre,
            'domain': _domain,
            'authorship': _authorship,
          }),
        );
  }

  void _split() {
    _saveDraft();
    setState(() {
      _sentences = splitSentences(_text.text).map(_Sentence.new).toList();
      _step = 1;
    });
  }

  void _merge(int i) {
    if (i == 0) return;
    setState(() {
      final prev = _sentences[i - 1];
      prev.ses.text =
          '${prev.ses.text.trim()} ${_sentences[i].ses.text.trim()}';
      if (_sentences[i].fra.text.isNotEmpty) {
        prev.fra.text =
            '${prev.fra.text.trim()} ${_sentences[i].fra.text.trim()}'.trim();
      }
      _sentences.removeAt(i);
    });
  }

  void _splitAt(int i) {
    final c = _sentences[i].ses;
    final pos = c.selection.baseOffset;
    if (pos <= 0 || pos >= c.text.length) return;
    setState(() {
      final rest = c.text.substring(pos).trim();
      c.text = c.text.substring(0, pos).trim();
      _sentences.insert(i + 1, _Sentence(rest));
    });
  }

  Future<void> _send() async {
    final l = context.l;
    setState(() => _busy = true);
    var sentences = _sentences
        .where((s) => s.ses.text.trim().isNotEmpty)
        .toList();
    // Doublons : textes proches montrés avant l'envoi (en ligne seulement)
    final results = await Future.wait([
      for (final s in sentences)
        checkDuplicates(
          ref,
          ses: s.ses.text.trim(),
          fra: s.showFra && s.fra.text.trim().isNotEmpty
              ? s.fra.text.trim()
              : null,
        ),
    ]);
    if (!mounted) return;
    final checks = <String, (String, DupCheck)>{
      for (var i = 0; i < sentences.length; i++)
        if (results[i] != null)
          l.dupSentenceN(i + 1): (sentences[i].ses.text.trim(), results[i]!),
    };
    final choice = await showDuplicatesDialog(
      context,
      checks,
      allowPartial: true,
    );
    if (!mounted) return;
    if (choice == DupChoice.edit) {
      setState(() {
        _busy = false;
        _step = 1;
      });
      return;
    }
    if (choice == DupChoice.sendWithout) {
      sentences = [
        for (var i = 0; i < sentences.length; i++)
          if (results[i]?.blocked != true) sentences[i],
      ];
    }
    await ref.read(syncProvider.notifier).enqueue('text', {
      'title': _title.text.trim().isEmpty ? null : _title.text.trim(),
      'genre': _genre,
      'domain': _domain,
      'authorship': _authorship,
      'copy_ack': _copyAck,
      'sentences': [
        for (final s in sentences)
          {
            'id': s.id,
            'ses': s.ses.text.trim(),
            if (s.showFra && s.fra.text.trim().isNotEmpty)
              'fra': s.fra.text.trim(),
          },
      ],
      'typing_ms': DateTime.now()
          .difference(_startedAt ?? DateTime.now())
          .inMilliseconds,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    await ref.read(storeProvider).write('draft.freetext', null);
    if (!mounted) return;
    showSnack(context, l.writeSent, color: AppColors.success);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _saveDraft(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.writeTitle),
          actions: [
            if (_step == 0 && _text.text.isNotEmpty)
              IconButton(
                tooltip: l.writeDiscard,
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(storeProvider).write('draft.freetext', null);
                  setState(() {
                    _text.clear();
                    _title.clear();
                  });
                },
              ),
          ],
        ),
        body: Column(
          children: [
            _StepperHeader(
              step: _step,
              labels: [l.writeStep1, l.writeStep2, l.writeStep3],
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(a),
                    child: c,
                  ),
                ),
                child: switch (_step) {
                  0 => _stepText(context),
                  1 => _stepSentences(context),
                  _ => _stepConfirm(context),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepText(BuildContext context) {
    final l = context.l;
    final cfg = ref.watch(configProvider);
    return ListView(
      key: const ValueKey(0),
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _title,
          decoration: InputDecoration(
            labelText: '${l.writeTitleField} (${l.optional})',
            prefixIcon: const Icon(Icons.title),
          ),
        ),
        const SizedBox(height: 16),
        Text(l.writeGenre, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in cfg.genres)
              ChoiceChip(
                label: Text(l.genre(g)),
                selected: _genre == g,
                onSelected: (_) => setState(() => _genre = g),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l.writeDomain, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in cfg.domains)
              ChoiceChip(
                label: Text(l.domain(d['code'])),
                selected: _domain == d['code'],
                onSelected: (s) =>
                    setState(() => _domain = s ? d['code'] : null),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l.writeAuthorship, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
              value: 'own_composition',
              label: Text(l.authorship_own_composition),
              icon: const Icon(Icons.edit),
            ),
            ButtonSegment(
              value: 'oral_tradition',
              label: Text(l.authorship_oral_tradition),
              icon: const Icon(Icons.record_voice_over),
            ),
          ],
          selected: {_authorship},
          onSelectionChanged: (s) => setState(() => _authorship = s.first),
        ),
        const SizedBox(height: 20),
        SonrayField(
          controller: _text,
          label: l.writeTextLabel,
          hint: l.writeTextHint,
          minLines: 8,
          maxLines: 16,
          perSentenceLimit: false,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _text.text.trim().isEmpty ? null : _split,
          icon: const Icon(Icons.call_split),
          label: Text(l.writeSplit),
        ),
      ],
    );
  }

  Widget _stepSentences(BuildContext context) {
    final l = context.l;
    return Column(
      key: const ValueKey(1),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            l.writeSentencesHelp,
            style: const TextStyle(color: AppColors.muted),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _sentences.length,
            onReorderItem: (a, b) =>
                setState(() => _sentences.insert(b, _sentences.removeAt(a))),
            footer: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _sentences.add(_Sentence(''))),
                icon: const Icon(Icons.add),
                label: Text(l.writeAddSentence),
              ),
            ),
            itemBuilder: (_, i) {
              final s = _sentences[i];
              return Padding(
                key: ValueKey(s.id),
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: AppColors.banco,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l.writeSentence(i + 1),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            PopupMenuButton<String>(
                              onSelected: (v) => switch (v) {
                                'merge' => _merge(i),
                                'split' => _splitAt(i),
                                _ => setState(() => _sentences.removeAt(i)),
                              },
                              itemBuilder: (_) => [
                                if (i > 0)
                                  PopupMenuItem(
                                    value: 'merge',
                                    child: ListTile(
                                      leading: const Icon(Icons.merge),
                                      title: Text(l.writeMergeUp),
                                    ),
                                  ),
                                PopupMenuItem(
                                  value: 'split',
                                  child: ListTile(
                                    leading: const Icon(Icons.content_cut),
                                    title: Text(l.writeSplitHere),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.danger,
                                    ),
                                    title: Text(l.writeDelete),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SonrayField(
                          controller: s.ses,
                          minLines: 1,
                          maxLines: 4,
                          showGuide: false,
                        ),
                        AnimatedCrossFade(
                          duration: const Duration(milliseconds: 220),
                          crossFadeState: s.showFra
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          firstChild: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => setState(() => s.showFra = true),
                              icon: const Icon(Icons.translate, size: 18),
                              label: Text(l.writeAddTranslation),
                            ),
                          ),
                          secondChild: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: SonrayField(
                              controller: s.fra,
                              lang: 'fra',
                              source: s.ses.text,
                              label: l.writeTranslationLabel,
                              minLines: 1,
                              maxLines: 4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        _bottomBar(
          context,
          onBack: () => setState(() => _step = 0),
          onNext: _sentences.any((s) => s.ses.text.trim().isNotEmpty)
              ? () => setState(() => _step = 2)
              : null,
          nextLabel: l.next,
        ),
      ],
    );
  }

  Widget _stepConfirm(BuildContext context) {
    final l = context.l;
    final count = _sentences.where((s) => s.ses.text.trim().isNotEmpty).length;
    final translated = _sentences
        .where((s) => s.showFra && s.fra.text.trim().isNotEmpty)
        .length;
    return Column(
      key: const ValueKey(2),
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title.text.isEmpty ? l.genre(_genre) : _title.text,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Chip(label: Text(l.genre(_genre))),
                          if (_domain != null)
                            Chip(label: Text(l.domain(_domain))),
                          Chip(
                            label: Text(
                              _authorship == 'own_composition'
                                  ? l.authorship_own_composition
                                  : l.authorship_oral_tradition,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.writeSummary(count, translated),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.writeCopyWarning,
                        style: const TextStyle(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _copyAck,
                onChanged: (v) => setState(() => _copyAck = v ?? false),
                title: Text(
                  l.writeCopyAck,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
        _bottomBar(
          context,
          onBack: () => setState(() => _step = 1),
          onNext: _copyAck && !_busy ? _send : null,
          nextLabel: l.send,
          icon: Icons.send_rounded,
        ),
      ],
    );
  }

  Widget _bottomBar(
    BuildContext context, {
    required VoidCallback onBack,
    VoidCallback? onNext,
    required String nextLabel,
    IconData icon = Icons.arrow_forward,
  }) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onBack,
              child: Text(context.l.back),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: onNext,
              icon: Icon(icon),
              label: Text(nextLabel),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StepperHeader extends StatelessWidget {
  final int step;
  final List<String> labels;
  const _StepperHeader({required this.step, required this.labels});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: i <= step ? AppColors.banco : AppColors.sableDark,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: i < step
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: i <= step ? Colors.white : AppColors.muted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            labels[i],
            style: TextStyle(
              fontWeight: i == step ? FontWeight.w800 : FontWeight.w500,
              color: i <= step ? AppColors.ink : AppColors.muted,
            ),
          ),
          if (i < labels.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: i < step ? AppColors.banco : AppColors.sableDark,
              ),
            ),
        ],
      ],
    ),
  );
}
