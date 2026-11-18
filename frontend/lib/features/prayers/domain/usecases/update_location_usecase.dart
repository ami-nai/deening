import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../repositories/prayer_repository.dart';

class UpdateLocationUseCase {
  final PrayerRepository repository;

  UpdateLocationUseCase({required this.repository});

  Future<Either<Failure, void>> call({
    required double latitude,
    required double longitude,
    String? timezone,
  }) async {
    return await repository.updateLocation(
      latitude: latitude,
      longitude: longitude,
      timezone: timezone,
    );
  }
}