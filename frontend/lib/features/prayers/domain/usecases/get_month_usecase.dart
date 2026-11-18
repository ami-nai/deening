import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/prayer_log_entity.dart';
import '../repositories/prayer_repository.dart';

class GetMonthUseCase {
  final PrayerRepository repository;

  GetMonthUseCase({required this.repository});

  Future<Either<Failure, List<DailyCountEntity>>> call({
    required String month,
  }) async {
    return await repository.getMonth(month: month);
  }
}