from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import (
    ArticleBookmarkRecord,
    ArticleCategoryRecord,
    ArticleRecord,
    DoctorRecord,
    FacilityRecord,
    Profile,
    SpecialtyRecord,
)
from app.schemas.models import (
    ArticleOut,
    DoctorOut,
    FacilityOut,
    SearchResultsResponse,
    SearchSuggestionsResponse,
    SpecialtyOut,
)

router = APIRouter(prefix="/search", tags=["Phase 2: Global Search"])


async def _run_discovery_search(
    db: AsyncSession,
    user_id: str,
    *,
    q: str,
    specialty: str | None = None,
    telehealth_only: bool = False,
    available_only: bool = False,
    max_fee: float | None = None,
    min_experience: int | None = None,
    facility_category: str | None = None,
    max_distance_km: float | None = None,
    article_category: str | None = None,
) -> tuple[list[DoctorOut], list[SpecialtyOut], list[FacilityOut], list[ArticleOut]]:
    needle = q.strip().lower()

    all_docs = (await db.scalars(select(DoctorRecord))).all()
    all_specs = (
        await db.scalars(
            select(SpecialtyRecord).order_by(SpecialtyRecord.sort_order.asc())
        )
    ).all()
    all_facs = (await db.scalars(select(FacilityRecord))).all()
    all_cats = (await db.scalars(select(ArticleCategoryRecord))).all()
    cat_map = {c.id: c.name for c in all_cats}
    bms = (
        await db.scalars(
            select(ArticleBookmarkRecord).where(
                ArticleBookmarkRecord.user_id == user_id
            )
        )
    ).all()
    bm_ids = {b.article_id for b in bms}
    all_arts = (
        await db.scalars(
            select(ArticleRecord)
            .where(ArticleRecord.status == "published")
            .order_by(ArticleRecord.published_at.desc())
        )
    ).all()

    doc_counts: dict[str, int] = {}
    for d in all_docs:
        doc_counts[d.specialty.lower()] = doc_counts.get(d.specialty.lower(), 0) + 1

    doctors: list[DoctorOut] = []
    for d in all_docs:
        if specialty and d.specialty.lower() != specialty.strip().lower():
            continue
        if telehealth_only and not d.supports_telehealth:
            continue
        if available_only and not d.available_slots:
            continue
        if max_fee is not None and d.consultation_fee > max_fee:
            continue
        if min_experience is not None and d.experience_years < min_experience:
            continue
        if needle and not (
            needle in d.full_name.lower()
            or needle in d.specialty.lower()
            or needle in str(d.experience_years)
            or needle in d.clinic_name.lower()
        ):
            continue
        doctors.append(DoctorOut.model_validate(d))

    specialties: list[SpecialtyOut] = []
    for s in all_specs:
        if specialty and s.name.lower() != specialty.strip().lower():
            continue
        if needle and needle not in s.name.lower() and needle not in s.description.lower():
            continue
        specialties.append(
            SpecialtyOut(
                id=s.id,
                name=s.name,
                description=s.description,
                icon_name=s.icon_name,
                is_popular=s.is_popular,
                is_discovery_only=s.is_discovery_only,
                doctor_count=doc_counts.get(s.name.lower(), 0),
            )
        )

    facilities: list[FacilityOut] = []
    for f in all_facs:
        if facility_category and f.category.lower() != facility_category.strip().lower():
            continue
        if max_distance_km is not None and f.distance_km > max_distance_km:
            continue
        if needle and not (
            needle in f.name.lower()
            or needle in f.category.lower()
            or any(needle in svc.lower() for svc in (f.services or []))
        ):
            continue
        facilities.append(FacilityOut.model_validate(f))

    articles: list[ArticleOut] = []
    for a in all_arts:
        cname = cat_map.get(a.category_id, "Wellness")
        if article_category and cname.lower() != article_category.strip().lower():
            continue
        if needle and not (
            needle in a.title.lower()
            or needle in a.summary.lower()
            or needle in cname.lower()
        ):
            continue
        articles.append(
            ArticleOut(
                id=a.id,
                category_id=a.category_id,
                category_name=cname,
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
        )

    return doctors, specialties, facilities, articles


@router.get("/suggestions", response_model=SearchSuggestionsResponse)
async def get_search_suggestions(
    q: str = Query(default="", max_length=100),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SearchSuggestionsResponse:
    if len(q.strip()) < 2:
        return SearchSuggestionsResponse(
            doctors=[], specialties=[], facilities=[], articles=[]
        )
    docs, specs, facs, arts = await _run_discovery_search(
        db, current_user.id, q=q
    )
    return SearchSuggestionsResponse(
        doctors=docs[:5],
        specialties=specs[:5],
        facilities=facs[:5],
        articles=arts[:5],
    )


@router.get("", response_model=SearchResultsResponse)
async def search_results(
    q: str = Query(default="", max_length=100),
    specialty: str | None = Query(default=None),
    telehealth_only: bool = Query(default=False),
    available_only: bool = Query(default=False),
    max_fee: float | None = Query(default=None, ge=0),
    min_experience: int | None = Query(default=None, ge=0),
    facility_category: str | None = Query(default=None),
    max_distance_km: float | None = Query(default=None, ge=0),
    article_category: str | None = Query(default=None),
    sort: str = Query(default="relevance", pattern="^(relevance|rating|fee_low|distance)$"),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SearchResultsResponse:
    docs, specs, facs, arts = await _run_discovery_search(
        db,
        current_user.id,
        q=q,
        specialty=specialty,
        telehealth_only=telehealth_only,
        available_only=available_only,
        max_fee=max_fee,
        min_experience=min_experience,
        facility_category=facility_category,
        max_distance_km=max_distance_km,
        article_category=article_category,
    )

    if sort == "rating":
        docs.sort(key=lambda x: x.rating, reverse=True)
        facs.sort(key=lambda x: x.rating, reverse=True)
    elif sort == "fee_low":
        docs.sort(key=lambda x: x.consultation_fee)
    elif sort == "distance":
        facs.sort(key=lambda x: x.distance_km)

    return SearchResultsResponse(
        query=q.strip(),
        doctors=docs,
        specialties=specs,
        facilities=facs,
        articles=arts,
        counts={
            "all": len(docs) + len(specs) + len(facs) + len(arts),
            "doctors": len(docs),
            "specialties": len(specs),
            "facilities": len(facs),
            "articles": len(arts),
        },
    )
