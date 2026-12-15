from datetime import datetime, timezone
from uuid import uuid4

from sqlalchemy import (
    BigInteger,
    Boolean,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    JSON,
    String,
    Text,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.db.database import Base


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _uuid() -> str:
    return str(uuid4())


class Profile(Base):
    __tablename__ = "profiles"

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    full_name: Mapped[str] = mapped_column(String(120))
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    phone: Mapped[str] = mapped_column(String(40), default="")
    date_of_birth: Mapped[str | None] = mapped_column(String(32), nullable=True)
    gender: Mapped[str | None] = mapped_column(String(40), nullable=True)
    blood_group: Mapped[str] = mapped_column(String(16), default="O+")
    allergies: Mapped[list[str]] = mapped_column(JSON, default=list)
    avatar_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    is_email_verified: Mapped[bool] = mapped_column(Boolean, default=False)
    is_profile_completed: Mapped[bool] = mapped_column(Boolean, default=False)
    verification_otp: Mapped[str | None] = mapped_column(String(16), nullable=True)
    recovery_token: Mapped[str | None] = mapped_column(String(64), nullable=True)
    token_version: Mapped[int] = mapped_column(Integer, default=1)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class FamilyMemberRecord(Base):
    __tablename__ = "family_members"

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    full_name: Mapped[str] = mapped_column(String(120))
    relationship: Mapped[str] = mapped_column(String(60))
    blood_group: Mapped[str] = mapped_column(String(16), default="O+")
    age: Mapped[int | None] = mapped_column(Integer, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class UserPreference(Base):
    __tablename__ = "user_preferences"

    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True
    )
    theme_mode: Mapped[str] = mapped_column(String(16), default="light")
    selected_city: Mapped[str] = mapped_column(String(80), default="Austin, TX")
    appointment_reminders: Mapped[bool] = mapped_column(Boolean, default=True)
    medication_reminders: Mapped[bool] = mapped_column(Boolean, default=True)
    recent_searches: Mapped[list[str]] = mapped_column(JSON, default=list)
    recent_quick_actions: Mapped[list[str]] = mapped_column(JSON, default=list)
    text_scale: Mapped[str] = mapped_column(String(16), default="default")
    reduce_motion: Mapped[bool] = mapped_column(Boolean, default=False)
    language_code: Mapped[str] = mapped_column(String(16), default="en")
    app_lock_enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    auto_lock_timing: Mapped[str] = mapped_column(String(32), default="immediately")
    notification_preferences: Mapped[dict] = mapped_column(JSON, default=dict)
    privacy_preferences: Mapped[dict] = mapped_column(JSON, default=dict)
    version: Mapped[int] = mapped_column(Integer, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class SpecialtyRecord(Base):
    __tablename__ = "specialties"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    name: Mapped[str] = mapped_column(String(80), unique=True, index=True)
    description: Mapped[str] = mapped_column(Text)
    icon_name: Mapped[str] = mapped_column(String(60))
    is_popular: Mapped[bool] = mapped_column(Boolean, default=False)
    is_discovery_only: Mapped[bool] = mapped_column(Boolean, default=False)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)


class DoctorRecord(Base):
    __tablename__ = "doctors"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    full_name: Mapped[str] = mapped_column(String(120), index=True)
    specialty: Mapped[str] = mapped_column(String(80), index=True)
    clinic_name: Mapped[str] = mapped_column(String(160))
    clinic_address: Mapped[str] = mapped_column(String(255))
    experience_years: Mapped[int] = mapped_column(Integer)
    rating: Mapped[float] = mapped_column(Float)
    review_count: Mapped[int] = mapped_column(Integer, default=0)
    consultation_fee: Mapped[float] = mapped_column(Float)
    supports_telehealth: Mapped[bool] = mapped_column(Boolean, default=True)
    bio: Mapped[str] = mapped_column(Text)
    credentials: Mapped[list[str]] = mapped_column(JSON, default=list)
    languages: Mapped[list[str]] = mapped_column(JSON, default=list)
    available_slots: Mapped[list[str]] = mapped_column(JSON, default=list)


class DoctorSpecialty(Base):
    __tablename__ = "doctor_specialties"
    __table_args__ = (UniqueConstraint("doctor_id", "specialty_id"),)

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    doctor_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("doctors.id", ondelete="CASCADE"), index=True
    )
    specialty_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("specialties.id", ondelete="CASCADE"), index=True
    )


