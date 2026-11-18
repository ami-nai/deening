import 'package:equatable/equatable.dart';

class UserStatsEntity extends Equatable {
  final int totalPrayed;
  final int currentStreak;
  final int longestStreak;

  const UserStatsEntity({
    required this.totalPrayed,
    required this.currentStreak,
    required this.longestStreak,
  });

  @override
  List<Object?> get props => [totalPrayed, currentStreak, longestStreak];
}