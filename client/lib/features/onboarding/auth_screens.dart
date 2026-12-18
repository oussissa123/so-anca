import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';

class LanguageToggle extends ConsumerWidget {
  final bool light;
  const LanguageToggle({super.key, this.light = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(localeProvider).languageCode;
    final fg = light ? Colors.white : AppColors.ink;
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        foregroundColor: fg,
        selectedForegroundColor: light ? AppColors.banco : Colors.white,
        selectedBackgroundColor: light ? Colors.white : AppColors.banco,
        side: BorderSide(color: fg.withValues(alpha: 0.4)),
        visualDensity: VisualDensity.compact,
      ),
      segments: const [
        ButtonSegment(value: 'fr', label: Text('FR')),
        ButtonSegment(value: 'ses', label: Text('SES')),
      ],
      selected: {code},
      onSelectionChanged: (s) => ref.read(localeProvider.notifier).set(s.first),
    );
  }
}

/// Présentation (visiteur) : carrousel animé.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _page = PageController();
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final slides = [
      (
        Icons.record_voice_over_rounded,
        l.welcomeSlide1Title,
        l.welcomeSlide1Body,
        kGradientBanco,
      ),
      (
        Icons.translate_rounded,
        l.welcomeSlide2Title,
        l.welcomeSlide2Body,
        kGradientFleuve,
      ),
      (
        Icons.volunteer_activism_rounded,
        l.welcomeSlide3Title,
        l.welcomeSlide3Body,
        kGradientMil,
      ),
    ];
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(gradient: slides[_index].$4),
        child: SonrayMotif(
          anchor: Alignment.topRight,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SonrayLogo(size: 44, onDark: true),
                        ),
                      ),
                      if (kLanguageChoiceEnabled)
                        const LanguageToggle(light: true),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _page,
                    itemCount: slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (_, i) {
                      final (icon, title, body, _) = slides[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                              key: ValueKey(i),
                              tween: Tween(begin: 0.6, end: 1),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.elasticOut,
                              builder: (_, s, c) =>
                                  Transform.scale(scale: s, child: c),
                              child: Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  icon,
                                  size: 76,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppTheme.display(30, color: Colors.white),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              body,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 17,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _index ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: i == _index ? 1 : 0.45,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.banco,
                          ),
                          onPressed: () {
                            if (_index < slides.length - 1) {
                              _page.nextPage(
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeOutCubic,
                              );
                            } else {
                              context.push('/login');
                            }
                          },
                          child: Text(
                            _index < slides.length - 1
                                ? l.next
                                : l.welcomeStart,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/login'),
                        child: Text(
                          l.welcomeHaveAccount,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

bool isValidEmail(String v) => _emailRe.hasMatch(v.trim());

/// Connexion / inscription : un code à usage unique est envoyé par e-mail.
class EmailScreen extends ConsumerStatefulWidget {
  const EmailScreen({super.key});
  @override
  ConsumerState<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends ConsumerState<EmailScreen> {
  final _ctrl = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    if (!isValidEmail(_ctrl.text)) {
      setState(() => _error = context.l.emailInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(sessionProvider.notifier)
          .requestOtp(_ctrl.text.trim());
      if (!mounted) return;
      context.push(
        '/otp',
        extra: {'email': _ctrl.text.trim().toLowerCase(), ...res},
      );
    } on ApiException catch (e) {
      setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const _StepIcon(Icons.mark_email_unread_rounded),
            const SizedBox(height: 24),
            Text(
              l.emailTitle,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              l.emailSubtitle,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 16,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _ctrl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.send,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: l.emailLabel,
                hintText: l.emailHint,
                prefixIcon: const Icon(Icons.mail_outline),
                errorText: _error,
              ),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.loginNote,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _busy || !isValidEmail(_ctrl.text) ? null : _send,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(l.emailSendCode),
            ),
          ],
        ),
      ),
    );
  }
}

class OtpScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> args;
  const OtpScreen({super.key, required this.args});
  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen>
    with SingleTickerProviderStateMixin {
  final _ctrl = TextEditingController();
  late String _challenge = widget.args['challenge_id'];
  late String? _devCode = widget.args['dev_code'];
  bool _busy = false;
  String? _error;
  int _seconds = 60;
  Timer? _timer;
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _seconds = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _seconds--);
      if (_seconds <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_ctrl.text.length != 6) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .verifyOtp(_challenge, _ctrl.text);
      if (mounted) context.go('/');
    } on ApiException catch (e) {
      _shake.forward(from: 0);
      HapticFeedback.heavyImpact();
      setState(() {
        _error = e.detail;
        _ctrl.clear();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final res = await ref
          .read(sessionProvider.notifier)
          .requestOtp(widget.args['email']);
      setState(() {
        _challenge = res['challenge_id'];
        _devCode = res['dev_code'];
        _error = null;
      });
      _startTimer();
    } on ApiException catch (e) {
      setState(() => _error = e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const _StepIcon(Icons.password_rounded),
            const SizedBox(height: 24),
            Text(l.otpTitle, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              l.otpSubtitle(widget.args['email'] ?? ''),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 16,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 32),
            AnimatedBuilder(
              animation: _shake,
              builder: (_, child) => Transform.translate(
                offset: Offset(
                  12 *
                      (0.5 - (_shake.value * 6 % 1 - 0.5).abs()) *
                      (_shake.isAnimating ? 1 : 0),
                  0,
                ),
                child: child,
              ),
              child: _OtpBoxes(
                controller: _ctrl,
                onCompleted: _verify,
                error: _error != null,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_devCode != null) ...[
              const SizedBox(height: 16),
              Center(
                child: ActionChip(
                  avatar: const Icon(Icons.developer_mode, size: 18),
                  label: Text(l.otpDevCode(_devCode!)),
                  onPressed: () {
                    _ctrl.text = _devCode!;
                    _verify();
                  },
                ),
              ),
            ],
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(l.otpVerify),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _seconds > 0 ? null : _resend,
                child: Text(
                  _seconds > 0 ? l.otpResendIn(_seconds) : l.otpResend,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OtpBoxes extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback onCompleted;
  final bool error;
  const _OtpBoxes({
    required this.controller,
    required this.onCompleted,
    required this.error,
  });
  @override
  State<_OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<_OtpBoxes> {
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(() => mounted ? setState(() {}) : null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    return Stack(
      children: [
        Opacity(
          opacity: 0,
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (v) {
              if (v.length == 6) widget.onCompleted();
            },
          ),
        ),
        GestureDetector(
          onTap: () => _focus.requestFocus(),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 6; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 48,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      width: i == text.length ? 2.5 : 1.5,
                      color: widget.error
                          ? AppColors.danger
                          : (i == text.length
                                ? AppColors.banco
                                : (i < text.length
                                      ? AppColors.banco.withValues(alpha: 0.5)
                                      : AppColors.lineStrong)),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 150),
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: Text(
                      i < text.length ? text[i] : '',
                      key: ValueKey('$i${i < text.length ? text[i] : ''}'),
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepIcon extends StatelessWidget {
  final IconData icon;
  const _StepIcon(this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        gradient: kGradientBanco,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(icon, color: Colors.white, size: 32),
    ),
  );
}

class StepIcon extends _StepIcon {
  const StepIcon(super.icon, {super.key});
}

class SuspendedScreen extends ConsumerWidget {
  const SuspendedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      body: SafeArea(
        child: EmptyState(
          icon: Icons.pause_circle_outline,
          title: l.suspendedTitle,
          body: l.suspendedBody,
          action: Column(
            children: [
              FilledButton.icon(
                onPressed: () => context.push('/support'),
                icon: const Icon(Icons.support_agent),
                label: Text(l.profileMenuSupport),
              ),
              TextButton(
                onPressed: () => ref.read(sessionProvider.notifier).logout(),
                child: Text(l.profileMenuLogout),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: EmptyState(
        icon: Icons.system_update,
        title: context.l.updateTitle,
        body: context.l.updateBody,
      ),
    ),
  );
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppColors.sable,
    body: Column(
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SonrayLogo(size: 132, vertical: true),
                SizedBox(height: 32),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
              ],
            ),
          ),
        ),
        SonrayFrieze(height: 14),
      ],
    ),
  );
}
