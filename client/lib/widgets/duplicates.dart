import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/theme.dart';

/// Résultat de `POST /tools/duplicates` : textes proches déjà en base et sort prévu de l'envoi.
class DupCheck {
  final Map<String, dynamic> raw;
  DupCheck(this.raw);
  List<Map<String, dynamic>> get matches => List<Map<String, dynamic>>.from(
    (raw['matches'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
  );
  bool get blocked => raw['blocked'] == true;
  bool get grouped => raw['grouped'] == true;
  bool get any => matches.isNotEmpty;
}

/// Vérifie les doublons avant l'envoi. Hors ligne ou serveur lent : `null`, l'envoi n'est pas bloqué
/// (le serveur rejoue la vérification à la synchronisation).
Future<DupCheck?> checkDuplicates(
  WidgetRef ref, {
  String? ses,
  String? fra,
  String? taskId,
  String? excludeType,
  String? excludeId,
}) async {
  if (!ref.read(syncProvider).online) return null;
  try {
    final r = await ref
        .read(apiProvider)
        .post('/tools/duplicates', {
          'ses': ?ses,
          'fra': ?fra,
          'task_id': ?taskId,
          'exclude_type': ?excludeType,
          'exclude_id': ?excludeId,
        })
        .timeout(const Duration(seconds: 6));
    return DupCheck(Map<String, dynamic>.from(r));
  } catch (_) {
    return null;
  }
}

/// Fiche d'un texte proche : sonray, français éventuel, statut et part de mots communs.
class DupMatchTile extends StatelessWidget {
  final Map<String, dynamic> match;
  const DupMatchTile(this.match, {super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final validated = match['validated'] == true;
    final color = validated ? AppColors.success : AppColors.fleuveDeep;
    final pct = (((match['score'] ?? 0) as num) * 100).round();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                validated
                    ? Icons.verified_rounded
                    : Icons.hourglass_top_rounded,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                validated ? l.dupValidated : l.dupPending,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const Spacer(),
              Text(
                l.dupScore(pct),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            match['ses'] ?? '',
            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
          ),
          if (match['fra'] != null) ...[
            const SizedBox(height: 2),
            Text(
              match['fra'],
              style: const TextStyle(color: AppColors.fleuveDeep, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

enum DupChoice { send, edit, sendWithout }

/// Montre les textes proches avant l'envoi. `checks` : un résultat par phrase concernée (clé = libellé de
/// la phrase, ex. « Phrase 2 » ; valeur = (texte saisi, résultat)).
Future<DupChoice> showDuplicatesDialog(
  BuildContext context,
  Map<String, (String, DupCheck)> checks, {
  bool allowPartial = false,
}) async {
  final l = context.l;
  final concerned = {
    for (final e in checks.entries)
      if (e.value.$2.any) e.key: e.value,
  };
  if (concerned.isEmpty) return DupChoice.send;
  final anyBlocked = concerned.values.any((c) => c.$2.blocked);
  final allBlocked = checks.values.every((c) => c.$2.blocked);
  final anyGrouped = concerned.values.any((c) => c.$2.grouped);
  final r = await showModalBottomSheet<DupChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(l.dupTitle, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(l.dupIntro, style: const TextStyle(color: AppColors.muted)),
            if (anyBlocked) _note(l.dupBlocked, AppColors.danger),
            if (anyGrouped) _note(l.dupGrouped, AppColors.warning),
            for (final e in concerned.entries) ...[
              const SizedBox(height: 16),
              Text(
                concerned.length > 1 || checks.length > 1
                    ? '${e.key} · ${l.dupYours}'
                    : l.dupYours,
                style: const TextStyle(
                  color: AppColors.banco,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                e.value.$1,
                style: const TextStyle(fontSize: 16, height: 1.3),
              ),
              for (final m in e.value.$2.matches) DupMatchTile(m),
            ],
            const SizedBox(height: 20),
            if (!anyBlocked)
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, DupChoice.send),
                icon: const Icon(Icons.send_rounded),
                label: Text(l.dupSendAnyway),
              ),
            if (anyBlocked && allowPartial && !allBlocked)
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, DupChoice.sendWithout),
                icon: const Icon(Icons.send_rounded),
                label: Text(l.dupSendWithout),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, DupChoice.edit),
              icon: const Icon(Icons.edit_rounded),
              label: Text(l.dupEdit),
            ),
          ],
        ),
      ),
    ),
  );
  return r ?? DupChoice.edit;
}

Widget _note(String text, Color color) => Container(
  margin: const EdgeInsets.only(top: 12),
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: color.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.info_outline, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);
