import 'package:equatable/equatable.dart';

/// One day in the month detail: which prayers were prayed.
class MonthDetailDayEntity extends Equatable {
  final String date;
  final Map<String, bool> prayers;

  const MonthDetailDayEntity({
    required this.date,
    required this.prayers,
  });

  @override
  List<Object?> get props => [date, prayers];
}

/// Full month detail response: map of date -> prayers map.
class MonthDetailEntity extends Equatable {
  final Map<String, Map<String, bool>> days;

  const MonthDetailEntity({required this.days});

  /// Get prayers for a specific date, or all false if not found.
  Map<String, bool> getPrayersForDate(String date) {
    return days[date] ?? {'fazr': false, 'zuhr': false, 'asr': false, 'maghrib': false, 'isha': false};
  }

  @override
  List<Object?> get props => [days];
}