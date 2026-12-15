from datetime import datetime
from typing import Any, Literal
from pydantic import BaseModel, ConfigDict, EmailStr, Field, model_validator


class ErrorDetail(BaseModel):
    code: str
    message: str


class ErrorEnvelope(BaseModel):
    error: ErrorDetail


# ---------------- Phase 1: Auth & Profile ----------------

class RegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=80)
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)
    phone: str = Field(default="", max_length=32)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=72)
    remember_me: bool = True


class VerifyEmailRequest(BaseModel):
    email: EmailStr
    otp_code: str = Field(min_length=6, max_length=8)


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    recovery_token: str = Field(min_length=4, max_length=120)
    new_password: str = Field(min_length=8, max_length=72)


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(min_length=1, max_length=72)
    new_password: str = Field(min_length=8, max_length=72)
    sign_out_other_sessions: bool = True


class ChangePasswordResponse(BaseModel):
    message: str
    access_token: str | None = None


class RevokeSessionsOut(BaseModel):
    message: str
    access_token: str


class ChangeEmailRequestPayload(BaseModel):
    new_email: EmailStr
    current_password: str | None = Field(default=None, max_length=72)


class ConfirmChangeEmailRequest(BaseModel):
    new_email: EmailStr
    otp_code: str = Field(min_length=6, max_length=8)


class DeleteAccountRequest(BaseModel):
    current_password: str | None = Field(default=None, max_length=72)
    reason: str | None = Field(default=None, max_length=120)
    feedback: str | None = Field(default=None, max_length=500)


class GoogleAuthRequest(BaseModel):
    id_token: str | None = None
    access_token: str | None = None

    @model_validator(mode="after")
    def require_token(self) -> "GoogleAuthRequest":
        has_id = bool(self.id_token and self.id_token.strip())
        has_access = bool(self.access_token and self.access_token.strip())
        if not has_id and not has_access:
            raise ValueError("Either id_token or access_token is required.")
        return self


class CompleteProfileRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=80)
    phone: str = Field(default="", max_length=32)
    date_of_birth: str | None = None
    gender: str | None = Field(default=None, max_length=40)
    blood_group: str = Field(default="O+", max_length=16)
    allergies: list[str] = Field(default_factory=list)
    avatar_url: str | None = Field(default=None, max_length=3_000_000)
    remove_avatar: bool = False


class FamilyMemberCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=80)
    relationship: str = Field(min_length=2, max_length=40)
    blood_group: str = Field(default="O+", max_length=16)
    age: int | None = Field(default=None, ge=0, le=130)


class FamilyMemberOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    full_name: str
    relationship: str
    blood_group: str
    age: int | None


class PatientProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    full_name: str
    email: str
    phone: str
    date_of_birth: str | None
    gender: str | None
    blood_group: str
    allergies: list[str]
    avatar_url: str | None
    is_email_verified: bool
    is_profile_completed: bool
    family_members: list[FamilyMemberOut] = Field(default_factory=list)


class AuthTokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    patient: PatientProfileOut
    demo_otp: str | None = None


class MessageResponse(BaseModel):
    message: str


class PreferencesUpdateRequest(BaseModel):
    theme_mode: Literal["light", "dark", "system"] | None = None
    selected_city: str | None = Field(default=None, max_length=80)
    appointment_reminders: bool | None = None
    medication_reminders: bool | None = None
    text_scale: Literal["default", "large", "larger"] | None = None
    reduce_motion: bool | None = None
    language_code: Literal["en", "te", "hi", "system"] | None = None
    app_lock_enabled: bool | None = None
    auto_lock_timing: str | None = Field(default=None, max_length=32)
    notification_preferences: dict[str, Any] | None = None
    privacy_preferences: dict[str, Any] | None = None
    expected_version: int | None = None


class PreferencesOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    theme_mode: str
    selected_city: str
    appointment_reminders: bool
    medication_reminders: bool
    recent_searches: list[str]
    recent_quick_actions: list[str]
    text_scale: str = "default"
    reduce_motion: bool = False
    language_code: str = "en"
    app_lock_enabled: bool = False
    auto_lock_timing: str = "immediately"
    notification_preferences: dict[str, Any] = Field(default_factory=dict)
    privacy_preferences: dict[str, Any] = Field(default_factory=dict)
    version: int = 1
    updated_at: datetime | None = None


