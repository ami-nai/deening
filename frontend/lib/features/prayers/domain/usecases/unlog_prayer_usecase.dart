import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../repositories/prayer_repository.dart';

class UnlogPrayerUseCase {
  final PrayerRepository repository;

  UnlogPrayerUseCase({required this.repository});

  Future<Either<Failure, void>> call({
    required String date,
    required String prayer,
  }) async {
    return await repository.unlogPrayer(date: date, prayer: prayer);
  }
}