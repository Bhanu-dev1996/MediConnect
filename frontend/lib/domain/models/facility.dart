enum FacilityCategory {
  hospital('Hospital'),
  clinic('Clinic'),
  diagnosticCenter('Diagnostic Center'),
  dentalClinic('Dental Clinic'),
  physiotherapy('Physiotherapy');

  const FacilityCategory(this.label);
  final String label;
}

class HealthcareFacility {
  const HealthcareFacility({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.address,
    required this.city,
    required this.distanceKm,
    required this.rating,
    required this.operatingHours,
    required this.phone,
    required this.services,
    required this.specialties,
    required this.doctorIds,
    required this.amenities,
  });

  final String id;
  final String name;
  final FacilityCategory category;
  final String description;
  final String address;
  final String city;
  final double distanceKm;
  final double rating;
  final String operatingHours;
  final String phone;
  final List<String> services;
  final List<String> specialties;
  final List<String> doctorIds;
  final List<String> amenities;
}
