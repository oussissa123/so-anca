import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/text_tools.dart';
import '../core/theme.dart';

/// Barre de caractères spéciaux au-dessus du clavier système (F-CLA-01).
/// La liste vient de GET /config : modifiable sans mise à jour de l'application.
class SpecialCharsBar extends ConsumerWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  const SpecialCharsBar({super.key, required this.controller, this.focusNode});

  void _insert(String ch) {
    final sel = controller.selection;
    final text = controller.text;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, ch),
      selection: TextSelection.collapsed(offset: start + ch.length),
    );
    HapticFeedback.selectionClick();
    focusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chars = ref.watch(configProvider).specialChars;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.sableDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        itemCount: chars.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) => Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _insert(chars[i]),
            child: Container(
              constraints: const BoxConstraints(minWidth: 42),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                chars[i],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Champ de saisie avec barre de caractères, compteur et vérifications en direct (F-CLA-02/04).
class SonrayField extends ConsumerStatefulWidget {
  final TextEditingController controller;
  final String lang; // ses | fra
  final String? source;
  final String? label;
  final String? hint;
  final int minLines;
  final int maxLines;
  final bool autofocus;
  final bool showGuide;
  final bool perSentenceLimit;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onFirstKey;

  const SonrayField({
    super.key,
    required this.controller,
    this.lang = 'ses',
    this.source,
    this.label,
    this.hint,
    this.minLines = 3,
    this.maxLines = 6,
    this.autofocus = false,
    this.showGuide = true,
    this.perSentenceLimit = true,
    this.focusNode,
    this.onChanged,
    this.onFirstKey,
  });

  @override
  ConsumerState<SonrayField> createState() => _SonrayFieldState();
}

class _SonrayFieldState extends ConsumerState<SonrayField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (!_typed && widget.controller.text.isNotEmpty) {
      _typed = true;
      widget.onFirstKey?.call();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final cfg = ref.watch(configProvider);
    final text = widget.controller.text;
    final check = text.isEmpty
        ? const LiveCheck(null, [])
        : liveCheck(
            text,
            lang: widget.lang,
            source: widget.source,
            maxChars: widget.perSentenceLimit ? cfg.maxChars : 100000,
            alphabet: cfg.alphabet,
            frenchWords: cfg.frenchWords,
            ratioMin: cfg.ratioMin,
            ratioMax: cfg.ratioMax,
          );
    final messages = <(IconData, String, Color)>[
      if (check.blocking == Blocking.tooLong)
        (Icons.block, l.blockTooLong, AppColors.danger),
      if (check.blocking == Blocking.identical)
        (Icons.block, l.blockIdentical, AppColors.danger),
      for (final w in check.warnings)
        (
          Icons.info_outline,
          switch (w) {
            Warning.outsideAlphabet => l.warnOutsideAlphabet(check.badChars),
            Warning.frenchWords => l.warnFrenchWords,
            Warning.tooShort => l.warnTooShort,
            Warning.unusualLength => l.warnUnusualLength,
            Warning.lengthRatio => l.warnLengthRatio,
            Warning.personalData => l.warnPersonalData,
          },
          AppColors.warning,
        ),
    ];
    final over = widget.perSentenceLimit && text.length > cfg.maxChars;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label!,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.showGuide && widget.lang == 'ses')
                  TextButton.icon(
                    onPressed: () => context.push('/guide'),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text(l.guideOpen),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        TextField(
          controller: widget.controller,
          focusNode: _focus,
          autofocus: widget.autofocus,
          minLines: widget.minLines,
          maxLines: widget.maxLines,
          textCapitalization: TextCapitalization.sentences,
          keyboardType: TextInputType.multiline,
          style: const TextStyle(fontSize: 19, height: 1.4),
          onChanged: widget.onChanged,
          decoration: InputDecoration(
            hintText: widget.hint,
            counterText: widget.perSentenceLimit
                ? l.charsCount(text.length, cfg.maxChars)
                : null,
            counterStyle: TextStyle(
              color: over ? AppColors.danger : AppColors.muted,
              fontWeight: over ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        if (widget.lang == 'ses') ...[
          const SizedBox(height: 8),
          SpecialCharsBar(controller: widget.controller, focusNode: _focus),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: messages.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      for (final (icon, msg, color) in messages)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(icon, size: 18, color: color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  msg,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
