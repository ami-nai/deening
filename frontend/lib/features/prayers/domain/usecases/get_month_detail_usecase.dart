import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/month_detail_entity.dart';
import '../repositories/prayer_repository.dart';

class GetMonthDetailUseCase {
  final PrayerRepository repository;

  GetMonthDetailUseCase({required this.repository});

  Future<Either<Failure, MonthDetailEntity>> call({
    required String month,
  }) async {
    return await repository.getMonthDetail(month: month);
  }
}