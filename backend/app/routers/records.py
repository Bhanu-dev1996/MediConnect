from datetime import datetime, timezone
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user, record_audit
from app.db.database import get_db
from app.db.models import MedicalRecordEntry, Profile
from app.schemas.models import (
    MedicalRecordCreate,
    MedicalRecordOut,
    MedicalRecordUpdate,
    RecordFindingSchema,
)

router = APIRouter(prefix="/records", tags=["Phase 3: Medical Records"])


def _to_out(rec: MedicalRecordEntry) -> MedicalRecordOut:
    findings = [
        RecordFindingSchema.model_validate(item) for item in (rec.findings or [])
    ]
    return MedicalRecordOut(
        id=rec.id,
        patient_id=rec.user_id,
        title=rec.title,
        category=rec.category,
        provider_name=rec.provider_name,
        facility_name=rec.facility_name,
        recorded_date=rec.recorded_date,
        summary=rec.summary,
        findings=findings,
        attachment_label=rec.attachment_label,
    )


@router.get("", response_model=list[MedicalRecordOut])
async def list_records(
    category: str | None = Query(default=None),
    q: str = Query(default=""),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[MedicalRecordOut]:
    stmt = (
        select(MedicalRecordEntry)
        .where(MedicalRecordEntry.user_id == current_user.id)
        .order_by(MedicalRecordEntry.recorded_date.desc())
    )
    if category:
        stmt = stmt.where(MedicalRecordEntry.category == category)

    rows = (await db.scalars(stmt)).all()
    query = q.strip().lower()
    if query:
        rows = [
            r
            for r in rows
            if query in r.title.lower()
            or query in r.provider_name.lower()
            or query in r.facility_name.lower()
            or query in r.category.lower()
            or query in (r.attachment_label or "").lower()
            or query in r.summary.lower()
        ]
    return [_to_out(r) for r in rows]


@router.get("/{record_id}", response_model=MedicalRecordOut)
async def get_record(
    record_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medical record not found.",
        )
    return _to_out(rec)


@router.post("", response_model=MedicalRecordOut, status_code=status.HTTP_201_CREATED)
async def create_record(
    payload: MedicalRecordCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    recorded_at = payload.recorded_date or datetime.now(timezone.utc)
    if recorded_at.tzinfo is None:
        recorded_at = recorded_at.replace(tzinfo=timezone.utc)

    rec = MedicalRecordEntry(
        id=f"rec-{uuid4().hex[:8]}",
        user_id=current_user.id,
        title=payload.title.strip(),
        category=payload.category,
        provider_name=payload.provider_name.strip(),
        facility_name=(payload.facility_name or "").strip() or "Patient Uploaded",
        recorded_date=recorded_at,
        summary=payload.summary.strip(),
        findings=[f.model_dump() for f in payload.findings],
        attachment_label=(payload.attachment_label or "").strip() or None,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="records.create",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _to_out(rec)


@router.put("/{record_id}", response_model=MedicalRecordOut)
async def update_record(
    record_id: str,
    payload: MedicalRecordUpdate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medical record not found.",
        )

    recorded_at = (
        payload.recorded_date.replace(tzinfo=timezone.utc)
        if payload.recorded_date.tzinfo is None
        else payload.recorded_date.astimezone(timezone.utc)
    )
    rec.title = payload.title.strip()
    rec.category = payload.category
    rec.provider_name = payload.provider_name.strip()
    rec.facility_name = (payload.facility_name or "").strip() or "Patient Uploaded"
    rec.recorded_date = recorded_at
    rec.summary = payload.summary.strip()
    if payload.findings is not None:
        rec.findings = [f.model_dump() for f in payload.findings]
    if payload.attachment_label is not None:
        rec.attachment_label = payload.attachment_label.strip() or None

    await record_audit(
        db,
        user_id=current_user.id,
        action="records.update",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _to_out(rec)


@router.delete("/{record_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_record(
    record_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medical record not found.",
        )

    await record_audit(
        db,
        user_id=current_user.id,
        action="records.delete",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.delete(rec)
    await db.commit()
