import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/ui/screens/fazr_screen.dart';
import 'package:frontend/features/prayers/ui/screens/zuhr_screen.dart';
import 'package:frontend/features/prayers/ui/screens/asr_screen.dart';
import 'package:frontend/features/prayers/ui/screens/maghrib_screen.dart';
import 'package:frontend/features/prayers/ui/screens/isha_screen.dart';
import 'package:go_router/go_router.dart';
import 'core/api/session_events.dart';
import 'core/location/location_sync.dart';
import 'core/location/location_screen.dart';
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
  late final GoRouter _router;
  Timer? _statusTimer;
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
      ref.invalidate(homeMonthCountProvider);
      ref.invalidate(statsNotifierProvider);
    } catch (_) {
      // Storage/network errors are handled by the normal session/data flows.
    }
  }

  Future<void> _syncLocation() async {
    if (_syncingLocation) return;
    _syncingLocation = true;
    try {
      final updated = await ref.read(locationSyncProvider)();
      if (updated && mounted) await _refreshToday();
    } finally {
      _syncingLocation = false;
    }
  }

  void _followCurrentPrayer(PrayerStatusEntity status) {
    final path = _automaticPrayerPath;
    if (path == null || _router.routeInformationProvider.value.uri.path != path) {
      return;
    }
    final next = status.currentPrayer;
    final target =
        next == null || status.isCurrentPrayerMarked ? '/home' : '/$next';
    if (target == path) return;
    _automaticPrayerPath = target == '/home' ? null : target;
    _router.go(target);
  }

  void _handleSessionExpired() {
    _automaticPrayerPath = null;
    _router.go('/login');
    ref.invalidate(authNotifierProvider);
    ref.invalidate(prayerNotifierProvider);
    ref.invalidate(prayerStatusProvider);
    ref.invalidate(monthDetailProvider);
    ref.invalidate(homeMonthCountProvider);
    ref.invalidate(statsNotifierProvider);
    ref.invalidate(selectedMonthProvider);
    ref.invalidate(prayerRedirectShownProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(prayerStatusProvider, (_, next) {
      // Loading/error states must never navigate using a cached old prayer.
      if (!next.isLoading && !next.hasError && next.valueOrNull != null) {
        _followCurrentPrayer(next.valueOrNull!);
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

        // If the current prayer window hasn't been prayed yet, send the
        // user straight to that prayer screen. Only fires once per session so
        // the prayer screens' back button can return home without a bounce.
        if (hasToken && state.matchedLocation == '/home') {
          final alreadyRedirected = ref.read(prayerRedirectShownProvider);
          if (!alreadyRedirected) {
            final status = await _currentStatus();
            // A logout can occur while the status request is in flight.
            if (!await storage.hasAccessToken()) return '/login';
            final current = status?.currentPrayer;
            if (current != null &&
                (status?.isCurrentPrayerMarked ?? false) == false) {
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
        GoRoute(
          path: '/prayers',
          name: 'prayers',
          builder: (context, state) => const PrayerGridScreen(),
        ),
        GoRoute(
            path: '/fazr',
            name: 'fazr',
            builder: (context, state) => const FazrScreen()),
        GoRoute(
            path: '/zuhr',
            name: 'zuhr',
            builder: (context, state) => const ZuhrScreen()),
        GoRoute(
            path: '/asr',
            name: 'asr',
            builder: (context, state) => const AsrScreen()),
        GoRoute(
            path: '/maghrib',
            name: 'maghrib',
            builder: (context, state) => const MaghribScreen()),
        GoRoute(
            path: '/isha',
            name: 'isha',
            builder: (context, state) => const IshaScreen()),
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
      return await ref.refresh(prayerStatusProvider.future);
    } catch (_) {
      return null;
    }
  }
}
