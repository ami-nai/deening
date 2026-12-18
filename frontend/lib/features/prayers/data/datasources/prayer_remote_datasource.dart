import 'package:dio/dio.dart';
import 'package:frontend/core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/prayer_log_model.dart';
import '../models/prayer_status_model.dart';
import '../models/month_detail_model.dart';

abstract class PrayerRemoteDataSource {
  /// [kaza]: prayed after its time. The backend ignores it for the current
  /// prayer, which is always on time.
  Future<PrayerLogModel> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  });

  Future<void> unlogPrayer({
    required String date,
    required String prayer,
  });

  Future<List<DailyCountModel>> getMonth({required String month});

  Future<PrayerStatusModel> getStatus();

  Future<MonthDetailModel> getMonthDetail({required String month});

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    String? timezone,
  });
}

class PrayerRemoteDataSourceImpl implements PrayerRemoteDataSource {
  final Dio dio;

  PrayerRemoteDataSourceImpl({required this.dio});

  @override
  Future<PrayerLogModel> logPrayer({
    required String date,
    required String prayer,
    bool kaza = false,
  }) async {
    try {
      final response = await dio.post(
        ApiConstants.prayerLog,
        data: {
          'date': date,
          'prayer': prayer,
          'kaza': kaza,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return PrayerLogModel.fromJson(response.data);
      } else {
        throw ServerException(
          message: 'Failed to log prayer',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  @override
  Future<void> unlogPrayer({
    required String date,
    required String prayer,
  }) async {
    try {
      final response = await dio.post(
        ApiConstants.prayerUnlog,
        data: {
          'date': date,
          'prayer': prayer,
        },
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        throw ServerException(
          message: 'Failed to unlog prayer',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  @override
  Future<List<DailyCountModel>> getMonth({required String month}) async {
    try {
      final response = await dio.get(
        ApiConstants.prayerMonth,
        queryParameters: {'month': month},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data
              .map((item) =>
                  DailyCountModel.fromJson(item as Map<String, dynamic>))
              .toList();
        } else {
          throw ServerException(
            message: 'Unexpected response format',
            code: 'FORMAT',
          );
        }
      } else {
        throw ServerException(
          message: 'Failed to fetch month',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  @override
  Future<PrayerStatusModel> getStatus() async {
    try {
      final response = await dio.get(ApiConstants.prayerStatus);

      if (response.statusCode == 200) {
        return PrayerStatusModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw ServerException(
          message: 'Failed to fetch prayer status',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    String? timezone,
  }) async {
    try {
      final response = await dio.put(
        ApiConstants.userLocation,
        data: {
          'latitude': latitude,
          'longitude': longitude,
          if (timezone != null) 'timezone': timezone,
        },
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        throw ServerException(
          message: 'Failed to update location',
          code: '${response.statusCode}',
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }

  @override
  Future<MonthDetailModel> getMonthDetail({required String month}) async {
    try {
      final response = await dio.get(
        ApiConstants.prayerMonthDetail,
        queryParameters: {'month': month},
      );

      if (response.statusCode == 200) {
        return MonthDetailModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw ServerException(
          message: 'Failed to fetch month detail',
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