import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/error/either.dart';
import 'package:frontend/core/error/failures.dart';
import 'package:frontend/features/prayers/data/models/month_detail_model.dart';
import 'package:frontend/features/prayers/data/models/prayer_status_model.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_log_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/stats/domain/entities/user_stats_entity.dart';
import 'package:frontend/features/stats/domain/repositories/stats_repository.dart';
import 'package:frontend/features/stats/ui/month_marks.dart';
import 'package:frontend/features/stats/ui/providers/stats_provider.dart';
import 'package:frontend/features/stats/ui/screens/stats_screen.dart';
import 'package:frontend/features/stats/ui/widgets/day_sheet.dart';
import 'prayer_provider_test.dart' show FakePrayerRepository;

/// Saturday 12 December 2026, during Asr. The last three days can be marked.
const status = PrayerStatusEntity(
  date: '2026-12-12',
  prayers: {
    'fazr': true,
    'zuhr': true,
    'asr': false,
    'maghrib': false,
    'isha': false,
  },
  currentPrayer: 'asr',
  currentPrayerDate: '2026-12-12',
  kazaPrayers: ['fazr'],
  backfillFrom: '2026-12-09',
);

Map<String, bool> marked(Set<String> prayers) => {
      for (final p in prayerOrder) p: prayers.contains(p),
    };

final december = MonthDetailEntity(
  days: {
    '2026-12-03': marked({'fazr', 'zuhr', 'asr', 'maghrib', 'isha'}),
    '2026-12-10': marked({'fazr', 'asr', 'maghrib', 'isha'}),
    '2026-12-12': marked({'fazr', 'zuhr'}),
  },
  kaza: const {
    '2026-12-10': ['isha'],
    '2026-12-12': ['fazr'],
  },
);

/// Keeps the month detail in step with logs, as the backend would.
class DetailRepository extends FakePrayerRepository {
  DetailRepository() : super([], status: status, monthDetail: december);

  @override
  Future<Either<Failure, PrayerLogEntity>> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  }) async {
    monthDetail = MonthDetailEntity(
      days: {
        ...monthDetail.days,
        date: {...monthDetail.getPrayersForDate(date), prayer: true},
      },
      kaza: {
        ...monthDetail.kaza,
        if (kaza) date: [...?monthDetail.kaza[date], prayer],
      },
    );
    return super.logPrayer(date: date, prayer: prayer, kaza: kaza);
  }
}

/// December arrives at once; November waits until the test completes it.
class SlowMonthRepository extends DetailRepository {
  final november = Completer<Either<Failure, MonthDetailEntity>>();

  @override
  Future<Either<Failure, MonthDetailEntity>> getMonthDetail({
    required String month,
  }) =>
      month == '2026-11' ? november.future : super.getMonthDetail(month: month);
}

class FakeStats implements StatsRepository {
  @override
  Future<Either<Failure, UserStatsEntity>> getStats() async => const Right(
      UserStatsEntity(totalPrayed: 40, currentStreak: 2, longestStreak: 9));
}

