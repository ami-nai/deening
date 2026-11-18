import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/user_stats_entity.dart';
import '../repositories/stats_repository.dart';

class GetStatsUseCase {
  final StatsRepository repository;

  GetStatsUseCase({required this.repository});

  Future<Either<Failure, UserStatsEntity>> call() async {
    return await repository.getStats();
  }
}