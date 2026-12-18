// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prayer_log_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrayerLogModel _$PrayerLogModelFromJson(Map<String, dynamic> json) =>
    PrayerLogModel(
      id: json['id'] as String,
      date: json['date'] as String,
      prayer: json['prayer'] as String,
      prayedAt: DateTime.parse(json['prayed_at'] as String),
      kaza: json['kaza'] as bool? ?? false,
      created: json['created'] as bool? ?? true,
    );

Map<String, dynamic> _$PrayerLogModelToJson(PrayerLogModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'date': instance.date,
      'prayer': instance.prayer,
      'prayed_at': instance.prayedAt.toIso8601String(),
      'kaza': instance.kaza,
      'created': instance.created,
    };

DailyCountModel _$DailyCountModelFromJson(Map<String, dynamic> json) =>
    DailyCountModel(
      date: json['date'] as String,
      count: (json['count'] as num).toInt(),
    );

Map<String, dynamic> _$DailyCountModelToJson(DailyCountModel instance) =>
    <String, dynamic>{
      'date': instance.date,
      'count': instance.count,
    };
