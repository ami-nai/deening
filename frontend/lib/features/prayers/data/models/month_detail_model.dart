import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/month_detail_entity.dart';

part 'month_detail_model.g.dart';

/// Custom JSON converter for the flat date-keyed object from the backend
/// The backend returns: {"2026-08-01": {"fazr": true, ...}, ...}
class MonthDetailMapConverter
    implements JsonConverter<Map<String, Map<String, bool>>, Map<String, dynamic>> {
  const MonthDetailMapConverter();

  @override
  Map<String, Map<String, bool>> fromJson(Map<String, dynamic> json) {
    return json.map((k, v) => MapEntry(
      k,
      Map<String, bool>.from(v as Map),
    ));
  }

  @override
  Map<String, dynamic> toJson(Map<String, Map<String, bool>> object) {
    return object;
  }
}

@JsonSerializable(createFactory: false, explicitToJson: true)
class MonthDetailModel {
  @MonthDetailMapConverter()
  final Map<String, Map<String, bool>> days;

  MonthDetailModel({required this.days});

  // Custom factory to handle the flat root-level object
  factory MonthDetailModel.fromJson(Map<String, dynamic> json) {
    return MonthDetailModel(
      days: const MonthDetailMapConverter().fromJson(json),
    );
  }

  Map<String, dynamic> toJson() => _$MonthDetailModelToJson(this);

  MonthDetailEntity toEntity() {
    return MonthDetailEntity(days: days);
  }
}