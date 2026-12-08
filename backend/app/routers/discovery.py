from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user
from app.db.database import get_db
from app.db.models import (
    DoctorRecord,
    FacilityDoctor,
    FacilityRecord,
    Profile,
    SpecialtyRecord,
)
from app.schemas.models import DoctorOut, FacilityOut, SpecialtyOut

router = APIRouter(tags=["Phase 2: Discovery"])


@router.get("/specialties", response_model=list[SpecialtyOut])
async def list_specialties(
    q: str = Query(default="", max_length=80),
    popular_only: bool = Query(default=False),
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[SpecialtyOut]:
    specs = (
        await db.scalars(
            select(SpecialtyRecord).order_by(SpecialtyRecord.sort_order.asc())
        )
    ).all()
    docs = (await db.scalars(select(DoctorRecord))).all()
    counts: dict[str, int] = {}
    for d in docs:
        counts[d.specialty.lower()] = counts.get(d.specialty.lower(), 0) + 1

    needle = q.strip().lower()
    result: list[SpecialtyOut] = []
    for sp in specs:
        if popular_only and not sp.is_popular:
            continue
        if needle and needle not in sp.name.lower() and needle not in sp.description.lower():
            continue
        result.append(
            SpecialtyOut(
                id=sp.id,
                name=sp.name,
                description=sp.description,
                icon_name=sp.icon_name,
                is_popular=sp.is_popular,
                is_discovery_only=sp.is_discovery_only,
                doctor_count=counts.get(sp.name.lower(), 0),
            )
        )
    return result


@router.get("/specialties/{specialty_id}", response_model=SpecialtyOut)
async def get_specialty(
    specialty_id: str,
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SpecialtyOut:
    sp = await db.get(SpecialtyRecord, specialty_id)
    if sp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Specialty not found"
        )
    docs = (
        await db.scalars(
            select(DoctorRecord).where(DoctorRecord.specialty == sp.name)
        )
    ).all()
    return SpecialtyOut(
        id=sp.id,
        name=sp.name,
        description=sp.description,
        icon_name=sp.icon_name,
        is_popular=sp.is_popular,
        is_discovery_only=sp.is_discovery_only,
        doctor_count=len(docs),
    )


@router.get("/doctors", response_model=list[DoctorOut])
async def list_doctors(
    q: str = Query(default="", max_length=100),
    specialty: str | None = Query(default=None),
    telehealth_only: bool = Query(default=False),
    available_only: bool = Query(default=False),
    max_fee: float | None = Query(default=None, ge=0),
    min_experience: int | None = Query(default=None, ge=0),
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DoctorOut]:
    docs = (await db.scalars(select(DoctorRecord))).all()
    needle = q.strip().lower()
    out: list[DoctorOut] = []
    for d in docs:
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
            or needle in d.clinic_name.lower()
        ):
            continue
        out.append(DoctorOut.model_validate(d))
    return out


@router.get("/doctors/{doctor_id}", response_model=DoctorOut)
async def get_doctor(
    doctor_id: str,
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DoctorOut:
    doc = await db.get(DoctorRecord, doctor_id)
    if doc is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Doctor not found"
        )
    return DoctorOut.model_validate(doc)


@router.get("/facilities", response_model=list[FacilityOut])
async def list_facilities(
    q: str = Query(default="", max_length=100),
    category: str | None = Query(default=None),
    city: str | None = Query(default=None),
    max_distance_km: float | None = Query(default=None, ge=0),
    sort: str = Query(default="nearest", pattern="^(nearest|highest_rated|alphabetical)$"),
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[FacilityOut]:
    items = (await db.scalars(select(FacilityRecord))).all()
    needle = q.strip().lower()
    filtered = []
    for f in items:
        if category and f.category.lower() != category.strip().lower():
            continue
        if city and f.city.lower() != city.strip().lower():
            continue
        if max_distance_km is not None and f.distance_km > max_distance_km:
            continue
        if needle and not (
            needle in f.name.lower()
            or needle in f.category.lower()
            or any(needle in s.lower() for s in (f.services or []))
            or any(needle in sp.lower() for sp in (f.specialties or []))
        ):
            continue
        filtered.append(FacilityOut.model_validate(f))

    if sort == "highest_rated":
        filtered.sort(key=lambda x: x.rating, reverse=True)
    elif sort == "alphabetical":
        filtered.sort(key=lambda x: x.name)
    else:
        filtered.sort(key=lambda x: x.distance_km)
    return filtered


@router.get("/facilities/{facility_id}", response_model=FacilityOut)
async def get_facility(
    facility_id: str,
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FacilityOut:
    fac = await db.get(FacilityRecord, facility_id)
    if fac is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Facility not found"
        )
    return FacilityOut.model_validate(fac)


@router.get("/facilities/{facility_id}/doctors", response_model=list[DoctorOut])
async def get_facility_doctors(
    facility_id: str,
    _: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DoctorOut]:
    fac = await db.get(FacilityRecord, facility_id)
    if fac is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Facility not found"
        )
    links = (
        await db.scalars(
            select(FacilityDoctor).where(FacilityDoctor.facility_id == facility_id)
        )
    ).all()
    doctor_ids = {link.doctor_id for link in links}
    all_docs = (await db.scalars(select(DoctorRecord))).all()
    matched = [
        DoctorOut.model_validate(d)
        for d in all_docs
        if d.id in doctor_ids or d.specialty in (fac.specialties or [])
    ]
    return matched
