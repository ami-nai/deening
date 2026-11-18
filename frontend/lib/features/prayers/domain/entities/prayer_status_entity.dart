import 'package:equatable/equatable.dart';

/// Today's prayer status for a user: which prayers are marked, and which
/// prayer window we are currently in (backend-computed, in the user's timezone).
class PrayerStatusEntity extends Equatable {
  final String date;
  final Map<String, bool> prayers;
  final String? currentPrayer;

  const PrayerStatusEntity({
    required this.date,
    required this.prayers,
    this.currentPrayer,
  });

  @override
  List<Object?> get props => [date, prayers, currentPrayer];
}