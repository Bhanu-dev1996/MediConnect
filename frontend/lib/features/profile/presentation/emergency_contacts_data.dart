import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const int kMaxEmergencyContacts = 5;

const List<String> kEmergencyRelationships = [
  'Spouse / Partner',
  'Mother',
  'Father',
  'Brother',
  'Sister',
  'Friend',
  'Caregiver',
  'Other',
];

class EmergencyContactItem {
  const EmergencyContactItem({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phone,
    this.alternatePhone = '',
    this.email = '',
    this.notes = '',
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String relationship;
  final String phone;
  final String alternatePhone;
  final String email;
  final String notes;
  final bool isPrimary;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  EmergencyContactItem copyWith({
    String? id,
    String? name,
    String? relationship,
    String? phone,
    String? alternatePhone,
    String? email,
    String? notes,
    bool? isPrimary,
  }) {
    return EmergencyContactItem(
      id: id ?? this.id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      phone: phone ?? this.phone,
      alternatePhone: alternatePhone ?? this.alternatePhone,
      email: email ?? this.email,
      notes: notes ?? this.notes,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relationship': relationship,
        'phone': phone,
        if (alternatePhone.isNotEmpty) 'alternatePhone': alternatePhone,
        if (email.isNotEmpty) 'email': email,
        if (notes.isNotEmpty) 'notes': notes,
        if (isPrimary) 'isPrimary': isPrimary,
      };

  factory EmergencyContactItem.fromJson(Map<String, dynamic> json) =>
      EmergencyContactItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        relationship: json['relationship'] as String? ?? 'Friend',
        phone: json['phone'] as String? ?? '',
        alternatePhone: json['alternatePhone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        isPrimary: json['isPrimary'] as bool? ?? false,
      );

  static String storageKey(String userId) =>
      'healora_emergency_contacts_$userId';

  static Future<List<EmergencyContactItem>> loadForUser(
    String userId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey(userId));
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .whereType<Map<String, dynamic>>()
        .map(EmergencyContactItem.fromJson)
        .toList();
    list.sort((a, b) {
      if (a.isPrimary == b.isPrimary) return 0;
      return a.isPrimary ? -1 : 1;
    });
    return list;
  }

  static Future<void> saveForUser(
    String userId,
    List<EmergencyContactItem> contacts,
  ) async {
    final sorted = List<EmergencyContactItem>.from(contacts)
      ..sort((a, b) {
        if (a.isPrimary == b.isPrimary) return 0;
        return a.isPrimary ? -1 : 1;
      });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey(userId),
      jsonEncode(sorted.map((c) => c.toJson()).toList()),
    );
  }
}
