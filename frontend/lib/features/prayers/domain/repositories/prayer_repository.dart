import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/prayer_log_entity.dart';
import '../entities/prayer_status_entity.dart';
import '../entities/month_detail_entity.dart';

abstract class PrayerRepository {
  Future<Either<Failure, PrayerLogEntity>> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  });

  Future<Either<Failure, void>> unlogPrayer({
    required String date,
    required String prayer,
  });

  Future<Either<Failure, List<DailyCountEntity>>> getMonth({
    required String month,
  });

  Future<Either<Failure, MonthDetailEntity>> getMonthDetail({
    required String month,
  });

  Future<Either<Failure, PrayerStatusEntity>> getStatus();

  Future<Either<Failure, void>> updateLocation({
    required double latitude,
    required double longitude,
    String? timezone,
  });
}