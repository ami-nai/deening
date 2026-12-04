import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/api/providers.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/core/api/interceptors/auth_interceptor.dart';
import 'package:frontend/core/constants/api_constants.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'package:frontend/features/auth/ui/providers/auth_provider.dart';
import 'package:frontend/features/prayers/ui/screens/home_screen.dart';

class MemorySecureStorage extends FlutterSecureStorage {
  final values = <String, String>{};
  Completer<void>? writeGate;
  final writeStarted = Completer<void>();
  bool failDelete = false;

  @override
  Future<String?> read(
          {required String key,
          IOSOptions? iOptions,
          AndroidOptions? aOptions,
          LinuxOptions? lOptions,
          WebOptions? webOptions,
          MacOsOptions? mOptions,
          WindowsOptions? wOptions}) async =>
      values[key];

  @override
  Future<void> write(
      {required String key,
      required String? value,
      IOSOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      MacOsOptions? mOptions,
      WindowsOptions? wOptions}) async {
    if (!writeStarted.isCompleted) writeStarted.complete();
    if (writeGate != null) await writeGate!.future;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete(
      {required String key,
      IOSOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      MacOsOptions? mOptions,
      WindowsOptions? wOptions}) async {
    if (failDelete) throw StateError('storage unavailable');
    values.remove(key);
  }
}

class RefreshAdapter implements HttpClientAdapter {
  final refreshStarted = Completer<void>();
  final refreshResult = Completer<ResponseBody>();
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (options.path == ApiConstants.authRefresh) {
      refreshStarted.complete();
      return refreshResult.future;
    }
    return ResponseBody.fromString('{}', 401, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
      'logout wins over pending credential writes and preserves unrelated keys',
      () async {
    final memory = MemorySecureStorage()..writeGate = Completer<void>();
    memory.values['unrelated_setting'] = 'keep';
    final storage = SecureStorage(storage: memory);
    final save = storage.saveSession(
        accessToken: 'access',
        refreshToken: 'refresh',
        expectedVersion: storage.sessionVersion);
    await memory.writeStarted.future;
    final clear = storage.clearAll();
    memory.writeGate!.complete();
    expect(await save, false);
    await clear;
    expect(await storage.hasAccessToken(), false);
    expect(memory.values, {'unrelated_setting': 'keep'});
    expect(
        await storage.saveSession(
            accessToken: 'old', refreshToken: 'old', expectedVersion: 0),
        false);
  });

  test('a late refresh cannot restore tokens after logout', () async {
    final memory = MemorySecureStorage();
    final storage = SecureStorage(storage: memory);
    await storage.saveSession(
        accessToken: 'expired', refreshToken: 'refresh', expectedVersion: 0);
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    final adapter = RefreshAdapter();
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(secureStorage: storage, dio: dio));
    addTearDown(dio.close);
    final request = dio.get('/protected');
    final assertion = expectLater(request, throwsA(isA<DioException>()));
    await adapter.refreshStarted.future;
    await storage.clearAll();
    adapter.refreshResult.complete(ResponseBody.fromString(
      '{"access_token":"new","refresh_token":"new-refresh"}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    ));
    await assertion;
    expect(memory.values, isEmpty);
    expect(await storage.hasAccessToken(), false);
  });

  for (final offline in [false, true]) {
    test('logout clears storage and coalesces calls (offline=$offline)',
        () async {
      final memory = MemorySecureStorage();
      final storage = SecureStorage(storage: memory);
      await storage.saveSession(
          accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
      var revocations = 0;
      final container = ProviderContainer(overrides: [
        secureStorageProvider.overrideWithValue(storage),
        revokeSessionProvider.overrideWithValue((token) async {
          expect(token, 'r');
          revocations++;
          if (offline) throw StateError('offline');
        }),
      ]);
      addTearDown(container.dispose);
      await container.read(authNotifierProvider.future);
      final notifier = container.read(authNotifierProvider.notifier);
      final results = await Future.wait([notifier.logout(), notifier.logout()]);
      expect(results, [!offline, !offline]);
      expect(revocations, 1);
      expect(memory.values, isEmpty);
      expect(container.read(authNotifierProvider).value, isNull);
    });
  }

  test('storage failure is surfaced and can be retried', () async {
    final memory = MemorySecureStorage();
    final storage = SecureStorage(storage: memory);
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    final container = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      revokeSessionProvider.overrideWithValue((_) async {}),
    ]);
    addTearDown(container.dispose);
    await container.read(authNotifierProvider.future);
    final notifier = container.read(authNotifierProvider.notifier);
    memory.failDelete = true;
    await expectLater(notifier.logout(), throwsStateError);
    expect(await storage.hasAccessToken(), false);
    memory.failDelete = false;
    await notifier.logout();
    expect(memory.values, isEmpty);
  });

  testWidgets('logout clears cached month data and blocks protected routes',
      (tester) async {
    final memory = MemorySecureStorage();
    final storage = SecureStorage(storage: memory);
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    var detailFetches = 0;
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      revokeSessionProvider.overrideWithValue((_) async {}),
      locationSyncProvider.overrideWithValue(() async => false),
      prayerStatusProvider.overrideWith((ref) async => const PrayerStatusEntity(
          date: '2026-11-18', prayers: {}, currentPrayer: null)),
      monthDetailProvider.overrideWith((ref) async {
        detailFetches++;
        return const MonthDetailEntity(days: {});
      }),
    ], child: App(secureStorage: storage)));
    await tester.pumpAndSettle();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
    await container.read(monthDetailProvider.future);
    container.read(selectedMonthProvider.notifier).state = '2020-01';
    container.read(prayerRedirectShownProvider.notifier).state = true;
    await container.read(authNotifierProvider.notifier).logout();
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    await container.read(monthDetailProvider.future);
    expect(detailFetches, 2);
    expect(container.read(selectedMonthProvider), isNot('2020-01'));
    expect(container.read(prayerRedirectShownProvider), false);
    router.go('/stats');
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(router.canPop(), false);
  });

  testWidgets('homepage logout can be cancelled and confirmed', (tester) async {
    final memory = MemorySecureStorage();
    final storage = SecureStorage(storage: memory);
    await storage.saveSession(
        accessToken: 'a', refreshToken: 'r', expectedVersion: 0);
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
      GoRoute(
          path: '/login',
          builder: (_, __) => const Scaffold(body: Text('Sign in'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      revokeSessionProvider.overrideWithValue((_) async {}),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await storage.hasAccessToken(), true);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(router.canPop(), false);
    expect(memory.values, isEmpty);
  });
}
