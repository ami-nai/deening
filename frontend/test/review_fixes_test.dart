import 'package:frontend/features/prayers/ui/screens/prayer_screen.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/api/providers.dart';
import 'package:frontend/core/error/either.dart';
import 'package:frontend/core/error/failures.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'package:frontend/features/auth/domain/entities/auth_entity.dart';
import 'package:frontend/features/auth/ui/providers/auth_provider.dart';
import 'package:frontend/features/auth/ui/screens/register_screen.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_log_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/ui/screens/home_screen.dart';
import 'package:frontend/features/prayers/ui/widgets/mark_prayer.dart';
import 'package:frontend/shared/theme/prayer_screen_theme.dart';
import 'auth_flow_test.dart' show FakeAuthRepository, auth;
import 'prayer_provider_test.dart' show FakePrayerRepository;
import 'logout_test.dart' show MemorySecureStorage;

class ClockPrayerRepository extends FakePrayerRepository {
  ClockPrayerRepository() : super([]);
  String today = '2026-11-30';
  String? loggedDate;
  String? currentPrayer;
  String? currentPrayerDate;
  bool? currentPrayerMarked;
  bool setupComplete = true;
  final requestedMonths = <String>[];
  int statusCalls = 0;
  bool failStatus = false;

  @override
  Future<Either<Failure, PrayerStatusEntity>> getStatus() async {
    statusCalls++;
    if (failStatus) return Left(NetworkFailure(message: 'Offline'));
    return Right(PrayerStatusEntity(
        date: today,
        prayers: const {},
        currentPrayer: currentPrayer,
        currentPrayerDate: currentPrayerDate,
        currentPrayerMarked: currentPrayerMarked,
        setupComplete: setupComplete));
  }

  @override
  Future<Either<Failure, List<DailyCountEntity>>> getMonth(
      {required String month}) async {
    requestedMonths.add(month);
    return Right([
      DailyCountEntity(date: '$month-01', count: month == '2026-11' ? 3 : 1)
    ]);
  }

  @override
  Future<Either<Failure, PrayerLogEntity>> logPrayer(
      {required String date, required String prayer, bool kaza = false}) async {
    loggedDate = date;
    return super.logPrayer(date: date, prayer: prayer, kaza: kaza);
  }
}

class RegistrationRepository extends FakeAuthRepository {
  bool fail = true;
  int calls = 0;
  String? submittedEmail;
  @override
  Future<Either<Failure, AuthEntity>> register(
      {required String username,
      required String password,
      String? email}) async {
    calls++;
    submittedEmail = email;
    return fail
        ? Left(ValidationFailure(message: 'Username already taken'))
        : const Right(auth);
  }
}

class MarkScreen extends ConsumerWidget {
  final String prayer;
  const MarkScreen({super.key, this.prayer = 'fazr'});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(prayerStatusProvider);
    return Scaffold(
        body: TextButton(
            onPressed: () => markPrayer(context, ref, prayer),
            child: const Text('Mark')));
  }
}

Finder findPrayerScreen(String prayer) => find.byWidgetPredicate(
    (widget) => widget is PrayerScreen && widget.prayer == prayer);

