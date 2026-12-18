import 'package:equatable/equatable.dart';

class PrayerLogEntity extends Equatable {
  final String id;
  final String date;
  final String prayer;
  final DateTime prayedAt;

  /// Whether the stored mark is kaza.
  final bool kaza;

  /// False when the prayer was already marked: the stored mark is unchanged,
  /// so there is nothing to undo.
  final bool created;

  const PrayerLogEntity({
    required this.id,
    required this.date,
    required this.prayer,
    required this.prayedAt,
    this.kaza = false,
    this.created = true,
  });

  @override
  List<Object?> get props => [id, date, prayer, prayedAt, kaza, created];
}

/// One cell of the month grid: how many prayers were prayed on [date].
class DailyCountEntity extends Equatable {
  final String date;
  final int count;

  const DailyCountEntity({required this.date, required this.count});

  DailyCountEntity copyWith({String? date, int? count}) {
    return DailyCountEntity(
      date: date ?? this.date,
      count: count ?? this.count,
    );
  }

  @override
  List<Object?> get props => [date, count];
}