# ---------------- Phase 2: Discovery, Dashboard, Notifications, Health, Articles ----------------

MetricType = Literal[
    "heart_rate",
    "blood_pressure",
    "weight",
    "blood_oxygen",
    "temperature",
    "glucose",
]

METRIC_ALLOWED_UNITS: dict[str, set[str]] = {
    "heart_rate": {"bpm"},
    "blood_pressure": {"mmHg"},
    "weight": {"kg", "lbs"},
    "blood_oxygen": {"%"},
    "temperature": {"°C", "°F", "C", "F"},
    "glucose": {"mg/dL", "mmol/L"},
}


class SpecialtyOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    description: str
    icon_name: str
    is_popular: bool
    is_discovery_only: bool
    doctor_count: int = 0


class DoctorOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    full_name: str
    specialty: str
    clinic_name: str
    clinic_address: str
    experience_years: int
    rating: float
    review_count: int
    consultation_fee: float
    supports_telehealth: bool
    bio: str
    credentials: list[str]
    languages: list[str]
    available_slots: list[str]


class FacilityOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    category: str
    description: str
    address: str
    city: str
    distance_km: float
    rating: float
    operating_hours: str
    phone: str
    services: list[str]
    specialties: list[str]
    amenities: list[str]
    is_simulated: bool = True


class NotificationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    message: str
    category: str
    is_read: bool
    read_at: datetime | None
    action_route: str | None
    created_at: datetime


class HealthReadingCreate(BaseModel):
    metric_type: MetricType
    unit: str = Field(min_length=1, max_length=24)
    value: float = Field(gt=0, le=1000)
    secondary_value: float | None = Field(default=None, gt=0, le=500)
    measurement_context: str | None = Field(default=None, max_length=80)
    notes: str | None = Field(default=None, max_length=500)
    measured_at: datetime | None = None

    @model_validator(mode="after")
    def validate_metric_structure(self) -> "HealthReadingCreate":
        allowed = METRIC_ALLOWED_UNITS[self.metric_type]
        if self.unit not in allowed:
            raise ValueError(
                f"Invalid unit '{self.unit}' for {self.metric_type}; expected {sorted(allowed)}"
            )
        if self.metric_type == "blood_pressure":
            if self.secondary_value is None:
                raise ValueError("blood_pressure requires secondary_value (diastolic)")
            if self.secondary_value >= self.value:
                raise ValueError("diastolic pressure must be lower than systolic pressure")
        if self.metric_type == "blood_oxygen" and self.value > 100:
            raise ValueError("blood_oxygen cannot exceed 100%")
        return self


class HealthReadingUpdate(BaseModel):
    value: float | None = Field(default=None, gt=0, le=1000)
    secondary_value: float | None = Field(default=None, gt=0, le=500)
    measurement_context: str | None = Field(default=None, max_length=80)
    notes: str | None = Field(default=None, max_length=500)


class HealthReadingOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    metric_type: str
    unit: str
    source: str
    value: float
    secondary_value: float | None
    measurement_context: str | None
    notes: str | None
    measured_at: datetime
    created_at: datetime


class ArticleCategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    slug: str


class ArticleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    category_id: str
    category_name: str
    title: str
    slug: str
    summary: str
    content: str
    cover_image_url: str | None
    author_name: str
    status: str
    reading_time_minutes: int
    is_featured: bool
    is_bookmarked: bool = False
    published_at: datetime


class DashboardPatientSummary(BaseModel):
    first_name: str
    avatar_url: str | None = None


class DashboardResponse(BaseModel):
    patient: DashboardPatientSummary
    unread_notifications: int
    upcoming_appointment: dict | None = None
    specialties: list[SpecialtyOut]
    recommended_doctors: list[DoctorOut]
    medication_reminders: list[dict]
    health_overview: dict[str, HealthReadingOut | None]
    featured_facilities: list[FacilityOut]
    featured_articles: list[ArticleOut]


class SearchSuggestionsResponse(BaseModel):
    doctors: list[DoctorOut]
    specialties: list[SpecialtyOut]
    facilities: list[FacilityOut]
    articles: list[ArticleOut]