class FacilityRecord(Base):
    __tablename__ = "facilities"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    name: Mapped[str] = mapped_column(String(160), index=True)
    category: Mapped[str] = mapped_column(String(60), index=True)
    description: Mapped[str] = mapped_column(Text)
    address: Mapped[str] = mapped_column(String(255))
    city: Mapped[str] = mapped_column(String(80), index=True)
    distance_km: Mapped[float] = mapped_column(Float)
    rating: Mapped[float] = mapped_column(Float)
    operating_hours: Mapped[str] = mapped_column(String(160))
    phone: Mapped[str] = mapped_column(String(40))
    services: Mapped[list[str]] = mapped_column(JSON, default=list)
    specialties: Mapped[list[str]] = mapped_column(JSON, default=list)
    amenities: Mapped[list[str]] = mapped_column(JSON, default=list)


class FacilityDoctor(Base):
    __tablename__ = "facility_doctors"
    __table_args__ = (UniqueConstraint("facility_id", "doctor_id"),)

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    facility_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("facilities.id", ondelete="CASCADE"), index=True
    )
    doctor_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("doctors.id", ondelete="CASCADE"), index=True
    )


class FacilitySpecialty(Base):
    __tablename__ = "facility_specialties"
    __table_args__ = (UniqueConstraint("facility_id", "specialty_id"),)

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    facility_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("facilities.id", ondelete="CASCADE"), index=True
    )
    specialty_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("specialties.id", ondelete="CASCADE"), index=True
    )


class NotificationRecord(Base):
    __tablename__ = "notifications"

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    title: Mapped[str] = mapped_column(String(160))
    message: Mapped[str] = mapped_column(Text)
    category: Mapped[str] = mapped_column(String(48), index=True)
    is_read: Mapped[bool] = mapped_column(Boolean, default=False, index=True)
    read_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    action_route: Mapped[str | None] = mapped_column(String(160), nullable=True)
    extra_metadata: Mapped[dict] = mapped_column("metadata", JSON, default=dict)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, index=True
    )


