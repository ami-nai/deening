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
  bool failCalculation = false;
  String? method;
  String? madhab;
  final calculations = <(String?, String?)>[];

  /// False until a location is saved.
  bool located = true;
  bool setupComplete = false;
  Object? setupError;
  final setups = <(String?, String)>[];
  void Function()? onSetup;
  Map<String, dynamic> city = {
    'name': 'Dhaka, Bangladesh',
    'latitude': 23.8,
    'longitude': 90.4,
    'timezone': 'Asia/Dhaka',
    'prayer_times': {
      'fazr': '05:05',
      'zuhr': '11:52',
      'asr': '15:36',
      'maghrib': '17:13',
      'isha': '18:32',
    },
  };
  @override
  Future<Map<String, dynamic>> load() async {
    if (failLoad) throw StateError('Offline');
    return {
      ...located ? city : {'timezone': 'UTC'},
      'manual': located && manual,
      'setup_complete': setupComplete,
      'method': method ?? 'karachi',
      'madhab': madhab ?? 'hanafi',
      'method_is_auto': method == null,
      'madhab_is_auto': madhab == null,
      'region_method': 'karachi',
      'region_madhab': 'hanafi',
    };
  }

  @override
  Future<void> setCalculation({String? method, String? madhab}) async {
    if (failCalculation) throw StateError('Offline');
    calculations.add((method, madhab));
    this.method = method;
    this.madhab = madhab;
  }

  @override
  Future<List<Map<String, dynamic>>> search(String query) async => [city];
  @override
  Future<void> selectCity(Map<String, dynamic> value) async {
    manual = true;
    located = true;
  }

  @override
  Future<void> completeSetup({String? method, required String madhab}) async {
    if (setupError != null) throw setupError!;
    setups.add((method, madhab));
    this.method = method;
    this.madhab = madhab;
    setupComplete = true;
    onSetup?.call();
  }

  @override
  Future<bool> refresh({bool force = false}) async {
    if (failRefresh) throw StateError('GPS denied');
    manual = false;
    located = true;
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
    // Today's times at the location, to check against the local mosque.
    expect(find.text("Your phone's location"), findsOneWidget);
    expect(find.text('5:05'), findsOneWidget);
    expect(find.text('5:13'), findsOneWidget);
    await tester.tap(find.text('A city I choose'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Dhaka');
    await tester.ensureVisible(find.byTooltip('Search cities'));
    await tester.tap(find.byTooltip('Search cities'));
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
    await tester.ensureVisible(find.text('Automatic'));
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    expect(manager.manual, false);
    expect(find.text('Automatic location updated.'), findsOneWidget);
    expect(find.text("Your phone's location"), findsOneWidget);
    expect(find.text('Dhaka, Bangladesh'), findsNothing);
  });

  testWidgets('method and Asr follow the region until the user chooses',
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
    final karachi = find.text('University of Islamic Sciences, Karachi');
    expect(find.text('Common in your region'), findsNWidgets(2));

    // The method sheet names what the region uses; choosing saves at once.
    await tapVisible(tester, karachi);
    await tester.runAsync(() => capture(tester, 'method-sheet'));
    expect(
        find.text('Uses University of Islamic Sciences, Karachi here, and '
            'changes if you move.'),
        findsOneWidget);
    await tapVisible(tester, find.text('Egyptian General Authority of Survey'));
    expect(manager.calculations, [('egyptian', null)]);
    expect(find.text('Method changed to Egyptian General Authority of Survey.'),
        findsOneWidget);
    await tester.ensureVisible(find.text('Chosen by you'));
    await tester.pumpAndSettle();
    expect(find.text('Chosen by you'), findsOneWidget);
    await tester.runAsync(() => capture(tester, 'method-chosen'));

    // Asr keeps the chosen method.
    await tapVisible(tester, find.text('Hanafi'));
    await tapVisible(tester, find.text("Standard (Shafi'i, Maliki, Hanbali)"));
    expect(manager.calculations.last, ('egyptian', 'shafi'));
    expect(find.text("Asr changed to Standard (Shafi'i, Maliki, Hanbali)."),
        findsOneWidget);

    // Back to the region; dismissing or choosing the same changes nothing.
    await tapVisible(tester, find.text('Egyptian General Authority of Survey'));
    await tapVisible(tester, find.text('For your region'));
    expect(manager.calculations.last, (null, 'shafi'));
    expect(find.text('Method now follows your region.'), findsOneWidget);
    await tapVisible(tester, karachi);
    await tapVisible(tester, find.text('For your region'));
    expect(manager.calculations, hasLength(3));
  });

  testWidgets('a failed calculation change keeps the method in use',
      (tester) async {
    final manager = ScreenLocationManager()..failCalculation = true;
    await tester.pumpWidget(ProviderScope(
        overrides: [locationManagerProvider.overrideWithValue(manager)],
        child: MaterialApp(
            theme: AppTheme.lightTheme, home: const LocationScreen())));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Hanafi'));
    await tapVisible(tester, find.text("Standard (Shafi'i, Maliki, Hanbali)"));
    expect(
        find.textContaining("Couldn't change the Asr time."), findsOneWidget);
    expect(manager.calculations, isEmpty);
    await tester.scrollUntilVisible(find.text('Hanafi'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Hanafi'), findsOneWidget);
    expect(find.text('Common in your region'), findsNWidgets(2));
  });

  testWidgets('a location that fails to load offers to try again',
      (tester) async {
    final manager = ScreenLocationManager()..failLoad = true;
    await tester.pumpWidget(ProviderScope(
        overrides: [locationManagerProvider.overrideWithValue(manager)],
        child: MaterialApp(
            theme: AppTheme.lightTheme, home: const LocationScreen())));
    await tester.pumpAndSettle();
    expect(find.text("Your location couldn't be loaded"), findsOneWidget);
    manager.failLoad = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("Your phone's location"), findsOneWidget);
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
    expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
    await tester.ensureVisible(find.text('Automatic'));
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    expect(manager.manual, true);
    expect(find.textContaining('Your saved location is still in use.'),
        findsOneWidget);
    manager.failRefresh = false;
    await tester.ensureVisible(find.text('Automatic'));
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    expect(manager.manual, false);
  });
}

/// Scrolls [finder] into view, taps it, and waits for the result.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('preview')));
  final image = await boundary.toImage(pixelRatio: 2);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('${Directory.systemTemp.path}/deening-location-$name.png')
      .writeAsBytes(data!.buffer.asUint8List());
  image.dispose();
}
