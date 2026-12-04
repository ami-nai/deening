import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:frontend/shared/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/location/location_screen.dart';
import 'package:frontend/core/location/location_service.dart';
import 'package:frontend/core/location/location_sync.dart';
import 'package:frontend/core/storage/secure_storage.dart';
import 'logout_test.dart' show MemorySecureStorage;

class ScreenLocationManager extends LocationManager {
  ScreenLocationManager()
      : super(
            storage: SecureStorage(storage: MemorySecureStorage()),
            dio: Dio(),
            service: LocationService());
  bool manual = false;
  bool failRefresh = false;
  bool failLoad = false;
  Map<String, dynamic> city = {
    'name': 'Dhaka, Bangladesh',
    'latitude': 23.8,
    'longitude': 90.4,
    'timezone': 'Asia/Dhaka'
  };
  @override
  Future<Map<String, dynamic>> load() async {
    if (failLoad) throw StateError('Offline');
    return {...city, 'manual': manual};
  }

  @override
  Future<List<Map<String, dynamic>>> search(String query) async => [city];
  @override
  Future<void> selectCity(Map<String, dynamic> value) async {
    manual = true;
  }

  @override
  Future<bool> refresh({bool force = false}) async {
    if (failRefresh) throw StateError('GPS denied');
    manual = false;
    return true;
  }
}

void main() {
  testWidgets(
      'city selection persists visibly and automatic refresh is explicit',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final manager = ScreenLocationManager();
    await tester.pumpWidget(ProviderScope(
        overrides: [locationManagerProvider.overrideWithValue(manager)],
        child: RepaintBoundary(
            key: const ValueKey('preview'),
            child: MaterialApp(
                theme: AppTheme.lightTheme, home: const LocationScreen()))));
    await tester.pumpAndSettle();
    await tester.runAsync(() => capture(tester, 'initial'));
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Dhaka');
    await tester.ensureVisible(find.text('Search cities'));
    await tester.tap(find.text('Search cities'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dhaka, Bangladesh'));
    await tester.tap(find.text('Dhaka, Bangladesh'));
    await tester.pumpAndSettle();
    expect(manager.manual, false);
    await tester.tap(find.text('Use this city'));
    await tester.pumpAndSettle();
    expect(manager.manual, true);
    expect(find.text('Location changed to Dhaka, Bangladesh.'), findsOneWidget);
    await tester.runAsync(() => capture(tester, 'saved'));
    // Saving succeeds even if the subsequent details request fails.
    manager.failLoad = true;
    await tester.ensureVisible(find.text('Use automatic location'));
    await tester.ensureVisible(find.text('Use automatic location'));
    await tester.tap(find.text('Use automatic location'));
    await tester.pumpAndSettle();
    expect(manager.manual, false);
    expect(find.text('Automatic location updated.'), findsOneWidget);
    expect(find.text('Device location'), findsOneWidget);
    expect(find.text('Dhaka, Bangladesh'), findsNothing);
  });

  testWidgets('failed refresh retains the selected city and offers retry',
      (tester) async {
    final manager = ScreenLocationManager()
      ..manual = true
      ..failRefresh = true;
    await tester.pumpWidget(ProviderScope(
        overrides: [locationManagerProvider.overrideWithValue(manager)],
        child: RepaintBoundary(
            key: const ValueKey('preview'),
            child: MaterialApp(
                theme: AppTheme.lightTheme, home: const LocationScreen()))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use automatic location'));
    await tester.tap(find.text('Use automatic location'));
    await tester.pumpAndSettle();
    expect(manager.manual, true);
    expect(find.textContaining('Your saved location is still in use.'),
        findsOneWidget);
    manager.failRefresh = false;
    await tester.ensureVisible(find.text('Use automatic location'));
    await tester.tap(find.text('Use automatic location'));
    await tester.pumpAndSettle();
    expect(manager.manual, false);
  });
}

Future<void> capture(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('preview')));
  final image = await boundary.toImage(pixelRatio: 2);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('/tmp/deening-location-$name.png')
      .writeAsBytes(data!.buffer.asUint8List());
  image.dispose();
}
