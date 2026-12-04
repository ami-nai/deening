import 'package:equatable/equatable.dart';

/// Calendar date plus the active prayer day's flags. Before Fajr, all five
/// prayers belong to the previous day (resolved in the backend timezone).
class PrayerStatusEntity extends Equatable {
  final String date;
  final Map<String, bool> prayers;
  final String? currentPrayer;

  final String? currentPrayerDate;
  final bool? currentPrayerMarked;

  const PrayerStatusEntity({
    required this.date,
    required this.prayers,
    this.currentPrayer,
    this.currentPrayerDate,
    this.currentPrayerMarked,
  });

  String dateFor(String prayer) => currentPrayerDate ?? date;

  bool get isCurrentPrayerMarked =>
      currentPrayerMarked ?? prayers[currentPrayer] ?? false;

  Map<String, bool> get actionablePrayers => {
        ...prayers,
        if (currentPrayer != null) currentPrayer!: isCurrentPrayerMarked,
      };

  @override
  List<Object?> get props =>
      [date, prayers, currentPrayer, currentPrayerDate, currentPrayerMarked];
}
