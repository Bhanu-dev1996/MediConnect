class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.fullName,
    required this.relationship,
    required this.bloodGroup,
    this.age,
  });

  final String id;
  final String fullName;
  final String relationship;
  final String bloodGroup;
  final int? age;
}

class Patient {
  const Patient({
    required this.id,
    required this.fullName,
    required this.email,
    required this.dateOfBirth,
    required this.phone,
    required this.bloodGroup,
    required this.allergies,
    this.gender,
    this.avatarUrl,
    this.medicalHistory = const [],
    this.familyMembers = const [],
    this.isEmailVerified = true,
    this.isProfileCompleted = true,
  });

  final String id;
  final String fullName;
  final String email;
  final DateTime dateOfBirth;
  final String phone;
  final String bloodGroup;
  final List<String> allergies;
  final String? gender;
  final String? avatarUrl;
  final List<String> medicalHistory;
  final List<FamilyMember> familyMembers;
  final bool isEmailVerified;
  final bool isProfileCompleted;

  String get firstName => fullName.split(' ').first;

  Patient copyWith({
    String? fullName,
    String? email,
    DateTime? dateOfBirth,
    String? phone,
    String? bloodGroup,
    List<String>? allergies,
    String? gender,
    String? avatarUrl,
    bool clearAvatar = false,
    List<String>? medicalHistory,
    List<FamilyMember>? familyMembers,
    bool? isEmailVerified,
    bool? isProfileCompleted,
  }) {
    return Patient(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      phone: phone ?? this.phone,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      allergies: allergies ?? this.allergies,
      gender: gender ?? this.gender,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      medicalHistory: medicalHistory ?? this.medicalHistory,
      familyMembers: familyMembers ?? this.familyMembers,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isProfileCompleted: isProfileCompleted ?? this.isProfileCompleted,
    );
  }
}
