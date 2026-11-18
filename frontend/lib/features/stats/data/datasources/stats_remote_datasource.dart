import 'package:dio/dio.dart';
import 'package:frontend/core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/user_stats_model.dart';

abstract class StatsRemoteDataSource {
  Future<UserStatsModel> getStats();
}

class StatsRemoteDataSourceImpl implements StatsRemoteDataSource {
  final Dio dio;

  StatsRemoteDataSourceImpl({required this.dio});

  @override
  Future<UserStatsModel> getStats() async {
    try {
      final response = await dio.get(ApiConstants.stats);

      if (response.statusCode == 200) {
        return UserStatsModel.fromJson(response.data);
      } else {
        throw ServerException(
          message: 'Failed to fetch stats',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  AppException _handleDioException(DioException e) {
    if (e.error is AppException) {
      return e.error as AppException;
    }
    return AppException(message: e.message ?? 'Unknown error');
  }
}