class SearchResultsResponse(BaseModel):
    query: str
    doctors: list[DoctorOut]
    specialties: list[SpecialtyOut]
    facilities: list[FacilityOut]
    articles: list[ArticleOut]
    counts: dict[str, int]


# ---------------- Phase 3: Appointments, Meds, Records, Consultations, Care Hub ----------------

VisitTypeLiteral = Literal["video", "in_person"]
AppointmentStatusLiteral = Literal["confirmed", "in_progress", "completed", "cancelled"]
DoseTimeSlotLiteral = Literal["morning", "afternoon", "evening", "bedtime"]
RecordCategoryLiteral = Literal[
    "prescription",
    "lab_result",
    "imaging",
    "discharge_summary",
    "visit_summary",
    "vaccination",
    "health_checkup",
    "vitals",
    "medical_certificate",
    "other",
]
MessageSenderLiteral = Literal["patient", "doctor", "system"]
PrescriptionStatusLiteral = Literal["active", "refill_requested", "completed", "expired"]
PaymentMethodLiteral = Literal["card", "upi", "insurance"]
PaymentStatusLiteral = Literal["paid", "pending", "refunded"]


class AppointmentCreate(BaseModel):
    doctor_id: str = Field(min_length=1, max_length=36)
    scheduled_at: datetime
    visit_type: VisitTypeLiteral = "video"
    reason: str = Field(min_length=5, max_length=500)


class AppointmentReschedule(BaseModel):
    scheduled_at: datetime


class AppointmentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    patient_id: str
    doctor_id: str
    doctor_name: str
    doctor_specialty: str
    scheduled_at: datetime
    visit_type: str
    status: str
    reason: str
    fee_amount: float


class MedicationScheduleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    patient_id: str
    medication_name: str
    dosage: str
    time_slot: str
    scheduled_time_label: str
    reminder_enabled: bool
    taken_today: bool


class RecordFindingSchema(BaseModel):
    label: str
    value: str
    unit: str | None = None
    reference_range: str | None = None
    is_abnormal: bool = False


class MedicalRecordCreate(BaseModel):
    title: str = Field(min_length=3, max_length=180)
    category: RecordCategoryLiteral = "lab_result"
    provider_name: str = Field(min_length=1, max_length=120)
    facility_name: str = Field(default="Patient Uploaded", max_length=160)
    recorded_date: datetime | None = None
    summary: str = Field(min_length=5, max_length=2000)
    findings: list[RecordFindingSchema] = Field(default_factory=list)
    attachment_label: str | None = Field(default=None, max_length=200)


class MedicalRecordUpdate(BaseModel):
    title: str = Field(min_length=3, max_length=180)
    category: RecordCategoryLiteral
    provider_name: str = Field(min_length=1, max_length=120)
    facility_name: str = Field(default="Patient Uploaded", max_length=160)
    recorded_date: datetime
    summary: str = Field(min_length=5, max_length=2000)
    findings: list[RecordFindingSchema] | None = None
    attachment_label: str | None = Field(default=None, max_length=200)


class RecordAttachmentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    original_filename: str
    mime_type: str
    file_size_bytes: int
    sort_order: int = 0


class MedicalRecordOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    patient_id: str
    title: str
    category: str
    provider_name: str
    facility_name: str
    recorded_date: datetime
    summary: str
    findings: list[RecordFindingSchema] = Field(default_factory=list)
    attachment_label: str | None = None
    notes: str = ""
    tags: list[str] = Field(default_factory=list)
    status: str = "active"
    is_demo: bool = False
    version: int = 1
    attachment_count: int = 0
    total_size_bytes: int = 0
    attachments: list[RecordAttachmentOut] = Field(default_factory=list)
    created_at: datetime | None = None
    updated_at: datetime | None = None


class ConsultationMessageCreate(BaseModel):
    sender_name: str = Field(min_length=1, max_length=120)
    content: str = Field(min_length=1, max_length=2000)


class ConsultationDoctorReplyCreate(BaseModel):
    doctor_name: str = Field(min_length=1, max_length=120)
    patient_message: str = Field(min_length=1, max_length=2000)


class ConsultationMessageOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    appointment_id: str
    sender: str
    sender_name: str
    content: str
    sent_at: datetime


class PrescriptionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    patient_id: str
    doctor_name: str
    medication_name: str
    dosage: str
    frequency: str
    instructions: str
    refills_remaining: int
    status: str
    issued_date: datetime
    expiry_date: datetime


class PaymentCheckoutCreate(BaseModel):
    appointment_id: str = Field(min_length=1, max_length=36)
    title: str = Field(min_length=1, max_length=180)
    doctor_name: str = Field(min_length=1, max_length=120)
    amount: float = Field(gt=0, le=10000)
    method: PaymentMethodLiteral = "card"
    method_detail: str | None = Field(default=None, max_length=120)


class PaymentInvoiceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    patient_id: str
    appointment_id: str
    title: str
    doctor_name: str
    amount: float
    method: str
    status: str
    issued_at: datetime
    method_detail: str | None = None


class FaqItemOut(BaseModel):
    id: str
    category: str
    question: str
    answer: str
    topic_id: str | None = None
    topic_label: str | None = None
    question_te: str | None = None
    answer_te: str | None = None
    question_hi: str | None = None
    answer_hi: str | None = None
    is_popular: bool = True
    helpful: bool | None = None


class SupportTicketCreate(BaseModel):
    subject: str = Field(min_length=4, max_length=180)
    category: str = Field(min_length=1, max_length=60)
    message: str = Field(min_length=10, max_length=4000)
    issue_type: str = Field(default="General Inquiry", max_length=80)
    attachments: list[dict[str, Any]] = Field(default_factory=list)
    device_info: dict[str, Any] = Field(default_factory=dict)
    idempotency_key: str | None = Field(default=None, max_length=120)


class SupportTicketOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    subject: str
    category: str
    message: str
    created_at: datetime
    ticket_ref: str | None = None
    issue_type: str = "General Inquiry"
    status: str = "Open"
    last_snippet: str = ""
    unread_replies: int = 0
    attachment_count: int = 0
    updated_at: datetime | None = None


# ---------------- Phase 3: Profile Completion, Health, Contacts, Addresses, Privacy, Security, Support ----------------


class ProfileCompletionOut(BaseModel):
    percent: int
    completed_fields: list[str]
    missing_fields: list[str]
    emergency_contacts_count: int
    addresses_count: int
    has_health_profile: bool


class AllergyDetailIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    category: str = Field(default="Environmental", max_length=60)
    reaction: str = Field(default="Mild reaction", max_length=200)
    severity: Literal["Mild", "Moderate", "Severe"] = "Mild"
    notes: str = Field(default="", max_length=1000)


class ConditionItemIn(BaseModel):
    name: str = Field(min_length=1, max_length=140)
    reported_since: str = Field(default="2024", max_length=32)
    status: str = Field(default="Ongoing", max_length=40)
    notes: str = Field(default="", max_length=1000)


class SurgeryItemIn(BaseModel):
    name: str = Field(min_length=1, max_length=160)
    year: str = Field(default="2020", max_length=16)
    hospital: str = Field(default="", max_length=160)
    notes: str = Field(default="", max_length=1000)


class FamilyHistoryItemIn(BaseModel):
    condition: str = Field(min_length=1, max_length=140)
    relationship: str = Field(default="Parent", max_length=60)
    notes: str = Field(default="", max_length=1000)


class HealthProfilePayload(BaseModel):
    blood_group: str | None = Field(default=None, max_length=24)
    height_cm: float | None = Field(default=None, ge=50, le=260)
    weight_kg: float | None = Field(default=None, ge=15, le=400)
    no_known_allergies_confirmed: bool = False
    allergies: list[AllergyDetailIn] = Field(default_factory=list)
    conditions_reporting_status: Literal["yes", "none", "not_provided"] = "not_provided"
    conditions: list[ConditionItemIn] = Field(default_factory=list)
    surgeries_reporting_status: Literal["yes", "none", "not_provided"] = "not_provided"
    surgeries: list[SurgeryItemIn] = Field(default_factory=list)
    family_reporting_status: Literal["yes", "none", "not_provided"] = "not_provided"
    family_history: list[FamilyHistoryItemIn] = Field(default_factory=list)
    physical_activity: str = Field(default="Prefer not to say", max_length=80)
    smoking_status: str = Field(default="Prefer not to say", max_length=80)
    alcohol_consumption: str = Field(default="Prefer not to say", max_length=80)
    dietary_preference: str = Field(default="Prefer not to say", max_length=80)
    average_sleep: str = Field(default="Prefer not to say", max_length=80)
    lifestyle_notes: str = Field(default="", max_length=1000)
    expected_version: int | None = None


