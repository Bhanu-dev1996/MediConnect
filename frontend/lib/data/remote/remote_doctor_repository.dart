import 'package:dio/dio.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/doctor_repository.dart';
import 'package:mediconnect/domain/models/doctor.dart';

class RemoteDoctorRepository implements DoctorRepository {
  RemoteDoctorRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Doctor>> fetchDoctors({
    String query = '',
    String? specialty,
    bool telehealthOnly = false,
    bool availableOnly = false,
  }) async {
    try {
      final params = <String, dynamic>{
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (specialty != null && specialty.isNotEmpty && specialty != 'All')
          'specialty': specialty,
        if (telehealthOnly) 'telehealth_only': true,
        if (availableOnly) 'available_only': true,
      };
      final response = await _client.dio.get<List<dynamic>>(
        '/doctors',
        queryParameters: params,
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(doctorFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Doctor?> getDoctorById(String doctorId) async {
    try {
      final response =
          await _client.dio.get<Map<String, dynamic>>('/doctors/$doctorId');
      if (response.data == null) return null;
      return doctorFromJson(response.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<String>> fetchSpecialties() async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/specialties');
      final names = (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((s) => s['name'] as String)
          .toList()
        ..sort();
      return ['All', ...names];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}
