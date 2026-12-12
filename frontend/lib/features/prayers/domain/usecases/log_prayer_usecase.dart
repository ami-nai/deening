import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/prayer_log_entity.dart';
import '../repositories/prayer_repository.dart';

class LogPrayerUseCase {
  final PrayerRepository repository;

  LogPrayerUseCase({required this.repository});

  Future<Either<Failure, PrayerLogEntity>> call({
    required String date,
    required String prayer,
    bool kaza = false,
  }) async {
    return await repository.logPrayer(date: date, prayer: prayer, kaza: kaza);
  }
}