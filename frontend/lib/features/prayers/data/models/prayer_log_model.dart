import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/prayer_log_entity.dart';

part 'prayer_log_model.g.dart';

@JsonSerializable()
class PrayerLogModel {
  final String id;
  final String date;
  final String prayer;

  @JsonKey(name: 'prayed_at')
  final DateTime prayedAt;

  @JsonKey(defaultValue: false)
  final bool kaza;

  @JsonKey(defaultValue: true)
  final bool created;

  PrayerLogModel({
    required this.id,
    required this.date,
    required this.prayer,
    required this.prayedAt,
    this.kaza = false,
    this.created = true,
  });

  factory PrayerLogModel.fromJson(Map<String, dynamic> json) =>
      _$PrayerLogModelFromJson(json);

  Map<String, dynamic> toJson() => _$PrayerLogModelToJson(this);

  PrayerLogEntity toEntity() {
    return PrayerLogEntity(
      id: id,
      date: date,
      prayer: prayer,
      prayedAt: prayedAt,
      kaza: kaza,
      created: created,
    );
  }
}

@JsonSerializable()
class DailyCountModel {
  final String date;
  final int count;

  DailyCountModel({required this.date, required this.count});

  factory DailyCountModel.fromJson(Map<String, dynamic> json) =>
      _$DailyCountModelFromJson(json);

  Map<String, dynamic> toJson() => _$DailyCountModelToJson(this);

  DailyCountEntity toEntity() {
    return DailyCountEntity(date: date, count: count);
  }
}
