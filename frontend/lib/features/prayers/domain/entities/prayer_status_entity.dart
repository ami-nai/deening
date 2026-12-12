import 'package:equatable/equatable.dart';

/// The five daily prayers, in the order of the day.
const prayerOrder = ['fazr', 'zuhr', 'asr', 'maghrib', 'isha'];

/// What marking a prayer allows, mirroring the backend's rule
/// (`prayer_service.check_log_allowed`).
enum MarkRule {
  /// The current prayer: always on time.
  onTime,

  /// An earlier prayer in the backfill window: the user says on time or kaza.
  choose,

  /// Its time hasn't started yet.
  notYet,

  /// Older than the backfill window.
  tooOld,
}

/// Calendar date plus the active prayer day's flags. Before Fajr, all five
/// prayers belong to the previous day (resolved in the backend timezone).
class PrayerStatusEntity extends Equatable {
  final String date;
  final Map<String, bool> prayers;
  final String? currentPrayer;

  final String? currentPrayerDate;
  final bool? currentPrayerMarked;

  /// Prayers of the active day marked as kaza (prayed after their time).
  /// They show as marked but don't count.
  final List<String> kazaPrayers;

  /// Earliest prayer day that can still be marked (`yyyy-MM-dd`).
  final String? backfillFrom;

  const PrayerStatusEntity({
    required this.date,
    required this.prayers,
    this.currentPrayer,
    this.currentPrayerDate,
    this.currentPrayerMarked,
    this.kazaPrayers = const [],
    this.backfillFrom,
  });

  String dateFor(String prayer) => currentPrayerDate ?? date;

  /// The prayer day in progress: yesterday until Fajr, else today.
  String get activeDay => currentPrayerDate ?? date;

  bool isKaza(String prayer) => kazaPrayers.contains(prayer);

  /// How [prayer] on [day] (`yyyy-MM-dd`) can be marked. ISO dates compare
  /// correctly as strings.
  MarkRule ruleFor(String day, String prayer) {
    final active = activeDay;
    if (day.compareTo(active) > 0) return MarkRule.notYet;
    final from = backfillFrom;
    if (from != null && day.compareTo(from) < 0) return MarkRule.tooOld;
    final current = currentPrayer;
    if (day == active && current != null) {
      final gap = prayerOrder.indexOf(prayer) - prayerOrder.indexOf(current);
      if (gap > 0) return MarkRule.notYet;
      if (gap == 0) return MarkRule.onTime;
    }
    return MarkRule.choose;
  }

  bool get isCurrentPrayerMarked =>
      currentPrayerMarked ?? prayers[currentPrayer] ?? false;

  Map<String, bool> get actionablePrayers => {
        ...prayers,
        if (currentPrayer != null) currentPrayer!: isCurrentPrayerMarked,
      };

  @override
  List<Object?> get props => [
        date,
        prayers,
        currentPrayer,
        currentPrayerDate,
        currentPrayerMarked,
        kazaPrayers,
        backfillFrom,
      ];
}
