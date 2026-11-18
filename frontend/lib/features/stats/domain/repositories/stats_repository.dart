import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../entities/user_stats_entity.dart';

abstract class StatsRepository {
  Future<Either<Failure, UserStatsEntity>> getStats();
}