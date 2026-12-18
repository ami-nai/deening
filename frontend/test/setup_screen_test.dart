import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/api/providers.dart';
import 'package:frontend/core/error/exceptions.dart';
import 'package:frontend/core/location/choice_row.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/core/location/setup_screen.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/ui/screens/home_screen.dart';
import 'package:frontend/shared/theme/app_theme.dart';
import 'package:go_router/go_router.dart';

import 'location_screen_test.dart' show ScreenLocationManager, tapVisible;
import 'logout_test.dart' show MemorySecureStorage;
import 'review_fixes_test.dart' show ClockPrayerRepository;

/// A new user: no location, no setup. Finishing setup on the "server" makes
/// the status say so, as the backend would.
(ScreenLocationManager, ClockPrayerRepository) newUser() {
  final repo = ClockPrayerRepository()..setupComplete = false;
  final manager = ScreenLocationManager()..located = false;
  return (manager, repo);
}

Future<void> pumpSetup(
  WidgetTester tester,
  ScreenLocationManager manager,
  ClockPrayerRepository repo,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/setup', routes: [
    GoRoute(path: '/setup', builder: (_, __) => const SetupScreen()),
    GoRoute(
        path: '/home', builder: (_, __) => const Scaffold(body: Text('Home'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      locationManagerProvider.overrideWithValue(manager),
      prayerRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

FilledButton button(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  testWidgets('setup asks for location, method and Asr, then opens home',
      (tester) async {
    final (manager, repo) = newUser();
    manager.onSetup = () => repo.setupComplete = true;
    await pumpSetup(tester, manager, repo);

    // Location: nothing to continue with until one is saved.
    expect(find.text('Where are you?'), findsOneWidget);
    expect(button(tester).onPressed, isNull);
    await tapVisible(tester, find.text("Use my phone's location"));
    expect(find.textContaining('Found, in Asia/Dhaka time.'), findsOneWidget);
    await tapVisible(tester, find.text('Continue'));

    // Method: the region's is chosen unless the user picks another.
    expect(find.text('Calculation method'), findsOneWidget);
    expect(
        find.text('Uses University of Islamic Sciences, Karachi here, and '
            'changes if you move.'),
        findsOneWidget);
    await tapVisible(tester, find.text('Continue'));

    // Asr: no default; it has to be chosen.
    expect(find.text('Asr time'), findsOneWidget);
    expect(find.text('Common in your area'), findsOneWidget);
    expect(button(tester).onPressed, isNull);
    await tapVisible(tester, find.text('Hanafi'));
    await tapVisible(tester, find.text('Finish setup'));
    expect(manager.setups, [(null, 'hanafi')]);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('a chosen city and method are kept when going back',
      (tester) async {
    final (manager, repo) = newUser();
    manager.onSetup = () => repo.setupComplete = true;
    await pumpSetup(tester, manager, repo);

    await tapVisible(tester, find.text('Choose a city'));
    await tester.enterText(find.byType(TextField), 'Dhaka');
    await tapVisible(tester, find.byTooltip('Search cities'));
    await tapVisible(tester, find.text('Dhaka, Bangladesh'));
    // The city is saved and shown as the choice.
    expect(manager.manual, true);
    expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
    await tapVisible(tester, find.text('Continue'));

    await tapVisible(tester, find.text('Egyptian General Authority of Survey'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.byTooltip('Back'));
    // Still chosen after going back.
    final egyptian = tester.widget<ChoiceRow>(
        find.widgetWithText(ChoiceRow, 'Egyptian General Authority of Survey'));
    expect(egyptian.selected, true);
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text("Standard (Shafi'i, Maliki, Hanbali)"));
    await tapVisible(tester, find.text('Finish setup'));
    expect(manager.setups, [('egyptian', 'shafi')]);
  });

  testWidgets('failures explain themselves and keep the user in setup',
      (tester) async {
    final (manager, repo) = newUser();
    manager.failRefresh = true;
    await pumpSetup(tester, manager, repo);
    await tapVisible(tester, find.text("Use my phone's location"));
    expect(find.textContaining("Couldn't find your location."), findsOneWidget);
    expect(button(tester).onPressed, isNull);

    manager.failRefresh = false;
    await tapVisible(tester, find.text("Use my phone's location"));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Hanafi'));
    // The backend's reason is shown as written.
    manager.setupError = DioException(
      requestOptions: RequestOptions(),
      error: ValidationException(message: 'Set your location first.'),
    );
    await tapVisible(tester, find.text('Finish setup'));
    expect(find.text('Set your location first.'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('a signed-in user who has not finished setup cannot skip it',
      (tester) async {
    final (manager, repo) = newUser();
    manager.onSetup = () => repo.setupComplete = true;
    var syncs = 0;
    final storage = SecureStorage(storage: MemorySecureStorage());
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      prayerRepositoryProvider.overrideWithValue(repo),
      locationManagerProvider.overrideWithValue(manager),
      locationSyncProvider.overrideWithValue(() async {
        syncs++;
        return false;
      }),
    ], child: App(secureStorage: storage)));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    // No background GPS check, so no permission prompt behind setup.
    expect(syncs, 0);

    // Home can't be reached around it.
    GoRouter.of(tester.element(find.byType(SetupScreen))).go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);

    await tapVisible(tester, find.text("Use my phone's location"));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Hanafi'));
    await tapVisible(tester, find.text('Finish setup'));
    expect(find.byType(HomeScreen), findsOneWidget);

    // Background checks resume once setup is done.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(syncs, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