void main() {
  testWidgets(
      'cold launch opens Isha; automatic screen follows refreshed prayer',
      (tester) async {
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'isha'
      ..currentPrayerDate = '2026-11-30'
      ..currentPrayerMarked = false;
    final storage = SecureStorage(storage: MemorySecureStorage());
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      prayerRepositoryProvider.overrideWithValue(repo),
      locationSyncProvider.overrideWithValue(() async => false),
    ], child: App(secureStorage: storage)));
    await tester.pumpAndSettle();
    expect(findPrayerScreen('isha'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    repo.currentPrayer = 'fazr';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(findPrayerScreen('fazr'), findsOneWidget);
    final router = GoRouter.of(tester.element(findPrayerScreen('fazr')));
    router.go('/home');
    await tester.pumpAndSettle();
    router.push('/fazr');
    await tester.pumpAndSettle();
    repo.currentPrayer = 'isha';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    // A deliberately selected historical prayer must not be replaced.
    expect(findPrayerScreen('fazr'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test('home totals ignore Stats month and follow the backend month rollover',
      () async {
    final repo = ClockPrayerRepository();
    final container = ProviderContainer(
        overrides: [prayerRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    container.read(selectedMonthProvider.notifier).state = '2024-01';
    expect(await container.read(homeMonthCountProvider.future), 3);
    expect(repo.requestedMonths, ['2026-11']);
    repo.today = '2026-12-01';
    container.invalidate(prayerStatusProvider);
    expect(await container.read(homeMonthCountProvider.future), 1);
    expect(repo.requestedMonths.last, '2026-12');
    expect(container.read(selectedMonthProvider), '2024-01');
  });

  for (final offline in [false, true]) {
    testWidgets(
        'mark refreshes date and handles a root route (offline=$offline)',
        (tester) async {
      final repo = ClockPrayerRepository()..currentPrayer = 'fazr';
      final router = GoRouter(initialLocation: '/fazr', routes: [
        GoRoute(path: '/fazr', builder: (_, __) => const MarkScreen()),
        GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('Home'))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
          overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp.router(routerConfig: router)));
      await tester.pumpAndSettle();
      repo.today = '2026-12-01';
      repo.failStatus = offline;
      await tester.tap(find.text('Mark'));
      await tester.pumpAndSettle();
      if (offline) {
        expect(repo.loggedDate, isNull);
        expect(find.text('Could not mark this prayer. Try again.'),
            findsOneWidget);
      } else {
        expect(repo.loggedDate, '2026-12-01');
        expect(find.text('Home'), findsOneWidget);
        expect(
            find.text('Could not mark this prayer. Try again.'), findsNothing);
      }
    });
  }

  for (final prayer in ['fazr', 'zuhr', 'asr', 'maghrib', 'isha']) {
    testWidgets('after-midnight $prayer logs the previous prayer date',
        (tester) async {
      final repo = ClockPrayerRepository()
        ..today = '2026-12-01'
        ..currentPrayer = 'isha'
        ..currentPrayerDate = '2026-11-30'
        ..currentPrayerMarked = false;
      final router = GoRouter(initialLocation: '/isha', routes: [
        GoRoute(path: '/isha', builder: (_, __) => MarkScreen(prayer: prayer)),
        GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('Home'))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark'));
      await tester.pumpAndSettle();
      if (prayer != 'isha') {
        // An earlier prayer than the current one: on time, or kaza?
        final label = PrayerScreenTheme.byPrayer[prayer]!.label;
        expect(find.text('Did you pray $label on time?'), findsOneWidget);
        await tester.tap(find.text('On time'));
        await tester.pumpAndSettle();
      }
      expect(repo.loggedDate, '2026-11-30');
      expect(repo.lastKaza, false);
      expect(find.text('Home'), findsOneWidget);
    });
  }

  testWidgets('an earlier prayer can be marked as kaza', (tester) async {
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'asr'
      ..currentPrayerDate = '2026-11-30';
    final router = GoRouter(initialLocation: '/zuhr', routes: [
      GoRoute(
          path: '/zuhr', builder: (_, __) => const MarkScreen(prayer: 'zuhr')),
      GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaza'));
    await tester.pumpAndSettle();
    expect(repo.lastKaza, true);
    expect(find.text('Zuhr marked as kaza'), findsOneWidget);
  });

  testWidgets('a prayer already marked elsewhere keeps its mark, without Undo',
      (tester) async {
    // Marked as kaza on another device while this one asked the question.
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'asr'
      ..currentPrayerDate = '2026-11-30'
      ..markedElsewhere('2026-11-30', 'zuhr', kaza: true);
    final router = GoRouter(initialLocation: '/zuhr', routes: [
      GoRoute(
          path: '/zuhr', builder: (_, __) => const MarkScreen(prayer: 'zuhr')),
      GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('On time'));
    await tester.pumpAndSettle();
    expect(repo.lastKaza, false);
    expect(find.text('Zuhr was already marked as kaza'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(repo.unlogCalls, 0);
  });

  testWidgets('dismissing the kaza question marks nothing', (tester) async {
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'asr'
      ..currentPrayerDate = '2026-11-30';
    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: MarkScreen(prayer: 'zuhr')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(repo.logCalls, 0);
  });

  testWidgets('a prayer whose time has not come cannot be marked',
      (tester) async {
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'zuhr'
      ..currentPrayerDate = '2026-11-30';
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: PrayerScreen(prayer: 'maghrib')),
    ));
    await tester.pumpAndSettle();
    expect(find.text("Its time hasn't started yet"), findsOneWidget);

    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: MarkScreen(prayer: 'maghrib')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    expect(find.text("Maghrib's time hasn't started yet."), findsOneWidget);
    expect(repo.logCalls, 0);
  });

  testWidgets('marking offers Undo on home, and Undo removes the mark',
      (tester) async {
    final repo = ClockPrayerRepository()..currentPrayer = 'fazr';
    final router = GoRouter(initialLocation: '/fazr', routes: [
      GoRoute(path: '/fazr', builder: (_, __) => const MarkScreen()),
      GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Fazr marked as prayed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repo.unlogCalls, 1);
  });

  testWidgets('a marked prayer shows its state and can be unmarked',
      (tester) async {
    final repo = ClockPrayerRepository()
      ..currentPrayer = 'asr'
      ..currentPrayerDate = '2026-11-30'
      ..currentPrayerMarked = true;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [prayerRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: PrayerScreen(prayer: 'asr')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Marked as prayed'), findsOneWidget);
    expect(find.text('Swipe right to mark as prayed'), findsNothing);
    await tester.tap(find.text('Mark as not prayed'));
    await tester.pumpAndSettle();
    expect(repo.unlogCalls, 1);
  });

  test('active prayer status does not overwrite calendar history', () {
    const status = PrayerStatusEntity(
      date: '2026-11-21',
      prayers: {'isha': false},
      currentPrayer: 'isha',
      currentPrayerDate: '2026-11-20',
      currentPrayerMarked: true,
    );
    expect(status.dateFor('isha'), '2026-11-20');
    expect(status.dateFor('fazr'), '2026-11-20');
    expect(status.isCurrentPrayerMarked, true);
    expect(status.actionablePrayers['isha'], true);
    expect(status.prayers['isha'], false);
  });

  testWidgets('registration shows field and server errors and permits retry',
      (tester) async {
    final repo = RegistrationRepository();
    final storage = SecureStorage(storage: MemorySecureStorage());
    final router = GoRouter(initialLocation: '/register', routes: [
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repo),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    final submit = find.byTooltip('Create Account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Username is required'), findsOneWidget);
    expect(repo.calls, 0);
    await tester.enterText(find.byType(TextFormField).at(0), ' test_user ');
    await tester.enterText(
        find.byType(TextFormField).at(1), ' Person@Example.com ');
    await tester.enterText(find.byType(TextFormField).at(2), 'password');
    await tester.enterText(find.byType(TextFormField).at(3), 'wrong');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(repo.calls, 0);
    await tester.enterText(find.byType(TextFormField).at(3), 'password');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Username already taken'), findsOneWidget);
    expect(repo.submittedEmail, 'person@example.com');
    repo.fail = false;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets(
      'slow GPS does not block launch; resume and timer refresh the date',
      (tester) async {
    final repo = ClockPrayerRepository();
    final gps = Completer<bool>();
    final storage = SecureStorage(storage: MemorySecureStorage());
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      prayerRepositoryProvider.overrideWithValue(repo),
      locationSyncProvider.overrideWithValue(() => gps.future),
    ], child: App(secureStorage: storage)));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(gps.isCompleted, false);
    final initial = repo.statusCalls;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    repo.today = '2026-12-01';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(repo.statusCalls, greaterThan(initial));
    final resumed = repo.statusCalls;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(repo.statusCalls, greaterThan(resumed));
    gps.complete(true);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
