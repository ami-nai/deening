import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../../domain/entities/user_stats_entity.dart';
import '../../domain/repositories/stats_repository.dart';
import '../datasources/stats_remote_datasource.dart';

class StatsRepositoryImpl implements StatsRepository {
  final StatsRemoteDataSource remoteDataSource;

  StatsRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, UserStatsEntity>> getStats() async {
    try {
      final model = await remoteDataSource.getStats();
      return Right<Failure, UserStatsEntity>(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left<Failure, UserStatsEntity>(UnauthorizedFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left<Failure, UserStatsEntity>(ValidationFailure(message: e.message));
    } on ServerException catch (e) {
      return Left<Failure, UserStatsEntity>(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left<Failure, UserStatsEntity>(NetworkFailure(message: e.message));
    } catch (e) {
      return Left<Failure, UserStatsEntity>(UnknownFailure(message: e.toString()));
    }
  }
}