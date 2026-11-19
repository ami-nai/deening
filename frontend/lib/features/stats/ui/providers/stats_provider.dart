import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../../core/api/providers.dart';
import '../../data/datasources/stats_remote_datasource.dart';
import '../../data/repositories/stats_repository_impl.dart';
import '../../domain/entities/user_stats_entity.dart';
import '../../domain/repositories/stats_repository.dart';
import '../../domain/usecases/get_stats_usecase.dart';

part 'stats_provider.g.dart';

final statsRemoteDataSourceProvider = Provider<StatsRemoteDataSource>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return StatsRemoteDataSourceImpl(dio: apiClient.dio);
});

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  final dataSource = ref.watch(statsRemoteDataSourceProvider);
  return StatsRepositoryImpl(remoteDataSource: dataSource);
});

final getStatsUseCaseProvider = Provider<GetStatsUseCase>((ref) {
  return GetStatsUseCase(repository: ref.watch(statsRepositoryProvider));
});

/// How the monthly grid is drawn: one dot per prayer (false), or a
/// left-to-right fill of each day's prayed count (true).
final statsLevelGridProvider = StateProvider<bool>((ref) => false);

@riverpod
class StatsNotifier extends _$StatsNotifier {
  @override
  FutureOr<UserStatsEntity> build() {
    final usecase = ref.watch(getStatsUseCaseProvider);
    return _fetch(usecase);
  }

  Future<UserStatsEntity> _fetch(GetStatsUseCase usecase) async {
    final result = await usecase();
    return result.fold(
      (failure) => throw failure,
      (data) => data,
    );
  }
}