class HealthProfileOut(BaseModel):
    blood_group: str
    height_cm: float | None = None
    weight_kg: float | None = None
    no_known_allergies_confirmed: bool = False
    allergies: list[AllergyDetailIn] = Field(default_factory=list)
    conditions_reporting_status: str = "not_provided"
    conditions: list[ConditionItemIn] = Field(default_factory=list)
    surgeries_reporting_status: str = "not_provided"
    surgeries: list[SurgeryItemIn] = Field(default_factory=list)
    family_reporting_status: str = "not_provided"
    family_history: list[FamilyHistoryItemIn] = Field(default_factory=list)
    physical_activity: str = "Prefer not to say"
    smoking_status: str = "Prefer not to say"
    alcohol_consumption: str = "Prefer not to say"
    dietary_preference: str = "Prefer not to say"
    average_sleep: str = "Prefer not to say"
    lifestyle_notes: str = ""
    version: int = 1
    last_updated: datetime


class EmergencyContactPayload(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    relationship: str = Field(min_length=2, max_length=60)
    phone: str = Field(min_length=6, max_length=40)
    alternate_phone: str = Field(default="", max_length=40)
    email: str = Field(default="", max_length=255)
    notes: str = Field(default="", max_length=500)
    is_primary: bool = False


class EmergencyContactOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    relationship: str
    phone: str
    alternate_phone: str = ""
    email: str = ""
    notes: str = ""
    is_primary: bool = False
    created_at: datetime
    updated_at: datetime


class PatientAddressPayload(BaseModel):
    label: str = Field(min_length=1, max_length=60)
    category: Literal["Home", "Work", "Other"] = "Home"
    recipient_name: str = Field(default="", max_length=120)
    address_line: str = Field(min_length=2, max_length=200)
    street_road: str = Field(default="", max_length=200)
    area_locality: str = Field(default="", max_length=160)
    city: str = Field(min_length=2, max_length=100)
    state_name: str = Field(default="", max_length=100)
    country: str = Field(default="India", max_length=80)
    pincode: str = Field(min_length=4, max_length=20)
    landmark: str = Field(default="", max_length=160)
    phone: str = Field(default="", max_length=40)
    is_default: bool = False


class PatientAddressOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    label: str
    category: str
    recipient_name: str = ""
    address_line: str
    street_road: str = ""
    area_locality: str = ""
    city: str
    state_name: str = ""
    country: str = "India"
    pincode: str
    landmark: str = ""
    phone: str = ""
    is_default: bool = False
    created_at: datetime
    updated_at: datetime


class PrivacyHistoryItemOut(BaseModel):
    id: str
    preference_key: str
    title: str
    enabled: bool
    policy_version: str
    recorded_at: datetime


class DataExportCreateRequest(BaseModel):
    format: Literal["zip", "json", "csv", "pdf"] = "zip"
    format_label: str = Field(default="ZIP Archive", max_length=60)
    categories: list[str] = Field(min_length=1, max_length=12)


class DataExportOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    format: str
    format_label: str
    categories: list[str]
    categories_count: int
    status: str
    size_label: str
    expires_at: datetime
    downloaded_at: datetime | None = None
    created_at: datetime


class AccountDeletionSummaryOut(BaseModel):
    upcoming_appointments_count: int
    has_recent_export: bool
    is_google_account: bool
    email: str


class AccountDeletionAuthorizeRequest(BaseModel):
    current_password: str | None = None


class AccountDeletionAuthorizeOut(BaseModel):
    authorized: bool
    reauth_token: str


class AccountDeletionExecuteRequest(BaseModel):
    current_password: str | None = None
    reauth_token: str | None = None
    reason: str | None = Field(default=None, max_length=160)
    feedback: str | None = Field(default=None, max_length=2000)


class AccountDeletionStepOut(BaseModel):
    step_key: str
    status: str
    detail: str


class AccountDeletionResultOut(BaseModel):
    request_ref: str
    status: str
    requested_at: datetime
    completed_at: datetime | None = None
    steps: list[AccountDeletionStepOut] = Field(default_factory=list)


class SecurityActivityOut(BaseModel):
    id: str
    event_type: str
    description: str
    device_label: str
    platform_label: str
    created_at: datetime


class AccountStatusOut(BaseModel):
    active: bool
    email: str
    is_email_verified: bool
    app_lock_enabled: bool
    auto_lock_timing: str
    recent_activity: list[SecurityActivityOut] = Field(default_factory=list)


class HelpCategoryOut(BaseModel):
    id: str
    slug: str
    title: str
    subtitle: str
    icon_name: str
    article_count: int = 0


class HelpArticleOut(BaseModel):
    id: str
    slug: str
    category_id: str
    topic_label: str
    title: str
    summary: str
    body: str
    read_time: str
    updated_label: str
    content_json: dict[str, Any] = Field(default_factory=dict)
    is_popular: bool = False
    user_feedback: dict[str, Any] | None = None


class HelpHomeOut(BaseModel):
    categories: list[HelpCategoryOut]
    popular_articles: list[HelpArticleOut]
    popular_faqs: list[FaqItemOut]
    open_tickets_count: int = 0


class HelpSearchOut(BaseModel):
    query: str
    articles: list[HelpArticleOut]
    faqs: list[FaqItemOut]


class FaqFeedbackRequest(BaseModel):
    helpful: bool


class FaqFeedbackOut(BaseModel):
    faq_id: str
    helpful: bool | None = None
    updated_at: datetime | None = None


class ArticleFeedbackRequest(BaseModel):
    helpful: bool
    reasons: list[str] = Field(default_factory=list)
    comment: str = Field(default="", max_length=1500)


class ArticleFeedbackOut(BaseModel):
    article_id: str
    helpful: bool | None = None
    reasons: list[str] = Field(default_factory=list)
    comment: str = ""
    updated_at: datetime | None = None


class SupportTicketMessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=4000)
    attachments: list[dict[str, Any]] = Field(default_factory=list)


