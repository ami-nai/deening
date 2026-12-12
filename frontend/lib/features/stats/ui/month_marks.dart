import '../../prayers/domain/entities/month_detail_entity.dart';
import '../../prayers/domain/entities/prayer_status_entity.dart';

/// How one prayer on one day shows in Stats.
enum PrayerMark { onTime, kaza, missed, notYet }

/// One month of prayer marks, read against the backend's prayer day: what each
/// cell shows and the month's counts. Only on-time prayers count; kaza ones
/// are kept and shown, faded.
class MonthMarks {
  final int year;
  final int month;
  final MonthDetailEntity detail;
  final PrayerStatusEntity? status;

  /// The prayer day in progress (`yyyy-MM-dd`). Later days haven't come yet.
  final String today;

  MonthMarks({
    required this.year,
    required this.month,
    required this.detail,
    required this.status,
    DateTime? now,
  }) : today = status?.activeDay ?? _iso(now ?? DateTime.now());

  /// Parses a `yyyy-MM` month key.
  factory MonthMarks.forKey(
    String monthKey, {
    required MonthDetailEntity detail,
    required PrayerStatusEntity? status,
  }) {
    final parts = monthKey.split('-');
    return MonthMarks(
      year: int.parse(parts[0]),
      month: int.parse(parts[1]),
      detail: detail,
      status: status,
    );
  }

  int get daysInMonth => DateTime(year, month + 1, 0).day;

  String dateOf(int day) => _iso(DateTime(year, month, day));

  bool isToday(int day) => dateOf(day) == today;

  PrayerMark mark(int day, String prayer) {
    final date = dateOf(day);
    if (detail.isMarked(date, prayer)) {
      return detail.isKaza(date, prayer) ? PrayerMark.kaza : PrayerMark.onTime;
    }
    final order = date.compareTo(today);
    if (order > 0) return PrayerMark.notYet;
    final current = status?.currentPrayer;
    if (order == 0 &&
        current != null &&
        prayerOrder.indexOf(prayer) > prayerOrder.indexOf(current)) {
      return PrayerMark.notYet;
    }
    return PrayerMark.missed;
  }

  int _count(String prayer, PrayerMark wanted) => [
        for (var day = 1; day <= daysInMonth; day++) mark(day, prayer),
      ].where((m) => m == wanted).length;

  int onTime(String prayer) => _count(prayer, PrayerMark.onTime);

  int kaza(String prayer) => _count(prayer, PrayerMark.kaza);

  /// Days this prayer's time has come this month.
  int possible(String prayer) =>
      daysInMonth - _count(prayer, PrayerMark.notYet);

  int get onTimeTotal => prayerOrder.fold(0, (sum, p) => sum + onTime(p));

  int get kazaTotal => prayerOrder.fold(0, (sum, p) => sum + kaza(p));

  int get possibleTotal => prayerOrder.fold(0, (sum, p) => sum + possible(p));
}

String _iso(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
