import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../../core/api/providers.dart';
import '../../../stats/ui/providers/stats_provider.dart';
import '../../data/datasources/prayer_remote_datasource.dart';
import '../../data/repositories/prayer_repository_impl.dart';
import '../../domain/entities/month_detail_entity.dart';
import '../../domain/entities/prayer_log_entity.dart';
import '../../domain/entities/prayer_status_entity.dart';
import '../../domain/repositories/prayer_repository.dart';
import '../../domain/usecases/get_month_detail_usecase.dart';
import '../../domain/usecases/get_month_usecase.dart';
import '../../domain/usecases/get_prayer_status_usecase.dart';
import '../../domain/usecases/log_prayer_usecase.dart';
import '../../domain/usecases/unlog_prayer_usecase.dart';
import '../../domain/usecases/update_location_usecase.dart';

part 'prayer_provider.g.dart';

String _currentMonth() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
}

// --- DI chain: datasource -> repository -> usecases ---------------------
// Same pattern as the auth providers: each one just watches the one below it.

final prayerRemoteDataSourceProvider = Provider<PrayerRemoteDataSource>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PrayerRemoteDataSourceImpl(dio: apiClient.dio);
});

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) {
  final dataSource = ref.watch(prayerRemoteDataSourceProvider);
  return PrayerRepositoryImpl(remoteDataSource: dataSource);
});

final logPrayerUseCaseProvider = Provider<LogPrayerUseCase>((ref) {
  return LogPrayerUseCase(repository: ref.watch(prayerRepositoryProvider));
});

final unlogPrayerUseCaseProvider = Provider<UnlogPrayerUseCase>((ref) {
  return UnlogPrayerUseCase(repository: ref.watch(prayerRepositoryProvider));
});

final getMonthUseCaseProvider = Provider<GetMonthUseCase>((ref) {
  return GetMonthUseCase(repository: ref.watch(prayerRepositoryProvider));
});

final getMonthDetailUseCaseProvider = Provider<GetMonthDetailUseCase>((ref) {
  return GetMonthDetailUseCase(repository: ref.watch(prayerRepositoryProvider));
});

final getPrayerStatusUseCaseProvider = Provider<GetPrayerStatusUseCase>((ref) {
  return GetPrayerStatusUseCase(
      repository: ref.watch(prayerRepositoryProvider));
});

final updateLocationUseCaseProvider = Provider<UpdateLocationUseCase>((ref) {
  return UpdateLocationUseCase(repository: ref.watch(prayerRepositoryProvider));
});

/// Tracks whether the auto-redirect to the current prayer has fired this
/// session, so the back button can return home without being bounced back.
final prayerRedirectShownProvider = StateProvider<bool>((ref) => false);

/// Today's per-prayer status + current prayer window, fetched from the backend
/// (which knows the user's timezone and location). Cached so the router
/// redirect doesn't hammer the network; invalidated after every log/unlog.
final prayerStatusProvider = FutureProvider<PrayerStatusEntity>((ref) async {
  final usecase = ref.watch(getPrayerStatusUseCaseProvider);
  final result = await usecase();
  return result.fold(
    (failure) => throw failure,
    (data) => data,
  );
});

/// Home always shows the backend's current month, independently of the
/// month being browsed in Stats. Counts are monthly, not lifetime totals.
final homeMonthCountProvider = FutureProvider<int>((ref) async {
  final usecase = ref.watch(getMonthUseCaseProvider);
  final status = await ref.watch(prayerStatusProvider.future);
  final result = await usecase(month: status.date.substring(0, 7));
  return result.fold(
    (failure) => throw failure,
    (days) => days.fold<int>(0, (total, day) => total + day.count),
  );
});

/// Per-prayer detail for each day of the current month.
/// Used by the stats screen to render the 5-row dot grid.
final monthDetailProvider = FutureProvider<MonthDetailEntity>((ref) async {
  final month = ref.watch(selectedMonthProvider);
  final usecase = ref.watch(getMonthDetailUseCaseProvider);
  final result = await usecase(month: month);
  return result.fold(
    (failure) => throw failure,
    (data) => data,
  );
});

// The month the grid is showing. Because PrayerNotifier.build() *watches*
// this, changing it automatically refetches the grid.
final selectedMonthProvider = StateProvider<String>((ref) => _currentMonth());

@riverpod
class PrayerNotifier extends _$PrayerNotifier {
  @override
  FutureOr<List<DailyCountEntity>> build() {
    final month = ref.watch(selectedMonthProvider);
    final usecase = ref.watch(getMonthUseCaseProvider);
    return _fetch(usecase, month);
  }

  Future<List<DailyCountEntity>> _fetch(
    GetMonthUseCase usecase,
    String month,
  ) async {
    final result = await usecase(month: month);
    // Throwing a Failure makes Riverpod set state to AsyncValue.error.
    return result.fold(
      (failure) => throw failure,
      (data) => data,
    );
  }

  Future<void> logPrayer({required String date, required String prayer}) async {
    final link = ref.keepAlive();
    try {
      final result = await ref
          .read(logPrayerUseCaseProvider)
          .call(date: date, prayer: prayer);
      result.fold((failure) => throw failure, (_) {});
      _refreshPrayerData();
    } finally {
      link.close();
    }
  }

  Future<void> unlogPrayer(
      {required String date, required String prayer}) async {
    final link = ref.keepAlive();
    try {
      final result = await ref
          .read(unlogPrayerUseCaseProvider)
          .call(date: date, prayer: prayer);
      result.fold((failure) => throw failure, (_) {});
      _refreshPrayerData();
    } finally {
      link.close();
    }
  }

  void _refreshPrayerData() {
    ref.invalidate(prayerStatusProvider);
    ref.invalidate(monthDetailProvider);
    ref.invalidate(homeMonthCountProvider);
    ref.invalidate(statsNotifierProvider);
    ref.invalidateSelf();
  }
}
