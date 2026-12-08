import 'package:mediconnect/domain/models/app_notification.dart';

/// Contract for appointment, medication, and care notifications.
abstract class NotificationRepository {
  Future<List<AppNotification>> fetchNotifications(String patientId);
  Future<AppNotification> markAsRead(String notificationId);
  Future<void> markAllAsRead(String patientId);
  Future<void> deleteNotification(String notificationId);
  Future<void> restoreNotification(AppNotification notification);
  Future<void> clearAll(String patientId);
}
