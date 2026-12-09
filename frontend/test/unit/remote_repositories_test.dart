import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/remote/remote_auth_repository.dart';
import 'package:mediconnect/data/remote/remote_discovery_repository.dart';
import 'package:mediconnect/data/remote/remote_doctor_repository.dart';
import 'package:mediconnect/data/remote/remote_notification_repository.dart';
import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:shared_preferences/shared_preferences.dart';

ApiClient _mockApiClient(
  TokenStorage storage,
  dynamic Function(RequestOptions options) responder,
) {
  final dio = Dio(BaseOptions(baseUrl: 'https://mediconnect-e922.onrender.com/api/v1'));
  final client = ApiClient(tokenStorage: storage, dio: dio);
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final data = responder(options);
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: data,
          ),
        );
      },
    ),
  );
  return client;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiClient.mapDioError extracts FastAPI ErrorEnvelope message', () {
    final req = RequestOptions(path: '/auth/login');
    final err = ApiClient.mapDioError(
      DioException(
        requestOptions: req,
        response: Response(
          requestOptions: req,
          statusCode: 401,
          data: {
            'error': {'code': 'http_401', 'message': 'Invalid email or password.'}
          },
        ),
        type: DioExceptionType.badResponse,
      ),
    );
    expect(err.type, AppErrorType.unauthorized);
    expect(err.message, 'Invalid email or password.');
  });

  test('RemoteAuthRepository signs in, restores session, and completes profile',
      () async {
    final storage = InMemoryTokenStorage();
    final patientPayload = {
      'id': 'u-1',
      'full_name': 'Alex Morgan',
      'email': 'alex@healora.app',
      'phone': '+1 512 555 0100',
      'date_of_birth': '1992-05-14',
      'gender': 'Non-binary',
      'blood_group': 'O+',
      'allergies': ['Penicillin'],
      'avatar_url': null,
      'is_email_verified': true,
      'is_profile_completed': false,
      'family_members': [],
    };
    final client = _mockApiClient(storage, (options) {
      if (options.path == '/auth/login') {
        return {
          'access_token': 'jwt-live-1',
          'refresh_token': 'ref-1',
          'patient': patientPayload,
        };
      }
      if (options.path == '/profile/me') {
        return patientPayload;
      }
      if (options.path == '/profile/complete') {
        return {
          ...patientPayload,
          'full_name': options.data['full_name'],
          'is_profile_completed': true,
        };
      }
      if (options.path == '/auth/google') {
        return {
          'access_token': 'jwt-google-1',
          'refresh_token': 'ref-g-1',
          'patient': {
            ...patientPayload,
            'email': 'google.user@healora.app',
            'full_name': 'Google User',
          },
        };
      }
      if (options.path == '/auth/forgot-password') {
        return {
          'message': 'If an account matches this email, password reset instructions have been sent.'
        };
      }
      if (options.path == '/auth/reset-password') {
        expect(options.data['recovery_token'], 'code-1234');
        return {'message': 'Password updated successfully.'};
      }
      if (options.path == '/auth/verification-status') {
        return {...patientPayload, 'is_email_verified': true};
      }
      if (options.path == '/auth/verify-email') {
        expect(options.data['otp_code'], '482913');
        return {...patientPayload, 'is_email_verified': true};
      }
      if (options.path == '/auth/logout') {
        return null;
      }
      return {};
    });

    final repo = RemoteAuthRepository(
      client,
      tokenStorage: storage,
      googleSignInFetcher: () async =>
          (idToken: 'mock-google-id-token', accessToken: null),
    );
    await repo.requestPasswordReset('alex@healora.app');
    expect(await repo.hasValidRecoverySession(), isTrue);
    await repo.confirmPasswordReset(
      newPassword: 'NewPassword123!',
      recoveryToken: 'code-1234',
    );
    expect(await repo.hasValidRecoverySession(), isFalse);

    final checkedLink = await repo.checkEmailVerification(email: 'alex@healora.app');
    expect(checkedLink?.isEmailVerified, isTrue);
    final checkedOtp = await repo.verifyEmail(
      email: 'alex@healora.app',
      otpCode: '482913',
    );
    expect(checkedOtp.isEmailVerified, isTrue);

    final signedIn =
        await repo.signIn(email: 'alex@healora.app', password: 'Password123!');
    expect(signedIn.id, 'u-1');
    expect(await storage.readAccessToken(), 'jwt-live-1');

    final googleUser = await repo.signInWithGoogle();
    expect(googleUser.email, 'google.user@healora.app');
    expect(await storage.readAccessToken(), 'jwt-google-1');

    final restored = await repo.restoreSession();
    expect(restored?.email, 'alex@healora.app');

    final updated = await repo.updateProfile(
      fullName: 'Alex M. Morgan',
      phone: '+1 512 555 0199',
      bloodGroup: 'A+',
      allergies: const ['Peanuts'],
      dateOfBirth: DateTime(1992, 5, 14),
      gender: 'Other',
    );
    expect(updated.fullName, 'Alex M. Morgan');
    expect(updated.isProfileCompleted, isTrue);

    await repo.signOut();
    expect(await storage.readAccessToken(), isNull);
  });

  test('RemoteDiscoveryRepository, RemoteDoctorRepository & RemoteNotificationRepository map API responses',
      () async {
    final storage = InMemoryTokenStorage();
    final client = _mockApiClient(storage, (options) {
      if (options.path == '/doctors') {
        return [
          {
            'id': 'doc-1',
            'full_name': 'Dr. Elena Vance',
            'specialty': 'Cardiology',
            'clinic_name': 'Heart Center',
            'clinic_address': '410 Pkwy',
            'experience_years': 12,
            'rating': 4.9,
            'review_count': 80,
            'consultation_fee': 140,
            'supports_telehealth': true,
            'bio': 'Cardiology bio',
            'credentials': ['MD'],
            'languages': ['English'],
            'available_slots': ['2026-12-09T10:00:00Z'],
          }
        ];
      }
      if (options.path == '/specialties') {
        return [
          {'id': 's1', 'name': 'Cardiology'},
          {'id': 's2', 'name': 'Dermatology'},
        ];
      }
      if (options.path == '/facilities/fac-1') {
        return {
          'id': 'fac-1',
          'name': 'Healora Medical Centre',
          'category': 'hospital',
          'description': 'Hospital desc',
          'address': '410 Pkwy',
          'city': 'Austin, TX',
          'distance_km': 1.2,
          'rating': 4.9,
          'operating_hours': 'Open 24 Hours',
          'phone': '555-0101',
          'services': ['ECG'],
          'specialties': ['Cardiology'],
          'amenities': ['Parking'],
        };
      }
      if (options.path == '/facilities/fac-1/doctors') {
        return [
          {'id': 'doc-1'}
        ];
      }
      if (options.path == '/health/readings') {
        return [
          {
            'id': 'hr-1',
            'metric_type': 'blood_pressure',
            'unit': 'mmHg',
            'source': 'self_reported',
            'value': 120,
            'secondary_value': 78,
            'measurement_context': 'Resting',
            'notes': null,
            'measured_at': '2026-12-08T10:00:00Z',
          }
        ];
      }
      if (options.path == '/articles') {
        return [
          {
            'id': 'art-1',
            'category_name': 'Heart Health',
            'title': 'Healthy Blood Pressure',
            'summary': 'Summary',
            'content': 'Body',
            'author_name': 'Healora Editorial',
            'reading_time_minutes': 4,
            'published_at': '2026-12-01T10:00:00Z',
            'is_featured': true,
            'is_bookmarked': true,
          }
        ];
      }
      if (options.path == '/notifications') {
        return [
          {
            'id': 'not-1',
            'title': 'Reminder',
            'message': 'Check vitals',
            'category': 'medication',
            'is_read': false,
            'action_route': '/medications',
            'created_at': '2026-12-08T09:00:00Z',
          }
        ];
      }
      return [];
    });

    final docRepo = RemoteDoctorRepository(client);
    final doctors = await docRepo.fetchDoctors();
    expect(doctors.single.initials, 'EV');
    expect(await docRepo.fetchSpecialties(), ['All', 'Cardiology', 'Dermatology']);

    final discRepo = RemoteDiscoveryRepository(client);
    final facility = await discRepo.fetchFacilityById('fac-1');
    expect(facility?.category, FacilityCategory.hospital);
    expect(facility?.doctorIds, ['doc-1']);

    final readings = await discRepo.fetchHealthReadings('u-1');
    expect(readings.single.metricType, HealthMetricType.bloodPressure);
    expect(readings.single.formattedValue, '120/78');

    final articles = await discRepo.fetchArticles();
    expect(articles.single.isBookmarked, isTrue);

    final notifRepo = RemoteNotificationRepository(client);
    final notifications = await notifRepo.fetchNotifications('u-1');
    expect(notifications.single.type, NotificationType.medicationReminder);
    expect(healthMetricToApi(HealthMetricType.bloodOxygen), 'blood_oxygen');
  });
}
