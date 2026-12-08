import 'package:dio/dio.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/notification_repository.dart';
import 'package:mediconnect/domain/models/app_notification.dart';

class RemoteNotificationRepository implements NotificationRepository {
  RemoteNotificationRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<AppNotification>> fetchNotifications(String patientId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/notifications');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((n) => notificationFromJson(n, patientId))
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<AppNotification> markAsRead(String notificationId) async {
    try {
      final response = await _client.dio.patch<Map<String, dynamic>>(
        '/notifications/$notificationId/read',
      );
      return notificationFromJson(response.data!, '');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> markAllAsRead(String patientId) async {
    try {
      await _client.dio.patch<Map<String, dynamic>>('/notifications/read-all');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    try {
      await _client.dio.delete<void>('/notifications/$notificationId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> restoreNotification(AppNotification notification) async {
    // Server deletions are permanent; no restore endpoint on Phase 2 API.
  }

  @override
  Future<void> clearAll(String patientId) async {
    final items = await fetchNotifications(patientId);
    await Future.wait(items.map((n) => deleteNotification(n.id)));
  }
}
