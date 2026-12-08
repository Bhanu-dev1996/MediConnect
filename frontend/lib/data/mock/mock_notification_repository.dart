import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/notification_repository.dart';
import 'package:mediconnect/domain/models/app_notification.dart';

class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 120),
  });

  final MockDataStore _store;
  final Duration delay;

  @override
  Future<List<AppNotification>> fetchNotifications(String patientId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final items = _store.notifications
        .where((n) => n.patientId == patientId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  @override
  Future<AppNotification> markAsRead(String notificationId) async {
    final index =
        _store.notifications.indexWhere((n) => n.id == notificationId);
    if (index == -1) {
      return AppNotification(
        id: notificationId,
        patientId: _store.demoPatient.id,
        title: '',
        body: '',
        type: NotificationType.system,
        createdAt: DateTime.now(),
        isRead: true,
      );
    }
    final updated = _store.notifications[index].copyWith(isRead: true);
    _store.notifications[index] = updated;
    return updated;
  }

  @override
  Future<void> markAllAsRead(String patientId) async {
    for (var i = 0; i < _store.notifications.length; i++) {
      if (_store.notifications[i].patientId == patientId) {
        _store.notifications[i] =
            _store.notifications[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    _store.notifications.removeWhere((n) => n.id == notificationId);
  }

  @override
  Future<void> restoreNotification(AppNotification notification) async {
    if (_store.notifications.any((n) => n.id == notification.id)) return;
    _store.notifications.add(notification);
  }

  @override
  Future<void> clearAll(String patientId) async {
    _store.notifications.removeWhere((n) => n.patientId == patientId);
  }
}
