import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sonray_field.dart';

/// Didacticiel d'accueil : règles d'écriture, exemples, test d'entrée de 10 phrases de contrôle (F-INS-07).
class TutorialScreen extends ConsumerStatefulWidget {
  const TutorialScreen({super.key});
  @override
  ConsumerState<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends ConsumerState<TutorialScreen> {
  int _step = 0; // 0 règles, 1 test, 2 résultat
  List<Task> _tasks = [];
  int _current = 0;
  final _answers = <String, String>{};
  final _ctrl = TextEditingController();
  Map<String, dynamic>? _result;
  bool _busy = false;

  Future<void> _startTest() async {
    setState(() => _busy = true);
    try {
      final res = await ref.read(apiProvider).get('/tasks/entry-test');
      _tasks = (res['tasks'] as List)
          .map((e) => Task(Map<String, dynamic>.from(e)))
          .toList();
      if (_tasks.isEmpty) {
        final raw = await ref.read(apiProvider).post('/me/entry-test/skip');
        ref
            .read(sessionProvider.notifier)
            .setMe(Map<String, dynamic>.from(raw));
        if (mounted) context.go('/');
        return;
      }
      setState(() => _step = 1);
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(
          context,
          e.detail,
          icon: Icons.error_outline,
          color: AppColors.danger,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next([String? answer]) async {
    final t = _tasks[_current];
    _answers[t.id] = answer ?? _ctrl.text;
    _ctrl.clear();
    if (_current < _tasks.length - 1) {
      setState(() => _current++);
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await ref.read(apiProvider).post('/me/entry-test', {
        'answers': [
          for (final e in _answers.entries)
            {'task_id': e.key, 'answer': e.value},
        ],
      });
      await ref.read(sessionProvider.notifier).refreshMe();
      setState(() {
        _result = Map<String, dynamic>.from(res);
        _step = 2;
      });
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(
          context,
          e.detail,
          icon: Icons.error_outline,
          color: AppColors.danger,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l.tutorialTitle)),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(a),
              child: c,
            ),
          ),
          child: switch (_step) {
            0 => _rules(context),
            1 => _test(context),
            _ => _resultView(context),
          },
        ),
      ),
    );
  }

  Widget _rules(BuildContext context) {
    final l = context.l;
    final rules = [
      (Icons.record_voice_over, l.tutorialRule1),
      (Icons.keyboard_alt_outlined, l.tutorialRule2),
      (Icons.short_text, l.tutorialRule3),
      (Icons.privacy_tip_outlined, l.tutorialRule4),
      (Icons.do_not_disturb_on_outlined, l.tutorialRule5),
    ];
    return ListView(
      key: const ValueKey('rules'),
      padding: const EdgeInsets.all(24),
      children: [
        for (var i = 0; i < rules.length; i++)
          FadeSlideIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.banco.withValues(alpha: 0.12),
                    child: Icon(rules[i].$1, color: AppColors.banco),
                  ),
                  title: Text(
                    rules[i].$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          color: AppColors.fleuveDeep,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.tutorialExample,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '« Je vais au marché. »',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.arrow_downward,
                      color: AppColors.mil,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l.langSes,
                      style: const TextStyle(
                        color: AppColors.mil,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  '« Ay ga koy habu. »',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l.tutorialTestIntro(10),
          style: const TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _busy ? null : _startTest,
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.play_arrow_rounded),
          label: Text(l.tutorialStartTest),
        ),
      ],
    );
  }

  Widget _test(BuildContext context) {
    final l = context.l;
    final t = _tasks[_current];
    final isReview = t.kind == 'review';
    return ListView(
      key: ValueKey('test$_current'),
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Text(
              l.testQuestion(_current + 1, _tasks.length),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedProgressBar(value: (_current + 1) / _tasks.length),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.translateSource,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t.sourceText,
                  style: const TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (isReview) ...[
                  const Divider(height: 28),
                  Text(
                    t.shownTranslation ?? '',
                    style: const TextStyle(
                      fontSize: 20,
                      color: AppColors.fleuveDeep,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (isReview) ...[
          Text(
            l.testReviewQuestion,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _next('reject'),
                  icon: const Icon(Icons.close, color: AppColors.danger),
                  label: Text(l.reviewReject),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: () => _next('validate'),
                  icon: const Icon(Icons.check),
                  label: Text(l.reviewValidate),
                ),
              ),
            ],
          ),
        ] else ...[
          SonrayField(
            controller: _ctrl,
            lang: t.targetLang,
            label: l.translateYour(
              t.targetLang == 'ses' ? l.langSes : l.langFra,
            ),
            autofocus: true,
            showGuide: false,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : () => _next(),
            child: Text(_current < _tasks.length - 1 ? l.next : l.done),
          ),
        ],
      ],
    );
  }

  Widget _resultView(BuildContext context) {
    final l = context.l;
    final r = _result ?? {};
    final results = List<Map<String, dynamic>>.from(
      (r['results'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
    );
    return ListView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 12),
        Center(
          child: RingGauge(
            value: ((r['score'] ?? 1) as num).toDouble(),
            size: 140,
            stroke: 12,
            color: AppColors.success,
            center: Text(
              '${r['passed'] ?? 0}/${r['total'] ?? 0}',
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 30,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l.testResultTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          l.testResultBody(r['passed'] ?? 0, r['total'] ?? 0),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        for (final res in results.where((e) => e['passed'] != true))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: const Icon(
                  Icons.lightbulb_outline,
                  color: AppColors.mil,
                ),
                title: Text(l.testExpected('${res['expected'] ?? ''}')),
              ),
            ),
          ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => context.go('/'),
          child: Text(l.tutorialFinish),
        ),
      ],
    );
  }
}
