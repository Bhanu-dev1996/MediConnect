import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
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
import 'package:mediconnect/features/consultation/presentation/video_consultation_flow_screen.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_availability_and_saved_screens.dart';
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
import 'package:mediconnect/features/profile/presentation/account_security_screen.dart';
import 'package:mediconnect/features/profile/presentation/appearance_screen.dart';
import 'package:mediconnect/features/profile/presentation/change_email_screen.dart';
import 'package:mediconnect/features/profile/presentation/change_password_screen.dart';
import 'package:mediconnect/features/profile/presentation/delete_account_screen.dart';
import 'package:mediconnect/features/profile/presentation/edit_health_profile_screen.dart';
import 'package:mediconnect/features/profile/presentation/edit_profile_screen.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_screen.dart';
import 'package:mediconnect/features/profile/presentation/health_profile_screen.dart';
import 'package:mediconnect/features/profile/presentation/language_screen.dart';
import 'package:mediconnect/features/profile/presentation/manage_addresses_screen.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_screen.dart';
import 'package:mediconnect/features/profile/presentation/personal_details_screen.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_screen.dart';
import 'package:mediconnect/features/profile/presentation/profile_screen.dart';
import 'package:mediconnect/features/profile/presentation/settings_screen.dart';
import 'package:mediconnect/features/quick_actions/presentation/quick_actions_screen.dart';
import 'package:mediconnect/features/records/presentation/all_records_screen.dart';
import 'package:mediconnect/features/records/presentation/record_categories_screen.dart';
import 'package:mediconnect/features/records/presentation/record_detail_screen.dart';
import 'package:mediconnect/features/records/presentation/record_upload_and_viewer_screens.dart';
import 'package:mediconnect/features/records/presentation/records_screen.dart';
import 'package:mediconnect/features/records/presentation/search_records_screen.dart';
import 'package:mediconnect/features/search/presentation/global_search_screen.dart';
import 'package:mediconnect/features/search/presentation/search_results_screen.dart';
import 'package:mediconnect/features/specialties/presentation/specialties_screen.dart';
import 'package:mediconnect/features/support/presentation/about_healora_screen.dart';
import 'package:mediconnect/features/support/presentation/contact_support_screen.dart';
import 'package:mediconnect/features/support/presentation/faqs_screen.dart';
import 'package:mediconnect/features/support/presentation/help_article_detail_screen.dart';
import 'package:mediconnect/features/support/presentation/help_centre_screen.dart';
import 'package:mediconnect/features/support/presentation/my_support_tickets_screen.dart';
import 'package:mediconnect/features/support/presentation/send_feedback_screen.dart';
import 'package:mediconnect/features/support/presentation/ticket_details_screen.dart';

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
                    path: 'saved',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const SavedDoctorsScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => DoctorDetailScreen(
                      doctorId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'availability',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => DoctorAvailabilityScreen(
                          doctorId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'book',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => BookAppointmentScreen(
                          doctorId: state.pathParameters['id']!,
                          initialVisitType:
                              state.uri.queryParameters['visitType'] == 'video'
                                  ? VisitType.video
                                  : null,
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
                    path: 'all',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final rawCategory = state.uri.queryParameters['category'];
                      return AllMedicalRecordsScreen(
                        initialCategory: rawCategory != null
                            ? recordCategoryFromApi(rawCategory)
                            : null,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'categories',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const RecordCategoriesScreen(),
                  ),
                  GoRoute(
                    path: 'timeline',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const MedicalTimelineScreen(),
                  ),
                  GoRoute(
                    path: 'storage',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const StorageDocumentsScreen(),
                  ),
                  GoRoute(
                    path: 'search',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final rawCat = state.uri.queryParameters['category'];
                      return SearchRecordsScreen(
                        initialQuery: state.uri.queryParameters['q'] ?? '',
                        initialCategory:
                            rawCat != null ? recordCategoryFromApi(rawCat) : null,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'upload',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final rawCat = state.uri.queryParameters['category'];
                      return UploadRecordScreen(
                        initialSource:
                            state.uri.queryParameters['source'] ?? 'device',
                        initialCategory:
                            rawCat != null ? recordCategoryFromApi(rawCat) : null,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => RecordDetailScreen(
                      recordId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'viewer',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => RecordDocumentViewerScreen(
                          recordId: state.pathParameters['id']!,
                          initialAttachmentId:
                              state.uri.queryParameters['attachmentId'],
                        ),
                      ),
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => EditRecordScreen(
                          recordId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: 'share-download',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) {
                          final rawMode = state.uri.queryParameters['mode'];
                          final mode = switch (rawMode) {
                            'download' => ShareDownloadMode.download,
                            'export' => ShareDownloadMode.export,
                            _ => ShareDownloadMode.share,
                          };
                          return ShareDownloadScreen(
                            recordId: state.pathParameters['id']!,
                            initialMode: mode,
                            initialDocName: state.uri.queryParameters['doc'],
                          );
                        },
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
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'personal-details',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const PersonalDetailsScreen(),
                  ),
                  GoRoute(
                    path: 'edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const EditProfileScreen(),
                  ),
                  GoRoute(
                    path: 'health-profile',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const HealthProfileScreen(),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => EditHealthProfileScreen(
                          initialSection:
                              state.uri.queryParameters['section'] ?? 'basic',
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'emergency-contacts',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        const EmergencyContactsScreen(),
                  ),
                  GoRoute(
                    path: 'addresses',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        const ManageAddressesScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const SettingsScreen(),
                    routes: [
                      GoRoute(
                        path: 'notifications',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const NotificationPreferencesScreen(),
                      ),
                      GoRoute(
                        path: 'appearance',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const AppearanceScreen(),
                      ),
                      GoRoute(
                        path: 'language',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const LanguageScreen(),
                      ),
                      GoRoute(
                        path: 'account-security',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const AccountSecurityScreen(),
                      ),
                      GoRoute(
                        path: 'change-password',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const ChangePasswordScreen(),
                      ),
                      GoRoute(
                        path: 'change-email',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const ChangeEmailScreen(),
                      ),
                      GoRoute(
                        path: 'privacy-data',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const PrivacyDataScreen(),
                      ),
                      GoRoute(
                        path: 'delete-account',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const DeleteAccountScreen(),
                      ),
                      GoRoute(
                        path: 'help-centre',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const HelpCentreScreen(),
                      ),
                    ],
                  ),
                ],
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
        path: '/book-appointment',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => BookAppointmentScreen(
          doctorId: state.uri.queryParameters['doctorId'],
        ),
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
        path: '/help-centre',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HelpCentreScreen(),
      ),
      GoRoute(
        path: '/help-article/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => HelpArticleDetailScreen(
          articleId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/faqs',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => FaqsScreen(
          initialCategoryId: state.uri.queryParameters['category'] ?? 'all',
          initialExpandedFaqId: state.uri.queryParameters['faq'],
        ),
      ),
      GoRoute(
        path: '/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ContactSupportScreen(),
      ),
      GoRoute(
        path: '/feedback',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SendFeedbackScreen(),
      ),
      GoRoute(
        path: '/about',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AboutHealoraScreen(),
      ),
      GoRoute(
        path: '/support-tickets',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const MySupportTicketsScreen(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => TicketDetailsScreen(
              ticketId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/video-consultation',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final viewParam = state.uri.queryParameters['view'];
          final initialView = switch (viewParam) {
            'setup' => VideoConsultView.setup,
            'history' => VideoConsultView.history,
            'onlineDoctors' => VideoConsultView.onlineDoctors,
            _ => VideoConsultView.hub,
          };
          return VideoConsultationFlowScreen(
            initialView: initialView,
            initialAppointmentId: state.uri.queryParameters['appointmentId'],
          );
        },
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
