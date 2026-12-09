import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/features/appointments/presentation/appointments_screen.dart';
import 'package:mediconnect/features/appointments/presentation/book_appointment_screen.dart';
import 'package:mediconnect/features/articles/presentation/article_detail_screen.dart';
import 'package:mediconnect/features/articles/presentation/articles_screen.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/auth/presentation/complete_profile_screen.dart';
import 'package:mediconnect/features/auth/presentation/forgot_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/onboarding_screen.dart';
import 'package:mediconnect/features/auth/presentation/register_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_success_screen.dart';
import 'package:mediconnect/features/auth/presentation/sign_in_screen.dart';
import 'package:mediconnect/features/auth/presentation/verify_email_screen.dart';
import 'package:mediconnect/features/auth/presentation/welcome_screen.dart';
import 'package:mediconnect/features/consultation/presentation/consultation_screen.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_detail_screen.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_discovery_screen.dart';
import 'package:mediconnect/features/facilities/presentation/facilities_screen.dart';
import 'package:mediconnect/features/facilities/presentation/facility_detail_screen.dart';
import 'package:mediconnect/features/health_overview/presentation/health_overview_screen.dart';
import 'package:mediconnect/features/home/presentation/app_shell.dart';
import 'package:mediconnect/features/home/presentation/home_screen.dart';
import 'package:mediconnect/features/legal/presentation/legal_screens.dart';
import 'package:mediconnect/features/medications/presentation/medications_screen.dart';
import 'package:mediconnect/features/notifications/presentation/notifications_screen.dart';
import 'package:mediconnect/features/payments/presentation/payments_screen.dart';
import 'package:mediconnect/features/prescriptions/presentation/prescriptions_screen.dart';
import 'package:mediconnect/features/profile/presentation/profile_screen.dart';
import 'package:mediconnect/features/quick_actions/presentation/quick_actions_screen.dart';
import 'package:mediconnect/features/records/presentation/record_detail_screen.dart';
import 'package:mediconnect/features/records/presentation/records_screen.dart';
import 'package:mediconnect/features/search/presentation/global_search_screen.dart';
import 'package:mediconnect/features/search/presentation/search_results_screen.dart';
import 'package:mediconnect/features/specialties/presentation/specialties_screen.dart';
import 'package:mediconnect/features/support/presentation/support_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
    ref.listen(onboardingControllerProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _RouterRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  const authRoutes = {
    '/welcome',
    '/login',
    '/sign-in',
    '/register',
    '/verify-email',
    '/otp',
    '/forgot-password',
    '/reset-password',
    '/reset-success',
  };

  const legalRoutes = {'/terms', '/privacy'};

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final onboardingState = ref.read(onboardingControllerProvider);
      if (authState.isLoading || onboardingState.isLoading) return null;

      final patient = authState.value;
      final onboardingDone = onboardingState.value ?? false;
      final location = state.matchedLocation;

      if (legalRoutes.contains(location)) return null;

      if (patient != null) {
        if (!patient.isEmailVerified) {
          return location == '/verify-email' ? null : '/verify-email';
        }
        if (!patient.isProfileCompleted) {
          return location == '/complete-profile' ? null : '/complete-profile';
        }
        if (location == '/onboarding' ||
            location == '/complete-profile' ||
            authRoutes.contains(location)) {
          return '/home';
        }
        return null;
      }

      if (location == '/reset-password' &&
          (state.uri.queryParameters['token']?.isNotEmpty ?? false)) {
        return null;
      }
      if (location == '/verify-email' &&
          (state.uri.queryParameters['code']?.isNotEmpty ?? false)) {
        return null;
      }

      if (!onboardingDone) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      if (!authRoutes.contains(location)) {
        return '/welcome';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => VerifyEmailScreen(
          email: state.uri.queryParameters['email'] ?? '',
          verificationCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        path: '/otp',
        builder: (context, state) => VerifyEmailScreen(
          email: state.uri.queryParameters['email'] ?? '',
          verificationCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => ResetPasswordScreen(
          email: state.uri.queryParameters['email'],
          recoveryToken: state.uri.queryParameters['token'],
        ),
      ),
      GoRoute(
        path: '/reset-success',
        builder: (context, state) => const ResetSuccessScreen(),
      ),
      GoRoute(
        path: '/complete-profile',
        builder: (context, state) => const CompleteProfileScreen(),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) => const TermsScreen(),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/doctors',
                builder: (context, state) => const DoctorDiscoveryScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => DoctorDetailScreen(
                      doctorId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'book',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => BookAppointmentScreen(
                          doctorId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/appointments',
                builder: (context, state) => const AppointmentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/records',
                builder: (context, state) => const RecordsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => RecordDetailScreen(
                      recordId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/bookings',
        redirect: (_, _) => '/appointments',
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const GlobalSearchScreen(),
        routes: [
          GoRoute(
            path: 'results',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => SearchResultsScreen(
              initialQuery: state.uri.queryParameters['q'] ?? '',
              initialTab: state.uri.queryParameters['tab'] ?? 'all',
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/specialties',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SpecialtiesScreen(),
      ),
      GoRoute(
        path: '/facilities',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const FacilitiesScreen(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => FacilityDetailScreen(
              facilityId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/health-overview',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HealthOverviewScreen(),
      ),
      GoRoute(
        path: '/quick-actions',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const QuickActionsScreen(),
      ),
      GoRoute(
        path: '/articles',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ArticlesScreen(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => ArticleDetailScreen(
              articleId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/prescriptions',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PrescriptionsScreen(),
      ),
      GoRoute(
        path: '/medications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const MedicationsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/payments',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PaymentsScreen(),
      ),
      GoRoute(
        path: '/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SupportScreen(),
      ),
      GoRoute(
        path: '/consultation/:appointmentId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ConsultationScreen(
          appointmentId: state.pathParameters['appointmentId']!,
        ),
      ),
    ],
  );
});
