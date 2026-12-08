import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/doctor.dart';

class DoctorFilter {
  const DoctorFilter({
    this.query = '',
    this.specialty = 'All',
    this.telehealthOnly = false,
    this.availableOnly = false,
  });

  final String query;
  final String specialty;
  final bool telehealthOnly;
  final bool availableOnly;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      specialty != 'All' ||
      telehealthOnly ||
      availableOnly;

  DoctorFilter copyWith({
    String? query,
    String? specialty,
    bool? telehealthOnly,
    bool? availableOnly,
  }) {
    return DoctorFilter(
      query: query ?? this.query,
      specialty: specialty ?? this.specialty,
      telehealthOnly: telehealthOnly ?? this.telehealthOnly,
      availableOnly: availableOnly ?? this.availableOnly,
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
    state = state.copyWith(telehealthOnly: !state.telehealthOnly);
  }

  void toggleAvailableOnly() {
    state = state.copyWith(availableOnly: !state.availableOnly);
  }

  void reset() {
    state = const DoctorFilter();
  }
}

final specialtiesProvider = FutureProvider<List<String>>(
  (ref) => ref.read(doctorRepositoryProvider).fetchSpecialties(),
  retry: (_, _) => null,
);

final doctorsProvider = FutureProvider<List<Doctor>>(
  (ref) {
    final filter = ref.watch(doctorFilterProvider);
    return ref.read(doctorRepositoryProvider).fetchDoctors(
          query: filter.query,
          specialty: filter.specialty,
          telehealthOnly: filter.telehealthOnly,
          availableOnly: filter.availableOnly,
        );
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
