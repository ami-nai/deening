import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/prayer_status_entity.dart';

part 'prayer_status_model.g.dart';

@JsonSerializable()
class PrayerStatusModel {
  final String date;
  final Map<String, bool> prayers;

  @JsonKey(name: 'current_prayer')
  final String? currentPrayer;

  PrayerStatusModel({
    required this.date,
    required this.prayers,
    this.currentPrayer,
  });

  factory PrayerStatusModel.fromJson(Map<String, dynamic> json) =>
      _$PrayerStatusModelFromJson(json);

  Map<String, dynamic> toJson() => _$PrayerStatusModelToJson(this);

  PrayerStatusEntity toEntity() {
    return PrayerStatusEntity(
      date: date,
      prayers: prayers,
      currentPrayer: currentPrayer,
    );
  }
}