import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/api/session_events.dart';
import '../../../../core/api/providers.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../domain/entities/auth_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/register_usecase.dart';
import '../../domain/usecases/recover_usecase.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';

part 'auth_provider.g.dart';

// Provider for remote data source
final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthRemoteDataSourceImpl(dio: apiClient.dio);
});

// Provider for repository
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final remoteDataSource = ref.watch(authRemoteDataSourceProvider);
  return AuthRepositoryImpl(remoteDataSource: remoteDataSource);
});

// Usecase providers
final registerUseCaseProvider = Provider<RegisterUseCase>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return RegisterUseCase(repository: repository);
});

final loginUseCaseProvider = Provider<LoginUseCase>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return LoginUseCase(repository: repository);
});

final recoverUseCaseProvider = Provider<RecoverUseCase>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return RecoverUseCase(repository: repository);
});

// Separate provider makes revocation independently testable.
final revokeSessionProvider = Provider<Future<void> Function(String)>((ref) {
  final client = ref.watch(apiClientProvider);
  return (token) async {
    await client.dio
        .post(
          ApiConstants.authLogout,
          data: {'refresh_token': token},
          options: Options(
            extra: {'skipAuthRefresh': true, 'skipAuth': true},
            sendTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
          ),
        )
        .timeout(const Duration(seconds: 6));
  };
});

// Auth state notifier
@riverpod
class AuthNotifier extends _$AuthNotifier {
  late SecureStorage _secureStorage;
  Future<bool>? _logoutFuture;
  String? _logoutToken;

  @override
  FutureOr<AuthEntity?> build() async {
    ref.keepAlive();
    _secureStorage = ref.watch(secureStorageProvider);
    // Try to restore auth from storage
    return null;
  }

  Future<void> register({
    required String username,
    required String password,
    String? email,
  }) async {
    final version = _secureStorage.sessionVersion;
    state = const AsyncValue.loading();
    final usecase = ref.read(registerUseCaseProvider);

    final result = await usecase(
      username: username,
      password: password,
      email: email,
    );

    if (version != _secureStorage.sessionVersion) return;
    await result.fold<Future<void>>(
      (failure) async {
        state = AsyncValue.error(failure.message, StackTrace.current);
        return;
      },
      (auth) async {
        try {
          if (await _saveAuth(auth, version)) {
            state = AsyncValue.data(auth);
          }
        } catch (error, stack) {
          if (version != _secureStorage.sessionVersion) return;
          await _secureStorage.clearAll();
          state = AsyncValue.error(error, stack);
        }
        return;
      },
    );
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    final version = _secureStorage.sessionVersion;
    state = const AsyncValue.loading();
    final usecase = ref.read(loginUseCaseProvider);

    final result = await usecase(
      username: username,
      password: password,
    );

    if (version != _secureStorage.sessionVersion) return;
    await result.fold<Future<void>>(
      (failure) async {
        state = AsyncValue.error(failure.message, StackTrace.current);
        return;
      },
      (auth) async {
        try {
          if (await _saveAuth(auth, version)) {
            state = AsyncValue.data(auth);
          }
        } catch (error, stack) {
          if (version != _secureStorage.sessionVersion) return;
          await _secureStorage.clearAll();
          state = AsyncValue.error(error, stack);
        }
        return;
      },
    );
  }

  Future<void> recover({required String email}) async {
    final usecase = ref.read(recoverUseCaseProvider);
    final result = await usecase(email: email);
    result.fold((failure) => throw failure, (_) {});
  }

  /// Always ends the local session, even when the server is unreachable.
  /// Returns whether server revocation was confirmed.
  Future<bool> logout() {
    return _logoutFuture ??= _logout().whenComplete(() => _logoutFuture = null);
  }

  Future<bool> _logout() async {
    final revoke = ref.read(revokeSessionProvider);
    _logoutToken ??= await _secureStorage.getRefreshToken();
    final refreshToken = _logoutToken;
    // If secure storage fails, propagate the error so the user can retry.
    // Never report success while credentials may remain on disk.
    await _secureStorage.clearAll();
    state = const AsyncValue.data(null);
    var revoked = refreshToken == null;
    if (refreshToken != null) {
      try {
        await revoke(refreshToken);
        revoked = true;
      } catch (_) {
        // Local logout must work offline. Server tokens expire normally.
      }
    }
    _logoutToken = null;
    notifySessionExpired();
    return revoked;
  }

  Future<bool> _saveAuth(AuthEntity auth, int version) {
    return _secureStorage.saveSession(
      accessToken: auth.accessToken,
      refreshToken: auth.refreshToken,
      userId: auth.id,
      username: auth.username,
      expectedVersion: version,
    );
  }
}
