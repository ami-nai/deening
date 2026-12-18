import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/either.dart';
import '../../domain/entities/prayer_log_entity.dart';
import '../../domain/entities/prayer_status_entity.dart';
import '../../domain/entities/month_detail_entity.dart';
import '../../domain/repositories/prayer_repository.dart';
import '../datasources/prayer_remote_datasource.dart';

class PrayerRepositoryImpl implements PrayerRepository {
  final PrayerRemoteDataSource remoteDataSource;

  PrayerRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, PrayerLogEntity>> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  }) async {
    try {
      final model = await remoteDataSource.logPrayer(
        date: date,
        prayer: prayer,
        kaza: kaza,
      );
      return Right<Failure, PrayerLogEntity>(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left<Failure, PrayerLogEntity>(UnauthorizedFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left<Failure, PrayerLogEntity>(ValidationFailure(message: e.message));
    } on ServerException catch (e) {
      return Left<Failure, PrayerLogEntity>(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left<Failure, PrayerLogEntity>(NetworkFailure(message: e.message));
    } catch (e) {
      return Left<Failure, PrayerLogEntity>(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> unlogPrayer({
    required String date,
    required String prayer,
  }) async {
    try {
      await remoteDataSource.unlogPrayer(date: date, prayer: prayer);
      return const Right<Failure, void>(null);
    } on UnauthorizedException catch (e) {
      return Left<Failure, void>(UnauthorizedFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left<Failure, void>(ValidationFailure(message: e.message));
    } on ServerException catch (e) {
      return Left<Failure, void>(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left<Failure, void>(NetworkFailure(message: e.message));
    } catch (e) {
      return Left<Failure, void>(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<DailyCountEntity>>> getMonth({
    required String month,
  }) async {
    try {
      final models = await remoteDataSource.getMonth(month: month);
      final entities = models.map((model) => model.toEntity()).toList();
      return Right<Failure, List<DailyCountEntity>>(entities);
    } on UnauthorizedException catch (e) {
      return Left<Failure, List<DailyCountEntity>>(
        UnauthorizedFailure(message: e.message),
      );
    } on ValidationException catch (e) {
      return Left<Failure, List<DailyCountEntity>>(
        ValidationFailure(message: e.message),
      );
    } on ServerException catch (e) {
      return Left<Failure, List<DailyCountEntity>>(
        ServerFailure(message: e.message),
      );
    } on NetworkException catch (e) {
      return Left<Failure, List<DailyCountEntity>>(
        NetworkFailure(message: e.message),
      );
    } catch (e) {
      return Left<Failure, List<DailyCountEntity>>(
        UnknownFailure(message: e.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, MonthDetailEntity>> getMonthDetail({
    required String month,
  }) async {
    try {
      final model = await remoteDataSource.getMonthDetail(month: month);
      return Right<Failure, MonthDetailEntity>(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left<Failure, MonthDetailEntity>(
        UnauthorizedFailure(message: e.message),
      );
    } on ValidationException catch (e) {
      return Left<Failure, MonthDetailEntity>(
        ValidationFailure(message: e.message),
      );
    } on ServerException catch (e) {
      return Left<Failure, MonthDetailEntity>(
        ServerFailure(message: e.message),
      );
    } on NetworkException catch (e) {
      return Left<Failure, MonthDetailEntity>(
        NetworkFailure(message: e.message),
      );
    } catch (e) {
      return Left<Failure, MonthDetailEntity>(
        UnknownFailure(message: e.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, PrayerStatusEntity>> getStatus() async {
    try {
      final model = await remoteDataSource.getStatus();
      return Right<Failure, PrayerStatusEntity>(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left<Failure, PrayerStatusEntity>(
        UnauthorizedFailure(message: e.message),
      );
    } on ValidationException catch (e) {
      return Left<Failure, PrayerStatusEntity>(
        ValidationFailure(message: e.message),
      );
    } on ServerException catch (e) {
      return Left<Failure, PrayerStatusEntity>(
        ServerFailure(message: e.message),
      );
    } on NetworkException catch (e) {
      return Left<Failure, PrayerStatusEntity>(
        NetworkFailure(message: e.message),
      );
    } catch (e) {
      return Left<Failure, PrayerStatusEntity>(
        UnknownFailure(message: e.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, void>> updateLocation({
    required double latitude,
    required double longitude,
    String? timezone,
  }) async {
    try {
      await remoteDataSource.updateLocation(
        latitude: latitude,
        longitude: longitude,
        timezone: timezone,
      );
      return const Right<Failure, void>(null);
    } on UnauthorizedException catch (e) {
      return Left<Failure, void>(UnauthorizedFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left<Failure, void>(ValidationFailure(message: e.message));
    } on ServerException catch (e) {
      return Left<Failure, void>(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left<Failure, void>(NetworkFailure(message: e.message));
    } catch (e) {
      return Left<Failure, void>(UnknownFailure(message: e.toString()));
    }
  }
}