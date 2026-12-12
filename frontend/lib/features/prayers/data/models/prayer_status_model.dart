import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/prayer_status_entity.dart';

part 'prayer_status_model.g.dart';

@JsonSerializable()
class PrayerStatusModel {
  final String date;
  final Map<String, bool> prayers;

  @JsonKey(name: 'current_prayer')
  final String? currentPrayer;

  @JsonKey(name: 'current_prayer_date')
  final String? currentPrayerDate;

  @JsonKey(name: 'current_prayer_marked')
  final bool? currentPrayerMarked;

  @JsonKey(name: 'kaza_prayers', defaultValue: <String>[])
  final List<String> kazaPrayers;

  @JsonKey(name: 'backfill_from')
  final String? backfillFrom;

  PrayerStatusModel({
    required this.date,
    required this.prayers,
    this.currentPrayer,
    this.currentPrayerDate,
    this.currentPrayerMarked,
    this.kazaPrayers = const [],
    this.backfillFrom,
  });

  factory PrayerStatusModel.fromJson(Map<String, dynamic> json) =>
      _$PrayerStatusModelFromJson(json);

  Map<String, dynamic> toJson() => _$PrayerStatusModelToJson(this);

  PrayerStatusEntity toEntity() {
    return PrayerStatusEntity(
      date: date,
      prayers: prayers,
      currentPrayer: currentPrayer,
      currentPrayerDate: currentPrayerDate,
      currentPrayerMarked: currentPrayerMarked,
      kazaPrayers: kazaPrayers,
      backfillFrom: backfillFrom,
    );
  }
}