class HealthReadingRecord(Base):
    __tablename__ = "health_readings"

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    metric_type: Mapped[str] = mapped_column(String(40), index=True)
    unit: Mapped[str] = mapped_column(String(24))
    source: Mapped[str] = mapped_column(String(40), default="self_reported")
    value: Mapped[float] = mapped_column(Float)
    secondary_value: Mapped[float | None] = mapped_column(Float, nullable=True)
    measurement_context: Mapped[str | None] = mapped_column(String(80), nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    measured_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class ArticleCategoryRecord(Base):
    __tablename__ = "article_categories"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    name: Mapped[str] = mapped_column(String(80), unique=True)
    slug: Mapped[str] = mapped_column(String(80), unique=True)


class ArticleRecord(Base):
    __tablename__ = "articles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    category_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("article_categories.id", ondelete="RESTRICT"), index=True
    )
    title: Mapped[str] = mapped_column(String(220))
    slug: Mapped[str] = mapped_column(String(220), unique=True, index=True)
    summary: Mapped[str] = mapped_column(Text)
    content: Mapped[str] = mapped_column(Text)
    cover_image_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    author_name: Mapped[str] = mapped_column(String(120))
    status: Mapped[str] = mapped_column(String(24), default="published", index=True)
    reading_time_minutes: Mapped[int] = mapped_column(Integer, default=4)
    is_featured: Mapped[bool] = mapped_column(Boolean, default=False)
    published_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class ArticleBookmarkRecord(Base):
    __tablename__ = "article_bookmarks"
    __table_args__ = (UniqueConstraint("user_id", "article_id"),)

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    article_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("articles.id", ondelete="CASCADE"), index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class AuditLogRecord(Base):
    __tablename__ = "audit_logs"

    id: Mapped[str] = mapped_column(Uuid(as_uuid=False), primary_key=True, default=_uuid)
    user_id: Mapped[str | None] = mapped_column(Uuid(as_uuid=False), nullable=True, index=True)
    action: Mapped[str] = mapped_column(String(80))
    resource_type: Mapped[str] = mapped_column(String(60))
    resource_id: Mapped[str | None] = mapped_column(String(80), nullable=True)
    occurred_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class AppointmentRecord(Base):
    __tablename__ = "appointments"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    doctor_id: Mapped[str] = mapped_column(String(36), index=True)
    doctor_name: Mapped[str] = mapped_column(String(120))
    doctor_specialty: Mapped[str] = mapped_column(String(80))
    scheduled_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    visit_type: Mapped[str] = mapped_column(String(24), default="video")
    status: Mapped[str] = mapped_column(String(24), default="confirmed", index=True)
    reason: Mapped[str] = mapped_column(Text)
    fee_amount: Mapped[float] = mapped_column(Float, default=0.0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class MedicationScheduleRecord(Base):
    __tablename__ = "medication_schedules"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    medication_name: Mapped[str] = mapped_column(String(140))
    dosage: Mapped[str] = mapped_column(String(80))
    time_slot: Mapped[str] = mapped_column(String(24), default="morning")
    scheduled_time_label: Mapped[str] = mapped_column(String(40))
    reminder_enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    taken_today: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class MedicalRecordEntry(Base):
    __tablename__ = "medical_records"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    title: Mapped[str] = mapped_column(String(180))
    category: Mapped[str] = mapped_column(String(32), index=True)
    provider_name: Mapped[str] = mapped_column(String(120))
    facility_name: Mapped[str] = mapped_column(String(160), default="Patient Uploaded")
    recorded_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    summary: Mapped[str] = mapped_column(Text)
    findings: Mapped[list[dict]] = mapped_column(JSON, default=list)
    attachment_label: Mapped[str | None] = mapped_column(String(200), nullable=True)
    notes: Mapped[str] = mapped_column(Text, default="")
    tags: Mapped[list[str]] = mapped_column(JSON, default=list)
    status: Mapped[str] = mapped_column(String(32), default="active", index=True)
    is_demo: Mapped[bool] = mapped_column(Boolean, default=False)
    version: Mapped[int] = mapped_column(Integer, default=1)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class ConsultationMessageRecord(Base):
    __tablename__ = "consultation_messages"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    appointment_id: Mapped[str] = mapped_column(String(36), index=True)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    sender: Mapped[str] = mapped_column(String(24))
    sender_name: Mapped[str] = mapped_column(String(120))
    content: Mapped[str] = mapped_column(Text)
    sent_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PrescriptionRecord(Base):
    __tablename__ = "prescriptions"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    doctor_name: Mapped[str] = mapped_column(String(120))
    medication_name: Mapped[str] = mapped_column(String(140))
    dosage: Mapped[str] = mapped_column(String(80))
    frequency: Mapped[str] = mapped_column(String(120))
    instructions: Mapped[str] = mapped_column(Text)
    refills_remaining: Mapped[int] = mapped_column(Integer, default=0)
    status: Mapped[str] = mapped_column(String(32), default="active")
    issued_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    expiry_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PaymentInvoiceRecord(Base):
    __tablename__ = "payment_invoices"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    appointment_id: Mapped[str] = mapped_column(String(36), index=True)
    title: Mapped[str] = mapped_column(String(180))
    doctor_name: Mapped[str] = mapped_column(String(120))
    amount: Mapped[float] = mapped_column(Float, default=0.0)
    method: Mapped[str] = mapped_column(String(24), default="card")
    status: Mapped[str] = mapped_column(String(24), default="paid")
    method_detail: Mapped[str | None] = mapped_column(String(120), nullable=True)
    issued_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class SupportTicketRecord(Base):
    __tablename__ = "support_tickets"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    ticket_ref: Mapped[str | None] = mapped_column(String(40), nullable=True)
    subject: Mapped[str] = mapped_column(String(180))
    category: Mapped[str] = mapped_column(String(60))
    issue_type: Mapped[str] = mapped_column(String(80), default="General Inquiry")
    status: Mapped[str] = mapped_column(String(32), default="Open")
    message: Mapped[str] = mapped_column(Text)
    last_snippet: Mapped[str] = mapped_column(Text, default="")
    unread_replies: Mapped[int] = mapped_column(Integer, default=0)
    attachment_count: Mapped[int] = mapped_column(Integer, default=0)
    device_info: Mapped[dict] = mapped_column(JSON, default=dict)
    rating: Mapped[int | None] = mapped_column(Integer, nullable=True)
    rating_comment: Mapped[str] = mapped_column(Text, default="")
    idempotency_key: Mapped[str | None] = mapped_column(String(120), nullable=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


# ---------------- Phase 3: Health Profile, Contacts, Addresses, Privacy & Help ----------------


class HealthProfileRecord(Base):
    __tablename__ = "health_profiles"

    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True
    )
    height_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    weight_kg: Mapped[float | None] = mapped_column(Float, nullable=True)
    allergy_reporting_status: Mapped[str] = mapped_column(String(24), default="not_provided")
    conditions_reporting_status: Mapped[str] = mapped_column(String(24), default="not_provided")
    surgeries_reporting_status: Mapped[str] = mapped_column(String(24), default="not_provided")
    family_reporting_status: Mapped[str] = mapped_column(String(24), default="not_provided")
    lifestyle_notes: Mapped[str] = mapped_column(Text, default="")
    version: Mapped[int] = mapped_column(Integer, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class PatientAllergyRecord(Base):
    __tablename__ = "patient_allergies"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    allergen_name: Mapped[str] = mapped_column(String(120))
    category: Mapped[str] = mapped_column(String(60), default="Environmental")
    reaction: Mapped[str] = mapped_column(String(200), default="Mild reaction")
    severity: Mapped[str] = mapped_column(String(24), default="Mild")
    notes: Mapped[str] = mapped_column(Text, default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PatientConditionRecord(Base):
    __tablename__ = "patient_conditions"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    condition_name: Mapped[str] = mapped_column(String(140))
    reported_since: Mapped[str] = mapped_column(String(32), default="2024")
    status: Mapped[str] = mapped_column(String(40), default="Ongoing")
    notes: Mapped[str] = mapped_column(Text, default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PatientSurgeryRecord(Base):
    __tablename__ = "patient_surgical_history"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    procedure_name: Mapped[str] = mapped_column(String(160))
    year: Mapped[str] = mapped_column(String(16), default="2020")
    hospital: Mapped[str] = mapped_column(String(160), default="")
    notes: Mapped[str] = mapped_column(Text, default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PatientFamilyHistoryRecord(Base):
    __tablename__ = "patient_family_history"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    condition_name: Mapped[str] = mapped_column(String(140))
    relationship: Mapped[str] = mapped_column(String(60), default="Parent")
    notes: Mapped[str] = mapped_column(Text, default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class PatientLifestyleRecord(Base):
    __tablename__ = "patient_lifestyle"

    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True
    )
    physical_activity: Mapped[str] = mapped_column(String(80), default="Prefer not to say")
    smoking_status: Mapped[str] = mapped_column(String(80), default="Prefer not to say")
    alcohol_consumption: Mapped[str] = mapped_column(String(80), default="Prefer not to say")
    dietary_preference: Mapped[str] = mapped_column(String(80), default="Prefer not to say")
    average_sleep: Mapped[str] = mapped_column(String(80), default="Prefer not to say")
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class EmergencyContactRecord(Base):
    __tablename__ = "emergency_contacts"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    full_name: Mapped[str] = mapped_column(String(120))
    relationship: Mapped[str] = mapped_column(String(60))
    phone_primary: Mapped[str] = mapped_column(String(40))
    phone_alternate: Mapped[str] = mapped_column(String(40), default="")
    email: Mapped[str] = mapped_column(String(255), default="")
    notes: Mapped[str] = mapped_column(Text, default="")
    is_primary: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class PatientAddressRecord(Base):
    __tablename__ = "patient_addresses"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    label: Mapped[str] = mapped_column(String(60))
    category: Mapped[str] = mapped_column(String(24), default="Home")
    recipient_name: Mapped[str] = mapped_column(String(120), default="")
    house_building: Mapped[str] = mapped_column(String(200))
    street_road: Mapped[str] = mapped_column(String(200), default="")
    area_locality: Mapped[str] = mapped_column(String(160), default="")
    city: Mapped[str] = mapped_column(String(100))
    state_name: Mapped[str] = mapped_column(String(100), default="")
    country: Mapped[str] = mapped_column(String(80), default="India")
    pincode: Mapped[str] = mapped_column(String(20))
    landmark: Mapped[str] = mapped_column(String(160), default="")
    phone: Mapped[str] = mapped_column(String(40), default="")
    is_default: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class PrivacyPreferenceHistoryRecord(Base):
    __tablename__ = "privacy_preference_history"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    preference_key: Mapped[str] = mapped_column(String(64))
    title: Mapped[str] = mapped_column(String(140))
    enabled: Mapped[bool] = mapped_column(Boolean)
    policy_version: Mapped[str] = mapped_column(String(32), default="Policy v2.1")
    recorded_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class DataExportRequestRecord(Base):
    __tablename__ = "data_export_requests"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    format: Mapped[str] = mapped_column(String(24), default="zip")
    format_label: Mapped[str] = mapped_column(String(60), default="ZIP Archive")
    categories: Mapped[list[str]] = mapped_column(JSON, default=list)
    categories_count: Mapped[int] = mapped_column(Integer, default=0)
    status: Mapped[str] = mapped_column(String(24), default="ready")
    size_label: Mapped[str] = mapped_column(String(32), default="1.2 MB")
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    downloaded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class AccountDeletionRequestRecord(Base):
    __tablename__ = "account_deletion_requests"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    request_ref: Mapped[str] = mapped_column(String(40), index=True)
    user_id: Mapped[str | None] = mapped_column(String(64), nullable=True)
    reason: Mapped[str | None] = mapped_column(String(160), nullable=True)
    feedback: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(32), default="completed")
    requested_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class AccountDeletionStepRecord(Base):
    __tablename__ = "account_deletion_steps"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    request_id: Mapped[str] = mapped_column(
        String(48), ForeignKey("account_deletion_requests.id", ondelete="CASCADE"), index=True
    )
    step_key: Mapped[str] = mapped_column(String(60))
    status: Mapped[str] = mapped_column(String(24), default="completed")
    detail: Mapped[str] = mapped_column(Text, default="")
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class SecurityActivityRecord(Base):
    __tablename__ = "security_activity"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    event_type: Mapped[str] = mapped_column(String(64))
    description: Mapped[str] = mapped_column(String(240))
    device_label: Mapped[str] = mapped_column(String(120), default="Healora Client")
    platform_label: Mapped[str] = mapped_column(String(80), default="Mobile / Web")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class HelpCategoryRecord(Base):
    __tablename__ = "help_categories"

    id: Mapped[str] = mapped_column(String(48), primary_key=True)
    slug: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    title: Mapped[str] = mapped_column(String(120))
    subtitle: Mapped[str] = mapped_column(String(240), default="")
    icon_name: Mapped[str] = mapped_column(String(48), default="helpCircle")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    translations: Mapped[dict] = mapped_column(JSON, default=dict)


class HelpArticleRecord(Base):
    __tablename__ = "help_articles"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    slug: Mapped[str] = mapped_column(String(96), unique=True, index=True)
    category_id: Mapped[str] = mapped_column(
        String(48), ForeignKey("help_categories.id", ondelete="CASCADE"), index=True
    )
    topic_label: Mapped[str] = mapped_column(String(120))
    title: Mapped[str] = mapped_column(String(220))
    summary: Mapped[str] = mapped_column(Text)
    body: Mapped[str] = mapped_column(Text)
    read_time: Mapped[str] = mapped_column(String(40), default="3 min read")
    updated_label: Mapped[str] = mapped_column(String(40), default="14 Dec 2026")
    content_json: Mapped[dict] = mapped_column(JSON, default=dict)
    is_popular: Mapped[bool] = mapped_column(Boolean, default=False)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class HelpFaqRecord(Base):
    __tablename__ = "help_faqs"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    category_id: Mapped[str] = mapped_column(String(48), index=True)
    topic_label: Mapped[str] = mapped_column(String(120))
    question: Mapped[str] = mapped_column(Text)
    answer: Mapped[str] = mapped_column(Text)
    translations: Mapped[dict] = mapped_column(JSON, default=dict)
    is_popular: Mapped[bool] = mapped_column(Boolean, default=False)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)


class HelpFaqFeedbackRecord(Base):
    __tablename__ = "help_faq_feedback"
    __table_args__ = (
        UniqueConstraint("faq_id", "user_id", name="uq_help_faq_feedback_user"),
    )

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    faq_id: Mapped[str] = mapped_column(
        String(64), ForeignKey("help_faqs.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    helpful: Mapped[bool] = mapped_column(Boolean)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class HelpArticleFeedbackRecord(Base):
    __tablename__ = "help_article_feedback"
    __table_args__ = (
        UniqueConstraint("article_id", "user_id", name="uq_help_article_feedback_user"),
    )

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    article_id: Mapped[str] = mapped_column(String(64), index=True)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    helpful: Mapped[bool] = mapped_column(Boolean)
    reasons: Mapped[list[str]] = mapped_column(JSON, default=list)
    comment: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class SupportTicketMessageRecord(Base):
    __tablename__ = "support_ticket_messages"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    ticket_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("support_tickets.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    sender: Mapped[str] = mapped_column(String(24), default="patient")
    body: Mapped[str] = mapped_column(Text)
    attachments: Mapped[list[dict]] = mapped_column(JSON, default=list)
    is_new: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class SupportTicketActivityRecord(Base):
    __tablename__ = "support_ticket_activities"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    ticket_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("support_tickets.id", ondelete="CASCADE"), index=True
    )
    title: Mapped[str] = mapped_column(String(160))
    subtitle: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class AppFeedbackRecord(Base):
    __tablename__ = "app_feedback"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    feedback_ref: Mapped[str] = mapped_column(String(40), index=True)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    experience_rating: Mapped[int | None] = mapped_column(Integer, nullable=True)
    feedback_type: Mapped[str] = mapped_column(String(64))
    module_name: Mapped[str] = mapped_column(String(80), default="")
    subject: Mapped[str] = mapped_column(String(180), default="")
    details: Mapped[str] = mapped_column(Text)
    allow_follow_up: Mapped[bool] = mapped_column(Boolean, default=False)
    include_technical_info: Mapped[bool] = mapped_column(Boolean, default=False)
    device_info: Mapped[dict] = mapped_column(JSON, default=dict)
    screenshots: Mapped[list[dict]] = mapped_column(JSON, default=list)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class RecordCategoryRecord(Base):
    __tablename__ = "record_categories"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    slug: Mapped[str] = mapped_column(String(48), unique=True, index=True)
    name: Mapped[str] = mapped_column(String(80))
    description: Mapped[str] = mapped_column(Text, default="")
    icon_key: Mapped[str] = mapped_column(String(48), default="fileText")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class MedicalRecordAttachmentRecord(Base):
    __tablename__ = "medical_record_attachments"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    record_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("medical_records.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    storage_path: Mapped[str] = mapped_column(String(320), unique=True)
    original_filename: Mapped[str] = mapped_column(String(240))
    mime_type: Mapped[str] = mapped_column(String(96), default="application/pdf")
    file_size_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    checksum_sha256: Mapped[str] = mapped_column(String(64), default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class RecordUploadSessionRecord(Base):
    __tablename__ = "record_upload_sessions"
    __table_args__ = (
        UniqueConstraint("user_id", "client_submission_id", name="uq_upload_session_client"),
    )

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    client_submission_id: Mapped[str] = mapped_column(String(120))
    record_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    expected_attachment_count: Mapped[int] = mapped_column(Integer, default=1)
    status: Mapped[str] = mapped_column(String(32), default="created", index=True)
    reserved_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    cleanup_status: Mapped[str] = mapped_column(String(32), default="none")
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )


class RecordUploadFileRecord(Base):
    __tablename__ = "record_upload_files"
    __table_args__ = (
        UniqueConstraint("session_id", "client_attachment_id", name="uq_upload_file_client"),
    )

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    session_id: Mapped[str] = mapped_column(
        String(48), ForeignKey("record_upload_sessions.id", ondelete="CASCADE"), index=True
    )
    client_attachment_id: Mapped[str] = mapped_column(String(120))
    file_name: Mapped[str] = mapped_column(String(240))
    mime_type: Mapped[str] = mapped_column(String(96), default="application/pdf")
    file_size_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    storage_path: Mapped[str] = mapped_column(String(320))
    checksum_sha256: Mapped[str] = mapped_column(String(64), default="")
    display_order: Mapped[int] = mapped_column(Integer, default=0)
    status: Mapped[str] = mapped_column(String(32), default="staged")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class MedicalRecordDeletionRequestRecord(Base):
    __tablename__ = "medical_record_deletion_requests"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), index=True
    )
    record_id: Mapped[str] = mapped_column(String(36), index=True)
    record_title: Mapped[str] = mapped_column(String(180), default="")
    status: Mapped[str] = mapped_column(String(32), default="pending", index=True)
    idempotency_key: Mapped[str | None] = mapped_column(String(120), nullable=True)
    staged_documents: Mapped[int] = mapped_column(Integer, default=0)
    deleted_documents: Mapped[int] = mapped_column(Integer, default=0)
    remaining_documents: Mapped[int] = mapped_column(Integer, default=0)
    staged_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    released_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    remaining_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    requested_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class MedicalRecordDeletionFileRecord(Base):
    __tablename__ = "medical_record_deletion_files"

    id: Mapped[str] = mapped_column(String(48), primary_key=True, default=_uuid)
    request_id: Mapped[str] = mapped_column(
        String(48), ForeignKey("medical_record_deletion_requests.id", ondelete="CASCADE"), index=True
    )
    storage_path: Mapped[str] = mapped_column(String(320))
    file_name: Mapped[str] = mapped_column(String(240))
    file_size_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    cleanup_status: Mapped[str] = mapped_column(String(32), default="pending")
    retry_count: Mapped[int] = mapped_column(Integer, default=0)
    confirmed_deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class PatientStorageQuotaRecord(Base):
    __tablename__ = "patient_storage_quotas"

    user_id: Mapped[str] = mapped_column(
        Uuid(as_uuid=False), ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True
    )
    quota_bytes: Mapped[int] = mapped_column(BigInteger, default=250_000_000)
    active_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    pending_cleanup_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    staged_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    reserved_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    version: Mapped[int] = mapped_column(Integer, default=1)
    last_reconciled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_utcnow, onupdate=_utcnow
    )
