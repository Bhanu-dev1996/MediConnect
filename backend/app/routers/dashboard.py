from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import (
    ArticleBookmarkRecord,
    ArticleCategoryRecord,
    ArticleRecord,
    DoctorRecord,
    FacilityRecord,
    HealthReadingRecord,
    NotificationRecord,
    Profile,
    SpecialtyRecord,
)
from app.schemas.models import (
    ArticleOut,
    DashboardPatientSummary,
    DashboardResponse,
    DoctorOut,
    FacilityOut,
    HealthReadingOut,
    SpecialtyOut,
)

router = APIRouter(prefix="/dashboard", tags=["Phase 2: Dashboard"])


@router.get("", response_model=DashboardResponse)
async def get_dashboard(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DashboardResponse:
    first_name = current_user.full_name.strip().split(" ")[0] if current_user.full_name else "Alex"

    unread = await db.scalar(
        select(func.count(NotificationRecord.id)).where(
            NotificationRecord.user_id == current_user.id,
            NotificationRecord.is_read.is_(False),
        )
    )

    all_docs = (await db.scalars(select(DoctorRecord))).all()
    doc_counts: dict[str, int] = {}
    for d in all_docs:
        doc_counts[d.specialty.lower()] = doc_counts.get(d.specialty.lower(), 0) + 1

    specs = (
        await db.scalars(
            select(SpecialtyRecord)
            .where(SpecialtyRecord.is_popular.is_(True))
            .order_by(SpecialtyRecord.sort_order.asc())
        )
    ).all()

    facs = (
        await db.scalars(
            select(FacilityRecord).order_by(FacilityRecord.distance_km.asc()).limit(3)
        )
    ).all()

    cats = (await db.scalars(select(ArticleCategoryRecord))).all()
    cat_map = {c.id: c.name for c in cats}
    bms = (
        await db.scalars(
            select(ArticleBookmarkRecord).where(
                ArticleBookmarkRecord.user_id == current_user.id
            )
        )
    ).all()
    bm_ids = {b.article_id for b in bms}
    arts = (
        await db.scalars(
            select(ArticleRecord)
            .where(ArticleRecord.status == "published")
            .order_by(ArticleRecord.is_featured.desc(), ArticleRecord.published_at.desc())
            .limit(3)
        )
    ).all()

    readings = (
        await db.scalars(
            select(HealthReadingRecord)
            .where(HealthReadingRecord.user_id == current_user.id)
            .order_by(HealthReadingRecord.measured_at.desc())
        )
    ).all()
    overview: dict[str, HealthReadingOut | None] = {
        "heart_rate": None,
        "blood_pressure": None,
        "weight": None,
    }
    for r in readings:
        if r.metric_type in overview and overview[r.metric_type] is None:
            overview[r.metric_type] = HealthReadingOut.model_validate(r)

    return DashboardResponse(
        patient=DashboardPatientSummary(
            first_name=first_name,
            avatar_url=current_user.avatar_url,
        ),
        unread_notifications=int(unread or 0),
        upcoming_appointment=None,
        specialties=[
            SpecialtyOut(
                id=s.id,
                name=s.name,
                description=s.description,
                icon_name=s.icon_name,
                is_popular=s.is_popular,
                is_discovery_only=s.is_discovery_only,
                doctor_count=doc_counts.get(s.name.lower(), 0),
            )
            for s in specs
        ],
        recommended_doctors=[
            DoctorOut.model_validate(d)
            for d in sorted(all_docs, key=lambda x: x.rating, reverse=True)[:4]
        ],
        medication_reminders=[],
        health_overview=overview,
        featured_facilities=[FacilityOut.model_validate(f) for f in facs],
        featured_articles=[
            ArticleOut(
                id=a.id,
                category_id=a.category_id,
                category_name=cat_map.get(a.category_id, "Wellness"),
                title=a.title,
                slug=a.slug,
                summary=a.summary,
                content=a.content,
                cover_image_url=a.cover_image_url,
                author_name=a.author_name,
                status=a.status,
                reading_time_minutes=a.reading_time_minutes,
                is_featured=a.is_featured,
                is_bookmarked=a.id in bm_ids,
                published_at=a.published_at,
            )
            for a in arts
        ],
    )
