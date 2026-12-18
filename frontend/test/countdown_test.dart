import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/prayers/data/models/prayer_status_model.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/features/prayers/domain/entities/prayer_status_entity.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/ui/screens/home_screen.dart';
import 'package:frontend/features/prayers/ui/widgets/countdown.dart';
import 'package:frontend/features/stats/ui/month_marks.dart';
import 'package:go_router/go_router.dart';

import 'prayer_provider_test.dart' show FakePrayerRepository;

/// 9:00 on 12 December: Fazr's time ended at sunrise, Zuhr starts at noon.
PrayerStatusEntity morning({DateTime? zuhrAt}) => PrayerStatusEntity(
      date: '2026-12-12',
      prayers: const {
        'fazr': false,
        'zuhr': false,
        'asr': false,
        'maghrib': false,
        'isha': false,
      },
      currentPrayerDate: '2026-12-12',
      nextPrayer: 'zuhr',
      nextPrayerAt: zuhrAt ?? DateTime.utc(2026, 12, 12, 6),
      backfillFrom: '2026-12-09',
    );

Widget arc(DateTime? until,
        {String caption = 'left to pray', VoidCallback? onTimeUp}) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: ArcCountdown(
            until: until,
            caption: caption,
            ink: Colors.black,
            size: 40,
            onTimeUp: onTimeUp,
          ),
        ),
      ),
    );

/// The countdown's number line, read as plain text ("1h 5m").
Finder number(String text) => find.text(text, findRichText: true);

DateTime fromNow(Duration d) => DateTime.now().add(d);

