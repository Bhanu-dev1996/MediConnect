enum NotificationType {
  appointmentReminder('Appointment'),
  medicationReminder('Medication'),
  consultation('Consultation'),
  medicalRecord('Records'),
  account('Account'),
  system('General');

  const NotificationType(this.label);
  final String label;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.patientId,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    required this.isRead,
    this.targetRoute,
  });

  final String id;
  final String patientId;
  final String title;
  final String body;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final String? targetRoute;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      patientId: patientId,
      title: title,
      body: body,
      type: type,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      targetRoute: targetRoute,
    );
  }
}
