import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const String _keyAccessToken = 'access_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keyUserId = 'user_id';
  static const String _keyUsername = 'username';

  final FlutterSecureStorage _storage;
  Future<void> _pendingWrite = Future.value();
  int _sessionVersion = 0;
  bool _signedOut = false;

  int get sessionVersion => _sessionVersion;

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pendingWrite.then((_) => action());
    _pendingWrite =
        result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  /// Serializing writes ensures logout wins over any already-running write.
  Future<bool> saveSession({
    required String accessToken,
    required String refreshToken,
    required int expectedVersion,
    String? userId,
    String? username,
  }) =>
      _serialize(() async {
        if (expectedVersion != _sessionVersion) return false;
        await saveAccessToken(accessToken);
        await saveRefreshToken(refreshToken);
        if (userId != null) await saveUserId(userId);
        if (username != null) await saveUsername(username);
        if (expectedVersion != _sessionVersion) return false;
        _signedOut = false;
        return true;
      });

  SecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> saveAccessToken(String token) async {
    await _storage.write(key: _keyAccessToken, value: token);
  }

  Future<String?> getAccessToken() async {
    if (_signedOut) return null;
    final token = await _storage.read(key: _keyAccessToken);
    return _signedOut ? null : token;
  }

  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _keyRefreshToken, value: token);
  }

  Future<String?> getRefreshToken() async {
    if (_signedOut) return null;
    final token = await _storage.read(key: _keyRefreshToken);
    return _signedOut ? null : token;
  }

  Future<void> saveUserId(String userId) async {
    await _storage.write(key: _keyUserId, value: userId);
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: _keyUserId);
  }

  Future<void> saveUsername(String username) async {
    await _storage.write(key: _keyUsername, value: username);
  }

  Future<String?> getUsername() async {
    return await _storage.read(key: _keyUsername);
  }

  Future<String?> readLocationState(String account) =>
      _storage.read(key: 'location_state:$account');

  Future<bool> saveLocationState(String account, String value, int version) =>
      _serialize(() async {
        if (version != _sessionVersion || _signedOut) return false;
        await _storage.write(key: 'location_state:$account', value: value);
        return version == _sessionVersion && !_signedOut;
      });

  Future<void> clearAll() {
    _sessionVersion++;
    _signedOut = true;
    return _serialize(() async {
      // Delete only this app's session keys; preserve unrelated secure settings.
      for (final key in [
        _keyAccessToken,
        _keyRefreshToken,
        _keyUserId,
        _keyUsername
      ]) {
        await _storage.delete(key: key);
      }
    });
  }

  Future<bool> hasAccessToken() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }
}
