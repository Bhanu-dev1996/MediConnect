from datetime import datetime
from typing import Literal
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


class PreferencesOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    theme_mode: str
    selected_city: str
    appointment_reminders: bool
    medication_reminders: bool
    recent_searches: list[str]
    recent_quick_actions: list[str]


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
RecordCategoryLiteral = Literal["lab_result", "visit_summary", "imaging", "vitals"]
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


class SupportTicketCreate(BaseModel):
    subject: str = Field(min_length=4, max_length=180)
    category: str = Field(min_length=1, max_length=60)
    message: str = Field(min_length=10, max_length=2000)


class SupportTicketOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    subject: str
    category: str
    message: str
    created_at: datetime