class SupportTicketMessageOut(BaseModel):
    id: str
    ticket_id: str
    sender: str
    body: str
    attachments: list[dict[str, Any]] = Field(default_factory=list)
    is_new: bool = False
    created_at: datetime


class SupportTicketActivityOut(BaseModel):
    id: str
    title: str
    subtitle: str
    created_at: datetime


class SupportTicketDetailOut(SupportTicketOut):
    messages: list[SupportTicketMessageOut] = Field(default_factory=list)
    activities: list[SupportTicketActivityOut] = Field(default_factory=list)
    rating: int | None = None
    rating_comment: str = ""


class SupportTicketPatchRequest(BaseModel):
    status: Literal["Open", "In Progress", "Awaiting You", "Resolved", "Closed"] | None = None
    reason: str | None = Field(default=None, max_length=1000)
    mark_read: bool | None = None
    rating: int | None = Field(default=None, ge=1, le=5)
    rating_comment: str | None = Field(default=None, max_length=1500)


class SupportTicketsSummaryOut(BaseModel):
    total: int
    active: int
    awaiting_you: int
    resolved: int
    closed: int


class AppFeedbackCreateRequest(BaseModel):
    experience_rating: int | None = Field(default=None, ge=1, le=5)
    feedback_type: str = Field(min_length=2, max_length=64)
    module_name: str = Field(default="", max_length=80)
    subject: str = Field(default="", max_length=180)
    details: str = Field(min_length=10, max_length=4000)
    allow_follow_up: bool = False
    include_technical_info: bool = False
    device_info: dict[str, Any] = Field(default_factory=dict)
    screenshots: list[dict[str, Any]] = Field(default_factory=list)


class AppFeedbackOut(BaseModel):
    id: str
    feedback_ref: str
    experience_rating: int | None = None
    feedback_type: str
    module_name: str
    subject: str
    details: str
    allow_follow_up: bool
    include_technical_info: bool
    created_at: datetime
