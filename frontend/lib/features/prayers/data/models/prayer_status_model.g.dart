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
    );

Map<String, dynamic> _$PrayerStatusModelToJson(PrayerStatusModel instance) =>
    <String, dynamic>{
      'date': instance.date,
      'prayers': instance.prayers,
      'current_prayer': instance.currentPrayer,
    };
