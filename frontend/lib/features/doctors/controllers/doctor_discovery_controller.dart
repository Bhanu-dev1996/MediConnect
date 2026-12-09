import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/doctor.dart';

enum DoctorSortOption {
  relevance('Relevance', 'Best match for your search & filters'),
  experience('Experience', 'Most years of clinical practice first'),
  feeLowToHigh('Consultation Fee: Low to High', 'Lowest consultation cost first'),
  feeHighToLow('Consultation Fee: High to Low', 'Highest consultation cost first'),
  earliestSlot('Earliest Available Appointment', 'Doctors with the soonest open slot');

  const DoctorSortOption(this.label, this.description);
  final String label;
  final String description;
}

class DoctorFilter {
  const DoctorFilter({
    this.query = '',
    this.specialty = 'All',
    this.telehealthOnly = false,
    this.inPersonOnly = false,
    this.availableOnly = false,
    this.maxFee = 200,
    this.minExperience = 0,
    this.facilityName = 'All',
    this.sortBy = DoctorSortOption.relevance,
  });

  final String query;
  final String specialty;
  final bool telehealthOnly;
  final bool inPersonOnly;
  final bool availableOnly;
  final double maxFee;
  final int minExperience;
  final String facilityName;
  final DoctorSortOption sortBy;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      specialty != 'All' ||
      telehealthOnly ||
      inPersonOnly ||
      availableOnly ||
      maxFee < 200 ||
      minExperience > 0 ||
      facilityName != 'All';

  int get activeFilterCount {
    var count = 0;
    if (specialty != 'All') count++;
    if (telehealthOnly || inPersonOnly) count++;
    if (availableOnly) count++;
    if (maxFee < 200) count++;
    if (minExperience > 0) count++;
    if (facilityName != 'All') count++;
    return count;
  }

  DoctorFilter copyWith({
    String? query,
    String? specialty,
    bool? telehealthOnly,
    bool? inPersonOnly,
    bool? availableOnly,
    double? maxFee,
    int? minExperience,
    String? facilityName,
    DoctorSortOption? sortBy,
  }) {
    return DoctorFilter(
      query: query ?? this.query,
      specialty: specialty ?? this.specialty,
      telehealthOnly: telehealthOnly ?? this.telehealthOnly,
      inPersonOnly: inPersonOnly ?? this.inPersonOnly,
      availableOnly: availableOnly ?? this.availableOnly,
      maxFee: maxFee ?? this.maxFee,
      minExperience: minExperience ?? this.minExperience,
      facilityName: facilityName ?? this.facilityName,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

final doctorFilterProvider =
    NotifierProvider<DoctorFilterController, DoctorFilter>(
  DoctorFilterController.new,
);

class DoctorFilterController extends Notifier<DoctorFilter> {
  @override
  DoctorFilter build() => const DoctorFilter();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setSpecialty(String specialty) {
    state = state.copyWith(specialty: specialty);
  }

  void toggleTelehealthOnly() {
    state = state.copyWith(
      telehealthOnly: !state.telehealthOnly,
      inPersonOnly: false,
    );
  }

  void setConsultationMode({required bool inPersonOnly, required bool videoOnly}) {
    state = state.copyWith(
      inPersonOnly: inPersonOnly,
      telehealthOnly: videoOnly,
    );
  }

  void toggleAvailableOnly() {
    state = state.copyWith(availableOnly: !state.availableOnly);
  }

  void applySheetFilters({
    required String specialty,
    required bool inPersonOnly,
    required bool telehealthOnly,
    required double maxFee,
    required int minExperience,
    required String facilityName,
  }) {
    state = state.copyWith(
      specialty: specialty,
      inPersonOnly: inPersonOnly,
      telehealthOnly: telehealthOnly,
      maxFee: maxFee,
      minExperience: minExperience,
      facilityName: facilityName,
    );
  }

  void setSortOption(DoctorSortOption sortBy) {
    state = state.copyWith(sortBy: sortBy);
  }

  void reset() {
    state = const DoctorFilter();
  }
}

class SavedDoctorsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {'doc-001'};

  void toggleSaved(String doctorId) {
    final next = {...state};
    if (next.contains(doctorId)) {
      next.remove(doctorId);
    } else {
      next.add(doctorId);
    }
    state = next;
  }

  bool isSaved(String doctorId) => state.contains(doctorId);
}

final savedDoctorIdsProvider =
    NotifierProvider<SavedDoctorsController, Set<String>>(
  SavedDoctorsController.new,
);

final specialtiesProvider = FutureProvider<List<String>>(
  (ref) => ref.read(doctorRepositoryProvider).fetchSpecialties(),
  retry: (_, _) => null,
);

final doctorsProvider = FutureProvider<List<Doctor>>(
  (ref) async {
    final filter = ref.watch(doctorFilterProvider);
    final raw = await ref.read(doctorRepositoryProvider).fetchDoctors(
          query: filter.query,
          specialty: filter.specialty,
          telehealthOnly: filter.telehealthOnly,
          availableOnly: filter.availableOnly,
        );

    final filtered = raw.where((d) {
      if (filter.inPersonOnly && d.supportsTelehealth && filter.telehealthOnly) {
        return false;
      }
      if (d.consultationFee > filter.maxFee) return false;
      if (d.experienceYears < filter.minExperience) return false;
      if (filter.facilityName != 'All' &&
          !d.clinicName
              .toLowerCase()
              .contains(filter.facilityName.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    switch (filter.sortBy) {
      case DoctorSortOption.relevance:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
      case DoctorSortOption.experience:
        filtered.sort((a, b) => b.experienceYears.compareTo(a.experienceYears));
      case DoctorSortOption.feeLowToHigh:
        filtered.sort((a, b) => a.consultationFee.compareTo(b.consultationFee));
      case DoctorSortOption.feeHighToLow:
        filtered.sort((a, b) => b.consultationFee.compareTo(a.consultationFee));
      case DoctorSortOption.earliestSlot:
        filtered.sort((a, b) {
          final aFirst = a.availableSlots.isNotEmpty
              ? a.availableSlots.first
              : DateTime(2099);
          final bFirst = b.availableSlots.isNotEmpty
              ? b.availableSlots.first
              : DateTime(2099);
          return aFirst.compareTo(bFirst);
        });
    }
    return filtered;
  },
  retry: (_, _) => null,
);

final popularDoctorsProvider = FutureProvider<List<Doctor>>(
  (ref) async {
    final all = await ref.read(doctorRepositoryProvider).fetchDoctors();
    final sorted = [...all]..sort((a, b) => b.rating.compareTo(a.rating));
    return sorted.take(4).toList();
  },
  retry: (_, _) => null,
);

final doctorDetailProvider = FutureProvider.family<Doctor?, String>(
  (ref, doctorId) => ref.read(doctorRepositoryProvider).getDoctorById(doctorId),
  retry: (_, _) => null,
);
