import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/error/either.dart';
import 'package:frontend/core/error/failures.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_log_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/domain/repositories/prayer_repository.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/ui/screens/prayer_grid_screen.dart';

String _today() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}'
      '-${now.day.toString().padLeft(2, '0')}';
}

/// A fake repository. In tests we swap it in via ProviderScope.overrideWithValue
/// — this is how you test a widget without a real backend.
class FakePrayerRepository implements PrayerRepository {
  final List<DailyCountEntity> days;
  final Set<String> _logged = {};
  final Map<String, bool> _storedKaza = {};
  int logCalls = 0;
  bool? lastKaza;
  int unlogCalls = 0;
  int detailCalls = 0;
  PrayerStatusEntity status;
  MonthDetailEntity monthDetail;

  FakePrayerRepository(this.days,
      {PrayerStatusEntity? status, MonthDetailEntity? monthDetail})
      : status = status ??
            const PrayerStatusEntity(
              date: '2026-08-18',
              prayers: {
                'fazr': false,
                'zuhr': false,
                'asr': false,
                'maghrib': false,
                'isha': false
              },
              currentPrayer: 'fazr',
            ),
        monthDetail = monthDetail ?? const MonthDetailEntity(days: {});

  @override
  Future<Either<Failure, List<DailyCountEntity>>> getMonth({
    required String month,
  }) async {
    return Right(days);
  }

  /// A mark made elsewhere (another device) that [status] doesn't show yet.
  void markedElsewhere(String date, String prayer, {bool kaza = false}) {
    _logged.add('$date/$prayer');
    _storedKaza['$date/$prayer'] = kaza;
  }

  @override
  Future<Either<Failure, PrayerLogEntity>> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  }) async {
    logCalls += 1;
    lastKaza = kaza;
    // Like the backend: an existing mark is kept as it is.
    final key = '$date/$prayer';
    final created = _logged.add(key);
    if (created) {
      _storedKaza[key] = kaza;
      final index = days.indexWhere((day) => day.date == date);
      if (index >= 0) {
        days[index] = days[index].copyWith(count: days[index].count + 1);
      } else {
        days.add(DailyCountEntity(date: date, count: 1));
      }
    }
    return Right(
      PrayerLogEntity(
          id: '1',
          date: date,
          prayer: prayer,
          prayedAt: DateTime.now(),
          kaza: _storedKaza[key]!,
          created: created),
    );
  }

  @override
  Future<Either<Failure, void>> unlogPrayer({
    required String date,
    required String prayer,
  }) async {
    unlogCalls += 1;
    _storedKaza.remove('$date/$prayer');
    if (_logged.remove('$date/$prayer')) {
      final index = days.indexWhere((day) => day.date == date);
      if (index >= 0) {
        final count = days[index].count - 1;
        if (count == 0) {
          days.removeAt(index);
        } else {
          days[index] = days[index].copyWith(count: count);
        }
      }
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, PrayerStatusEntity>> getStatus() async {
    return Right(status);
  }

  @override
  Future<Either<Failure, void>> updateLocation({
    required double latitude,
    required double longitude,
    String? timezone,
  }) async {
    return const Right(null);
  }

  @override
  Future<Either<Failure, MonthDetailEntity>> getMonthDetail({
    required String month,
  }) async {
    detailCalls += 1;
    return Right(monthDetail);
  }
}

Widget _buildApp(FakePrayerRepository repo) {
  return ProviderScope(
    overrides: [
      prayerRepositoryProvider.overrideWithValue(repo),
    ],
    child: const MaterialApp(home: PrayerGridScreen()),
  );
}

void main() {
  testWidgets('shows loading, then the daily counts', (tester) async {
    final repo = FakePrayerRepository([
      const DailyCountEntity(date: '2026-08-15', count: 2),
      const DailyCountEntity(date: '2026-08-16', count: 4),
    ]);

    await tester.pumpWidget(_buildApp(repo));

    // AsyncNotifier starts in AsyncLoading until build() completes.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(repo.logCalls, 0);
  });

  testWidgets('tapping "Log Fazr today" updates the grid via the notifier',
      (tester) async {
    final today = _today();
    final repo = FakePrayerRepository([
      DailyCountEntity(date: today, count: 0),
    ]);

    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.text('Log Fazr today'));
    await tester.pumpAndSettle();

    expect(repo.logCalls, 1);
    // The notifier refetched the authoritative count: 0 -> 1.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    await tester.tap(find.text('Log Fazr today'));
    await tester.pumpAndSettle();
    expect(repo.logCalls, 2);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  test('mutations refresh month details and repeated unlogs stay empty',
      () async {
    final repo = FakePrayerRepository([]);
    final container = ProviderContainer(overrides: [
      prayerRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
    final subscription = container.listen(prayerNotifierProvider, (_, __) {});
    addTearDown(subscription.close);
    await container.read(prayerNotifierProvider.future);
    await container.read(monthDetailProvider.future);
    final notifier = container.read(prayerNotifierProvider.notifier);
    await notifier.logPrayer(date: _today(), prayer: 'fazr');
    expect(
        (await container.read(prayerNotifierProvider.future)).single.count, 1);
    await container.read(monthDetailProvider.future);
    expect(repo.detailCalls, 2);
    await notifier.unlogPrayer(date: _today(), prayer: 'fazr');
    expect(await container.read(prayerNotifierProvider.future), isEmpty);
    await container.read(monthDetailProvider.future);
    expect(repo.detailCalls, 3);
    await notifier.unlogPrayer(date: _today(), prayer: 'fazr');
    expect(await container.read(prayerNotifierProvider.future), isEmpty);
  });

  test('prayerStatusProvider returns today\'s status from the backend',
      () async {
    final repo = FakePrayerRepository([]);
    final container = ProviderContainer(
      overrides: [
        prayerRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(() => container.dispose());

    final status = await container.read(prayerStatusProvider.future);

    expect(status.date, '2026-08-18');
    expect(status.currentPrayer, 'fazr');
    expect(status.prayers['fazr'], false);
  });
}
