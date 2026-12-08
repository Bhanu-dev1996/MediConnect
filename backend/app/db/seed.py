from datetime import datetime, timedelta, timezone

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import hash_password
from app.db.models import (
    ArticleCategoryRecord,
    ArticleRecord,
    DoctorRecord,
    DoctorSpecialty,
    FacilityDoctor,
    FacilityRecord,
    FacilitySpecialty,
    FamilyMemberRecord,
    HealthReadingRecord,
    NotificationRecord,
    Profile,
    SpecialtyRecord,
    UserPreference,
)

DEMO_USER_ID = "00000000-0000-4000-8000-000000000001"
DEMO_USER_EMAIL = "alex.morgan@mediconnect.demo"


async def seed_demo_data(session: AsyncSession) -> None:
    existing_spec = await session.scalar(select(SpecialtyRecord).limit(1))
    if existing_spec is None:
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
        for sid, name, desc, icon_name, is_pop, is_disc, order in specialties:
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

        now = datetime.now(timezone.utc)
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
        for doc in doctors:
            session.add(doc)

        spec_by_name = {name: sid for sid, name, *_ in specialties}
        for doc in doctors:
            if doc.specialty in spec_by_name:
                session.add(
                    DoctorSpecialty(
                        doctor_id=doc.id,
                        specialty_id=spec_by_name[doc.specialty],
                    )
                )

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
        for fac in facilities:
            session.add(fac)
            for did in fac_doc_map[fac.id]:
                session.add(FacilityDoctor(facility_id=fac.id, doctor_id=did))
            for sp in fac.specialties:
                if sp in spec_by_name:
                    session.add(
                        FacilitySpecialty(
                            facility_id=fac.id,
                            specialty_id=spec_by_name[sp],
                        )
                    )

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
        for cid, name, slug in categories:
            session.add(ArticleCategoryRecord(id=cid, name=name, slug=slug))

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
        for art in articles:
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

    await session.commit()
