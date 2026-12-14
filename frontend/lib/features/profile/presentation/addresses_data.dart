import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const int kMaxSavedAddresses = 5;

const List<String> kAddressCategories = ['Home', 'Work', 'Other'];

class SavedAddressItem {
  const SavedAddressItem({
    required this.id,
    required this.label,
    required this.addressLine,
    required this.city,
    required this.pincode,
    this.category = 'Home',
    this.recipientName = '',
    this.streetRoad = '',
    this.areaLocality = '',
    this.stateName = '',
    this.country = 'India',
    this.landmark = '',
    this.phone = '',
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String addressLine; // House / Flat / Building
  final String city;
  final String pincode;
  final String category; // 'Home' | 'Work' | 'Other'
  final String recipientName;
  final String streetRoad;
  final String areaLocality;
  final String stateName;
  final String country;
  final String landmark;
  final String phone;
  final bool isDefault;

  String get resolvedCategory {
    if (kAddressCategories.contains(category)) return category;
    final lower = label.toLowerCase();
    if (lower.contains('work') || lower.contains('office')) return 'Work';
    if (lower.contains('home')) return 'Home';
    return 'Other';
  }

  String get categoryBadgeLabel => switch (resolvedCategory) {
        'Home' => 'Residential',
        'Work' => 'Office',
        _ => 'Other',
      };

  String get formattedAddress {
    final parts = [
      addressLine.trim(),
      streetRoad.trim(),
      areaLocality.trim(),
      city.trim(),
      stateName.trim(),
      country.trim(),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(', ');
  }

  String get copyableSummary {
    final lines = <String>[
      if (recipientName.trim().isNotEmpty) recipientName.trim(),
      formattedAddress,
      if (pincode.trim().isNotEmpty) 'Postal code: ${pincode.trim()}',
      if (landmark.trim().isNotEmpty) 'Landmark: ${landmark.trim()}',
      if (phone.trim().isNotEmpty) phone.trim(),
    ];
    return lines.join('\n');
  }

  SavedAddressItem copyWith({
    String? id,
    String? label,
    String? addressLine,
    String? city,
    String? pincode,
    String? category,
    String? recipientName,
    String? streetRoad,
    String? areaLocality,
    String? stateName,
    String? country,
    String? landmark,
    String? phone,
    bool? isDefault,
  }) {
    return SavedAddressItem(
      id: id ?? this.id,
      label: label ?? this.label,
      addressLine: addressLine ?? this.addressLine,
      city: city ?? this.city,
      pincode: pincode ?? this.pincode,
      category: category ?? this.category,
      recipientName: recipientName ?? this.recipientName,
      streetRoad: streetRoad ?? this.streetRoad,
      areaLocality: areaLocality ?? this.areaLocality,
      stateName: stateName ?? this.stateName,
      country: country ?? this.country,
      landmark: landmark ?? this.landmark,
      phone: phone ?? this.phone,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'addressLine': addressLine,
        'city': city,
        'pincode': pincode,
        'category': resolvedCategory,
        if (recipientName.isNotEmpty) 'recipientName': recipientName,
        if (streetRoad.isNotEmpty) 'streetRoad': streetRoad,
        if (areaLocality.isNotEmpty) 'areaLocality': areaLocality,
        if (stateName.isNotEmpty) 'stateName': stateName,
        'country': country,
        if (landmark.isNotEmpty) 'landmark': landmark,
        if (phone.isNotEmpty) 'phone': phone,
        if (isDefault) 'isDefault': isDefault,
      };

  factory SavedAddressItem.fromJson(Map<String, dynamic> json) {
    final label = json['label'] as String? ?? 'Home';
    final rawCat = json['category'] as String? ?? '';
    final inferredCat = kAddressCategories.contains(rawCat)
        ? rawCat
        : (label.toLowerCase().contains('work')
            ? 'Work'
            : (label.toLowerCase().contains('home') ? 'Home' : 'Other'));
    return SavedAddressItem(
      id: json['id'] as String? ?? '',
      label: label,
      addressLine: json['addressLine'] as String? ?? '',
      city: json['city'] as String? ?? '',
      pincode: json['pincode'] as String? ?? '',
      category: inferredCat,
      recipientName: json['recipientName'] as String? ?? '',
      streetRoad: json['streetRoad'] as String? ?? '',
      areaLocality: json['areaLocality'] as String? ?? '',
      stateName: json['stateName'] as String? ?? '',
      country: json['country'] as String? ?? 'India',
      landmark: json['landmark'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  static String storageKey(String userId) => 'healora_saved_addresses_$userId';

  static Future<List<SavedAddressItem>> loadForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey(userId));
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .whereType<Map<String, dynamic>>()
        .map(SavedAddressItem.fromJson)
        .toList();
    list.sort((a, b) {
      if (a.isDefault == b.isDefault) return 0;
      return a.isDefault ? -1 : 1;
    });
    return list;
  }

  static Future<void> saveForUser(
    String userId,
    List<SavedAddressItem> addresses,
  ) async {
    final sorted = List<SavedAddressItem>.from(addresses)
      ..sort((a, b) {
        if (a.isDefault == b.isDefault) return 0;
        return a.isDefault ? -1 : 1;
      });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey(userId),
      jsonEncode(sorted.map((a) => a.toJson()).toList()),
    );
  }
}
