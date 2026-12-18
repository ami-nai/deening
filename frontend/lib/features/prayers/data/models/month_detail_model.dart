import '../../domain/entities/month_detail_entity.dart';

/// The backend returns
/// `{"days": {"2026-08-01": {"fazr": true, ...}}, "kaza": {"2026-08-01": ["asr"]}}`.
/// `days` marks every logged prayer, kaza included; `kaza` lists the ones
/// prayed after their time. An older backend sent only the flat `days` map.
class MonthDetailModel {
  final Map<String, Map<String, bool>> days;
  final Map<String, List<String>> kaza;

  MonthDetailModel({required this.days, this.kaza = const {}});

  factory MonthDetailModel.fromJson(Map<String, dynamic> json) {
    final nested = json['days'] is Map;
    final rawDays = nested ? json['days'] as Map : json;
    final rawKaza = nested && json['kaza'] is Map ? json['kaza'] as Map : {};
    return MonthDetailModel(
      days: {
        for (final entry in rawDays.entries)
          entry.key as String: Map<String, bool>.from(entry.value as Map),
      },
      kaza: {
        for (final entry in rawKaza.entries)
          entry.key as String: List<String>.from(entry.value as List),
      },
    );
  }

  Map<String, dynamic> toJson() => {'days': days, 'kaza': kaza};

  MonthDetailEntity toEntity() => MonthDetailEntity(days: days, kaza: kaza);
}
