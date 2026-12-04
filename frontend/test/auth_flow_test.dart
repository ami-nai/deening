import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/api/providers.dart';
import 'package:frontend/core/error/either.dart';
import 'package:frontend/core/error/failures.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'package:frontend/features/auth/domain/entities/auth_entity.dart';
import 'package:frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frontend/features/auth/ui/providers/auth_provider.dart';
import 'package:frontend/features/auth/ui/screens/recover_screen.dart';
import 'package:frontend/features/auth/ui/screens/login_screen.dart';

const auth = AuthEntity(
    id: '1', username: 'test', accessToken: 'access', refreshToken: 'refresh');

class FakeAuthRepository implements AuthRepository {
  String? recoveredEmail;
  String? loginIdentifier;
  String? resetCode;
  String? resetPassword;
  Failure? recoveryFailure;
  @override
  Future<Either<Failure, AuthEntity>> login(
      {required String username, required String password}) async {
    loginIdentifier = username;
    return const Right(auth);
  }

  @override
  Future<Either<Failure, AuthEntity>> register(
          {required String username,
          required String password,
          String? email}) async =>
      const Right(auth);
  @override
  Future<Either<Failure, void>> recover({required String email}) async {
    recoveredEmail = email;
    return recoveryFailure == null ? const Right(null) : Left(recoveryFailure!);
  }

  @override
  Future<Either<Failure, void>> reset(
      {required String email,
      required String code,
      required String newPassword}) async {
    resetCode = code;
    resetPassword = newPassword;
    return const Right(null);
  }

  @override
  Future<Either<Failure, UserEntity>> getMe() => throw UnimplementedError();
}

class DelayedStorage extends SecureStorage {
  final ready = Completer<void>();
  final started = Completer<void>();
  final saved = <String>[];
  @override
  Future<void> saveAccessToken(String token) async {
    started.complete();
    await ready.future;
    saved.add(token);
  }

  @override
  Future<void> saveRefreshToken(String token) async {
    saved.add(token);
  }

  @override
  Future<void> saveUserId(String id) async {
    saved.add(id);
  }

  @override
  Future<void> saveUsername(String username) async {
    saved.add(username);
  }
}

void main() {
  testWidgets('sign in validates and submits a username or email',
      (tester) async {
    final repo = FakeAuthRepository();
    final storage = DelayedStorage()..ready.complete();
    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      secureStorageProvider.overrideWithValue(storage),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Enter username / email'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Sign In'));
    await tester.tap(find.byTooltip('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Username or email is required'), findsOneWidget);
    expect(repo.loginIdentifier, isNull);
    await tester.enterText(
        find.byType(TextFormField).at(0), ' Person@Example.com ');
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.ensureVisible(find.byTooltip('Sign In'));
    await tester.tap(find.byTooltip('Sign In'));
    await tester.pumpAndSettle();
    expect(repo.loginIdentifier, 'Person@Example.com');
    expect(find.text('Home'), findsOneWidget);
  });

  for (final register in [false, true]) {
    test('${register ? 'registration' : 'login'} waits for token persistence',
        () async {
      final storage = DelayedStorage();
      final container = ProviderContainer(overrides: [
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ]);
      addTearDown(container.dispose);
      final subscription = container.listen(authNotifierProvider, (_, __) {});
      addTearDown(subscription.close);
      await container.read(authNotifierProvider.future);
      final notifier = container.read(authNotifierProvider.notifier);
      final pending = register
          ? notifier.register(username: 'test', password: 'password')
          : notifier.login(username: 'test', password: 'password');
      await storage.started.future;
      expect(container.read(authNotifierProvider).isLoading, isTrue);
      storage.ready.complete();
      await pending;
      expect(storage.saved, ['access', 'refresh', '1', 'test']);
      expect(container.read(authNotifierProvider).value, auth);
    });
  }

  testWidgets('recovery reports failure and completes reset after retry',
      (tester) async {
    final repo = FakeAuthRepository()
      ..recoveryFailure = NetworkFailure(message: 'Try again');
    final router = GoRouter(initialLocation: '/recover', routes: [
      GoRoute(path: '/recover', builder: (_, __) => const RecoverScreen()),
      GoRoute(
          path: '/login',
          builder: (_, __) => const Scaffold(body: Text('Sign in'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Person@Example.com');
    await tester.tap(find.byTooltip('Send recovery code'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    repo.recoveryFailure = null;
    await tester.tap(find.byTooltip('Send recovery code'));
    await tester.pumpAndSettle();
    expect(repo.recoveredEmail, 'person@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.enterText(find.byType(TextFormField).at(2), 'newpassword');
    await tester.enterText(find.byType(TextFormField).at(3), 'newpassword');
    await tester.ensureVisible(find.byTooltip('Reset password'));
    await tester.tap(find.byTooltip('Reset password'));
    await tester.pumpAndSettle();
    expect(repo.resetCode, '123456');
    expect(repo.resetPassword, 'newpassword');
    expect(find.text('Sign in'), findsOneWidget);
  });
}
