import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/ui/screens/prayer_screen.dart';
import 'package:go_router/go_router.dart';
import 'core/api/session_events.dart';
import 'core/location/location_sync.dart';
import 'core/location/location_screen.dart';
import 'core/location/setup_screen.dart';
import 'features/auth/ui/providers/auth_provider.dart';
import 'features/stats/ui/providers/stats_provider.dart';
import 'core/storage/secure_storage.dart';
import 'features/auth/ui/screens/login_screen.dart';
import 'features/auth/ui/screens/splash_screen.dart';
import 'features/auth/ui/screens/register_screen.dart';
import 'features/auth/ui/screens/onboarding_screen.dart';
import 'features/auth/ui/screens/recover_screen.dart';
import 'features/prayers/ui/screens/home_screen.dart';
import 'features/prayers/ui/screens/prayer_grid_screen.dart';
import 'features/stats/ui/screens/stats_screen.dart';
import 'shared/theme/app_theme.dart';

class App extends ConsumerStatefulWidget {
  final SecureStorage secureStorage;

  const App({required this.secureStorage, super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> with WidgetsBindingObserver {
  /// How long the launch redirect waits for today's status before showing
  /// home anyway, so a slow network never leaves the user on the splash.
  static const _launchStatusWait = Duration(seconds: 4);

  /// After home is shown without a status, a status that arrives within this
  /// window can still redirect, unless the user has touched anything.
  static const _lateRedirectWindow = Duration(seconds: 8);

  /// When a launch status request failed outright, retry it once after this.
  static const _lateRedirectRetryDelay = Duration(seconds: 3);

  late final GoRouter _router;
  Timer? _statusTimer;
  Timer? _lateRedirectRetryTimer;
  DateTime? _lateRedirectDeadline;
  bool _syncingLocation = false;
  String? _automaticPrayerPath;

  @override
  void initState() {
    super.initState();
    _router = _createRouter(widget.secureStorage);
    sessionExpiredNotifier.addListener(_handleSessionExpired);
    WidgetsBinding.instance.addObserver(this);
    _startStatusTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_syncLocation());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statusTimer?.cancel();
    _lateRedirectRetryTimer?.cancel();
    sessionExpiredNotifier.removeListener(_handleSessionExpired);
    _router.dispose();
    super.dispose();
  }

  void _startStatusTimer() {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(_refreshToday());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startStatusTimer();
      unawaited(_refreshToday());
      unawaited(_syncLocation());
    } else {
      _statusTimer?.cancel();
    }
  }

  Future<void> _refreshToday() async {
    try {
      if (!await widget.secureStorage.hasAccessToken() || !mounted) return;
      ref.invalidate(prayerStatusProvider);
      ref.invalidate(homeMonthDaysProvider);
      ref.invalidate(statsNotifierProvider);
    } catch (_) {
      // Storage/network errors are handled by the normal session/data flows.
    }
  }

  Future<void> _syncLocation() async {
    if (_syncingLocation) return;
    _syncingLocation = true;
    try {
      // Until setup is done, the setup screen asks for the location itself;
      // a background check would raise the GPS prompt behind it.
      if (!await _isSetupComplete()) return;
      final updated = await ref.read(locationSyncProvider)();
      if (updated && mounted) await _refreshToday();
    } finally {
      _syncingLocation = false;
    }
  }

  Future<bool> _isSetupComplete() async {
    try {
      if (!await widget.secureStorage.hasAccessToken()) return false;
      return (await ref.read(prayerStatusProvider.future)).setupComplete;
    } catch (_) {
      return false;
    }
  }

  /// Sends a signed-in user who hasn't finished setup there, from wherever
  /// they are. The splash and the sign-in screens decide for themselves.
  void _openSetup() {
    const exempt = {
      '/setup',
      '/splash',
      '/login',
      '/register',
      '/recover',
      '/onboarding',
    };
    if (exempt.contains(_router.routeInformationProvider.value.uri.path)) {
      return;
    }
    _cancelLateRedirect();
    _automaticPrayerPath = null;
    _router.go('/setup');
  }

  void _followCurrentPrayer(PrayerStatusEntity status) {
    final path = _automaticPrayerPath;
    if (path == null ||
        _router.routeInformationProvider.value.uri.path != path) {
      return;
    }
    final next = status.currentPrayer;
    // The open prayer is still current: marking it is that screen's job (it
    // shows its confirmation, then returns home), so don't cut it short.
    if (next != null && '/$next' == path) return;
    final target =
        next == null || status.isCurrentPrayerMarked ? '/home' : '/$next';
    if (target == path) return;
    _automaticPrayerPath = target == '/home' ? null : target;
    _router.go(target);
  }

  /// Opens the grace window for a late launch redirect. Called when home was
  /// shown because today's status was not available in time.
  void _armLateRedirect() {
    _lateRedirectDeadline = DateTime.now().add(_lateRedirectWindow);
    _lateRedirectRetryTimer?.cancel();
    _lateRedirectRetryTimer = Timer(_lateRedirectRetryDelay, () {
      if (!mounted || _lateRedirectDeadline == null) return;
      final status = ref.read(prayerStatusProvider);
      // A slow request is still in flight and will notify when done; only a
      // request that already failed needs another attempt.
      if (!status.isLoading && status.hasError) {
        ref.invalidate(prayerStatusProvider);
      }
    });
  }

  void _cancelLateRedirect() {
    _lateRedirectDeadline = null;
    _lateRedirectRetryTimer?.cancel();
    _lateRedirectRetryTimer = null;
  }

  /// Sends the user to the current prayer if the launch redirect missed it
  /// because the status arrived late. Only fires while the user is still on
  /// home, has not touched the screen, and is inside the grace window, so a
  /// routine refresh never pulls them away from what they are doing.
  bool _maybeLateRedirect(PrayerStatusEntity status) {
    final deadline = _lateRedirectDeadline;
    if (deadline == null) return false;
    _cancelLateRedirect();
    if (DateTime.now().isAfter(deadline) ||
        ref.read(prayerRedirectShownProvider) ||
        _router.routeInformationProvider.value.uri.path != '/home') {
      return false;
    }
    final current = status.currentPrayer;
    if (current == null || status.isCurrentPrayerMarked) return false;
    ref.read(prayerRedirectShownProvider.notifier).state = true;
    _automaticPrayerPath = '/$current';
    _router.go('/$current');
    return true;
  }

  void _handleSessionExpired() {
    _cancelLateRedirect();
    _automaticPrayerPath = null;
    _router.go('/login');
    ref.invalidate(authNotifierProvider);
    ref.invalidate(prayerNotifierProvider);
    ref.invalidate(prayerStatusProvider);
    ref.invalidate(monthDetailProvider);
    ref.invalidate(homeMonthDaysProvider);
    ref.invalidate(statsNotifierProvider);
    ref.invalidate(selectedMonthProvider);
    ref.invalidate(prayerRedirectShownProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(prayerStatusProvider, (_, next) {
      // Loading/error states must never navigate using a cached old prayer.
      if (!next.isLoading && !next.hasError && next.valueOrNull != null) {
        final status = next.valueOrNull!;
        if (!status.setupComplete) {
          _openSetup();
          return;
        }
        if (_maybeLateRedirect(status)) return;
        _followCurrentPrayer(status);
      }
    });
    ref.listen(authNotifierProvider, (previous, next) {
      if (next.valueOrNull != null &&
          previous?.valueOrNull != next.valueOrNull) {
        unawaited(_syncLocation());
      }
    });
    return MaterialApp.router(
      title: 'Prayer Tracker',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
      // Any touch means the user has started using home: a late launch
      // redirect must not interrupt them.
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _cancelLateRedirect(),
        child: child,
      ),
    );
  }

  GoRouter _createRouter(SecureStorage storage) {
    return GoRouter(
      initialLocation: '/splash',
      redirect: (context, state) async {
        if (state.matchedLocation != _automaticPrayerPath) {
          _automaticPrayerPath = null;
        }
        final hasToken = await storage.hasAccessToken();

        // The splash decides where to go once its animation finishes.
        if (state.matchedLocation == '/splash') return null;

        // If trying to access auth routes with token, go to home
        if (hasToken &&
            (state.matchedLocation == '/login' ||
                state.matchedLocation == '/register')) {
          return '/home';
        }

        // If no token and trying to access protected routes, go to login
        if (!hasToken &&
            state.matchedLocation != '/login' &&
            state.matchedLocation != '/register' &&
            state.matchedLocation != '/recover' &&
            state.matchedLocation != '/onboarding') {
          return '/login';
        }

        // Setup (location, method, Asr) comes before anything else. A status
        // still loading may be an old one, so only a settled one decides.
        if (hasToken) {
          final known = ref.read(prayerStatusProvider);
          final setupComplete =
              known.isLoading ? null : known.valueOrNull?.setupComplete;
          if (state.matchedLocation == '/setup') {
            return setupComplete == true ? '/home' : null;
          }
          if (setupComplete == false) return '/setup';
        }

        // If the current prayer window hasn't been prayed yet, send the
        // user straight to that prayer screen. Only fires once per session so
        // the prayer screens' back button can return home without a bounce.
        if (hasToken && state.matchedLocation == '/home') {
          final alreadyRedirected = ref.read(prayerRedirectShownProvider);
          if (!alreadyRedirected) {
            final status = await _currentStatus();
            // A logout can occur while the status request is in flight.
            if (!await storage.hasAccessToken()) return '/login';
            if (status == null) {
              // Show home now; redirect if the status turns up shortly.
              _armLateRedirect();
              return null;
            }
            if (!status.setupComplete) return '/setup';
            final current = status.currentPrayer;
            if (current != null && !status.isCurrentPrayerMarked) {
              ref.read(prayerRedirectShownProvider.notifier).state = true;
              _automaticPrayerPath = '/$current';
              return '/$current';
            }
          }
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/splash',
          name: 'splash',
          builder: (context, state) => SplashScreen(secureStorage: storage),
        ),
        GoRoute(
          path: '/onboarding',
          name: 'onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          name: 'register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/recover',
          name: 'recover',
          builder: (context, state) => const RecoverScreen(),
        ),
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(path: '/location', builder: (_, __) => const LocationScreen()),
        GoRoute(path: '/setup', builder: (_, __) => const SetupScreen()),
        GoRoute(
          path: '/prayers',
          name: 'prayers',
          builder: (context, state) => const PrayerGridScreen(),
        ),
        for (final prayer in const ['fazr', 'zuhr', 'asr', 'maghrib', 'isha'])
          GoRoute(
            path: '/$prayer',
            name: prayer,
            builder: (context, state) => PrayerScreen(prayer: prayer),
          ),
        GoRoute(
          path: '/stats',
          name: 'stats',
          builder: (context, state) => const StatsScreen(),
        ),
      ],
    );
  }

  Future<PrayerStatusEntity?> _currentStatus() async {
    try {
      // On timeout the request keeps running; its result reaches the
      // prayerStatusProvider listener, which handles the late redirect.
      return await ref
          .refresh(prayerStatusProvider.future)
          .timeout(_launchStatusWait);
    } catch (_) {
      return null;
    }
  }
}
