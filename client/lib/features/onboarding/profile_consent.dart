import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/countries.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/country_picker.dart';
import 'auth_screens.dart';

/// Profil déclaratif (F-INS-02, F-INS-03) — création et modification.
class ProfileFormScreen extends ConsumerStatefulWidget {
  final bool editing;
  const ProfileFormScreen({super.key, this.editing = false});
  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  static const _nativeLangs = [
    'ses',
    'khq',
    'dje',
    'bam',
    'ffm',
    'taq',
    'ara',
    'fra',
  ];

  final _pseudo = TextEditingController();
  final _phone = TextEditingController();
  final _region = TextEditingController();
  final _nativeOther = TextEditingController();
  final _origin = {
    for (final k in ['region', 'cercle', 'commune', 'village'])
      k: TextEditingController(),
  };
  String? _phoneCountry = 'ML';
  String? _country = 'ML';
  String? _nativeLang; // code de la liste, 'other' (saisie libre) ou null
  String? _originCountry;
  bool _phoneChanged = false;
  String? _variety;
  int? _fra, _ses;
  String? _age;
  bool _credit = true;
  bool? _available;
  String? _pseudoError;
  Timer? _debounce;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final me = ref.read(sessionProvider).me;
    if (me != null) {
      _pseudo.text = me.pseudonym ?? '';
      _region.text = me.region ?? '';
      if (isKnownCountry(me.country)) _country = me.country;
      if (me.phoneCountry != null) _phoneCountry = me.phoneCountry;
      final nl = me.nativeLang;
      if (nl != null) {
        if (_nativeLangs.contains(nl)) {
          _nativeLang = nl;
        } else {
          _nativeLang = 'other';
          _nativeOther.text = nl;
        }
      }
      final o = me.origin;
      _originCountry = o['country'] as String?;
      for (final e in _origin.entries) {
        e.value.text = (o[e.key] ?? '') as String;
      }
      _variety = me.variety;
      _fra = me.levelFra;
      _ses = me.levelSes;
      _age = me.ageRange;
      _credit = widget.editing ? me.creditOptIn : true;
      if (me.pseudonym != null) _available = true;
    }
  }

  void _checkPseudo(String v) {
    _debounce?.cancel();
    setState(() => _available = null);
    if (v.length < 3) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final r = await ref
            .read(apiProvider)
            .get('/pseudonyms/check', query: {'pseudonym': v});
        if (!mounted) return;
        final l = context.l;
        setState(() {
          _available = r['available'] == true;
          _pseudoError = r['reason'] == 'invalid'
              ? l.pseudonymInvalid
              : (r['reason'] == 'taken' ? l.pseudonymTaken : null);
        });
      } catch (_) {}
    });
  }

  /// Numéro déjà enregistré (masqué côté API) : on ne le redemande que si l'utilisateur le modifie.
  bool get _hasSavedPhone => ref.read(sessionProvider).me?.phoneMasked != null;

  bool get _phoneOk =>
      (_hasSavedPhone && !_phoneChanged) ||
      isValidPhoneFor(_phone.text, _phoneCountry);

  String? get _nativeValue => _nativeLang == 'other'
      ? (_nativeOther.text.trim().isEmpty ? null : _nativeOther.text.trim())
      : _nativeLang;

  bool get _valid =>
      _pseudo.text.length >= 3 &&
      _available == true &&
      _variety != null &&
      _region.text.trim().isNotEmpty &&
      _country != null &&
      _nativeValue != null &&
      _phoneOk &&
      _fra != null &&
      _ses != null;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final raw = await ref.read(apiProvider).patch('/me', {
        'pseudonym': _pseudo.text.trim(),
        if (!_hasSavedPhone || _phoneChanged) ...{
          'phone': _phone.text.trim(),
          'phone_country': _phoneCountry,
        },
        'variety': _variety,
        'region': _region.text.trim(),
        'country': _country,
        'native_lang': _nativeValue,
        'origin': {
          'country': _originCountry,
          for (final e in _origin.entries) e.key: e.value.text.trim(),
        },
        'level_fra': _fra,
        'level_ses': _ses,
        'age_range': _age,
        'credit_opt_in': _credit,
      });
      ref.read(sessionProvider.notifier).setMe(Map<String, dynamic>.from(raw));
      if (!mounted) return;
      if (widget.editing) {
        showSnack(context, context.l.profileSaved);
        context.pop();
      } else {
        context.go('/');
      }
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
    final l = context.l;
    final cfg = ref.watch(configProvider);
    return Scaffold(
      appBar: AppBar(
        title: widget.editing ? Text(l.profileMenuEdit) : null,
        actions: [
          if (kLanguageChoiceEnabled && !widget.editing)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: LanguageToggle(),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            if (!widget.editing) ...[
              const StepIcon(Icons.person_rounded),
              const SizedBox(height: 20),
              Text(
                l.profileTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                l.profileSubtitle,
                style: const TextStyle(color: AppColors.muted, height: 1.4),
              ),
              const SizedBox(height: 24),
            ],
            TextField(
              controller: _pseudo,
              onChanged: _checkPseudo,
              decoration: InputDecoration(
                labelText: l.pseudonym,
                helperText: l.pseudonymHelp,
                prefixIcon: const Icon(Icons.alternate_email),
                errorText: _available == false
                    ? (_pseudoError ?? l.pseudonymTaken)
                    : null,
                suffixIcon: _available == null
                    ? null
                    : Icon(
                        _available! ? Icons.check_circle : Icons.cancel,
                        color: _available!
                            ? AppColors.success
                            : AppColors.danger,
                      ),
              ),
            ),
            const SizedBox(height: 22),
            Text(l.varietyLabel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in cfg.varieties)
                  ChoiceChip(
                    label: Text(l.variety(v)),
                    selected: _variety == v,
                    onSelected: (_) => setState(() => _variety = v),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            _PhoneFields(
              country: _phoneCountry,
              controller: _phone,
              savedMasked: _phoneChanged
                  ? null
                  : ref.read(sessionProvider).me?.phoneMasked,
              onCountry: (c) => setState(() {
                _phoneCountry = c;
                _phoneChanged = true;
              }),
              onChanged: () => setState(() => _phoneChanged = true),
            ),
            const SizedBox(height: 22),
            CountryField(
              value: _country,
              label: l.countryLabel,
              onChanged: (c) => setState(() => _country = c),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _region,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l.regionLabel,
                prefixIcon: const Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              l.nativeLangLabel,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in [..._nativeLangs, 'other'])
                  ChoiceChip(
                    label: Text(
                      c == 'other' ? l.nativeLangOther : l.nativeLang(c),
                    ),
                    selected: _nativeLang == c,
                    onSelected: (_) => setState(() => _nativeLang = c),
                  ),
              ],
            ),
            if (_nativeLang == 'other') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _nativeOther,
                maxLength: 80,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l.nativeLangOtherHint,
                  prefixIcon: const Icon(Icons.translate),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Text(l.levelSes, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            LevelSelector(
              value: _ses,
              onChanged: (v) => setState(() => _ses = v),
            ),
            const SizedBox(height: 18),
            Text(l.levelFra, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            LevelSelector(
              value: _fra,
              onChanged: (v) => setState(() => _fra = v),
            ),
            const SizedBox(height: 22),
            Text(
              '${l.ageRange} (${l.optional})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in cfg.ageRanges)
                  ChoiceChip(
                    label: Text(a),
                    selected: _age == a,
                    onSelected: (s) => setState(() => _age = s ? a : null),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                initiallyExpanded:
                    _originCountry != null ||
                    _origin.values.any((c) => c.text.isNotEmpty),
                leading: const Icon(Icons.family_restroom_outlined),
                title: Text('${l.originTitle} (${l.optional})'),
                subtitle: Text(
                  l.originHelp,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                children: [
                  CountryField(
                    value: _originCountry,
                    label: l.originCountry,
                    icon: Icons.flag_outlined,
                    clearable: true,
                    onChanged: (c) => setState(() => _originCountry = c),
                  ),
                  for (final (key, label) in [
                    ('region', l.originRegion),
                    ('cercle', l.originCercle),
                    ('commune', l.originCommune),
                    ('village', l.originVillage),
                  ]) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _origin[key],
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: label,
                        counterText: '',
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.editing &&
                ref.read(sessionProvider).me?.email != null) ...[
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mail_outline),
                title: Text(l.loginEmail),
                subtitle: Text(ref.read(sessionProvider).me!.email!),
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _credit,
              onChanged: (v) => setState(() => _credit = v),
              title: Text(l.creditOptIn, style: const TextStyle(fontSize: 15)),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _valid && !_busy ? _save : null,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(widget.editing ? l.save : l.continueLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pays du numéro (indicatif) + numéro, validé selon le pays choisi.
class _PhoneFields extends StatelessWidget {
  final String? country;
  final TextEditingController controller;
  final String? savedMasked;
  final ValueChanged<String?> onCountry;
  final VoidCallback onChanged;
  const _PhoneFields({
    required this.country,
    required this.controller,
    required this.savedMasked,
    required this.onCountry,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final text = controller.text.trim();
    final invalid =
        text.isNotEmpty &&
        text.replaceAll(RegExp(r'\D'), '').length >= 6 &&
        !isValidPhoneFor(text, country);
    final dial = dialCode(country);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountryField(
          value: country,
          label: l.phoneCountryLabel,
          icon: Icons.flag_outlined,
          showDialCode: true,
          onChanged: onCountry,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ .\-]')),
          ],
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            labelText: l.phoneLabel,
            hintText: savedMasked,
            prefixIcon: const Icon(Icons.phone),
            prefixText: dial == null ? null : '+$dial ',
            helperText: l.phoneHelp,
            helperMaxLines: 2,
            errorText: invalid ? l.phoneInvalidFor(countryName(country)) : null,
            suffixIcon: text.isNotEmpty && isValidPhoneFor(text, country)
                ? const Icon(Icons.check_circle, color: AppColors.success)
                : null,
          ),
        ),
      ],
    );
  }
}

/// Consentement obligatoire en français et en sonray, version et horodatage enregistrés (F-INS-04).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});
  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  final _checked = <String, bool>{
    'terms': false,
    'license': false,
    'privacy': false,
  };
  String _lang = 'fr';
  bool _busy = false;

  Future<void> _accept() async {
    final versions = ref.read(configProvider).legalVersions;
    setState(() => _busy = true);
    try {
      final raw = await ref.read(apiProvider).post('/me/consents', {
        'consents': [
          for (final t in _checked.keys)
            {'doc_type': t, 'doc_version': versions[t] ?? '1.0', 'lang': _lang},
        ],
      });
      ref.read(sessionProvider.notifier).setMe(Map<String, dynamic>.from(raw));
      if (mounted) context.go('/');
    } on ApiException catch (e) {
      if (e.code == 'outdated_version') {
        await ref.read(configProvider.notifier).refresh();
      }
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
    final l = context.l;
    final labels = {
      'terms': l.consentTerms,
      'license': l.consentLicense,
      'privacy': l.consentPrivacy,
    };
    final icons = {
      'terms': Icons.gavel_rounded,
      'license': Icons.copyright_rounded,
      'privacy': Icons.shield_outlined,
    };
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            const StepIcon(Icons.handshake_rounded),
            const SizedBox(height: 20),
            Text(
              l.consentTitle,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              l.consentSubtitle,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'fr', label: Text(l.consentLangFr)),
                ButtonSegment(value: 'ses', label: Text(l.consentLangSes)),
              ],
              selected: {_lang},
              onSelectionChanged: (s) => setState(() => _lang = s.first),
            ),
            const SizedBox(height: 16),
            for (final t in _checked.keys)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icons[t], color: AppColors.banco),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                labels[t]!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            Checkbox(
                              value: _checked[t],
                              onChanged: (v) =>
                                  setState(() => _checked[t] = v ?? false),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                context.push('/legal/$t?lang=$_lang'),
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: Text(l.consentRead),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _checked.values.every((v) => v) && !_busy
                  ? _accept
                  : null,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(l.consentAccept),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page de lecture des textes (conditions, licence, données, guide, FAQ).
class LegalScreen extends ConsumerWidget {
  final String docType;
  final String lang;
  const LegalScreen({super.key, required this.docType, this.lang = 'fr'});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: ref
          .read(apiProvider)
          .get('/legal/$docType', query: {'lang': lang}),
      builder: (context, snap) {
        final data = snap.data as Map?;
        return Scaffold(
          appBar: AppBar(title: Text(data?['title'] ?? '')),
          body: snap.hasError
              ? ErrorView(error: snap.error!)
              : data == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(
                      'Version ${data['version']}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (data['requested_lang'] != null &&
                        data['requested_lang'] != data['lang']) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'La version en sonray est en cours de traduction : '
                        'le texte est affiché en français.',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SelectableText(
                      data['body'] ?? '',
                      style: const TextStyle(fontSize: 16, height: 1.6),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
