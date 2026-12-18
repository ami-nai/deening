import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../api/providers.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage.dart';
import 'location_service.dart';

final locationServiceProvider = Provider((ref) => LocationService());
final locationManagerProvider = Provider((ref) => LocationManager(
      storage: ref.watch(secureStorageProvider),
      dio: ref.watch(apiClientProvider).dio,
      service: ref.watch(locationServiceProvider),
    ));

/// Kept as a callback so app lifecycle tests can replace background work.
final locationSyncProvider = Provider<Future<bool> Function()>((ref) {
  return () => ref.read(locationManagerProvider).refresh();
});

class LocationManager {
  final SecureStorage storage;
  final Dio dio;
  final LocationService service;
  final DateTime Function() now;
  Future<void> _pending = Future.value();

  LocationManager(
      {required this.storage,
      required this.dio,
      required this.service,
      DateTime Function()? now})
      : now = now ?? DateTime.now;

  // Manual selection cannot race with an in-flight GPS update.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<Map<String, dynamic>> _cached(String account) async {
    try {
      final raw = await storage.readLocationState(account);
      return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw));
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> load() async {
    final version = storage.sessionVersion;
    final account = await storage.getUsername();
    final response = await dio.get(ApiConstants.userLocation,
        options: Options(extra: {'sessionVersion': version}));
    if (version != storage.sessionVersion) throw StateError('Session changed');
    final cached =
        account == null ? <String, dynamic>{} : await _cached(account);
    return {
      ...Map<String, dynamic>.from(response.data),
      'manual': cached['manual'] == true,
      'name': cached['name']
    };
  }

  Future<List<Map<String, dynamic>>> search(String query) async {
    final response = await dio.get(
        '${ApiConstants.apiPrefix}/users/locations/search',
        queryParameters: {'q': query.trim()},
        options: Options(extra: {'sessionVersion': storage.sessionVersion}));
    return (response.data as List)
        .map((v) => Map<String, dynamic>.from(v))
        .toList();
  }

  Future<void> selectCity(Map<String, dynamic> city) {
    final version = storage.sessionVersion;
    return _serialize(() async {
      final account = await storage.getUsername();
      if (account == null || version != storage.sessionVersion) {
        throw StateError('Session changed');
      }
      final data = {
        for (final key in ['latitude', 'longitude', 'timezone']) key: city[key]
      };
      await dio.put(ApiConstants.userLocation,
          data: data, options: Options(extra: {'sessionVersion': version}));
      if (!await storage.saveLocationState(
          account,
          jsonEncode({...data, 'name': city['name'], 'manual': true}),
          version)) {
        throw StateError('Session changed');
      }
    });
  }

  /// Saves how prayer times are calculated. A null [method] or [madhab]
  /// follows what is common in the user's region.
  Future<void> setCalculation({String? method, String? madhab}) async {
    await dio.put(ApiConstants.userCalculation,
        data: {'method': method, 'madhab': madhab},
        options: Options(extra: {'sessionVersion': storage.sessionVersion}));
  }

  /// Finishes first-run setup with the chosen method (null follows the
  /// region) and Asr madhab. The location must already be saved.
  Future<void> completeSetup({String? method, required String madhab}) async {
    await dio.post(ApiConstants.userSetup,
        data: {'method': method, 'madhab': madhab},
        options: Options(extra: {'sessionVersion': storage.sessionVersion}));
  }

  /// False means no server update. Explicit refresh throws on failure so the UI
  /// can explain that the saved location remains in use.
  Future<bool> refresh({bool force = false}) {
    final version = storage.sessionVersion;
    return _serialize(() async {
      try {
        if (!await storage.hasAccessToken() ||
            version != storage.sessionVersion) {
          return false;
        }
        final account = await storage.getUsername();
        if (account == null) return false;
        final cached = await _cached(account);
        if (!force && cached['manual'] == true) return false;
        final instant = now().toUtc();
        final timezone = await service.getTimezone();
        final checked =
            DateTime.tryParse(cached['checked_at'] as String? ?? '');
        final attempted =
            DateTime.tryParse(cached['attempted_at'] as String? ?? '');
        bool recent(DateTime? value, Duration age) =>
            value != null &&
            !instant.isBefore(value) &&
            instant.difference(value) < age;
        if (!force &&
            timezone == cached['timezone'] &&
            recent(checked, const Duration(hours: 6))) {
          return false;
        }
        if (!force &&
            cached['attempt_timezone'] == timezone &&
            recent(attempted, const Duration(minutes: 15))) {
          return false;
        }
        // Remember the first permission attempt, even when GPS is unavailable.
        final attemptState = {
          ...cached,
          'attempted_at': instant.toIso8601String(),
          'permission_requested': true,
          'attempt_timezone': timezone
        };
        if (!await storage.saveLocationState(
            account, jsonEncode(attemptState), version)) {
          return false;
        }
        final location = await service
            .getLocation(
                requestPermission:
                    force || cached['permission_requested'] != true)
            .timeout(const Duration(seconds: 20));
        if (location == null) throw StateError('Location unavailable');
        if (version != storage.sessionVersion) return false;
        final data = {
          'latitude': location.latitude,
          'longitude': location.longitude,
          'timezone': location.timezone
        };
        final moved = cached['latitude'] == null ||
            cached['longitude'] == null ||
            Geolocator.distanceBetween(
                    (cached['latitude'] as num).toDouble(),
                    (cached['longitude'] as num).toDouble(),
                    location.latitude,
                    location.longitude) >=
                5000;
        final update =
            force || moved || cached['timezone'] != location.timezone;
        if (update) {
          await dio.put(ApiConstants.userLocation,
              data: data, options: Options(extra: {'sessionVersion': version}));
        }
        // Retain the server's coordinates when the change is below 5 km.
        final saved = await storage.saveLocationState(
            account,
            jsonEncode({
              ...attemptState,
              if (update) ...data,
              'manual': false,
              'name': null,
              'checked_at': instant.toIso8601String(),
            }),
            version);
        return update && saved;
      } catch (_) {
        if (force) rethrow;
        return false;
      }
    });
  }
}