void main() {
  test('time left reads in whole minutes, rounded down', () {
    expect(shortTimeLeft(const Duration(seconds: 59)), '<1m');
    expect(shortTimeLeft(const Duration(minutes: 1, seconds: 59)), '1m');
    expect(shortTimeLeft(const Duration(minutes: 45)), '45m');
    expect(shortTimeLeft(const Duration(hours: 2)), '2h');
    expect(shortTimeLeft(const Duration(hours: 1, minutes: 5, seconds: 59)),
        '1h 5m');
    expect(shortTimeLeft(const Duration(hours: 9, minutes: 59)), '9h 59m');
    expect(spokenTimeLeft(const Duration(hours: 1, minutes: 5)),
        '1 hour 5 minutes');
    expect(spokenTimeLeft(const Duration(minutes: 1)), '1 minute');
    expect(spokenTimeLeft(const Duration(seconds: 30)), 'less than a minute');
  });

  test('status reads when the prayer ends and what comes next', () {
    final status = PrayerStatusModel.fromJson({
      'date': '2026-12-12',
      'prayers': {'fazr': false},
      'current_prayer': 'fazr',
      'current_prayer_date': '2026-12-12',
      'current_prayer_ends_at': '2026-12-12T00:35:00Z',
      'next_prayer': 'zuhr',
      'next_prayer_at': '2026-12-12T05:58:00Z',
    }).toEntity();
    expect(status.currentPrayerEndsAt, DateTime.utc(2026, 12, 12, 0, 35));
    expect(status.nextPrayer, 'zuhr');
    expect(status.nextPrayerAt, DateTime.utc(2026, 12, 12, 5, 58));

    final none = PrayerStatusModel.fromJson({
      'date': '2026-12-12',
      'prayers': <String, bool>{},
    }).toEntity();
    expect(none.currentPrayerEndsAt, isNull);
    expect(none.nextPrayer, isNull);
    expect(none.phase, isNull);
  });

  group('after sunrise', () {
    final status = morning();

    test('no prayer is current and the day is in its morning', () {
      expect(status.currentPrayer, isNull);
      expect(status.phase, morningPhase);
      expect(status.activeDay, '2026-12-12');
    });

    test('Fazr is marked on time or as kaza; Zuhr has not started', () {
      expect(status.ruleFor('2026-12-12', 'fazr'), MarkRule.choose);
      for (final later in ['zuhr', 'asr', 'maghrib', 'isha']) {
        expect(status.ruleFor('2026-12-12', later), MarkRule.notYet,
            reason: later);
      }
    });

    test('the month shows Fazr as missed and the rest as not yet', () {
      final marks = MonthMarks.forKey('2026-12',
          detail: const MonthDetailEntity(days: {}), status: status);
      expect(marks.mark(12, 'fazr'), PrayerMark.missed);
      expect(marks.mark(12, 'zuhr'), PrayerMark.notYet);
      expect(marks.mark(11, 'isha'), PrayerMark.missed);
    });
  });

  test('during Fazr it is on time; during Isha the whole day has begun', () {
    const fazr = PrayerStatusEntity(
      date: '2026-12-12',
      prayers: {},
      currentPrayer: 'fazr',
      currentPrayerDate: '2026-12-12',
      nextPrayer: 'zuhr',
    );
    expect(fazr.ruleFor('2026-12-12', 'fazr'), MarkRule.onTime);
    expect(fazr.ruleFor('2026-12-12', 'zuhr'), MarkRule.notYet);
    expect(fazr.phase, 'fazr');

    const isha = PrayerStatusEntity(
      date: '2026-12-13',
      prayers: {},
      currentPrayer: 'isha',
      currentPrayerDate: '2026-12-12',
      nextPrayer: 'fazr',
    );
    expect(isha.hasStarted('maghrib'), true);
    expect(isha.ruleFor('2026-12-12', 'isha'), MarkRule.onTime);
    expect(isha.ruleFor('2026-12-13', 'fazr'), MarkRule.notYet);
  });

  testWidgets('the time left is set large with what it counts to',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(arc(
        fromNow(const Duration(hours: 1, minutes: 5, seconds: 30)),
        caption: 'until Maghrib'));
    expect(number('1h 5m'), findsOneWidget);
    expect(find.text('until Maghrib'), findsOneWidget);
    expect(find.bySemanticsLabel('1 hour 5 minutes until Maghrib'),
        findsOneWidget);
    handle.dispose();
  });

  testWidgets('nothing is counted without a time, or once it has passed',
      (tester) async {
    await tester.pumpWidget(arc(null));
    expect(find.text('left to pray'), findsNothing);
    await tester.pumpWidget(arc(fromNow(const Duration(seconds: -5))));
    await tester.pump();
    expect(find.text('left to pray'), findsNothing);
  });

  testWidgets('the count moves on as the minutes pass', (tester) async {
    await tester.pumpWidget(
        arc(fromNow(const Duration(minutes: 1, milliseconds: 250))));
    expect(number('1m'), findsOneWidget);
    // Let real time pass the minute, then fire the countdown's timer.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(number('<1m'), findsOneWidget);
  });

  testWidgets('time up is reported once for each moment it arrives',
      (tester) async {
    var calls = 0;
    final ended = fromNow(const Duration(seconds: -1));
    await tester.pumpWidget(arc(ended, onTimeUp: () => calls++));
    await tester.pump();
    expect(calls, 1);

    // A refresh that brings back the same moment doesn't loop.
    await tester.pumpWidget(arc(ended, onTimeUp: () => calls++));
    await tester.pump();
    expect(calls, 1);

    await tester.pumpWidget(
        arc(fromNow(const Duration(seconds: -1)), onTimeUp: () => calls++));
    await tester.pump();
    expect(calls, 2);
  });

  Future<void> pumpHome(
      WidgetTester tester, Future<PrayerStatusEntity> Function() status) async {
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      prayerStatusProvider.overrideWith((ref) => status()),
      prayerRepositoryProvider.overrideWithValue(FakePrayerRepository([])),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
  }

  testWidgets('home in the morning shows Zuhr coming, not a missing location',
      (tester) async {
    await pumpHome(
        tester,
        () async => morning(
            zuhrAt:
                fromNow(const Duration(hours: 2, minutes: 30, seconds: 5))));
    expect(find.text('As-salamu alaykum'), findsOneWidget);
    expect(find.text('No prayer is due now'), findsOneWidget);
    expect(number('2h 30m'), findsOneWidget);
    expect(find.text('until Zuhr'), findsOneWidget);
    expect(find.textContaining('Set your location'), findsNothing);
  });

  PrayerStatusEntity asr({required bool marked}) => PrayerStatusEntity(
        date: '2026-12-12',
        prayers: {'zuhr': true, 'asr': marked},
        currentPrayer: 'asr',
        currentPrayerDate: '2026-12-12',
        currentPrayerMarked: marked,
        currentPrayerEndsAt: fromNow(const Duration(minutes: 45, seconds: 10)),
        nextPrayer: 'maghrib',
        nextPrayerAt: fromNow(const Duration(minutes: 45, seconds: 10)),
      );

  testWidgets('home counts the time left to pray inside the arc',
      (tester) async {
    await pumpHome(tester, () async => asr(marked: false));
    expect(find.text('Asr'), findsWidgets);
    expect(find.text('Not marked yet'), findsOneWidget);
    expect(number('45m'), findsOneWidget);
    expect(find.text('left to pray'), findsOneWidget);
  });

  testWidgets('once prayed, home counts down to the next prayer',
      (tester) async {
    await pumpHome(tester, () async => asr(marked: true));
    expect(find.text('Marked as prayed'), findsOneWidget);
    expect(number('45m'), findsOneWidget);
    expect(find.text('until Maghrib'), findsOneWidget);
  });

  testWidgets('home fetches the next prayer as soon as the time is up',
      (tester) async {
    var fetches = 0;
    final ended = fromNow(const Duration(seconds: -1));
    await pumpHome(tester, () async {
      fetches++;
      return PrayerStatusEntity(
        date: '2026-12-12',
        prayers: const {},
        currentPrayer: 'asr',
        currentPrayerDate: '2026-12-12',
        currentPrayerEndsAt: ended,
        nextPrayer: 'maghrib',
        nextPrayerAt: ended,
      );
    });
    // Once at launch, once when Asr's time was found to be up; the server
    // still saying Asr (a phone clock ahead) doesn't start a loop.
    expect(fetches, 2);
  });
}
