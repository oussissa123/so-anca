import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/providers.dart';
import 'features/campaigns/campaigns_screen.dart';
import 'features/freetext/write_screen.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/leaderboard/leaderboard_screen.dart';
import 'features/onboarding/auth_screens.dart';
import 'features/onboarding/profile_consent.dart';
import 'features/onboarding/tutorial_screen.dart';
import 'features/profile/profile_screens.dart';
import 'features/review/review_screen.dart';
import 'features/translate/translate_screen.dart';

class _RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

const _public = {'/welcome', '/login', '/otp'};
const _onboarding = {
  '/onboarding/profile',
  '/onboarding/consent',
  '/onboarding/tutorial',
};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.listen(sessionProvider, (_, _) => refresh.ping());
  ref.listen(configProvider, (_, _) => refresh.ping());

  CustomTransitionPage<void> fade(Widget child, GoRouterState s) =>
      CustomTransitionPage(
        key: s.pageKey,
        child: child,
        transitionDuration: const Duration(milliseconds: 320),
        transitionsBuilder: (_, a, _, c) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: c,
          ),
        ),
      );

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final loc = state.matchedLocation;
      if (needsUpdate(ref.read(configProvider))) {
        return loc == '/update' ? null : '/update';
      }
      if (session.status == AuthStatus.unknown) {
        return loc == '/splash' ? null : '/splash';
      }
      final isLegal =
          loc.startsWith('/legal') || loc == '/guide' || loc == '/support';
      if (session.status == AuthStatus.loggedOut) {
        return _public.contains(loc) || isLegal ? null : '/welcome';
      }
      final me = session.me!;
      if (me.status == 'suspended') {
        return loc == '/suspended' || isLegal ? null : '/suspended';
      }
      String? required;
      if (!me.profileDone) {
        required = '/onboarding/profile';
      } else if (!me.consentOk) {
        required = '/onboarding/consent';
      } else if (!me.entryTestDone) {
        required = '/onboarding/tutorial';
      }
      if (required != null) return loc == required || isLegal ? null : required;
      if (_public.contains(loc) ||
          _onboarding.contains(loc) ||
          loc == '/splash' ||
          loc == '/suspended' ||
          loc == '/update') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/home'),
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/update', builder: (_, _) => const UpdateScreen()),
      GoRoute(path: '/suspended', builder: (_, _) => const SuspendedScreen()),
      GoRoute(
        path: '/welcome',
        pageBuilder: (_, s) => fade(const WelcomeScreen(), s),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (_, s) => fade(const EmailScreen(), s),
      ),
      GoRoute(
        path: '/otp',
        pageBuilder: (_, s) => fade(
          OtpScreen(args: Map<String, dynamic>.from(s.extra as Map? ?? {})),
          s,
        ),
      ),
      GoRoute(
        path: '/onboarding/profile',
        pageBuilder: (_, s) => fade(const ProfileFormScreen(), s),
      ),
      GoRoute(
        path: '/onboarding/consent',
        pageBuilder: (_, s) => fade(const ConsentScreen(), s),
      ),
      GoRoute(
        path: '/onboarding/tutorial',
        pageBuilder: (_, s) => fade(const TutorialScreen(), s),
      ),
      GoRoute(
        path: '/legal/:type',
        builder: (_, s) => LegalScreen(
          docType: s.pathParameters['type']!,
          lang: s.uri.queryParameters['lang'] ?? 'fr',
        ),
      ),
      GoRoute(
        path: '/guide',
        builder: (_, _) => const LegalScreen(docType: 'guide'),
      ),
      GoRoute(path: '/support', builder: (_, _) => const SupportScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/contribute',
                builder: (_, _) => const ContributeHub(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ranking',
                builder: (_, _) => const LeaderboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/translate',
        pageBuilder: (_, s) => fade(const TranslateScreen(), s),
      ),
      GoRoute(
        path: '/write',
        pageBuilder: (_, s) => fade(const WriteScreen(), s),
      ),
      GoRoute(
        path: '/review',
        pageBuilder: (_, s) => fade(const ReviewScreen(), s),
      ),
      GoRoute(
        path: '/history',
        builder: (_, s) =>
            HistoryScreen(initialStatus: s.uri.queryParameters['status']),
      ),
      GoRoute(path: '/badges', builder: (_, _) => const BadgesScreen()),
      GoRoute(path: '/campaigns', builder: (_, _) => const CampaignsScreen()),
      GoRoute(
        path: '/campaigns/:id',
        builder: (_, s) => CampaignDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/data', builder: (_, _) => const DataScreen()),
      GoRoute(
        path: '/profile/edit',
        builder: (_, _) => const ProfileFormScreen(editing: true),
      ),
    ],
  );
});
