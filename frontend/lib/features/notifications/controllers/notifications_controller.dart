import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(
  NotificationsController.new,
  retry: (_, _) => null,
);

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  @override
  Future<List<AppNotification>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref
        .read(notificationRepositoryProvider)
        .fetchNotifications(patient.id);
  }

  Future<void> markAsRead(String notificationId) async {
    final updated = await ref
        .read(notificationRepositoryProvider)
        .markAsRead(notificationId);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current)
        if (item.id == updated.id) updated else item,
    ]);
  }

  Future<void> markAllAsRead() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    await ref.read(notificationRepositoryProvider).markAllAsRead(patient.id);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current) item.copyWith(isRead: true),
    ]);
  }

  Future<void> deleteNotification(String notificationId) async {
    await ref
        .read(notificationRepositoryProvider)
        .deleteNotification(notificationId);
    final current = state.value ?? [];
    state = AsyncData(
      current.where((n) => n.id != notificationId).toList(),
    );
  }

  Future<void> restoreNotification(AppNotification notification) async {
    await ref
        .read(notificationRepositoryProvider)
        .restoreNotification(notification);
    final current = state.value ?? [];
    if (current.any((n) => n.id == notification.id)) return;
    final next = [notification, ...current]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = AsyncData(next);
  }

  Future<void> clearAll() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    await ref.read(notificationRepositoryProvider).clearAll(patient.id);
    state = const AsyncData([]);
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref
          .read(notificationRepositoryProvider)
          .fetchNotifications(patient.id),
    );
  }
}

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationsControllerProvider).value ?? [];
  return items.where((n) => !n.isRead).length;
});
