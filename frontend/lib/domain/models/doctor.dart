class DoctorReview {
  const DoctorReview({
    required this.id,
    required this.patientName,
    required this.rating,
    required this.comment,
    required this.dateLabel,
  });

  final String id;
  final String patientName;
  final double rating;
  final String comment;
  final String dateLabel;
}

class Doctor {
  const Doctor({
    required this.id,
    required this.fullName,
    required this.specialty,
    required this.clinicName,
    required this.clinicAddress,
    required this.experienceYears,
    required this.rating,
    required this.reviewCount,
    required this.consultationFee,
    required this.supportsTelehealth,
    required this.bio,
    required this.credentials,
    required this.languages,
    required this.availableSlots,
    required this.initials,
    required this.accentHex,
    this.reviews = const [],
  });

  final String id;
  final String fullName;
  final String specialty;
  final String clinicName;
  final String clinicAddress;
  final int experienceYears;
  final double rating;
  final int reviewCount;
  final double consultationFee;
  final bool supportsTelehealth;
  final String bio;
  final List<String> credentials;
  final List<String> languages;
  final List<DateTime> availableSlots;
  final String initials;
  final int accentHex;
  final List<DoctorReview> reviews;

  Doctor copyWith({
    List<DateTime>? availableSlots,
  }) {
    return Doctor(
      id: id,
      fullName: fullName,
      specialty: specialty,
      clinicName: clinicName,
      clinicAddress: clinicAddress,
      experienceYears: experienceYears,
      rating: rating,
      reviewCount: reviewCount,
      consultationFee: consultationFee,
      supportsTelehealth: supportsTelehealth,
      bio: bio,
      credentials: credentials,
      languages: languages,
      availableSlots: availableSlots ?? this.availableSlots,
      initials: initials,
      accentHex: accentHex,
      reviews: reviews,
    );
  }
}
