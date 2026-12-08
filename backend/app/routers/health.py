from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import HealthReadingRecord, Profile
from app.schemas.models import (
    HealthReadingCreate,
    HealthReadingOut,
    HealthReadingUpdate,
)

router = APIRouter(prefix="/health", tags=["Phase 2: Health Overview"])

ALL_METRICS = (
    "heart_rate",
    "blood_pressure",
    "weight",
    "blood_oxygen",
    "temperature",
    "glucose",
)


@router.get("/overview", response_model=dict[str, HealthReadingOut | None])
async def get_health_overview(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, HealthReadingOut | None]:
    items = (
        await db.scalars(
            select(HealthReadingRecord)
            .where(HealthReadingRecord.user_id == current_user.id)
            .order_by(HealthReadingRecord.measured_at.desc())
        )
    ).all()
    latest: dict[str, HealthReadingOut | None] = {m: None for m in ALL_METRICS}
    for row in items:
        if row.metric_type in latest and latest[row.metric_type] is None:
            latest[row.metric_type] = HealthReadingOut.model_validate(row)
    return latest


@router.get("/readings", response_model=list[HealthReadingOut])
async def list_health_readings(
    metric_type: str | None = Query(default=None),
    range_days: int | None = Query(default=None, ge=1, le=365),
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[HealthReadingOut]:
    stmt = select(HealthReadingRecord).where(
        HealthReadingRecord.user_id == current_user.id
    )
    if metric_type:
        stmt = stmt.where(HealthReadingRecord.metric_type == metric_type.strip())
    if range_days is not None:
        cutoff = datetime.now(timezone.utc) - timedelta(days=range_days)
        stmt = stmt.where(HealthReadingRecord.measured_at >= cutoff)
    stmt = (
        stmt.order_by(HealthReadingRecord.measured_at.desc())
        .offset(offset)
        .limit(limit)
    )
    rows = (await db.scalars(stmt)).all()
    return [HealthReadingOut.model_validate(r) for r in rows]


@router.post(
    "/readings",
    response_model=HealthReadingOut,
    status_code=status.HTTP_201_CREATED,
)
async def add_health_reading(
    payload: HealthReadingCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> HealthReadingOut:
    row = HealthReadingRecord(
        user_id=current_user.id,
        metric_type=payload.metric_type,
        unit=payload.unit,
        source="self_reported",
        value=payload.value,
        secondary_value=payload.secondary_value,
        measurement_context=payload.measurement_context,
        notes=payload.notes,
        measured_at=payload.measured_at or datetime.now(timezone.utc),
    )
    db.add(row)
    await db.commit()
    await db.refresh(row)
    return HealthReadingOut.model_validate(row)


@router.patch("/readings/{reading_id}", response_model=HealthReadingOut)
async def update_health_reading(
    reading_id: str,
    payload: HealthReadingUpdate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> HealthReadingOut:
    row = await db.get(HealthReadingRecord, reading_id)
    if row is None or row.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Health reading not found"
        )
    new_val = payload.value if payload.value is not None else row.value
    new_sec = (
        payload.secondary_value
        if payload.secondary_value is not None
        else row.secondary_value
    )
    if row.metric_type == "blood_pressure":
        if new_sec is None or new_sec >= new_val:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Diastolic pressure must be lower than systolic pressure",
            )
    if row.metric_type == "blood_oxygen" and new_val > 100:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Blood oxygen cannot exceed 100%",
        )
    row.value = new_val
    row.secondary_value = new_sec
    if payload.measurement_context is not None:
        row.measurement_context = payload.measurement_context
    if payload.notes is not None:
        row.notes = payload.notes
    await db.commit()
    await db.refresh(row)
    return HealthReadingOut.model_validate(row)


@router.delete("/readings/{reading_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_health_reading(
    reading_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    row = await db.get(HealthReadingRecord, reading_id)
    if row is None or row.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Health reading not found"
        )
    await db.delete(row)
    await db.commit()
