from datetime import datetime, timedelta, timezone
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import (
    EmergencyContactRecord,
    HealthProfileRecord,
    HelpArticleRecord,
    HelpCategoryRecord,
    HelpFaqRecord,
    PatientAddressRecord,
    PatientAllergyRecord,
    PatientConditionRecord,
    PatientFamilyHistoryRecord,
    PatientLifestyleRecord,
    PatientSurgeryRecord,
    PrivacyPreferenceHistoryRecord,
    SecurityActivityRecord,
    SupportTicketActivityRecord,
    SupportTicketMessageRecord,
    SupportTicketRecord,
)

DEMO_USER_ID = "00000000-0000-4000-8000-000000000001"


async def seed_phase3_data(session: AsyncSession) -> None:
    now = datetime.now(timezone.utc)

    # 1. Help Centre Categories
    categories = [
        HelpCategoryRecord(
            id="getting_started",
            slug="getting-started",
            title="Getting Started",
            subtitle="Creating an account, signing in, and navigating Healora",
            icon_name="rocket",
            sort_order=1,
            translations={
                "te": {"title": "ప్రారంభించడం", "subtitle": "ఖాతా సృష్టించడం, సైన్ ఇన్ చేయడం"},
                "hi": {"title": "शुरुआत करना", "subtitle": "खाता बनाना और साइन इन करना"},
            },
        ),
        HelpCategoryRecord(
            id="account_profile",
            slug="account-profile",
            title="Account & Profile",
            subtitle="Personal details, health profile, emergency contacts & addresses",
            icon_name="user",
            sort_order=2,
            translations={
                "te": {"title": "ఖాతా & ప్రొఫైల్", "subtitle": "వ్యక్తిగత వివరాలు మరియు ఆరోగ్య ప్రొఫైల్"},
                "hi": {"title": "खाता और प्रोफ़ाइल", "subtitle": "व्यक्तिगत विवरण और स्वास्थ्य प्रोफ़ाइल"},
            },
        ),
        HelpCategoryRecord(
            id="privacy_security",
            slug="privacy-security",
            title="Privacy & Security",
            subtitle="App lock, password, data exports & account controls",
            icon_name="shield",
            sort_order=3,
            translations={
                "te": {"title": "గోప్యత & భద్రత", "subtitle": "యాప్ లాక్, పాస్‌వర్డ్ & డేటా ఎగుమతులు"},
                "hi": {"title": "गोपनीयता और सुरक्षा", "subtitle": "ऐप लॉक, पासवर्ड और डेटा एक्सपोर्ट"},
            },
        ),
        HelpCategoryRecord(
            id="appointments_care",
            slug="appointments-care",
            title="Appointments & Consultations",
            subtitle="Booking visits, rescheduling, and telehealth readiness",
            icon_name="calendar",
            sort_order=4,
            translations={
                "te": {"title": "అపాయింట్‌మెంట్లు", "subtitle": "సందర్శనల బుకింగ్ మరియు రీషెడ్యూలింగ్"},
                "hi": {"title": "अपॉइंटमेंट और परामर्श", "subtitle": "विज़िट बुकिंग और रीशेड्यूलिंग"},
            },
        ),
    ]
    existing_cat_ids = set((await session.scalars(select(HelpCategoryRecord.id))).all())
    for cat in categories:
        if cat.id not in existing_cat_ids:
            session.add(cat)
    await session.flush()

    # 2. Help Articles
    articles = [
        HelpArticleRecord(
            id="guide-reset-password",
            slug="reset-or-change-password",
            category_id="privacy_security",
            topic_label="Privacy & Security",
            title="How to reset or update your password",
            summary="Update your Healora password anytime or request a secure reset link if you forgot it.",
            body="Open Settings -> Account & Security -> Change Password, verify your current password, and choose a strong password with at least 8 characters.",
            read_time="2 min read",
            updated_label="14 Dec 2026",
            is_popular=True,
            sort_order=1,
            content_json={
                "introParagraphs": [
                    "Keeping your password updated helps protect your health records and appointment details.",
                    "If you signed in with Google, email/password changes are managed through your Google Account settings.",
                ],
                "beforeYouBegin": [
                    "Have your current Healora password ready (or access to your verified email).",
                    "Choose a strong password of at least 8 characters with letters and numbers.",
                ],
                "steps": [
                    {"title": "Open Account & Security", "description": "Go to Profile -> Settings -> Account & Security."},
                    {"title": "Select Change Password", "description": "Enter your current password and confirm your new password twice."},
                    {"title": "Confirm Update", "description": "Tap Update Password to save and record the change in security activity."},
                ],
                "primaryActionLabel": "Change Password",
                "primaryActionRoute": "/profile/settings/change-password",
                "relatedFaqIds": ["faq-password-reset", "faq-google-signin"],
            },
        ),
        HelpArticleRecord(
            id="guide-health-profile",
            slug="updating-your-health-profile",
            category_id="account_profile",
            topic_label="Account & Profile",
            title="Updating your allergies, conditions & health profile",
            summary="Keep your blood group, allergies, chronic conditions, and emergency contacts up to date.",
            body="Navigate to Profile -> Health Profile -> Edit Health Profile to manage blood group, vitals, allergies, and medical history.",
            read_time="3 min read",
            updated_label="14 Dec 2026",
            is_popular=True,
            sort_order=2,
            content_json={
                "introParagraphs": [
                    "Maintaining an accurate Health Profile ensures doctors have key context before appointments.",
                ],
                "steps": [
                    {"title": "Open Health Profile", "description": "From My Profile, tap Health Profile to review allergies, conditions, surgeries, and lifestyle."},
                    {"title": "Tap Edit", "description": "Update any section or mark None / Not Provided cleanly and save changes."},
                ],
                "primaryActionLabel": "Open Health Profile",
                "primaryActionRoute": "/profile/health-profile",
                "relatedFaqIds": ["faq-emergency-contacts"],
            },
        ),
        HelpArticleRecord(
            id="guide-privacy-export",
            slug="export-personal-health-data",
            category_id="privacy_security",
            topic_label="Privacy & Security",
            title="Exporting or managing your personal data",
            summary="Request a downloadable ZIP, JSON, or CSV archive of your Healora profile and care history.",
            body="Open Settings -> Privacy & Data -> Request Data Export to generate an archive of selected categories.",
            read_time="2 min read",
            updated_label="14 Dec 2026",
            is_popular=True,
            sort_order=3,
            content_json={
                "introParagraphs": [
                    "You can download a structured copy of your Healora profile, health summary, appointments, and preferences anytime.",
                ],
                "steps": [
                    {"title": "Open Privacy & Data", "description": "Go to Profile -> Settings -> Privacy & Data Management."},
                    {"title": "Choose Categories & Format", "description": "Select ZIP Archive, JSON, or CSV and generate your export."},
                ],
                "primaryActionLabel": "Privacy & Data",
                "primaryActionRoute": "/profile/settings/privacy",
                "relatedFaqIds": ["faq-data-export", "faq-account-delete"],
            },
        ),
        HelpArticleRecord(
            id="guide-first-visit",
            slug="getting-started-booking-appointments",
            category_id="getting_started",
            topic_label="Getting Started",
            title="Booking and preparing for your first Healora visit",
            summary="Search verified specialists, select in-person or video slots, and manage upcoming visits.",
            body="Use the Search tab to explore specialties or doctors, pick an available slot, and review appointment details from Appointments.",
            read_time="3 min read",
            updated_label="14 Dec 2026",
            is_popular=True,
            sort_order=4,
            content_json={
                "introParagraphs": [
                    "Healora makes it easy to discover doctors by specialty, compare slots, and manage upcoming visits.",
                ],
                "steps": [
                    {"title": "Find a Doctor", "description": "Browse specialties or search by doctor name from Home or Search."},
                    {"title": "Choose Slot & Confirm", "description": "Select In-Person or Video Visit and confirm your reason for visit."},
                ],
                "relatedFaqIds": ["faq-1", "faq-2"],
            },
        ),
    ]
    existing_art_ids = set((await session.scalars(select(HelpArticleRecord.id))).all())
    for art in articles:
        if art.id not in existing_art_ids:
            session.add(art)

    # 3. Help FAQs (includes both Phase 2 IDs faq-1..4 and Phase 3 IDs with EN/TE/HI)
    faqs = [
        HelpFaqRecord(
            id="faq-1",
            category_id="appointments_care",
            topic_label="Appointments",
            question="How do I reschedule or cancel a booked appointment?",
            answer="Open Appointments, select your confirmed visit, and choose Reschedule or Cancel anytime before the slot starts.",
            translations={
                "te": {
                    "question": "బుక్ చేసిన అపాయింట్‌మెంట్‌ను ఎలా రీషెడ్యూల్ లేదా రద్దు చేయాలి?",
                    "answer": "Appointments ట్యాబ్ తెరిచి, మీ విజిట్ ఎంచుకుని Reschedule లేదా Cancel నొక్కండి.",
                },
                "hi": {
                    "question": "बुक किए गए अपॉइंटमेंट को रीशेड्यूल या रद्द कैसे करें?",
                    "answer": "Appointments टैब खोलें, अपनी विज़िट चुनें और Reschedule या Cancel पर टैप करें।",
                },
            },
            is_popular=True,
            sort_order=1,
        ),
        HelpFaqRecord(
            id="faq-2",
            category_id="appointments_care",
            topic_label="Video Visits",
            question="Are video consultations live clinical services?",
            answer="Healora simulates video rooms, pre-call device checks, and chat replies for demonstration only.",
            translations={
                "te": {
                    "question": "వీడియో కన్సల్టేషన్లు లైవ్ క్లినికల్ సేవలేనా?",
                    "answer": "Healora డెమో కోసం వీడియో రూమ్స్ మరియు ప్రీ-కాల్ చెక్‌లను సిమ్యులేట్ చేస్తుంది.",
                },
                "hi": {
                    "question": "क्या वीडियो परामर्श लाइव क्लिनिकल सेवाएँ हैं?",
                    "answer": "Healora केवल प्रदर्शन के लिए वीडियो रूम और प्री-कॉल जांच का अनुकरण करता है।",
                },
            },
            is_popular=True,
            sort_order=2,
        ),
        HelpFaqRecord(
            id="faq-3",
            category_id="getting_started",
            topic_label="Billing",
            question="Do simulated payments charge my card or UPI?",
            answer="No. All demo checkout methods (card, wallet, or pay at clinic) create sample invoices without processing real money.",
            translations={},
            is_popular=False,
            sort_order=3,
        ),
        HelpFaqRecord(
            id="faq-4",
            category_id="account_profile",
            topic_label="Records",
            question="Can I edit or remove uploaded medical records?",
            answer="Yes. Open any record in Medical Records and tap the edit icon or Delete inside Record Details.",
            translations={},
            is_popular=False,
            sort_order=4,
        ),
        HelpFaqRecord(
            id="faq-password-reset",
            category_id="privacy_security",
            topic_label="Privacy & Security",
            question="How can I change my Healora password?",
            answer="Go to Profile -> Settings -> Account & Security -> Change Password, verify your current password, and enter a new password.",
            translations={
                "te": {
                    "question": "నా Healora పాస్‌వర్డ్‌ను ఎలా మార్చాలి?",
                    "answer": "Profile -> Settings -> Account & Security -> Change Password కు వెళ్లి మీ కొత్త పాస్‌వర్డ్ సేవ్ చేయండి.",
                },
                "hi": {
                    "question": "मैं अपना Healora पासवर्ड कैसे बदल सकता हूँ?",
                    "answer": "Profile -> Settings -> Account & Security -> Change Password पर जाएं और नया पासवर्ड सेव करें।",
                },
            },
            is_popular=True,
            sort_order=5,
        ),
        HelpFaqRecord(
            id="faq-emergency-contacts",
            category_id="account_profile",
            topic_label="Account & Profile",
            question="How many emergency contacts can I save?",
            answer="You can save up to 5 emergency contacts and designate one primary contact from My Profile -> Emergency Contacts.",
            translations={
                "te": {
                    "question": "నేను ఎన్ని అత్యవసర కాంటాక్ట్‌లను సేవ్ చేయగలను?",
                    "answer": "మీరు గరిష్టంగా 5 అత్యవసర కాంటాక్ట్‌లను సేవ్ చేసి ఒకరిని Primary గా ఎంచుకోవచ్చు.",
                },
                "hi": {
                    "question": "मैं कितने आपातकालीन संपर्क सहेज सकता हूँ?",
                    "answer": "आप अधिकतम 5 आपातकालीन संपर्क सहेज सकते हैं और किसी एक को Primary चुन सकते हैं।",
                },
            },
            is_popular=True,
            sort_order=6,
        ),
        HelpFaqRecord(
            id="faq-data-export",
            category_id="privacy_security",
            topic_label="Privacy & Security",
            question="How do I download a copy of my Healora data?",
            answer="Open Settings -> Privacy & Data Management -> Request Data Export to generate and download your archive in ZIP, JSON, or CSV format.",
            translations={},
            is_popular=True,
            sort_order=7,
        ),
        HelpFaqRecord(
            id="faq-account-delete",
            category_id="privacy_security",
            topic_label="Privacy & Security",
            question="What happens when I permanently delete my account?",
            answer="All profile details, health records, preferences, emergency contacts, and appointments are permanently removed after identity verification.",
            translations={},
            is_popular=False,
            sort_order=8,
        ),
    ]
    existing_faq_ids = set((await session.scalars(select(HelpFaqRecord.id))).all())
    for faq in faqs:
        if faq.id not in existing_faq_ids:
            session.add(faq)

    # 4. Demo User Phase 3 Health Profile, Contacts, Addresses, Activity & Support Tickets
    existing_hp = await session.get(HealthProfileRecord, DEMO_USER_ID)
    if existing_hp is None:
        session.add(
            HealthProfileRecord(
                user_id=DEMO_USER_ID,
                height_cm=176.0,
                weight_kg=72.5,
                allergy_reporting_status="yes",
                conditions_reporting_status="yes",
                surgeries_reporting_status="yes",
                family_reporting_status="yes",
                lifestyle_notes="Regular brisk walking 4x weekly.",
                version=1,
            )
        )
        session.add(
            PatientLifestyleRecord(
                user_id=DEMO_USER_ID,
                physical_activity="Moderate (3-4 days/week)",
                smoking_status="Never smoked",
                alcohol_consumption="Occasional",
                dietary_preference="Balanced",
                average_sleep="7-8 hours",
            )
        )
        session.add(
            PatientAllergyRecord(
                id="alg-demo-01",
                user_id=DEMO_USER_ID,
                allergen_name="Penicillin",
                category="Medication",
                reaction="Skin rash",
                severity="Moderate",
                notes="Avoid beta-lactam antibiotics.",
                sort_order=0,
            )
        )
        session.add(
            PatientConditionRecord(
                id="cond-demo-01",
                user_id=DEMO_USER_ID,
                condition_name="Seasonal Allergic Rhinitis",
                reported_since="2021",
                status="Managed",
                notes="Controlled with evening antihistamine when needed.",
                sort_order=0,
            )
        )
        session.add(
            PatientSurgeryRecord(
                id="surg-demo-01",
                user_id=DEMO_USER_ID,
                procedure_name="Appendectomy",
                year="2018",
                hospital="Apollo Care Hospital",
                notes="Uncomplicated laparoscopic recovery.",
                sort_order=0,
            )
        )
        session.add(
            PatientFamilyHistoryRecord(
                id="famh-demo-01",
                user_id=DEMO_USER_ID,
                condition_name="Type 2 Diabetes",
                relationship="Father",
                notes="Routine fasting glucose check annually.",
                sort_order=0,
            )
        )

    existing_ec = await session.scalar(
        select(EmergencyContactRecord.id).where(EmergencyContactRecord.user_id == DEMO_USER_ID)
    )
    if existing_ec is None:
        session.add_all(
            [
                EmergencyContactRecord(
                    id="ec-demo-01",
                    user_id=DEMO_USER_ID,
                    full_name="Jordan Morgan",
                    relationship="Spouse / Partner",
                    phone_primary="+91 98480 12345",
                    email="jordan.morgan@example.com",
                    notes="Primary emergency contact",
                    is_primary=True,
                ),
                EmergencyContactRecord(
                    id="ec-demo-02",
                    user_id=DEMO_USER_ID,
                    full_name="Priya Nair",
                    relationship="Caregiver",
                    phone_primary="+91 98480 67890",
                    is_primary=False,
                ),
            ]
        )

    existing_addr = await session.scalar(
        select(PatientAddressRecord.id).where(PatientAddressRecord.user_id == DEMO_USER_ID)
    )
    if existing_addr is None:
        session.add_all(
            [
                PatientAddressRecord(
                    id="addr-demo-01",
                    user_id=DEMO_USER_ID,
                    label="Home",
                    category="Home",
                    recipient_name="Alex Morgan",
                    house_building="Flat 402, Lotus Residency",
                    street_road="Road No. 12, Banjara Hills",
                    area_locality="Banjara Hills",
                    city="Hyderabad",
                    state_name="Telangana",
                    country="India",
                    pincode="500034",
                    landmark="Near Virinchi Hospital",
                    phone="+91 98765 43210",
                    is_default=True,
                ),
                PatientAddressRecord(
                    id="addr-demo-02",
                    user_id=DEMO_USER_ID,
                    label="Office",
                    category="Work",
                    recipient_name="Alex Morgan",
                    house_building="Tower B, 5th Floor",
                    street_road="HITEC City Main Rd",
                    area_locality="Madhapur",
                    city="Hyderabad",
                    state_name="Telangana",
                    country="India",
                    pincode="500081",
                    phone="+91 98765 43210",
                    is_default=False,
                ),
            ]
        )

    existing_sec = await session.scalar(
        select(SecurityActivityRecord.id).where(SecurityActivityRecord.user_id == DEMO_USER_ID)
    )
    if existing_sec is None:
        session.add_all(
            [
                SecurityActivityRecord(
                    id="sec-demo-01",
                    user_id=DEMO_USER_ID,
                    event_type="sign_in",
                    description="Signed in to Healora Patient Account",
                    device_label="Current Session",
                    platform_label="Mobile / Web",
                    created_at=now - timedelta(hours=2),
                ),
            ]
        )

    existing_hist = await session.scalar(
        select(PrivacyPreferenceHistoryRecord.id).where(
            PrivacyPreferenceHistoryRecord.user_id == DEMO_USER_ID
        )
    )
    if existing_hist is None:
        session.add(
            PrivacyPreferenceHistoryRecord(
                id="privh-demo-01",
                user_id=DEMO_USER_ID,
                preference_key="optionalAnalytics",
                title="Optional Usage Analytics",
                enabled=False,
                policy_version="Policy v2.1",
                recorded_at=now - timedelta(days=3),
            )
        )

    existing_ticket = await session.scalar(
        select(SupportTicketRecord.id).where(SupportTicketRecord.user_id == DEMO_USER_ID)
    )
    if existing_ticket is None:
        t1_id = "HLR-SUP-2026-00104"
        t2_id = "HLR-SUP-2026-00089"
        session.add_all(
            [
                SupportTicketRecord(
                    id=t1_id,
                    user_id=DEMO_USER_ID,
                    ticket_ref=t1_id,
                    subject="Unable to upload profile photo on Web",
                    category="Technical & App Issues",
                    issue_type="Bug / Upload Issue",
                    status="Awaiting You",
                    message="I tried selecting a PNG file for my profile avatar and noticed an intermittent warning.",
                    last_snippet="Please share a screenshot or let us know your browser version.",
                    unread_replies=1,
                    attachment_count=1,
                    created_at=now - timedelta(days=2),
                    updated_at=now - timedelta(hours=5),
                ),
                SupportTicketRecord(
                    id=t2_id,
                    user_id=DEMO_USER_ID,
                    ticket_ref=t2_id,
                    subject="Question about exporting medical summary",
                    category="Privacy & Security",
                    issue_type="Data Export",
                    status="Resolved",
                    message="How long do generated ZIP export archives remain downloadable?",
                    last_snippet="Export archives remain available for 7 days from creation.",
                    unread_replies=0,
                    attachment_count=0,
                    created_at=now - timedelta(days=8),
                    updated_at=now - timedelta(days=6),
                ),
            ]
        )
        await session.flush()
        session.add_all(
            [
                SupportTicketMessageRecord(
                    id="msg-demo-01",
                    ticket_id=t1_id,
                    user_id=DEMO_USER_ID,
                    sender="patient",
                    body="I tried selecting a PNG file for my profile avatar and noticed an intermittent warning.",
                    created_at=now - timedelta(days=2),
                ),
                SupportTicketMessageRecord(
                    id="msg-demo-02",
                    ticket_id=t1_id,
                    user_id=DEMO_USER_ID,
                    sender="support",
                    body="Hello! Thank you for contacting Healora Support. Please share a screenshot or let us know your browser version.",
                    attachments=[{"name": "profile-upload-guide.png", "sizeLabel": "PNG · 245 KB", "isPdf": False}],
                    is_new=True,
                    created_at=now - timedelta(hours=5),
                ),
                SupportTicketActivityRecord(
                    id="act-demo-01",
                    ticket_id=t1_id,
                    title="Support request created.",
                    subtitle="Submitted under Technical & App Issues.",
                    created_at=now - timedelta(days=2),
                ),
                SupportTicketActivityRecord(
                    id="act-demo-02",
                    ticket_id=t1_id,
                    title="Additional information requested.",
                    subtitle="Healora Support replied and marked ticket Awaiting You.",
                    created_at=now - timedelta(hours=5),
                ),
            ]
        )
