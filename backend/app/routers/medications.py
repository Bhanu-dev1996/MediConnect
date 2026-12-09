from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import MedicationScheduleRecord, Profile
from app.schemas.models import MedicationScheduleOut

router = APIRouter(prefix="/medications", tags=["Phase 3: Medications"])


def _to_out(rec: MedicationScheduleRecord) -> MedicationScheduleOut:
    return MedicationScheduleOut(
        id=rec.id,
        patient_id=rec.user_id,
        medication_name=rec.medication_name,
        dosage=rec.dosage,
        time_slot=rec.time_slot,
        scheduled_time_label=rec.scheduled_time_label,
        reminder_enabled=rec.reminder_enabled,
        taken_today=rec.taken_today,
    )


@router.get("", response_model=list[MedicationScheduleOut])
async def list_medications(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[MedicationScheduleOut]:
    rows = (
        await db.scalars(
            select(MedicationScheduleRecord)
            .where(MedicationScheduleRecord.user_id == current_user.id)
            .order_by(MedicationScheduleRecord.created_at.asc())
        )
    ).all()
    return [_to_out(r) for r in rows]


@router.post("/{schedule_id}/toggle-reminder", response_model=MedicationScheduleOut)
async def toggle_reminder(
    schedule_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationScheduleOut:
    rec = await db.scalar(
        select(MedicationScheduleRecord).where(
            MedicationScheduleRecord.id == schedule_id,
            MedicationScheduleRecord.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medication schedule not found.",
        )
    rec.reminder_enabled = not rec.reminder_enabled
    await db.commit()
    await db.refresh(rec)
    return _to_out(rec)


@router.post("/{schedule_id}/toggle-taken", response_model=MedicationScheduleOut)
async def toggle_taken_today(
    schedule_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationScheduleOut:
    rec = await db.scalar(
        select(MedicationScheduleRecord).where(
            MedicationScheduleRecord.id == schedule_id,
            MedicationScheduleRecord.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medication schedule not found.",
        )
    rec.taken_today = not rec.taken_today
    await db.commit()
    await db.refresh(rec)
    return _to_out(rec)