Future<void> pumpStats(WidgetTester tester, FakePrayerRepository repo) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prayerRepositoryProvider.overrideWithValue(repo),
      statsRepositoryProvider.overrideWithValue(FakeStats()),
      selectedMonthProvider.overrideWith((ref) => '2026-12'),
    ],
    child: const MaterialApp(home: StatsScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('parsing', () {
    test('month detail reads days and kaza', () {
      final model = MonthDetailModel.fromJson({
        'days': {
          '2026-12-10': {
            'fazr': true,
            'zuhr': false,
            'asr': true,
            'maghrib': false,
            'isha': false,
          },
        },
        'kaza': {
          '2026-12-10': ['asr'],
        },
      }).toEntity();
      expect(model.isMarked('2026-12-10', 'fazr'), true);
      expect(model.isKaza('2026-12-10', 'asr'), true);
      expect(model.onTimeCount('2026-12-10'), 1);
      expect(model.kazaCount('2026-12-10'), 1);
    });

    test('month detail still reads the older flat shape', () {
      final model = MonthDetailModel.fromJson({
        '2026-12-10': {
          'fazr': true,
          'zuhr': true,
          'asr': false,
          'maghrib': false,
          'isha': false,
        },
      }).toEntity();
      expect(model.onTimeCount('2026-12-10'), 2);
      expect(model.kaza, isEmpty);
    });

    test('status reads kaza prayers and the backfill window', () {
      final entity = PrayerStatusModel.fromJson({
        'date': '2026-12-12',
        'prayers': {'fazr': true},
        'current_prayer': 'asr',
        'current_prayer_date': '2026-12-12',
        'current_prayer_marked': false,
        'kaza_prayers': ['fazr'],
        'backfill_from': '2026-12-09',
      }).toEntity();
      expect(entity.isKaza('fazr'), true);
      expect(entity.backfillFrom, '2026-12-09');

      final older = PrayerStatusModel.fromJson({
        'date': '2026-12-12',
        'prayers': <String, bool>{},
      }).toEntity();
      expect(older.kazaPrayers, isEmpty);
      expect(older.backfillFrom, isNull);
    });
  });

  test('mark rules mirror the backend', () {
    expect(status.ruleFor('2026-12-12', 'asr'), MarkRule.onTime);
    expect(status.ruleFor('2026-12-12', 'zuhr'), MarkRule.choose);
    expect(status.ruleFor('2026-12-12', 'maghrib'), MarkRule.notYet);
    expect(status.ruleFor('2026-12-13', 'fazr'), MarkRule.notYet);
    expect(status.ruleFor('2026-12-09', 'isha'), MarkRule.choose);
    expect(status.ruleFor('2026-12-08', 'isha'), MarkRule.tooOld);

    // Before Fajr the active day is still yesterday.
    const beforeFajr = PrayerStatusEntity(
      date: '2026-12-13',
      prayers: {},
      currentPrayer: 'isha',
      currentPrayerDate: '2026-12-12',
      backfillFrom: '2026-12-09',
    );
    expect(beforeFajr.ruleFor('2026-12-12', 'isha'), MarkRule.onTime);
    expect(beforeFajr.ruleFor('2026-12-13', 'fazr'), MarkRule.notYet);
  });

  test('only on-time prayers count; later ones have not come yet', () {
    final marks =
        MonthMarks.forKey('2026-12', detail: december, status: status);
    expect(marks.mark(10, 'isha'), PrayerMark.kaza);
    expect(marks.mark(10, 'zuhr'), PrayerMark.missed);
    expect(marks.mark(12, 'fazr'), PrayerMark.kaza);
    expect(marks.mark(12, 'asr'), PrayerMark.missed);
    expect(marks.mark(12, 'maghrib'), PrayerMark.notYet);
    expect(marks.mark(13, 'fazr'), PrayerMark.notYet);
    expect(marks.onTimeTotal, 5 + 3 + 1);
    expect(marks.kazaTotal, 2);
    expect(marks.possible('asr'), 12);
    expect(marks.possible('maghrib'), 11);
  });

  testWidgets('stats shows the month and stops at the current one',
      (tester) async {
    await pumpStats(tester, DetailRepository());
    expect(find.text('December'), findsOneWidget);
    expect(find.text('9'), findsWidgets); // on-time total
    expect(find.text('2 more as kaza'), findsOneWidget);
    final next = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded));
    expect(next.onPressed, isNull);
  });

  testWidgets('a month that is loading never shows as missed', (tester) async {
    final repo = SlowMonthRepository();
    await pumpStats(tester, repo);
    expect(find.bySemanticsLabel(RegExp(r'\b3 December: 5 on time')),
        findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    // November is on its way: December's marks stay, for December's days,
    // and the grid can't be tapped.
    expect(find.text('November'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'\b3 December: 5 on time')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'November: 0 on time')), findsNothing);
    await tester.tap(find.text('12').first, warnIfMissed: false);
    await tester.pump();
    expect(find.byType(DaySheet), findsNothing);

    repo.november.complete(const Right(MonthDetailEntity(days: {
      '2026-11-05': {
        'fazr': true,
        'zuhr': true,
        'asr': false,
        'maghrib': false,
        'isha': false,
      },
    })));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp(r'\b5 November: 2 on time')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'December')), findsNothing);
  });

  testWidgets('a day in the window can be marked as kaza from stats',
      (tester) async {
    final repo = DetailRepository();
    await pumpStats(tester, repo);
    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Thursday 10 December')));
    await tester.pumpAndSettle();
    semantics.dispose();

    expect(find.text('Thursday'), findsOneWidget);
    // Zuhr is the only unmarked prayer that day.
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    expect(find.text('Did you pray Zuhr on time?'), findsOneWidget);
    // The question sits above the day sheet, which also lists Isha as kaza.
    await tester.tap(find.text('Kaza').last);
    await tester.pumpAndSettle();

    expect(repo.lastKaza, true);
    expect(find.text('Mark'), findsNothing);
    expect(find.text('Kaza'), findsNWidgets(2)); // Zuhr and Isha
  });

  testWidgets('older days are read-only and future days do not open',
      (tester) async {
    await pumpStats(tester, DetailRepository());
    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Sunday 13 December')));
    await tester.pumpAndSettle();
    expect(find.text('Sunday'), findsNothing);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^Thursday 3 December')));
    await tester.pumpAndSettle();
    semantics.dispose();
    expect(find.text('Only today and the 3 days before it can be changed.'),
        findsOneWidget);
    expect(find.text('Mark'), findsNothing);
    expect(find.text('Unmark'), findsNothing);
  });
}
