import 'package:equatable/equatable.dart';

/// Per-prayer marks for each day of a month. [days] holds every marked
/// prayer; [kaza] lists the ones prayed after their time, which are shown
/// faded and don't count.
class MonthDetailEntity extends Equatable {
  final Map<String, Map<String, bool>> days;
  final Map<String, List<String>> kaza;

  /// The month these marks are for (`yyyy-MM`), when known.
  final String? month;

  const MonthDetailEntity({
    required this.days,
    this.kaza = const {},
    this.month,
  });

  MonthDetailEntity forMonth(String month) =>
      MonthDetailEntity(days: days, kaza: kaza, month: month);

  /// Prayers for a date, all false when nothing was marked.
  Map<String, bool> getPrayersForDate(String date) {
    return days[date] ??
        {
          'fazr': false,
          'zuhr': false,
          'asr': false,
          'maghrib': false,
          'isha': false,
        };
  }

  bool isMarked(String date, String prayer) => days[date]?[prayer] ?? false;

  bool isKaza(String date, String prayer) =>
      kaza[date]?.contains(prayer) ?? false;

  /// Prayers prayed on time that day: the ones that count.
  int onTimeCount(String date) {
    final prayers = days[date];
    if (prayers == null) return 0;
    return prayers.entries.where((e) => e.value && !isKaza(date, e.key)).length;
  }

  int kazaCount(String date) => kaza[date]?.length ?? 0;

  @override
  List<Object?> get props => [days, kaza, month];
}
