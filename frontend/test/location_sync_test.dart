import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/location/location_service.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'logout_test.dart' show MemorySecureStorage;

class FakeLocationService extends LocationService {
  String timezone = 'Asia/Dhaka';
  LocationData? location = const LocationData(
      latitude: 23.81, longitude: 90.41, timezone: 'Asia/Dhaka');
  Completer<LocationData?>? gate;
  int calls = 0;
  final permissions = <bool>[];
  @override
  Future<String> getTimezone() async => timezone;
  @override
  Future<LocationData?> getLocation({bool requestPermission = false}) async {
    calls++;
    permissions.add(requestPermission);
    if (gate != null) return await gate!.future;
    return location;
  }
}

class LocationAdapter implements HttpClientAdapter {
  final updates = <Map<String, dynamic>>[];
  bool fail = false;
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (fail) return ResponseBody.fromString('{}', 503);
    updates.add(Map<String, dynamic>.from(options.data));
    return ResponseBody.fromString('', 204);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late SecureStorage storage;
  late FakeLocationService service;
  late LocationAdapter adapter;
  late LocationManager manager;
  late DateTime now;
  setUp(() async {
    storage = SecureStorage(storage: MemorySecureStorage());
    await storage.saveSession(
        accessToken: 'a',
        refreshToken: 'r',
        username: 'alice',
        expectedVersion: 0);
    now = DateTime.utc(2026, 11, 21);
    service = FakeLocationService();
    adapter = LocationAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    manager = LocationManager(
        storage: storage, dio: dio, service: service, now: () => now);
  });

  test('fresh location skips GPS; stale unchanged location avoids server write',
      () async {
    expect(await manager.refresh(), true);
    expect(await manager.refresh(), false);
    expect(service.calls, 1);
    now = now.add(const Duration(hours: 6));
    expect(await manager.refresh(), false);
    expect(service.calls, 2);
    expect(adapter.updates.length, 1);
    expect(service.permissions, [true, false]);
  });

  test('meaningful movement updates the saved coordinates', () async {
    await manager.refresh();
    now = now.add(const Duration(hours: 7));
    service.location = const LocationData(
        latitude: 24.0, longitude: 90.5, timezone: 'Asia/Dhaka');
    expect(await manager.refresh(), true);
    expect(adapter.updates.last['latitude'], 24.0);
  });

  test('manual selection wins over GPS already in progress', () async {
    service.gate = Completer<LocationData?>();
    final gps = manager.refresh();
    while (service.calls == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    final manual = manager.selectCity({
      'name': 'London',
      'latitude': 51.5,
      'longitude': -0.12,
      'timezone': 'Europe/London'
    });
    service.gate!.complete(service.location);
    await gps;
    await manual;
    expect(adapter.updates.last['timezone'], 'Europe/London');
    expect(await manager.refresh(), false);
  });

  test('timezone change refreshes even within the freshness window', () async {
    await manager.refresh();
    service.timezone = 'Asia/Kolkata';
    service.location = const LocationData(
        latitude: 22.57, longitude: 88.36, timezone: 'Asia/Kolkata');
    now = now.add(const Duration(minutes: 1));
    expect(await manager.refresh(), true);
    expect(adapter.updates.last['timezone'], 'Asia/Kolkata');
  });

  test(
      'manual city persists across managers and is not overwritten automatically',
      () async {
    await manager.selectCity({
      'name': 'London',
      'latitude': 51.5,
      'longitude': -0.12,
      'timezone': 'Europe/London'
    });
    expect(await manager.refresh(), false);
    expect(service.calls, 0);
    expect(await manager.refresh(force: true), true);
    expect(adapter.updates.last['timezone'], 'Asia/Dhaka');
    final cache = jsonDecode((await storage.readLocationState('alice'))!);
    expect(cache['manual'], false);
  });

  test(
      'GPS failure preserves saved location and does not repeatedly request permission',
      () async {
    await manager.refresh();
    final original = adapter.updates.single;
    now = now.add(const Duration(hours: 7));
    service.location = null;
    expect(await manager.refresh(), false);
    expect(await manager.refresh(), false);
    expect(service.calls, 2);
    expect(adapter.updates, [original]);
    expect(() => manager.refresh(force: true), throwsStateError);
  });

  test('failed upload is retried and never becomes a fresh success', () async {
    adapter.fail = true;
    expect(await manager.refresh(), false);
    adapter.fail = false;
    now = now.add(const Duration(minutes: 16));
    expect(await manager.refresh(), true);
    expect(service.calls, 2);
  });

  test(
      'logout discards pending GPS result and other accounts get their own cache',
      () async {
    service.gate = Completer<LocationData?>();
    final work = manager.refresh();
    while (service.calls == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    await storage.clearAll();
    service.gate!.complete(service.location);
    expect(await work, false);
    expect(adapter.updates, isEmpty);
    service.gate = null;
    await storage.saveSession(
        accessToken: 'b',
        refreshToken: 'r',
        username: 'bob',
        expectedVersion: storage.sessionVersion);
    expect(await manager.refresh(), true);
    expect(service.permissions, [true, true]);
  });
}
