import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';

/// In-memory seeded store shared by mock repositories for v1 MVP.
///
/// Each test or app launch gets an isolated instance via [MockDataStore.seeded].
class MockDataStore {
  MockDataStore({
    required this.demoPatient,
    required this.doctors,
    required this.appointments,
    required this.records,
    required this.prescriptions,
    required this.medicationSchedules,
    required this.notifications,
    required this.invoices,
    required this.faqs,
    required this.supportTickets,
    required this.messagesByAppointment,
    this.facilities = const [],
    this.healthReadings = const [],
    this.articles = const [],
    this.recentSearches = const [],
  });

  Patient demoPatient;
  final List<Doctor> doctors;
  final List<Appointment> appointments;
  final List<MedicalRecord> records;
  final List<Prescription> prescriptions;
  final List<MedicationSchedule> medicationSchedules;
  final List<AppNotification> notifications;
  final List<PaymentInvoice> invoices;
  final List<FaqItem> faqs;
  final List<SupportTicket> supportTickets;
  final Map<String, List<ConsultationMessage>> messagesByAppointment;
  final List<HealthcareFacility> facilities;
  final List<HealthReading> healthReadings;
  final List<HealthArticle> articles;
  final List<String> recentSearches;

  factory MockDataStore.seeded({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final patient = Patient(
      id: 'patient-001',
      fullName: 'Alex Morgan',
      email: 'alex.morgan@mediconnect.demo',
      dateOfBirth: DateTime(1992, 5, 14),
      phone: '+1 (512) 555-0184',
      bloodGroup: 'O+',
      allergies: const ['Penicillin', 'Dust Mites'],
      medicalHistory: const [
        'Mild Essential Hypertension (Managed with diet & checkups)',
        'Seasonal Allergic Rhinitis (Diagnosed 2021)',
        'COVID-19 & Seasonal Influenza Immunizations (Up to date)',
      ],
      familyMembers: const [
        FamilyMember(
          id: 'fam-001',
          fullName: 'Jordan Morgan',
          relationship: 'Spouse',
          bloodGroup: 'A+',
          age: 33,
        ),
        FamilyMember(
          id: 'fam-002',
          fullName: 'Maya Morgan',
          relationship: 'Daughter',
          bloodGroup: 'O+',
          age: 7,
        ),
      ],
    );

    DateTime slot(int daysAhead, int hour, [int minute = 0]) =>
        today.add(Duration(days: daysAhead, hours: hour, minutes: minute));

    final doctors = <Doctor>[
      Doctor(
        id: 'doc-001',
        fullName: 'Dr. Elena Vance',
        specialty: 'Cardiology',
        clinicName: 'Austin Heart & Vascular Center',
        clinicAddress: '410 Medical Pkwy, Suite 300, Austin, TX',
        experienceYears: 14,
        rating: 4.9,
        reviewCount: 218,
        consultationFee: 140,
        supportsTelehealth: true,
        bio:
            'Board-certified cardiologist focused on preventive cardiovascular care, hypertension management, and lipid disorders.',
        credentials: const ['MD, Johns Hopkins', 'FACC', 'ABIM Cardiology'],
        languages: const ['English', 'Spanish'],
        availableSlots: [
          slot(1, 10, 0),
          slot(1, 14, 30),
          slot(2, 9, 30),
          slot(3, 11, 0),
        ],
        initials: 'EV',
        accentHex: 0xFF0B6E78,
        reviews: const [
          DoctorReview(
            id: 'rev-1',
            patientName: 'Sarah K.',
            rating: 5.0,
            comment:
                'Explained my lipid panel clearly and never rushed the video visit.',
            dateLabel: '2 weeks ago',
          ),
          DoctorReview(
            id: 'rev-2',
            patientName: 'Daniel R.',
            rating: 4.8,
            comment: 'Very thorough blood pressure follow-up plan.',
            dateLabel: '1 month ago',
          ),
        ],
      ),
      Doctor(
        id: 'doc-002',
        fullName: 'Dr. Marcus Chen',
        specialty: 'General Practice',
        clinicName: 'Oakwood Primary Care Clinic',
        clinicAddress: '1250 Lamar Blvd, Suite 110, Austin, TX',
        experienceYears: 11,
        rating: 4.8,
        reviewCount: 342,
        consultationFee: 85,
        supportsTelehealth: true,
        bio:
            'Primary care physician dedicated to whole-person preventive medicine, acute telehealth triage, and chronic care coordination.',
        credentials: const ['MD, Baylor College of Medicine', 'ABFM Certified'],
        languages: const ['English', 'Mandarin'],
        availableSlots: [
          slot(1, 9, 0),
          slot(1, 15, 0),
          slot(2, 11, 30),
          slot(4, 16, 0),
        ],
        initials: 'MC',
        accentHex: 0xFF2B6CB0,
        reviews: const [
          DoctorReview(
            id: 'rev-3',
            patientName: 'Priya S.',
            rating: 4.9,
            comment: 'Quick same-week appointment and clear instructions.',
            dateLabel: '5 days ago',
          ),
        ],
      ),
      Doctor(
        id: 'doc-003',
        fullName: 'Dr. Priya Nair',
        specialty: 'Dermatology',
        clinicName: 'ClearSkin Medical Associates',
        clinicAddress: '780 Congress Ave, Floor 4, Austin, TX',
        experienceYears: 9,
        rating: 4.9,
        reviewCount: 164,
        consultationFee: 125,
        supportsTelehealth: true,
        bio:
            'Clinical dermatologist specializing in eczema, acne therapy, teledermatology screenings, and preventive skin exams.',
        credentials: const ['MD, Stanford University', 'FAAD'],
        languages: const ['English', 'Hindi'],
        availableSlots: [
          slot(2, 10, 30),
          slot(2, 13, 30),
          slot(3, 15, 0),
        ],
        initials: 'PN',
        accentHex: 0xFF6B46C1,
        reviews: const [
          DoctorReview(
            id: 'rev-4',
            patientName: 'Laura M.',
            rating: 5.0,
            comment: 'Practical treatment regimen that worked within two weeks.',
            dateLabel: '3 weeks ago',
          ),
        ],
      ),
      Doctor(
        id: 'doc-004',
        fullName: 'Dr. Samuel Okafor',
        specialty: 'Orthopedics',
        clinicName: 'Summit Sports & Spine Clinic',
        clinicAddress: '920 Barton Springs Rd, Austin, TX',
        experienceYears: 16,
        rating: 4.7,
        reviewCount: 129,
        consultationFee: 160,
        supportsTelehealth: false,
        bio:
            'Orthopedic specialist treating sports injuries, joint pain, and non-surgical musculoskeletal rehabilitation.',
        credentials: const ['MD, Duke University', 'AAOS Fellow'],
        languages: const ['English'],
        availableSlots: [
          slot(2, 8, 30),
          slot(3, 14, 0),
          slot(5, 10, 0),
        ],
        initials: 'SO',
        accentHex: 0xFFB45309,
        reviews: const [
          DoctorReview(
            id: 'rev-5',
            patientName: 'Kevin T.',
            rating: 4.7,
            comment: 'Great physical therapy guidance before considering imaging.',
            dateLabel: '1 month ago',
          ),
        ],
      ),
      Doctor(
        id: 'doc-005',
        fullName: 'Dr. Hannah Brooks',
        specialty: 'Psychiatry',
        clinicName: 'Harbor Behavioral Health',
        clinicAddress: '310 South 1st St, Suite 205, Austin, TX',
        experienceYears: 12,
        rating: 4.9,
        reviewCount: 195,
        consultationFee: 150,
        supportsTelehealth: true,
        bio:
            'Compassionate psychiatrist supporting adult anxiety, sleep health, burnout recovery, and evidence-based medication care.',
        credentials: const ['MD, Columbia University', 'ABPN Certified'],
        languages: const ['English'],
        availableSlots: [
          slot(1, 16, 30),
          slot(3, 10, 0),
          slot(4, 11, 0),
        ],
        initials: 'HB',
        accentHex: 0xFF0F766E,
        reviews: const [
          DoctorReview(
            id: 'rev-6',
            patientName: 'Elena P.',
            rating: 5.0,
            comment: 'Warm, attentive, and thoughtful follow-up.',
            dateLabel: '2 weeks ago',
          ),
        ],
      ),
      Doctor(
        id: 'doc-006',
        fullName: 'Dr. Mateo Alvarez',
        specialty: 'Pediatrics',
        clinicName: 'BrightStart Family Pediatrics',
        clinicAddress: '505 West Ave, Suite 102, Austin, TX',
        experienceYears: 10,
        rating: 4.8,
        reviewCount: 247,
        consultationFee: 95,
        supportsTelehealth: true,
        bio:
            'Pediatrician partnering with families on childhood wellness, immunizations, and same-day virtual sick visits.',
        credentials: const ['MD, UT Southwestern', 'FAAP'],
        languages: const ['English', 'Spanish'],
        availableSlots: [
          slot(1, 11, 0),
          slot(2, 16, 0),
        ],
        initials: 'MA',
        accentHex: 0xFF0369A1,
        reviews: const [
          DoctorReview(
            id: 'rev-7',
            patientName: 'Nora G.',
            rating: 4.8,
            comment: 'So patient with kids and helpful with after-hours questions.',
            dateLabel: '3 weeks ago',
          ),
        ],
      ),
    ];

    final appointments = <Appointment>[
      Appointment(
        id: 'appt-001',
        patientId: patient.id,
        doctorId: 'doc-001',
        doctorName: 'Dr. Elena Vance',
        doctorSpecialty: 'Cardiology',
        scheduledAt: slot(0, 16, 0).isAfter(now)
            ? slot(0, 16, 0)
            : slot(1, 9, 0),
        visitType: VisitType.video,
        status: AppointmentStatus.confirmed,
        reason: 'Review recent lipid panel and blood pressure readings',
        feeAmount: 140,
      ),
      Appointment(
        id: 'appt-002',
        patientId: patient.id,
        doctorId: 'doc-004',
        doctorName: 'Dr. Samuel Okafor',
        doctorSpecialty: 'Orthopedics',
        scheduledAt: slot(3, 10, 30),
        visitType: VisitType.inPerson,
        status: AppointmentStatus.confirmed,
        reason: 'Follow-up evaluation for right knee soreness after running',
        feeAmount: 160,
      ),
      Appointment(
        id: 'appt-003',
        patientId: patient.id,
        doctorId: 'doc-002',
        doctorName: 'Dr. Marcus Chen',
        doctorSpecialty: 'General Practice',
        scheduledAt: today.subtract(const Duration(days: 18, hours: -10)),
        visitType: VisitType.video,
        status: AppointmentStatus.completed,
        reason: 'Annual wellness checkup and lab order',
        feeAmount: 85,
      ),
    ];

    final records = <MedicalRecord>[
      MedicalRecord(
        id: 'rec-001',
        patientId: patient.id,
        title: 'Comprehensive Lipid & Metabolic Panel',
        category: RecordCategory.labResult,
        providerName: 'Dr. Elena Vance',
        facilityName: 'Austin Heart & Vascular Lab',
        recordedDate: today.subtract(const Duration(days: 6)),
        summary:
            'Total cholesterol and LDL remain well controlled on current lifestyle regimen. Fasting glucose within normal reference range.',
        findings: const [
          RecordFinding(
            label: 'Total Cholesterol',
            value: '172',
            unit: 'mg/dL',
            referenceRange: '< 200 mg/dL',
          ),
          RecordFinding(
            label: 'LDL Cholesterol',
            value: '96',
            unit: 'mg/dL',
            referenceRange: '< 100 mg/dL',
          ),
          RecordFinding(
            label: 'HDL Cholesterol',
            value: '58',
            unit: 'mg/dL',
            referenceRange: '> 40 mg/dL',
          ),
          RecordFinding(
            label: 'Fasting Glucose',
            value: '91',
            unit: 'mg/dL',
            referenceRange: '70 - 99 mg/dL',
          ),
        ],
        attachmentLabel: 'lipid_panel_report.pdf',
      ),
      MedicalRecord(
        id: 'rec-002',
        patientId: patient.id,
        title: 'Annual Preventive Wellness Visit',
        category: RecordCategory.visitSummary,
        providerName: 'Dr. Marcus Chen',
        facilityName: 'Oakwood Primary Care Clinic',
        recordedDate: today.subtract(const Duration(days: 18)),
        summary:
            'Routine annual exam completed. Mild seasonal allergy symptoms noted; advised continuation of daily antihistamine as needed.',
        findings: const [
          RecordFinding(
            label: 'Blood Pressure',
            value: '118/76',
            unit: 'mmHg',
            referenceRange: '< 120/80 mmHg',
          ),
          RecordFinding(
            label: 'Resting Heart Rate',
            value: '66',
            unit: 'bpm',
            referenceRange: '60 - 100 bpm',
          ),
        ],
        attachmentLabel: 'wellness_visit_summary.pdf',
      ),
      MedicalRecord(
        id: 'rec-003',
        patientId: patient.id,
        title: 'Right Knee X-Ray (2 Views)',
        category: RecordCategory.imaging,
        providerName: 'Dr. Samuel Okafor',
        facilityName: 'Austin Diagnostic Imaging',
        recordedDate: today.subtract(const Duration(days: 35)),
        summary:
            'No acute fracture or joint effusion identified. Mild patellofemoral wear consistent with overuse.',
        findings: const [
          RecordFinding(
            label: 'Joint Space',
            value: 'Preserved',
            referenceRange: 'Normal alignment',
          ),
          RecordFinding(
            label: 'Soft Tissue',
            value: 'Unremarkable',
            referenceRange: 'No effusion',
          ),
        ],
        attachmentLabel: 'knee_xray_radiology.pdf',
      ),
      MedicalRecord(
        id: 'rec-004',
        patientId: patient.id,
        title: 'Home Blood Pressure Log (7-Day Avg)',
        category: RecordCategory.vitals,
        providerName: 'Alex Morgan (Self-Logged)',
        facilityName: 'Home Monitoring',
        recordedDate: today.subtract(const Duration(days: 2)),
        summary:
            'Morning and evening cuff readings over 7 consecutive days remain stable without dizzy spells.',
        findings: const [
          RecordFinding(
            label: '7-Day Average BP',
            value: '122/78',
            unit: 'mmHg',
            referenceRange: '< 120/80 mmHg',
            isAbnormal: true,
          ),
        ],
      ),
    ];

    final prescriptions = <Prescription>[
      Prescription(
        id: 'rx-001',
        patientId: patient.id,
        doctorName: 'Dr. Elena Vance',
        medicationName: 'Atorvastatin',
        dosage: '10 mg Tablet',
        frequency: 'Once daily in the evening',
        instructions: 'Take with or without food. Avoid grapefruit juice.',
        refillsRemaining: 2,
        status: PrescriptionStatus.active,
        issuedDate: today.subtract(const Duration(days: 45)),
        expiryDate: today.add(const Duration(days: 135)),
      ),
      Prescription(
        id: 'rx-002',
        patientId: patient.id,
        doctorName: 'Dr. Marcus Chen',
        medicationName: 'Cetirizine',
        dosage: '10 mg Tablet',
        frequency: 'Once daily as needed',
        instructions: 'Take for seasonal nasal allergy symptoms.',
        refillsRemaining: 0,
        status: PrescriptionStatus.active,
        issuedDate: today.subtract(const Duration(days: 20)),
        expiryDate: today.add(const Duration(days: 90)),
      ),
      Prescription(
        id: 'rx-003',
        patientId: patient.id,
        doctorName: 'Dr. Marcus Chen',
        medicationName: 'Amoxicillin-Clavulanate',
        dosage: '875-125 mg Tablet',
        frequency: 'Twice daily for 7 days',
        instructions: 'Course completed. Take with meals if prescribed again.',
        refillsRemaining: 0,
        status: PrescriptionStatus.completed,
        issuedDate: today.subtract(const Duration(days: 120)),
        expiryDate: today.subtract(const Duration(days: 90)),
      ),
    ];

    final medicationSchedules = <MedicationSchedule>[
      MedicationSchedule(
        id: 'med-001',
        patientId: patient.id,
        medicationName: 'Cetirizine 10 mg',
        dosage: '1 tablet with water',
        timeSlot: DoseTimeSlot.morning,
        scheduledTimeLabel: '8:00 AM',
        reminderEnabled: true,
        takenToday: true,
      ),
      MedicationSchedule(
        id: 'med-002',
        patientId: patient.id,
        medicationName: 'Vitamin D3 1000 IU',
        dosage: '1 softgel after lunch',
        timeSlot: DoseTimeSlot.afternoon,
        scheduledTimeLabel: '1:00 PM',
        reminderEnabled: true,
        takenToday: false,
      ),
      MedicationSchedule(
        id: 'med-003',
        patientId: patient.id,
        medicationName: 'Atorvastatin 10 mg',
        dosage: '1 tablet',
        timeSlot: DoseTimeSlot.evening,
        scheduledTimeLabel: '8:30 PM',
        reminderEnabled: true,
        takenToday: false,
      ),
    ];

    final notifications = <AppNotification>[
      AppNotification(
        id: 'notif-001',
        patientId: patient.id,
        title: 'Upcoming Video Consultation',
        body: 'Video visit with Dr. Elena Vance (Cardiology) is confirmed.',
        type: NotificationType.appointmentReminder,
        createdAt: now.subtract(const Duration(hours: 1)),
        isRead: false,
        targetRoute: '/appointments',
      ),
      AppNotification(
        id: 'notif-002',
        patientId: patient.id,
        title: 'Evening Medication Reminder',
        body: 'Atorvastatin 10 mg scheduled for 8:30 PM today.',
        type: NotificationType.medicationReminder,
        createdAt: now.subtract(const Duration(hours: 3)),
        isRead: false,
        targetRoute: '/medications',
      ),
      AppNotification(
        id: 'notif-003',
        patientId: patient.id,
        title: 'Lab Report Available',
        body: 'Comprehensive Lipid & Metabolic Panel has been added to Records.',
        type: NotificationType.medicalRecord,
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        isRead: true,
        targetRoute: '/records',
      ),
      AppNotification(
        id: 'notif-004',
        patientId: patient.id,
        title: 'Consultation Summary Ready',
        body: 'Post-visit summary from Dr. Marcus Chen is available.',
        type: NotificationType.consultation,
        createdAt: now.subtract(const Duration(days: 6)),
        isRead: true,
        targetRoute: '/appointments',
      ),
    ];

    final invoices = <PaymentInvoice>[
      PaymentInvoice(
        id: 'INV-2026-014',
        patientId: patient.id,
        appointmentId: 'appt-001',
        title: 'Cardiology Video Consultation',
        doctorName: 'Dr. Elena Vance',
        amount: 140,
        method: PaymentMethod.card,
        status: PaymentStatus.paid,
        issuedAt: today.subtract(const Duration(days: 1)),
        methodDetail: 'Visa •••• 4242',
      ),
      PaymentInvoice(
        id: 'INV-2026-009',
        patientId: patient.id,
        appointmentId: 'appt-003',
        title: 'Annual Wellness Video Visit',
        doctorName: 'Dr. Marcus Chen',
        amount: 85,
        method: PaymentMethod.insurance,
        status: PaymentStatus.paid,
        issuedAt: today.subtract(const Duration(days: 18)),
        methodDetail: 'BlueCross Copay',
      ),
    ];

    const faqs = <FaqItem>[
      FaqItem(
        id: 'faq-1',
        category: 'Appointments',
        question: 'How do I join a video consultation?',
        answer:
            'Open Home or Appointments, locate your confirmed video visit, and tap Join Consultation to enter the room.',
      ),
      FaqItem(
        id: 'faq-2',
        category: 'Appointments',
        question: 'Can I reschedule or cancel an appointment?',
        answer:
            'Yes. Confirmed appointments on the Upcoming tab offer Reschedule and Cancel options, immediately freeing your previous slot.',
      ),
      FaqItem(
        id: 'faq-3',
        category: 'Medications',
        question: 'How do prescription refills work?',
        answer:
            'Go to Prescriptions, select an active medication with remaining refills, and tap Request Refill. If 0 refills remain, book a follow-up visit.',
      ),
      FaqItem(
        id: 'faq-4',
        category: 'Billing',
        question: 'Are real payments charged in this demo?',
        answer:
            'No. Checkout and invoices in MediConnect v1 are simulated locally for demonstration and testing.',
      ),
      FaqItem(
        id: 'faq-5',
        category: 'Privacy',
        question: 'Should I upload real medical records here?',
        answer:
            'No. MediConnect v1 stores seeded demo data locally without PHI encryption. Never enter real Protected Health Information.',
      ),
    ];

    final messagesByAppointment = <String, List<ConsultationMessage>>{
      'appt-001': [
        ConsultationMessage(
          id: 'msg-001',
          appointmentId: 'appt-001',
          sender: MessageSender.system,
          senderName: 'MediConnect',
          content:
              'Simulated consultation room ready. Share any updates before Dr. Vance joins.',
          sentAt: now.subtract(const Duration(minutes: 4)),
        ),
        ConsultationMessage(
          id: 'msg-002',
          appointmentId: 'appt-001',
          sender: MessageSender.doctor,
          senderName: 'Dr. Elena Vance',
          content:
              'Hello Alex! I reviewed your latest lipid panel — your LDL looks great. How have your home blood pressure readings felt this week?',
          sentAt: now.subtract(const Duration(minutes: 2)),
        ),
      ],
    };

    final facilities = <HealthcareFacility>[
      const HealthcareFacility(
        id: 'fac-001',
        name: 'Healora Medical Centre',
        category: FacilityCategory.hospital,
        description:
            'Full-service simulated multispecialty hospital with cardiology, diagnostics, and same-day telehealth triage.',
        address: '410 Medical Pkwy, Suite 300, Austin, TX',
        city: 'Austin, TX',
        distanceKm: 1.2,
        rating: 4.9,
        operatingHours: 'Open 24 Hours (Demo)',
        phone: '(512) 555-0101 (Demo)',
        services: [
          'Emergency Triage',
          'Cardiology Clinic',
          'Digital Imaging',
          'Outpatient Pharmacy',
        ],
        specialties: ['Cardiology', 'General Practice', 'Neurology'],
        doctorIds: ['doc-001', 'doc-002'],
        amenities: ['Wheelchair Accessible', 'On-site Parking', 'Wi-Fi'],
      ),
      const HealthcareFacility(
        id: 'fac-002',
        name: 'Greenleaf Family Clinic',
        category: FacilityCategory.clinic,
        description:
            'Neighborhood primary care and family wellness center offering preventive screenings and pediatric care.',
        address: '1250 Lamar Blvd, Suite 110, Austin, TX',
        city: 'Austin, TX',
        distanceKm: 2.4,
        rating: 4.8,
        operatingHours: 'Mon–Sat • 8:00 AM – 7:00 PM (Demo)',
        phone: '(512) 555-0148 (Demo)',
        services: [
          'Annual Wellness Visits',
          'Immunizations',
          'Chronic Care Checkups',
        ],
        specialties: ['General Practice', 'Pediatrics', 'Dermatology'],
        doctorIds: ['doc-002', 'doc-003'],
        amenities: ['Short Wait', 'Telehealth Rooms', 'Free Parking'],
      ),
      const HealthcareFacility(
        id: 'fac-003',
        name: 'Nova Diagnostics',
        category: FacilityCategory.diagnosticCenter,
        description:
            'Modern simulated laboratory and diagnostic imaging lab with digital lipid panels, ECGs, and MRI suites.',
        address: '780 Congress Ave, Floor 4, Austin, TX',
        city: 'Austin, TX',
        distanceKm: 3.1,
        rating: 4.7,
        operatingHours: 'Mon–Fri • 6:30 AM – 5:00 PM (Demo)',
        phone: '(512) 555-0192 (Demo)',
        services: [
          'Comprehensive Blood Panels',
          'Lipid & Glucose Screenings',
          'ECG & Echocardiography',
        ],
        specialties: ['Cardiology', 'General Practice'],
        doctorIds: ['doc-001'],
        amenities: ['Same-Day Digital Reports', 'Fasting Lounge'],
      ),
      const HealthcareFacility(
        id: 'fac-004',
        name: 'ClearSmile Dental Studio',
        category: FacilityCategory.dentalClinic,
        description:
            'Gentle simulated preventive dentistry, digital imaging, and hygiene clinic.',
        address: '920 South Congress Ave, Austin, TX',
        city: 'Austin, TX',
        distanceKm: 1.9,
        rating: 4.8,
        operatingHours: 'Mon–Fri • 8:30 AM – 6:00 PM (Demo)',
        phone: '(512) 555-0164 (Demo)',
        services: ['Dental Checkup', 'Hygiene Cleaning', 'Digital X-Ray'],
        specialties: ['Dentistry'],
        doctorIds: ['doc-002'],
        amenities: ['Evening Hours', 'Comfort Seating'],
      ),
      const HealthcareFacility(
        id: 'fac-005',
        name: 'ActiveMotion Physiotherapy',
        category: FacilityCategory.physiotherapy,
        description:
            'Guided physical therapy and mobility recovery center with simulated sports rehabilitation programs.',
        address: '1500 Burnet Rd, Suite 210, Austin, TX',
        city: 'Austin, TX',
        distanceKm: 2.8,
        rating: 4.9,
        operatingHours: 'Mon–Sat • 7:30 AM – 7:00 PM (Demo)',
        phone: '(512) 555-0177 (Demo)',
        services: ['Joint Rehabilitation', 'Posture Therapy', 'Sports Recovery'],
        specialties: ['Physiotherapy', 'Orthopedics'],
        doctorIds: ['doc-001'],
        amenities: ['Rehab Gym', 'Accessible Parking'],
      ),
    ];

    final healthReadings = <HealthReading>[
      HealthReading(
        id: 'hr-001',
        patientId: patient.id,
        metricType: HealthMetricType.heartRate,
        value: 72,
        unit: 'bpm',
        measurementContext: 'Resting',
        measuredAt: now.subtract(const Duration(hours: 2)),
      ),
      HealthReading(
        id: 'hr-002',
        patientId: patient.id,
        metricType: HealthMetricType.bloodPressure,
        value: 118,
        secondaryValue: 76,
        unit: 'mmHg',
        measurementContext: 'Morning cuff',
        measuredAt: now.subtract(const Duration(hours: 5)),
      ),
      HealthReading(
        id: 'hr-003',
        patientId: patient.id,
        metricType: HealthMetricType.weight,
        value: 68.4,
        unit: 'kg',
        measuredAt: now.subtract(const Duration(days: 1)),
      ),
      HealthReading(
        id: 'hr-004',
        patientId: patient.id,
        metricType: HealthMetricType.glucose,
        value: 92,
        unit: 'mg/dL',
        measurementContext: 'Fasting',
        measuredAt: now.subtract(const Duration(hours: 10)),
      ),
      HealthReading(
        id: 'hr-005',
        patientId: patient.id,
        metricType: HealthMetricType.bloodOxygen,
        value: 98,
        unit: '%',
        measuredAt: now.subtract(const Duration(days: 2)),
      ),
      HealthReading(
        id: 'hr-006',
        patientId: patient.id,
        metricType: HealthMetricType.temperature,
        value: 36.6,
        unit: '°C',
        measuredAt: now.subtract(const Duration(days: 1)),
      ),
      HealthReading(
        id: 'hr-007',
        patientId: patient.id,
        metricType: HealthMetricType.heartRate,
        value: 75,
        unit: 'bpm',
        measurementContext: 'Morning',
        measuredAt: now.subtract(const Duration(days: 3)),
      ),
      HealthReading(
        id: 'hr-008',
        patientId: patient.id,
        metricType: HealthMetricType.heartRate,
        value: 70,
        unit: 'bpm',
        measurementContext: 'Evening',
        measuredAt: now.subtract(const Duration(days: 6)),
      ),
      HealthReading(
        id: 'hr-009',
        patientId: patient.id,
        metricType: HealthMetricType.heartRate,
        value: 74,
        unit: 'bpm',
        measuredAt: now.subtract(const Duration(days: 18)),
      ),
      HealthReading(
        id: 'hr-010',
        patientId: patient.id,
        metricType: HealthMetricType.bloodPressure,
        value: 122,
        secondaryValue: 78,
        unit: 'mmHg',
        measurementContext: 'Morning cuff',
        measuredAt: now.subtract(const Duration(days: 5)),
      ),
      HealthReading(
        id: 'hr-011',
        patientId: patient.id,
        metricType: HealthMetricType.bloodPressure,
        value: 120,
        secondaryValue: 77,
        unit: 'mmHg',
        measuredAt: now.subtract(const Duration(days: 14)),
      ),
    ];

    final articles = <HealthArticle>[
      HealthArticle(
        id: 'art-001',
        category: 'Heart Health',
        title: 'Everyday Habits That Support Healthy Blood Pressure',
        summary:
            'Simple daily steps—like balanced sodium intake, brisk walking, and consistent sleep—help support steady cardiovascular wellness.',
        content:
            'Maintaining healthy blood pressure starts with small, repeatable daily routines rather than dramatic changes. Regular moderate movement such as 25 to 30 minutes of brisk walking most days strengthens vascular flexibility.\n\nPair physical activity with potassium-rich whole foods like leafy greens, beans, berries, and plain yogurt. Checking your cuff reading at the same time each morning helps you spot meaningful patterns to discuss during scheduled clinician visits.\n\nEducational Note: This article is for general wellness education only and does not substitute for medical advice or treatment.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 4,
        publishedAt: now.subtract(const Duration(days: 2)),
        isFeatured: true,
      ),
      HealthArticle(
        id: 'art-002',
        category: 'Sleep',
        title: 'Building a Restful Evening Wind-Down Routine',
        summary:
            'Learn how dim lighting, consistent wake times, and screen breaks improve deep sleep quality.',
        content:
            'Quality sleep restores energy, focus, and immune resilience. Setting a consistent wake window—even on weekends—anchors your circadian rhythm.\n\nAbout 45 minutes before bed, dim bright overhead lights and switch phones to Do Not Disturb. Gentle stretching or reading helps cue your body for rest.\n\nEducational Note: This summary is for educational wellness reflection only.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 3,
        publishedAt: now.subtract(const Duration(days: 5)),
      ),
      HealthArticle(
        id: 'art-003',
        category: 'Nutrition',
        title: 'Smart Hydration Tips Beyond Eight Glasses a Day',
        summary:
            'Why fluids, water-rich produce, and electrolytes work together across changing weather and workouts.',
        content:
            'Hydration needs vary with temperature, activity, and diet. Instead of forcing large amounts at once, keep water nearby and include hydrating foods such as cucumber, oranges, and soups.\n\nListening to mild thirst cues and checking pale-straw urine color are practical everyday ways to stay balanced.\n\nEducational Note: General educational guide; not individualized dietary prescription.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 3,
        publishedAt: now.subtract(const Duration(days: 9)),
      ),
      HealthArticle(
        id: 'art-004',
        category: 'Fitness',
        title: 'Gentle Mobility Habits for Busy Desk Schedules',
        summary:
            'Five-minute posture resets every hour help ease neck stiffness, shoulder tension, and midday fatigue.',
        content:
            'Long stretches at a computer tighten chest and hip flexor muscles. Standing once an hour for a brief walk and gentle thoracic rotations improves circulation and energy.\n\nKeep movements comfortable and gradual—consistency beats intensity.\n\nEducational Note: For general mobility education only; consult a clinician before starting new routines if recovering from injury.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 4,
        publishedAt: now.subtract(const Duration(days: 12)),
      ),
      HealthArticle(
        id: 'art-005',
        category: 'Mental Well-being',
        title: 'Box Breathing & Two-Minute Stress Reset Techniques',
        summary:
            'Structured slow breathing signals calm to your nervous system during demanding afternoons.',
        content:
            'When schedules feel overwhelming, slow paced breathing can settle a racing mind. Try inhaling comfortably for four seconds, pausing gently, and exhaling smoothly for six seconds.\n\nPairing breath pauses with short outdoor daylight breaks reinforces mental clarity throughout the day.\n\nEducational Note: Informational relaxation guide; not a substitute for behavioral healthcare.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 3,
        publishedAt: now.subtract(const Duration(days: 16)),
      ),
      HealthArticle(
        id: 'art-006',
        category: 'Preventive Care',
        title: 'Preparing Questions Before Your Annual Checkup',
        summary:
            'Organize medications, home vitals, and top priorities in advance to get more out of every clinic visit.',
        content:
            'Bringing a concise summary of recent blood pressure readings, active prescriptions, and two or three key questions helps your doctor focus directly on what matters most to you.\n\nUse your Healora Records and Health Overview screens to keep notes organized year-round.\n\nEducational Note: Educational visit-preparation guide.',
        authorName: 'Healora Wellness Editorial (Demo)',
        readingTimeMinutes: 5,
        publishedAt: now.subtract(const Duration(days: 20)),
      ),
    ];

    return MockDataStore(
      demoPatient: patient,
      doctors: doctors,
      appointments: appointments,
      records: records,
      prescriptions: prescriptions,
      medicationSchedules: medicationSchedules,
      notifications: notifications,
      invoices: invoices,
      faqs: faqs,
      supportTickets: <SupportTicket>[],
      messagesByAppointment: messagesByAppointment,
      facilities: facilities,
      healthReadings: healthReadings,
      articles: articles,
      recentSearches: ['Cardiology', 'Dr. Elena Vance', 'Healora Medical Centre'],
    );
  }
}
