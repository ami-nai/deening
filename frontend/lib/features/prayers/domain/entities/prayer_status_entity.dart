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

/// The stretch from sunrise to Zuhr, when no prayer's time is in progress.
const morningPhase = 'morning';

/// Calendar date plus the active prayer day's flags. Before Fajr, all five
/// prayers belong to the previous day (resolved in the backend timezone).
class PrayerStatusEntity extends Equatable {
  final String date;
  final Map<String, bool> prayers;

  /// The prayer whose time is in progress. Null between sunrise and Zuhr,
  /// and without a location.
  final String? currentPrayer;

  final String? currentPrayerDate;
  final bool? currentPrayerMarked;

  /// When [currentPrayer]'s time ends: sunrise for Fazr, else the next
  /// prayer's start.
  final DateTime? currentPrayerEndsAt;

  /// The next prayer to start, and when. Null without a location.
  final String? nextPrayer;
  final DateTime? nextPrayerAt;

  /// Prayers of the active day marked as kaza (prayed after their time).
  /// They show as marked but don't count.
  final List<String> kazaPrayers;

  /// Earliest prayer day that can still be marked (`yyyy-MM-dd`).
  final String? backfillFrom;

  /// False until first-run setup (location, method, Asr) is finished; the
  /// app sends the user there first.
  final bool setupComplete;

  const PrayerStatusEntity({
    required this.date,
    required this.prayers,
    this.currentPrayer,
    this.currentPrayerDate,
    this.currentPrayerMarked,
    this.currentPrayerEndsAt,
    this.nextPrayer,
    this.nextPrayerAt,
    this.kazaPrayers = const [],
    this.backfillFrom,
    this.setupComplete = true,
  });

  String dateFor(String prayer) => currentPrayerDate ?? date;

  /// The prayer day in progress: yesterday until Fajr, else today.
  String get activeDay => currentPrayerDate ?? date;

  /// Where the day is: the current prayer, [morningPhase] between sunrise
  /// and Zuhr, or null without a location. Picks the sky and the sun.
  String? get phase =>
      currentPrayer ?? (nextPrayer == 'zuhr' ? morningPhase : null);

  bool isKaza(String prayer) => kazaPrayers.contains(prayer);

  /// Whether [prayer]'s time has begun on the active day, mirroring the
  /// backend's `has_started`. Every prayer before the next one has; a next
  /// Fazr starts the next prayer day. Without a schedule none is held back.
  bool hasStarted(String prayer) {
    final index = prayerOrder.indexOf(prayer);
    final current = currentPrayer;
    if (current != null) return index <= prayerOrder.indexOf(current);
    final next = nextPrayer;
    if (next != null && next != prayerOrder.first) {
      return index < prayerOrder.indexOf(next);
    }
    return true;
  }

  /// How [prayer] on [day] (`yyyy-MM-dd`) can be marked. ISO dates compare
  /// correctly as strings.
  MarkRule ruleFor(String day, String prayer) {
    final active = activeDay;
    if (day.compareTo(active) > 0) return MarkRule.notYet;
    final from = backfillFrom;
    if (from != null && day.compareTo(from) < 0) return MarkRule.tooOld;
    if (day == active) {
      if (!hasStarted(prayer)) return MarkRule.notYet;
      // Only while its time is in progress; Fazr after sunrise is a choice.
      if (prayer == currentPrayer) return MarkRule.onTime;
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
        currentPrayerEndsAt,
        nextPrayer,
        nextPrayerAt,
        kazaPrayers,
        backfillFrom,
        setupComplete,
      ];
}
