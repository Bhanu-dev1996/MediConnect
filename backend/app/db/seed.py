from datetime import datetime, timedelta, timezone

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import hash_password
from app.db.models import (
    AppointmentRecord,
    ArticleCategoryRecord,
    ArticleRecord,
    ConsultationMessageRecord,
    DoctorRecord,
    DoctorSpecialty,
    FacilityDoctor,
    FacilityRecord,
    FacilitySpecialty,
    FamilyMemberRecord,
    HealthReadingRecord,
    MedicalRecordAttachmentRecord,
    MedicalRecordEntry,
    MedicationScheduleRecord,
    NotificationRecord,
    PatientStorageQuotaRecord,
    PaymentInvoiceRecord,
    PrescriptionRecord,
    Profile,
    RecordCategoryRecord,
    SpecialtyRecord,
    UserPreference,
)
from app.db.phase3_seed import seed_phase3_data

DEMO_USER_ID = "00000000-0000-4000-8000-000000000001"
DEMO_USER_EMAIL = "alex.morgan@mediconnect.demo"


async def seed_demo_data(session: AsyncSession) -> None:
    now = datetime.now(timezone.utc)
    specialties = [
        ("spec-01", "General Practice", "Primary care & preventive wellness visits", "stethoscope", True, False, 1),
        ("spec-02", "Cardiology", "Heart & cardiovascular health specialists", "heartPulse", True, False, 2),
        ("spec-03", "Dermatology", "Skin, hair & dermatologic care", "sparkles", True, False, 3),
        ("spec-04", "Neurology", "Brain, nerve & migraine care", "brain", True, False, 4),
        ("spec-05", "Orthopedics", "Bone, joint & sports mobility care", "bone", False, False, 5),
        ("spec-06", "Dentistry", "Preventive oral & dental care", "smile", False, False, 6),
        ("spec-07", "Ophthalmology", "Eye & vision health examinations", "eye", False, False, 7),
        ("spec-08", "Pediatrics", "Discovery directory (no child accounts in Phase 2)", "baby", False, True, 8),
        ("spec-09", "ENT", "Ear, nose & throat evaluations", "ear", False, False, 9),
        ("spec-10", "Gynecology", "Women's preventive & reproductive health", "heartHandshake", False, False, 10),
        ("spec-11", "Psychiatry", "Mental health & behavioral consultations", "messageCircleHeart", True, False, 11),
        ("spec-12", "Pulmonology", "Respiratory & lung care", "wind", False, False, 12),
        ("spec-13", "Gastroenterology", "Digestive wellness & gut health", "activity", False, False, 13),
        ("spec-14", "Urology", "Urinary & kidney wellness specialists", "droplets", False, False, 14),
        ("spec-15", "Physiotherapy", "Guided rehabilitation & movement therapy", "dumbbell", False, False, 15),
    ]
    existing_spec_ids = set((await session.scalars(select(SpecialtyRecord.id))).all())
    for sid, name, desc, icon_name, is_pop, is_disc, order in specialties:
        if sid not in existing_spec_ids:
            session.add(
                SpecialtyRecord(
                    id=sid,
                    name=name,
                    description=desc,
                    icon_name=icon_name,
                    is_popular=is_pop,
                    is_discovery_only=is_disc,
                    sort_order=order,
                )
            )
    await session.flush()

    slot1 = (now + timedelta(days=1)).replace(hour=10, minute=0, second=0, microsecond=0).isoformat()
    slot2 = (now + timedelta(days=2)).replace(hour=14, minute=30, second=0, microsecond=0).isoformat()

    doctors = [
        DoctorRecord(
            id="doc-001",
            full_name="Dr. Elena Vance",
            specialty="Cardiology",
            clinic_name="Austin Heart & Vascular Center",
            clinic_address="410 Medical Pkwy, Suite 300, Austin, TX",
            experience_years=14,
            rating=4.9,
            review_count=128,
            consultation_fee=140.0,
            supports_telehealth=True,
            bio="Board-certified cardiologist focused on preventive heart health and lipid management (demo profile).",
            credentials=["MD", "FACC"],
            languages=["English", "Spanish"],
            available_slots=[slot1, slot2],
        ),
        DoctorRecord(
            id="doc-002",
            full_name="Dr. Marcus Chen",
            specialty="General Practice",
            clinic_name="Oakwood Primary Care Clinic",
            clinic_address="1250 Lamar Blvd, Austin, TX",
            experience_years=11,
            rating=4.8,
            review_count=215,
            consultation_fee=85.0,
            supports_telehealth=True,
            bio="Primary care physician providing annual wellness exams and chronic condition guidance (demo profile).",
            credentials=["MD", "ABFM"],
            languages=["English", "Mandarin"],
            available_slots=[slot1, slot2],
        ),
        DoctorRecord(
            id="doc-003",
            full_name="Dr. Priya Nair",
            specialty="Dermatology",
            clinic_name="ClearSkin Medical Associates",
            clinic_address="640 Congress Ave, Austin, TX",
            experience_years=9,
            rating=4.9,
            review_count=94,
            consultation_fee=125.0,
            supports_telehealth=True,
            bio="Clinical dermatologist specializing in eczema, acne management, and skin screenings (demo profile).",
            credentials=["MD", "FAAD"],
            languages=["English", "Hindi"],
            available_slots=[slot2],
        ),
        DoctorRecord(
            id="doc-004",
            full_name="Dr. Samuel Okafor",
            specialty="Orthopedics",
            clinic_name="Summit Sports & Spine Clinic",
            clinic_address="900 Burnet Rd, Austin, TX",
            experience_years=16,
            rating=4.7,
            review_count=162,
            consultation_fee=155.0,
            supports_telehealth=False,
            bio="Orthopedic specialist in sports injuries, joint recovery, and conservative spine care (demo profile).",
            credentials=["MD", "FAAOS"],
            languages=["English"],
            available_slots=[slot1],
        ),
        DoctorRecord(
            id="doc-005",
            full_name="Dr. Hannah Brooks",
            specialty="Psychiatry",
            clinic_name="Harbor Behavioral Health",
            clinic_address="330 Barton Springs Rd, Austin, TX",
            experience_years=10,
            rating=4.9,
            review_count=88,
            consultation_fee=135.0,
            supports_telehealth=True,
            bio="Behavioral health clinician helping patients navigate sleep, stress, and mood wellness (demo profile).",
            credentials=["MD", "MPH"],
            languages=["English"],
            available_slots=[slot1, slot2],
        ),
        DoctorRecord(
            id="doc-006",
            full_name="Dr. Mateo Alvarez",
            specialty="Pediatrics",
            clinic_name="BrightStart Family Pediatrics",
            clinic_address="1500 S Congress Ave, Austin, TX",
            experience_years=12,
            rating=4.8,
            review_count=145,
            consultation_fee=95.0,
            supports_telehealth=True,
            bio="Pediatric discovery profile for family care exploration (demo profile).",
            credentials=["MD", "FAAP"],
            languages=["English", "Spanish"],
            available_slots=[slot2],
        ),
    ]
    existing_doc_ids = set((await session.scalars(select(DoctorRecord.id))).all())
    for doc in doctors:
        if doc.id not in existing_doc_ids:
            session.add(doc)
    await session.flush()

    spec_by_name = {name: sid for sid, name, *_ in specialties}
    existing_doc_specs = set(
        (await session.execute(select(DoctorSpecialty.doctor_id, DoctorSpecialty.specialty_id))).all()
    )
    for doc in doctors:
        sid = spec_by_name.get(doc.specialty)
        if sid and (doc.id, sid) not in existing_doc_specs:
            session.add(DoctorSpecialty(doctor_id=doc.id, specialty_id=sid))

    facilities = [
        FacilityRecord(
            id="fac-001",
            name="Healora Medical Centre",
            category="hospital",
            description="Full-service simulated multispecialty hospital with cardiology, diagnostics, and same-day telehealth triage.",
            address="410 Medical Pkwy, Suite 300, Austin, TX",
            city="Austin, TX",
            distance_km=1.2,
            rating=4.9,
            operating_hours="Open 24 Hours (Demo)",
            phone="(512) 555-0101 (Demo)",
            services=["Emergency Triage", "Cardiology Clinic", "Digital Imaging", "Outpatient Pharmacy"],
            specialties=["Cardiology", "General Practice", "Neurology"],
            amenities=["Wheelchair Accessible", "On-site Parking", "Wi-Fi"],
        ),
        FacilityRecord(
            id="fac-002",
            name="Greenleaf Family Clinic",
            category="clinic",
            description="Neighborhood primary care and family wellness center offering preventive screenings and pediatric care.",
            address="1250 Lamar Blvd, Suite 110, Austin, TX",
            city="Austin, TX",
            distance_km=2.4,
            rating=4.8,
            operating_hours="Mon-Sat 8:00 AM - 7:00 PM (Demo)",
            phone="(512) 555-0148 (Demo)",
            services=["Annual Wellness Visits", "Immunizations", "Chronic Care Checkups"],
            specialties=["General Practice", "Pediatrics", "Dermatology"],
            amenities=["Short Wait", "Telehealth Rooms", "Free Parking"],
        ),
        FacilityRecord(
            id="fac-003",
            name="Nova Diagnostics",
            category="diagnostic_center",
            description="Modern simulated laboratory and diagnostic imaging lab with digital lipid panels, ECGs, and MRI suites.",
            address="780 Congress Ave, Floor 4, Austin, TX",
            city="Austin, TX",
            distance_km=3.1,
            rating=4.7,
            operating_hours="Mon-Fri 6:30 AM - 5:00 PM (Demo)",
            phone="(512) 555-0192 (Demo)",
            services=["Comprehensive Blood Panels", "Lipid & Glucose Screenings", "ECG & Echocardiography"],
            specialties=["Cardiology", "General Practice"],
            amenities=["Same-Day Digital Reports", "Fasting Lounge"],
        ),
        FacilityRecord(
            id="fac-004",
            name="ClearSmile Dental Studio",
            category="dental_clinic",
            description="Gentle simulated preventive dentistry, digital imaging, and hygiene clinic.",
            address="920 South Congress Ave, Austin, TX",
            city="Austin, TX",
            distance_km=1.9,
            rating=4.8,
            operating_hours="Mon-Fri 8:30 AM - 6:00 PM (Demo)",
            phone="(512) 555-0164 (Demo)",
            services=["Dental Checkup", "Hygiene Cleaning", "Digital X-Ray"],
            specialties=["Dentistry"],
            amenities=["Evening Hours", "Comfort Seating"],
        ),
        FacilityRecord(
            id="fac-005",
            name="ActiveMotion Physiotherapy",
            category="physiotherapy",
            description="Guided physical therapy and mobility recovery center with simulated sports rehabilitation programs.",
            address="1500 Burnet Rd, Suite 210, Austin, TX",
            city="Austin, TX",
            distance_km=2.8,
            rating=4.9,
            operating_hours="Mon-Sat 7:30 AM - 7:00 PM (Demo)",
            phone="(512) 555-0177 (Demo)",
            services=["Joint Rehabilitation", "Posture Therapy", "Sports Recovery"],
            specialties=["Physiotherapy", "Orthopedics"],
            amenities=["Rehab Gym", "Accessible Parking"],
        ),
    ]
    fac_doc_map = {
        "fac-001": ["doc-001", "doc-002"],
        "fac-002": ["doc-002", "doc-003"],
        "fac-003": ["doc-001"],
        "fac-004": ["doc-002"],
        "fac-005": ["doc-001", "doc-004"],
    }
    existing_fac_ids = set((await session.scalars(select(FacilityRecord.id))).all())
    for fac in facilities:
        if fac.id not in existing_fac_ids:
            session.add(fac)
    await session.flush()

    existing_fac_docs = set(
        (await session.execute(select(FacilityDoctor.facility_id, FacilityDoctor.doctor_id))).all()
    )
    existing_fac_specs = set(
        (await session.execute(select(FacilitySpecialty.facility_id, FacilitySpecialty.specialty_id))).all()
    )
    for fac in facilities:
        for did in fac_doc_map[fac.id]:
            if (fac.id, did) not in existing_fac_docs:
                session.add(FacilityDoctor(facility_id=fac.id, doctor_id=did))
        for sp in fac.specialties:
            sid = spec_by_name.get(sp)
            if sid and (fac.id, sid) not in existing_fac_specs:
                session.add(FacilitySpecialty(facility_id=fac.id, specialty_id=sid))

    categories = [
        ("cat-01", "Heart Health", "heart-health"),
        ("cat-02", "Sleep", "sleep"),
        ("cat-03", "Healthy Habits", "healthy-habits"),
        ("cat-04", "Fitness", "fitness"),
        ("cat-05", "Mental Well-being", "mental-well-being"),
        ("cat-06", "Preventive Care", "preventive-care"),
        ("cat-07", "Nutrition", "nutrition"),
        ("cat-08", "General Wellness", "general-wellness"),
    ]
    existing_cat_ids = set((await session.scalars(select(ArticleCategoryRecord.id))).all())
    for cid, name, slug in categories:
        if cid not in existing_cat_ids:
            session.add(ArticleCategoryRecord(id=cid, name=name, slug=slug))
    await session.flush()

    articles = [
        ArticleRecord(
            id="art-001",
            category_id="cat-01",
            title="Everyday Habits That Support Healthy Blood Pressure",
            slug="everyday-habits-healthy-blood-pressure",
            summary="Simple daily habits like balanced sodium intake, brisk walking, and consistent sleep support cardiovascular wellness.",
            content=(
                "Maintaining steady blood pressure begins with consistent everyday choices.\n\n"
                "Regular moderate movement—such as 30 minutes of walking most days—helps support vascular flexibility.\n\n"
                "Disclaimer: This educational wellness guide is for informational purposes only and is not medical advice."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=4,
            is_featured=True,
            published_at=now - timedelta(days=2),
        ),
        ArticleRecord(
            id="art-002",
            category_id="cat-02",
            title="Building a Restful Evening Wind-Down Routine",
            slug="restful-evening-wind-down-routine",
            summary="Practical environmental and screen-free cues that help signal your body it is time to rest.",
            content=(
                "Consistent sleep and wake windows keep circadian rhythms predictable.\n\n"
                "Dimming lights 45 minutes before bed and keeping bedrooms cool help support restorative sleep."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=3,
            is_featured=False,
            published_at=now - timedelta(days=5),
        ),
        ArticleRecord(
            id="art-003",
            category_id="cat-03",
            title="Smart Hydration Tips Beyond Eight Glasses a Day",
            slug="smart-hydration-tips",
            summary="How activity, climate, and water-rich foods contribute to daily hydration balance.",
            content=(
                "Daily hydration needs vary with activity and climate.\n\n"
                "Fruits, vegetables, and pacing water intake across the day support steady hydration."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=3,
            is_featured=False,
            published_at=now - timedelta(days=8),
        ),
        ArticleRecord(
            id="art-004",
            category_id="cat-04",
            title="Gentle Mobility Habits for Busy Desk Schedules",
            slug="gentle-mobility-desk-schedules",
            summary="Five-minute hourly posture resets to reduce neck, shoulder, and lower-back stiffness.",
            content=(
                "Long stretches at a desk tighten hip flexors and round upper shoulders.\n\n"
                "Short hourly movement breaks improve energy and joint comfort."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=4,
            is_featured=False,
            published_at=now - timedelta(days=11),
        ),
        ArticleRecord(
            id="art-005",
            category_id="cat-05",
            title="Box Breathing & Two-Minute Stress Reset Techniques",
            slug="box-breathing-stress-reset",
            summary="Structured paced-breathing exercises to calm sympathetic nervous system arousal between tasks.",
            content=(
                "Slow nasal exhalations activate parasympathetic recovery.\n\n"
                "Try four-second inhale, hold, exhale, and rest cycles for two minutes."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=3,
            is_featured=False,
            published_at=now - timedelta(days=14),
        ),
        ArticleRecord(
            id="art-006",
            category_id="cat-06",
            title="Preparing Questions Before Your Annual Checkup",
            slug="preparing-questions-annual-checkup",
            summary="Organize medications, home vitals, and top priorities in advance to get more out of every clinic visit.",
            content=(
                "Writing down your top three health questions and logging sample home vitals makes preventive visits more productive.\n\n"
                "Educational content only; always consult a licensed clinician for care."
            ),
            author_name="Healora Wellness Editorial (Demo)",
            reading_time_minutes=5,
            is_featured=False,
            published_at=now - timedelta(days=18),
        ),
    ]
    existing_art_ids = set((await session.scalars(select(ArticleRecord.id))).all())
    for art in articles:
        if art.id not in existing_art_ids:
            session.add(art)

    existing_demo = await session.get(Profile, DEMO_USER_ID)
    if existing_demo is None:
        now = datetime.now(timezone.utc)
        demo_user = Profile(
            id=DEMO_USER_ID,
            full_name="Alex Morgan",
            email=DEMO_USER_EMAIL,
            password_hash=hash_password("DemoPass123!"),
            phone="+1 512 555 0142",
            date_of_birth="1992-05-14",
            gender="Prefer not to say",
            blood_group="O+",
            allergies=["Penicillin"],
            is_email_verified=True,
            is_profile_completed=True,
        )
        session.add(demo_user)
        await session.flush()
        session.add(UserPreference(user_id=DEMO_USER_ID))
        session.add(
            FamilyMemberRecord(
                user_id=DEMO_USER_ID,
                full_name="Jordan Morgan",
                relationship="Spouse",
                blood_group="A+",
                age=32,
            )
        )
        session.add_all(
            [
                NotificationRecord(
                    user_id=DEMO_USER_ID,
                    title="Upcoming Video Consultation",
                    message="Video visit with Dr. Elena Vance (Cardiology) is confirmed.",
                    category="appointment",
                    is_read=False,
                    action_route="/appointments",
                    created_at=now - timedelta(hours=1),
                ),
                NotificationRecord(
                    user_id=DEMO_USER_ID,
                    title="Evening Medication Reminder",
                    message="Atorvastatin 10 mg scheduled for 8:30 PM today.",
                    category="medication",
                    is_read=False,
                    action_route="/medications",
                    created_at=now - timedelta(hours=3),
                ),
                NotificationRecord(
                    user_id=DEMO_USER_ID,
                    title="Lab Report Available",
                    message="Comprehensive Lipid & Metabolic Panel has been added to Records.",
                    category="medical_record",
                    is_read=True,
                    read_at=now - timedelta(days=1),
                    action_route="/records",
                    created_at=now - timedelta(days=1, hours=2),
                ),
                NotificationRecord(
                    user_id=DEMO_USER_ID,
                    title="Consultation Summary Ready",
                    message="Post-visit summary from Dr. Marcus Chen is available.",
                    category="consultation",
                    is_read=True,
                    read_at=now - timedelta(days=5),
                    action_route="/appointments",
                    created_at=now - timedelta(days=6),
                ),
            ]
        )
        session.add_all(
            [
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="heart_rate",
                    unit="bpm",
                    value=72,
                    measurement_context="Resting",
                    measured_at=now - timedelta(hours=4),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="heart_rate",
                    unit="bpm",
                    value=75,
                    measurement_context="Morning",
                    measured_at=now - timedelta(days=3),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="blood_pressure",
                    unit="mmHg",
                    value=118,
                    secondary_value=76,
                    measurement_context="Resting",
                    measured_at=now - timedelta(hours=5),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="blood_pressure",
                    unit="mmHg",
                    value=122,
                    secondary_value=79,
                    measurement_context="Evening",
                    measured_at=now - timedelta(days=4),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="weight",
                    unit="kg",
                    value=70.4,
                    measurement_context="Morning",
                    measured_at=now - timedelta(days=1),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="blood_oxygen",
                    unit="%",
                    value=98,
                    measurement_context="Resting",
                    measured_at=now - timedelta(hours=6),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="temperature",
                    unit="°C",
                    value=36.7,
                    measurement_context="Morning",
                    measured_at=now - timedelta(days=1),
                ),
                HealthReadingRecord(
                    user_id=DEMO_USER_ID,
                    metric_type="glucose",
                    unit="mg/dL",
                    value=94,
                    measurement_context="Fasting",
                    measured_at=now - timedelta(hours=8),
                ),
            ]
        )

    existing_appt = await session.scalar(
        select(AppointmentRecord.id).where(AppointmentRecord.user_id == DEMO_USER_ID)
    )
    if existing_appt is None:
        appt1_id = "appt-001"
        appt2_id = "appt-002"
        session.add_all(
            [
                AppointmentRecord(
                    id=appt1_id,
                    user_id=DEMO_USER_ID,
                    doctor_id="doc-001",
                    doctor_name="Dr. Elena Vance",
                    doctor_specialty="Cardiology",
                    scheduled_at=now + timedelta(hours=3),
                    visit_type="video",
                    status="confirmed",
                    reason="Routine blood pressure & ECG follow-up",
                    fee_amount=120.0,
                ),
                AppointmentRecord(
                    id=appt2_id,
                    user_id=DEMO_USER_ID,
                    doctor_id="doc-003",
                    doctor_name="Dr. Amara Okafor",
                    doctor_specialty="Dermatology",
                    scheduled_at=now - timedelta(days=9),
                    visit_type="in_person",
                    status="completed",
                    reason="Annual skin check and dry patch assessment",
                    fee_amount=95.0,
                ),
            ]
        )
        session.add_all(
            [
                ConsultationMessageRecord(
                    id="msg-001",
                    appointment_id=appt1_id,
                    user_id=DEMO_USER_ID,
                    sender="system",
                    sender_name="Healora",
                    content="Simulated telehealth room ready for Dr. Elena Vance.",
                    sent_at=now - timedelta(minutes=2),
                ),
                PaymentInvoiceRecord(
                    id="inv-001",
                    user_id=DEMO_USER_ID,
                    appointment_id=appt1_id,
                    title="Cardiology (Video Consultation)",
                    doctor_name="Dr. Elena Vance",
                    amount=120.0,
                    method="card",
                    status="paid",
                    method_detail="Demo Card •••• 4242",
                    issued_at=now - timedelta(days=1),
                ),
            ]
        )

    existing_med = await session.scalar(
        select(MedicationScheduleRecord.id).where(
            MedicationScheduleRecord.user_id == DEMO_USER_ID
        )
    )
    if existing_med is None:
        session.add_all(
            [
                MedicationScheduleRecord(
                    id="med-001",
                    user_id=DEMO_USER_ID,
                    medication_name="Lisinopril",
                    dosage="10 mg tablet",
                    time_slot="morning",
                    scheduled_time_label="08:00 AM",
                    reminder_enabled=True,
                    taken_today=True,
                ),
                MedicationScheduleRecord(
                    id="med-002",
                    user_id=DEMO_USER_ID,
                    medication_name="Vitamin D3",
                    dosage="2000 IU softgel",
                    time_slot="afternoon",
                    scheduled_time_label="01:00 PM",
                    reminder_enabled=True,
                    taken_today=False,
                ),
                MedicationScheduleRecord(
                    id="med-003",
                    user_id=DEMO_USER_ID,
                    medication_name="Atorvastatin",
                    dosage="20 mg tablet",
                    time_slot="bedtime",
                    scheduled_time_label="09:30 PM",
                    reminder_enabled=False,
                    taken_today=False,
                ),
            ]
        )

    existing_rec = await session.scalar(
        select(MedicalRecordEntry.id).where(MedicalRecordEntry.user_id == DEMO_USER_ID)
    )
    if existing_rec is None:
        session.add_all(
            [
                MedicalRecordEntry(
                    id="rec-001",
                    user_id=DEMO_USER_ID,
                    title="Comprehensive Lipid & Metabolic Panel",
                    category="lab_result",
                    provider_name="Dr. Elena Vance",
                    facility_name="Healora Heart & Vascular Clinic",
                    recorded_date=now - timedelta(days=5),
                    summary="LDL slightly elevated; fasting glucose and HbA1c within healthy range.",
                    findings=[
                        {
                            "label": "Total Cholesterol",
                            "value": "194",
                            "unit": "mg/dL",
                            "reference_range": "< 200",
                            "is_abnormal": False,
                        },
                        {
                            "label": "LDL Cholesterol",
                            "value": "118",
                            "unit": "mg/dL",
                            "reference_range": "< 100",
                            "is_abnormal": True,
                        },
                        {
                            "label": "Fasting Glucose",
                            "value": "94",
                            "unit": "mg/dL",
                            "reference_range": "70 - 99",
                            "is_abnormal": False,
                        },
                    ],
                    attachment_label="lipid_panel_demo.pdf",
                ),
                MedicalRecordEntry(
                    id="rec-002",
                    user_id=DEMO_USER_ID,
                    title="Right Knee X-Ray (2 Views)",
                    category="imaging",
                    provider_name="Dr. Mateo Alvarez",
                    facility_name="Healora Orthopedics & Sports Med",
                    recorded_date=now - timedelta(days=18),
                    summary="Normal joint alignment without acute fracture or effusion.",
                    findings=[],
                    attachment_label="knee_xray_demo.pdf",
                ),
            ]
        )

    # Seed Phase 6 canonical categories & attachment/quota rows
    p6_categories = [
        ("cat-rx", "prescription", "Prescriptions", "Medications & dosage orders", "pill", 1),
        ("cat-lab", "lab_result", "Lab Reports", "Blood tests & clinical panels", "flaskConical", 2),
        ("cat-img", "imaging", "Radiology", "X-rays, MRI, CT & ultrasound", "scanLine", 3),
        ("cat-dis", "discharge_summary", "Discharge Summaries", "Hospital discharge & inpatient reports", "fileText", 4),
        ("cat-vis", "visit_summary", "Consultation Notes", "Doctor consultation & visit summaries", "stethoscope", 5),
        ("cat-vac", "vaccination", "Vaccinations", "Immunization & vaccine certificates", "syringe", 6),
        ("cat-chk", "health_checkup", "Health Checkups", "Annual wellness & preventive exams", "heartPulse", 7),
        ("cat-crt", "medical_certificate", "Medical Certificates", "Fitness, leave & clinical certificates", "fileCheck", 8),
        ("cat-oth", "other", "Other Documents", "Health insurance & other records", "folder", 9),
    ]
    existing_cat_slugs = set((await session.scalars(select(RecordCategoryRecord.slug))).all())
    for cid, slug, name, desc, icon_key, sort_order in p6_categories:
        if slug not in existing_cat_slugs:
            session.add(
                RecordCategoryRecord(
                    id=cid,
                    slug=slug,
                    name=name,
                    description=desc,
                    icon_key=icon_key,
                    sort_order=sort_order,
                    is_active=True,
                )
            )
    await session.flush()

    existing_att_rec_ids = set(
        (
            await session.scalars(
                select(MedicalRecordAttachmentRecord.record_id).where(
                    MedicalRecordAttachmentRecord.user_id == DEMO_USER_ID
                )
            )
        ).all()
    )
    demo_records = (
        await session.scalars(
            select(MedicalRecordEntry).where(MedicalRecordEntry.user_id == DEMO_USER_ID)
        )
    ).all()
    demo_bytes = 0
    for rec in demo_records:
        if rec.id not in existing_att_rec_ids:
            fname = (rec.attachment_label or f"{rec.id}.pdf").split(",")[0].strip()
            size_b = 3_200_000 if fname.lower().endswith(".pdf") else 1_600_000
            demo_bytes += size_b
            session.add(
                MedicalRecordAttachmentRecord(
                    id=f"att-{rec.id}-0",
                    record_id=rec.id,
                    user_id=DEMO_USER_ID,
                    storage_path=f"medical-records/users/{DEMO_USER_ID}/records/{rec.id}/{fname}",
                    original_filename=fname,
                    mime_type="application/pdf" if fname.lower().endswith(".pdf") else "image/jpeg",
                    file_size_bytes=size_b,
                    checksum_sha256="seed-demo",
                    sort_order=0,
                )
            )

    demo_quota = await session.get(PatientStorageQuotaRecord, DEMO_USER_ID)
    if demo_quota is None and demo_bytes > 0:
        session.add(
            PatientStorageQuotaRecord(
                user_id=DEMO_USER_ID,
                quota_bytes=250_000_000,
                active_bytes=demo_bytes,
            )
        )

    existing_rx = await session.scalar(
        select(PrescriptionRecord.id).where(PrescriptionRecord.user_id == DEMO_USER_ID)
    )
    if existing_rx is None:
        session.add_all(
            [
                PrescriptionRecord(
                    id="rx-001",
                    user_id=DEMO_USER_ID,
                    doctor_name="Dr. Elena Vance",
                    medication_name="Lisinopril",
                    dosage="10 mg",
                    frequency="Once daily in the morning",
                    instructions="Take with water; monitor home blood pressure.",
                    refills_remaining=2,
                    status="active",
                    issued_date=now - timedelta(days=14),
                    expiry_date=now + timedelta(days=160),
                ),
                PrescriptionRecord(
                    id="rx-002",
                    user_id=DEMO_USER_ID,
                    doctor_name="Dr. Marcus Chen",
                    medication_name="Cetirizine",
                    dosage="10 mg",
                    frequency="Once daily as needed",
                    instructions="Take in the evening for seasonal allergies.",
                    refills_remaining=1,
                    status="active",
                    issued_date=now - timedelta(days=30),
                    expiry_date=now + timedelta(days=90),
                ),
            ]
        )

    await seed_phase3_data(session)
    await session.commit()
