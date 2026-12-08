from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import NotificationRecord, Profile
from app.schemas.models import NotificationOut

router = APIRouter(prefix="/notifications", tags=["Phase 2: Notifications"])


@router.get("", response_model=list[NotificationOut])
async def list_notifications(
    unread_only: bool = Query(default=False),
    category: str | None = Query(default=None),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[NotificationOut]:
    stmt = select(NotificationRecord).where(NotificationRecord.user_id == current_user.id)
    if unread_only:
        stmt = stmt.where(NotificationRecord.is_read.is_(False))
    if category:
        stmt = stmt.where(NotificationRecord.category == category.strip().lower())
    stmt = (
        stmt.order_by(NotificationRecord.created_at.desc())
        .offset(offset)
        .limit(limit)
    )
    items = (await db.scalars(stmt)).all()
    return [NotificationOut.model_validate(i) for i in items]


@router.get("/unread-count", response_model=dict[str, int])
async def get_unread_count(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, int]:
    count = await db.scalar(
        select(func.count(NotificationRecord.id)).where(
            NotificationRecord.user_id == current_user.id,
            NotificationRecord.is_read.is_(False),
        )
    )
    return {"unread_count": int(count or 0)}


@router.patch("/read-all", response_model=dict[str, int])
async def mark_all_read(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, int]:
    now = datetime.now(timezone.utc)
    result = await db.execute(
        update(NotificationRecord)
        .where(
            NotificationRecord.user_id == current_user.id,
            NotificationRecord.is_read.is_(False),
        )
        .values(is_read=True, read_at=now)
    )
    await db.commit()
    return {"updated": int(result.rowcount or 0)}


@router.patch("/{notification_id}/read", response_model=NotificationOut)
async def mark_notification_read(
    notification_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> NotificationOut:
    item = await db.get(NotificationRecord, notification_id)
    if item is None or item.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found"
        )
    if not item.is_read:
        item.is_read = True
        item.read_at = datetime.now(timezone.utc)
        await db.commit()
        await db.refresh(item)
    return NotificationOut.model_validate(item)


@router.delete("/{notification_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_notification(
    notification_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    item = await db.get(NotificationRecord, notification_id)
    if item is None or item.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found"
        )
    await db.delete(item)
    await db.commit()
