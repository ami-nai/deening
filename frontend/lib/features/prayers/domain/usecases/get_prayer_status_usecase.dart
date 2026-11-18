import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/prayer_status_entity.dart';
import '../repositories/prayer_repository.dart';

class GetPrayerStatusUseCase {
  final PrayerRepository repository;

  GetPrayerStatusUseCase({required this.repository});

  Future<Either<Failure, PrayerStatusEntity>> call() async {
    return await repository.getStatus();
  }
}