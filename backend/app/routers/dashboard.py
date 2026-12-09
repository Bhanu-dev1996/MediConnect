from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import (
    AppointmentRecord,
    ArticleBookmarkRecord,
    ArticleCategoryRecord,
    ArticleRecord,
    DoctorRecord,
    FacilityRecord,
    HealthReadingRecord,
    MedicationScheduleRecord,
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

    next_appt = await db.scalar(
        select(AppointmentRecord)
        .where(
            AppointmentRecord.user_id == current_user.id,
            AppointmentRecord.status.in_(("confirmed", "in_progress")),
        )
        .order_by(AppointmentRecord.scheduled_at.asc())
        .limit(1)
    )
    meds = (
        await db.scalars(
            select(MedicationScheduleRecord)
            .where(MedicationScheduleRecord.user_id == current_user.id)
            .order_by(MedicationScheduleRecord.created_at.asc())
        )
    ).all()

    return DashboardResponse(
        patient=DashboardPatientSummary(
            first_name=first_name,
            avatar_url=current_user.avatar_url,
        ),
        unread_notifications=int(unread or 0),
        upcoming_appointment={
            "id": next_appt.id,
            "patient_id": next_appt.user_id,
            "doctor_id": next_appt.doctor_id,
            "doctor_name": next_appt.doctor_name,
            "doctor_specialty": next_appt.doctor_specialty,
            "scheduled_at": next_appt.scheduled_at.isoformat(),
            "visit_type": next_appt.visit_type,
            "status": next_appt.status,
            "reason": next_appt.reason,
            "fee_amount": next_appt.fee_amount,
        }
        if next_appt
        else None,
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
        medication_reminders=[
            {
                "id": m.id,
                "patient_id": m.user_id,
                "medication_name": m.medication_name,
                "dosage": m.dosage,
                "time_slot": m.time_slot,
                "scheduled_time_label": m.scheduled_time_label,
                "reminder_enabled": m.reminder_enabled,
                "taken_today": m.taken_today,
            }
            for m in meds
        ],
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
