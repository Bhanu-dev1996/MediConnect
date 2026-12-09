from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import AppointmentRecord, ConsultationMessageRecord, Profile
from app.schemas.models import (
    ConsultationDoctorReplyCreate,
    ConsultationMessageCreate,
    ConsultationMessageOut,
)

router = APIRouter(prefix="/consultations", tags=["Phase 3: Consultations"])


async def _ensure_appointment(
    db: AsyncSession, appointment_id: str, user_id: str
) -> AppointmentRecord:
    appt = await db.scalar(
        select(AppointmentRecord).where(
            AppointmentRecord.id == appointment_id,
            AppointmentRecord.user_id == user_id,
        )
    )
    if appt is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Appointment not found.",
        )
    return appt


@router.get("/{appointment_id}/messages", response_model=list[ConsultationMessageOut])
async def list_messages(
    appointment_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ConsultationMessageOut]:
    appt = await _ensure_appointment(db, appointment_id, current_user.id)
    rows = (
        await db.scalars(
            select(ConsultationMessageRecord)
            .where(
                ConsultationMessageRecord.appointment_id == appointment_id,
                ConsultationMessageRecord.user_id == current_user.id,
            )
            .order_by(ConsultationMessageRecord.sent_at.asc())
        )
    ).all()

    if not rows:
        welcome_msg = ConsultationMessageRecord(
            id=f"msg-{uuid4().hex[:8]}",
            appointment_id=appointment_id,
            user_id=current_user.id,
            sender="system",
            sender_name="Healora",
            content=f"Simulated telehealth room ready for {appt.doctor_name}.",
        )
        db.add(welcome_msg)
        await db.commit()
        await db.refresh(welcome_msg)
        rows = [welcome_msg]

    return [ConsultationMessageOut.model_validate(r) for r in rows]


@router.post(
    "/{appointment_id}/messages",
    response_model=ConsultationMessageOut,
    status_code=status.HTTP_201_CREATED,
)
async def send_patient_message(
    appointment_id: str,
    payload: ConsultationMessageCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ConsultationMessageOut:
    await _ensure_appointment(db, appointment_id, current_user.id)
    msg = ConsultationMessageRecord(
        id=f"msg-{uuid4().hex[:8]}",
        appointment_id=appointment_id,
        user_id=current_user.id,
        sender="patient",
        sender_name=payload.sender_name.strip(),
        content=payload.content.strip(),
    )
    db.add(msg)
    await db.commit()
    await db.refresh(msg)
    return ConsultationMessageOut.model_validate(msg)


@router.post(
    "/{appointment_id}/doctor-reply",
    response_model=ConsultationMessageOut,
    status_code=status.HTTP_201_CREATED,
)
async def generate_doctor_reply(
    appointment_id: str,
    payload: ConsultationDoctorReplyCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ConsultationMessageOut:
    await _ensure_appointment(db, appointment_id, current_user.id)
    patient_text = payload.patient_message.lower()
    if "prescription" in patient_text or "refill" in patient_text:
        reply_text = (
            "I've noted your medication question in this simulated visit. "
            "Check your Prescriptions tab after our session for updated instructions."
        )
    elif "pain" in patient_text or "fever" in patient_text or "symptom" in patient_text:
        reply_text = (
            "Thank you for sharing those symptom details. Keep tracking your readings "
            "in Health Overview and let's review duration and severity together."
        )
    else:
        reply_text = (
            "Got it — thank you for updating me. Everything looks steady for this "
            "simulated follow-up. Let me know if you have any other questions."
        )

    msg = ConsultationMessageRecord(
        id=f"msg-{uuid4().hex[:8]}",
        appointment_id=appointment_id,
        user_id=current_user.id,
        sender="doctor",
        sender_name=payload.doctor_name.strip(),
        content=reply_text,
    )
    db.add(msg)
    await db.commit()
    await db.refresh(msg)
    return ConsultationMessageOut.model_validate(msg)
