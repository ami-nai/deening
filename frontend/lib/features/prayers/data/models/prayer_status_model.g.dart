// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prayer_status_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrayerStatusModel _$PrayerStatusModelFromJson(Map<String, dynamic> json) =>
    PrayerStatusModel(
      date: json['date'] as String,
      prayers: Map<String, bool>.from(json['prayers'] as Map),
      currentPrayer: json['current_prayer'] as String?,
      currentPrayerDate: json['current_prayer_date'] as String?,
      currentPrayerMarked: json['current_prayer_marked'] as bool?,
      kazaPrayers: (json['kaza_prayers'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      backfillFrom: json['backfill_from'] as String?,
    );

Map<String, dynamic> _$PrayerStatusModelToJson(PrayerStatusModel instance) =>
    <String, dynamic>{
      'date': instance.date,
      'prayers': instance.prayers,
      'current_prayer': instance.currentPrayer,
      'current_prayer_date': instance.currentPrayerDate,
      'current_prayer_marked': instance.currentPrayerMarked,
      'kaza_prayers': instance.kazaPrayers,
      'backfill_from': instance.backfillFrom,
    };
