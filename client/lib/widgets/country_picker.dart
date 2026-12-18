import 'package:flutter/material.dart';

import '../core/countries.dart';
import '../core/l10n.dart';
import '../core/theme.dart';

/// Champ de sélection d'un pays (code ISO alpha-2), avec recherche dans une feuille modale.
class CountryField extends StatelessWidget {
  final String? value;
  final String label;
  final IconData icon;
  final bool showDialCode;
  final bool clearable;
  final ValueChanged<String?> onChanged;
  const CountryField({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.icon = Icons.public,
    this.showDialCode = false,
    this.clearable = false,
  });

  @override
  Widget build(BuildContext context) {
    final dial = dialCode(value);
    final text = value == null || value!.isEmpty
        ? ''
        : (showDialCode && dial != null
              ? '${countryName(value)}  (+$dial)'
              : countryName(value));
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await pickCountry(context, showDialCode: showDialCode);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        isEmpty: text.isEmpty,
        decoration: InputDecoration(
          labelText: label,
          hintText: context.l.countryChoose,
          prefixIcon: Icon(icon),
          suffixIcon: clearable && text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.arrow_drop_down),
        ),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

Future<String?> pickCountry(
  BuildContext context, {
  bool showDialCode = false,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _CountrySheet(showDialCode: showDialCode),
);

class _CountrySheet extends StatefulWidget {
  final bool showDialCode;
  const _CountrySheet({required this.showDialCode});
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

String _fold(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _fold(_q.trim());
    final preferred = [
      for (final code in kPreferredCountries)
        kCountries.firstWhere((c) => c.$1 == code),
    ];
    final all = q.isEmpty
        ? [
            ...preferred,
            ...kCountries.where((c) => !kPreferredCountries.contains(c.$1)),
          ]
        : kCountries
              .where(
                (c) =>
                    _fold(c.$2).contains(q) ||
                    c.$1.toLowerCase() == q ||
                    '+${c.$3}'.startsWith(q.startsWith('+') ? q : '+$q'),
              )
              .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.l.countrySearch,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: all.length,
              itemBuilder: (_, i) {
                final (code, name, dial) = all[i];
                final divider =
                    q.isEmpty && i == kPreferredCountries.length - 1;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    border: divider
                        ? const Border(
                            bottom: BorderSide(color: AppColors.lineStrong),
                          )
                        : null,
                  ),
                  child: ListTile(
                    title: Text(name),
                    trailing: widget.showDialCode
                        ? Text(
                            '+$dial',
                            style: const TextStyle(color: AppColors.muted),
                          )
                        : null,
                    onTap: () => Navigator.pop(context, code),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
