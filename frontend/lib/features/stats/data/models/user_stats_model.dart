import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/user_stats_entity.dart';

part 'user_stats_model.g.dart';

@JsonSerializable()
class UserStatsModel {
  @JsonKey(name: 'total_prayed')
  final int totalPrayed;

  @JsonKey(name: 'current_streak')
  final int currentStreak;

  @JsonKey(name: 'longest_streak')
  final int longestStreak;

  UserStatsModel({
    required this.totalPrayed,
    required this.currentStreak,
    required this.longestStreak,
  });

  factory UserStatsModel.fromJson(Map<String, dynamic> json) =>
      _$UserStatsModelFromJson(json);

  Map<String, dynamic> toJson() => _$UserStatsModelToJson(this);

  UserStatsEntity toEntity() {
    return UserStatsEntity(
      totalPrayed: totalPrayed,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
    );
  }
}