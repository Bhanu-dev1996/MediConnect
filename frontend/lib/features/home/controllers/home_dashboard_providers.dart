import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

final dashboardOfflineProvider = Provider<bool>((ref) => false);

final facilitiesProvider = FutureProvider<List<HealthcareFacility>>(
  (ref) => ref.watch(discoveryRepositoryProvider).fetchFacilities(),
  retry: (_, _) => null,
);

final healthReadingsControllerProvider =
    AsyncNotifierProvider<HealthReadingsController, List<HealthReading>>(
  HealthReadingsController.new,
  retry: (_, _) => null,
);

class HealthReadingsController extends AsyncNotifier<List<HealthReading>> {
  @override
  Future<List<HealthReading>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref.read(discoveryRepositoryProvider).fetchHealthReadings(patient.id);
  }

  Future<void> addReading(HealthReading reading) async {
    final added =
        await ref.read(discoveryRepositoryProvider).addHealthReading(reading);
    final current = state.value ?? [];
    state = AsyncData([added, ...current]);
  }

  Future<void> updateReading(HealthReading reading) async {
    final updated =
        await ref.read(discoveryRepositoryProvider).updateHealthReading(reading);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current)
        if (item.id == updated.id) updated else item,
    ]);
  }

  Future<void> deleteReading(String id) async {
    await ref.read(discoveryRepositoryProvider).deleteHealthReading(id);
    final current = state.value ?? [];
    state = AsyncData(current.where((r) => r.id != id).toList());
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () =>
          ref.read(discoveryRepositoryProvider).fetchHealthReadings(patient.id),
    );
  }
}

final healthArticlesControllerProvider =
    AsyncNotifierProvider<HealthArticlesController, List<HealthArticle>>(
  HealthArticlesController.new,
  retry: (_, _) => null,
);

class HealthArticlesController extends AsyncNotifier<List<HealthArticle>> {
  @override
  Future<List<HealthArticle>> build() async {
    return ref.read(discoveryRepositoryProvider).fetchArticles();
  }

  Future<void> toggleBookmark(String articleId) async {
    final updated =
        await ref.read(discoveryRepositoryProvider).toggleBookmark(articleId);
    final current = state.value ?? [];
    state = AsyncData([
      for (final a in current)
        if (a.id == updated.id) updated else a,
    ]);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(discoveryRepositoryProvider).fetchArticles(),
    );
  }
}
