from datetime import timezone
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user, record_audit
from app.core.email_service import (
    EmailDeliveryError,
    is_email_configured,
    send_appointment_confirmation_email,
)
from app.db.database import get_db
from app.db.models import AppointmentRecord, DoctorRecord, NotificationRecord, Profile
from app.schemas.models import (
    AppointmentCreate,
    AppointmentOut,
    AppointmentReschedule,
)

router = APIRouter(prefix="/appointments", tags=["Phase 3: Appointments"])


def _to_out(rec: AppointmentRecord) -> AppointmentOut:
    return AppointmentOut(
        id=rec.id,
        patient_id=rec.user_id,
        doctor_id=rec.doctor_id,
        doctor_name=rec.doctor_name,
        doctor_specialty=rec.doctor_specialty,
        scheduled_at=rec.scheduled_at,
        visit_type=rec.visit_type,
        status=rec.status,
        reason=rec.reason,
        fee_amount=rec.fee_amount,
    )


@router.get("", response_model=list[AppointmentOut])
async def list_appointments(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[AppointmentOut]:
    rows = (
        await db.scalars(
            select(AppointmentRecord)
            .where(AppointmentRecord.user_id == current_user.id)
            .order_by(AppointmentRecord.scheduled_at.asc())
        )
    ).all()
    return [_to_out(r) for r in rows]


@router.post("", response_model=AppointmentOut, status_code=status.HTTP_201_CREATED)
async def create_appointment(
    payload: AppointmentCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AppointmentOut:
    doctor = await db.scalar(
        select(DoctorRecord).where(DoctorRecord.id == payload.doctor_id)
    )
    if doctor is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Doctor not found.",
        )

    visit_type = payload.visit_type
    if visit_type == "video" and not doctor.supports_telehealth:
        visit_type = "in_person"

    scheduled_utc = (
        payload.scheduled_at.replace(tzinfo=timezone.utc)
        if payload.scheduled_at.tzinfo is None
        else payload.scheduled_at.astimezone(timezone.utc)
    )

    record = AppointmentRecord(
        id=f"appt-{uuid4().hex[:8]}",
        user_id=current_user.id,
        doctor_id=doctor.id,
        doctor_name=doctor.full_name,
        doctor_specialty=doctor.specialty,
        scheduled_at=scheduled_utc,
        visit_type=visit_type,
        status="confirmed",
        reason=payload.reason.strip(),
        fee_amount=doctor.consultation_fee,
    )
    db.add(record)

    db.add(
        NotificationRecord(
            user_id=current_user.id,
            title="Appointment Confirmed",
            message=(
                f"Your {visit_type.replace('_', ' ')} visit with {doctor.full_name} "
                f"on {scheduled_utc.strftime('%b %d, %I:%M %p UTC')} is confirmed."
            ),
            category="appointment",
            action_route="/appointments",
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="appointments.book",
        resource_type="appointment",
        resource_id=record.id,
    )
    await db.commit()
    await db.refresh(record)

    if is_email_configured():
        booking_ref = f"HLR-{record.id.split('-')[-1].upper()}"
        try:
            await send_appointment_confirmation_email(
                to_email=current_user.email,
                full_name=current_user.full_name,
                doctor_name=doctor.full_name,
                doctor_subtitle=f"{doctor.specialty} • {doctor.clinic_name}",
                specialty_label=f"{doctor.specialty.upper()} CONSULTATION",
                appointment_date=scheduled_utc.strftime("%a, %b %d, %Y"),
                appointment_time=scheduled_utc.strftime("%I:%M %p UTC (30 mins)"),
                visit_type="Video Consultation"
                if visit_type == "video"
                else "In-Clinic Visit",
                booking_id=booking_ref,
            )
        except EmailDeliveryError:
            pass

    return _to_out(record)


@router.patch("/{appointment_id}/reschedule", response_model=AppointmentOut)
async def reschedule_appointment(
    appointment_id: str,
    payload: AppointmentReschedule,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AppointmentOut:
    record = await db.scalar(
        select(AppointmentRecord).where(
            AppointmentRecord.id == appointment_id,
            AppointmentRecord.user_id == current_user.id,
        )
    )
    if record is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Appointment not found.",
        )

    scheduled_utc = (
        payload.scheduled_at.replace(tzinfo=timezone.utc)
        if payload.scheduled_at.tzinfo is None
        else payload.scheduled_at.astimezone(timezone.utc)
    )
    record.scheduled_at = scheduled_utc
    await record_audit(
        db,
        user_id=current_user.id,
        action="appointments.reschedule",
        resource_type="appointment",
        resource_id=record.id,
    )
    await db.commit()
    await db.refresh(record)
    return _to_out(record)


@router.post("/{appointment_id}/cancel", response_model=AppointmentOut)
async def cancel_appointment(
    appointment_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AppointmentOut:
    record = await db.scalar(
        select(AppointmentRecord).where(
            AppointmentRecord.id == appointment_id,
            AppointmentRecord.user_id == current_user.id,
        )
    )
    if record is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Appointment not found.",
        )

    record.status = "cancelled"
    await record_audit(
        db,
        user_id=current_user.id,
        action="appointments.cancel",
        resource_type="appointment",
        resource_id=record.id,
    )
    await db.commit()
    await db.refresh(record)
    return _to_out(record)
