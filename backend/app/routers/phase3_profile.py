from datetime import datetime, timedelta, timezone
import json
from urllib.parse import quote
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from fastapi.responses import JSONResponse
import httpx
from sqlalchemy import delete, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import get_current_user, record_audit
from app.core.security import create_access_token, decode_token, verify_password
from app.db.database import get_db
from app.db.models import (
    AccountDeletionRequestRecord,
    AccountDeletionStepRecord,
    AppointmentRecord,
    DataExportRequestRecord,
    EmergencyContactRecord,
    HealthProfileRecord,
    MedicationScheduleRecord,
    PatientAddressRecord,
    PatientAllergyRecord,
    PatientConditionRecord,
    PatientFamilyHistoryRecord,
    PatientLifestyleRecord,
    PatientSurgeryRecord,
    PrivacyPreferenceHistoryRecord,
    Profile,
    SecurityActivityRecord,
    UserPreference,
)
from app.schemas.models import (
    AccountDeletionAuthorizeOut,
    AccountDeletionAuthorizeRequest,
    AccountDeletionExecuteRequest,
    AccountDeletionResultOut,
    AccountDeletionStepOut,
    AccountDeletionSummaryOut,
    AccountStatusOut,
    AllergyDetailIn,
    ConditionItemIn,
    DataExportCreateRequest,
    DataExportOut,
    EmergencyContactOut,
    EmergencyContactPayload,
    FamilyHistoryItemIn,
    HealthProfileOut,
    HealthProfilePayload,
    PatientAddressOut,
    PatientAddressPayload,
    PrivacyHistoryItemOut,
    ProfileCompletionOut,
    SecurityActivityOut,
    SurgeryItemIn,
)

router = APIRouter(tags=["Phase 3: Profile, Health, Contacts, Addresses & Privacy"])

MAX_EMERGENCY_CONTACTS = 5
MAX_ADDRESSES = 5


def _ec_out(rec: EmergencyContactRecord) -> EmergencyContactOut:
    return EmergencyContactOut(
        id=rec.id,
        name=rec.full_name,
        relationship=rec.relationship,
        phone=rec.phone_primary,
        alternate_phone=rec.phone_alternate,
        email=rec.email,
        notes=rec.notes,
        is_primary=rec.is_primary,
        created_at=rec.created_at,
        updated_at=rec.updated_at,
    )


def _addr_out(rec: PatientAddressRecord) -> PatientAddressOut:
    return PatientAddressOut(
        id=rec.id,
        label=rec.label,
        category=rec.category,
        recipient_name=rec.recipient_name,
        address_line=rec.house_building,
        street_road=rec.street_road,
        area_locality=rec.area_locality,
        city=rec.city,
        state_name=rec.state_name,
        country=rec.country,
        pincode=rec.pincode,
        landmark=rec.landmark,
        phone=rec.phone,
        is_default=rec.is_default,
        created_at=rec.created_at,
        updated_at=rec.updated_at,
    )


async def _build_health_profile_out(
    db: AsyncSession,
    user: Profile,
) -> HealthProfileOut:
    hp = await db.get(HealthProfileRecord, user.id)
    lifestyle = await db.get(PatientLifestyleRecord, user.id)

    allergies_rows = (
        await db.scalars(
            select(PatientAllergyRecord)
            .where(PatientAllergyRecord.user_id == user.id)
            .order_by(PatientAllergyRecord.sort_order.asc())
        )
    ).all()
    conditions_rows = (
        await db.scalars(
            select(PatientConditionRecord)
            .where(PatientConditionRecord.user_id == user.id)
            .order_by(PatientConditionRecord.sort_order.asc())
        )
    ).all()
    surgeries_rows = (
        await db.scalars(
            select(PatientSurgeryRecord)
            .where(PatientSurgeryRecord.user_id == user.id)
            .order_by(PatientSurgeryRecord.sort_order.asc())
        )
    ).all()
    family_rows = (
        await db.scalars(
            select(PatientFamilyHistoryRecord)
            .where(PatientFamilyHistoryRecord.user_id == user.id)
            .order_by(PatientFamilyHistoryRecord.sort_order.asc())
        )
    ).all()

    allergies = [
        AllergyDetailIn(
            name=r.allergen_name,
            category=r.category,
            reaction=r.reaction,
            severity=r.severity if r.severity in ("Mild", "Moderate", "Severe") else "Mild",
            notes=r.notes,
        )
        for r in allergies_rows
    ]
    if not allergies and hp is None and user.allergies:
        allergies = [AllergyDetailIn(name=a) for a in user.allergies if a.strip()]

    allergy_status = hp.allergy_reporting_status if hp is not None else (
        "yes" if allergies else "not_provided"
    )

    return HealthProfileOut(
        blood_group=user.blood_group or "O+",
        height_cm=hp.height_cm if hp else None,
        weight_kg=hp.weight_kg if hp else None,
        no_known_allergies_confirmed=(allergy_status == "no_known"),
        allergies=allergies,
        conditions_reporting_status=hp.conditions_reporting_status if hp else "not_provided",
        conditions=[
            ConditionItemIn(
                name=r.condition_name,
                reported_since=r.reported_since,
                status=r.status,
                notes=r.notes,
            )
            for r in conditions_rows
        ],
        surgeries_reporting_status=hp.surgeries_reporting_status if hp else "not_provided",
        surgeries=[
            SurgeryItemIn(
                name=r.procedure_name,
                year=r.year,
                hospital=r.hospital,
                notes=r.notes,
            )
            for r in surgeries_rows
        ],
        family_reporting_status=hp.family_reporting_status if hp else "not_provided",
        family_history=[
            FamilyHistoryItemIn(
                condition=r.condition_name,
                relationship=r.relationship,
                notes=r.notes,
            )
            for r in family_rows
        ],
        physical_activity=lifestyle.physical_activity if lifestyle else "Prefer not to say",
        smoking_status=lifestyle.smoking_status if lifestyle else "Prefer not to say",
        alcohol_consumption=lifestyle.alcohol_consumption if lifestyle else "Prefer not to say",
        dietary_preference=lifestyle.dietary_preference if lifestyle else "Prefer not to say",
        average_sleep=lifestyle.average_sleep if lifestyle else "Prefer not to say",
        lifestyle_notes=hp.lifestyle_notes if hp else "",
        version=hp.version if hp else 1,
        last_updated=hp.updated_at if hp else user.updated_at,
    )


# ---------------- Profile Completion ----------------


@router.get("/profile/completion", response_model=ProfileCompletionOut)
async def get_profile_completion(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ProfileCompletionOut:
    completed: list[str] = []
    missing: list[str] = []

    if current_user.full_name.strip() and current_user.email.strip():
        completed.append("identity")
    else:
        missing.append("identity")

    if current_user.phone.strip():
        completed.append("phone")
    else:
        missing.append("phone")

    if current_user.blood_group.strip():
        completed.append("blood_group")
    else:
        missing.append("blood_group")

    if current_user.gender and current_user.gender.strip() and current_user.gender != "Prefer not to say":
        completed.append("gender")
    else:
        missing.append("gender")

    ec_count = (
        await db.scalar(
            select(func.count(EmergencyContactRecord.id)).where(
                EmergencyContactRecord.user_id == current_user.id
            )
        )
    ) or 0
    addr_count = (
        await db.scalar(
            select(func.count(PatientAddressRecord.id)).where(
                PatientAddressRecord.user_id == current_user.id
            )
        )
    ) or 0
    hp = await db.get(HealthProfileRecord, current_user.id)

    if (
        (current_user.avatar_url and current_user.avatar_url.strip())
        or current_user.allergies
        or ec_count > 0
        or hp is not None
    ):
        completed.append("health_or_avatar")
    else:
        missing.append("health_or_avatar")

    percent = max(20, min(100, len(completed) * 20))
    return ProfileCompletionOut(
        percent=percent,
        completed_fields=completed,
        missing_fields=missing,
        emergency_contacts_count=int(ec_count),
        addresses_count=int(addr_count),
        has_health_profile=hp is not None,
    )


# ---------------- Health Profile ----------------


@router.get("/health-profile", response_model=HealthProfileOut)
async def get_health_profile(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> HealthProfileOut:
    return await _build_health_profile_out(db, current_user)


@router.put("/health-profile", response_model=HealthProfileOut)
async def upsert_health_profile(
    payload: HealthProfilePayload,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> HealthProfileOut:
    hp = await db.get(HealthProfileRecord, current_user.id)
    if hp is not None and payload.expected_version is not None and hp.version != payload.expected_version:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Health profile was updated elsewhere. Please refresh and try again.",
        )

    now = datetime.now(timezone.utc)
    if hp is None:
        hp = HealthProfileRecord(user_id=current_user.id, version=1, updated_at=now)
        db.add(hp)
    else:
        hp.version += 1
        hp.updated_at = now

    hp.height_cm = payload.height_cm
    hp.weight_kg = payload.weight_kg
    hp.allergy_reporting_status = (
        "no_known"
        if payload.no_known_allergies_confirmed
        else ("yes" if payload.allergies else "not_provided")
    )
    hp.conditions_reporting_status = (
        "yes"
        if payload.conditions_reporting_status == "yes" and payload.conditions
        else ("none" if payload.conditions_reporting_status == "none" else "not_provided")
    )
    hp.surgeries_reporting_status = (
        "yes"
        if payload.surgeries_reporting_status == "yes" and payload.surgeries
        else ("none" if payload.surgeries_reporting_status == "none" else "not_provided")
    )
    hp.family_reporting_status = (
        "yes"
        if payload.family_reporting_status == "yes" and payload.family_history
        else ("none" if payload.family_reporting_status == "none" else "not_provided")
    )
    hp.lifestyle_notes = payload.lifestyle_notes.strip()

    if payload.blood_group and payload.blood_group.strip():
        current_user.blood_group = payload.blood_group.strip()

    allergies_to_save = [] if payload.no_known_allergies_confirmed else payload.allergies
    current_user.allergies = [a.name.strip() for a in allergies_to_save if a.name.strip()]

    # Replace normalized child rows atomically
    await db.execute(delete(PatientAllergyRecord).where(PatientAllergyRecord.user_id == current_user.id))
    for idx, alg in enumerate(allergies_to_save):
        db.add(
            PatientAllergyRecord(
                id=f"alg-{uuid4().hex[:10]}",
                user_id=current_user.id,
                allergen_name=alg.name.strip(),
                category=alg.category.strip(),
                reaction=alg.reaction.strip(),
                severity=alg.severity,
                notes=alg.notes.strip(),
                sort_order=idx,
            )
        )

    await db.execute(delete(PatientConditionRecord).where(PatientConditionRecord.user_id == current_user.id))
    if hp.conditions_reporting_status == "yes":
        for idx, cond in enumerate(payload.conditions):
            db.add(
                PatientConditionRecord(
                    id=f"cond-{uuid4().hex[:10]}",
                    user_id=current_user.id,
                    condition_name=cond.name.strip(),
                    reported_since=cond.reported_since.strip(),
                    status=cond.status.strip(),
                    notes=cond.notes.strip(),
                    sort_order=idx,
                )
            )

    await db.execute(delete(PatientSurgeryRecord).where(PatientSurgeryRecord.user_id == current_user.id))
    if hp.surgeries_reporting_status == "yes":
        for idx, surg in enumerate(payload.surgeries):
            db.add(
                PatientSurgeryRecord(
                    id=f"surg-{uuid4().hex[:10]}",
                    user_id=current_user.id,
                    procedure_name=surg.name.strip(),
                    year=surg.year.strip(),
                    hospital=surg.hospital.strip(),
                    notes=surg.notes.strip(),
                    sort_order=idx,
                )
            )

    await db.execute(delete(PatientFamilyHistoryRecord).where(PatientFamilyHistoryRecord.user_id == current_user.id))
    if hp.family_reporting_status == "yes":
        for idx, fh in enumerate(payload.family_history):
            db.add(
                PatientFamilyHistoryRecord(
                    id=f"famh-{uuid4().hex[:10]}",
                    user_id=current_user.id,
                    condition_name=fh.condition.strip(),
                    relationship=fh.relationship.strip(),
                    notes=fh.notes.strip(),
                    sort_order=idx,
                )
            )

    lifestyle = await db.get(PatientLifestyleRecord, current_user.id)
    if lifestyle is None:
        lifestyle = PatientLifestyleRecord(user_id=current_user.id)
        db.add(lifestyle)
    lifestyle.physical_activity = payload.physical_activity
    lifestyle.smoking_status = payload.smoking_status
    lifestyle.alcohol_consumption = payload.alcohol_consumption
    lifestyle.dietary_preference = payload.dietary_preference
    lifestyle.average_sleep = payload.average_sleep
    lifestyle.updated_at = now

    await record_audit(
        db,
        user_id=current_user.id,
        action="health_profile.update",
        resource_type="health_profile",
        resource_id=current_user.id,
    )
    await db.commit()
    await db.refresh(current_user)
    return await _build_health_profile_out(db, current_user)


# ---------------- Emergency Contacts ----------------


@router.get("/emergency-contacts", response_model=list[EmergencyContactOut])
async def list_emergency_contacts(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[EmergencyContactOut]:
    rows = (
        await db.scalars(
            select(EmergencyContactRecord)
            .where(EmergencyContactRecord.user_id == current_user.id)
            .order_by(EmergencyContactRecord.is_primary.desc(), EmergencyContactRecord.created_at.asc())
        )
    ).all()
    return [_ec_out(r) for r in rows]


@router.post(
    "/emergency-contacts",
    response_model=EmergencyContactOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_emergency_contact(
    payload: EmergencyContactPayload,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> EmergencyContactOut:
    count = (
        await db.scalar(
            select(func.count(EmergencyContactRecord.id)).where(
                EmergencyContactRecord.user_id == current_user.id
            )
        )
    ) or 0
    if count >= MAX_EMERGENCY_CONTACTS:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Maximum emergency contacts reached (5/5). Remove a contact before adding another.",
        )

    if payload.is_primary:
        await db.execute(
            update(EmergencyContactRecord)
            .where(
                EmergencyContactRecord.user_id == current_user.id,
                EmergencyContactRecord.is_primary.is_(True),
            )
            .values(is_primary=False)
        )
        await db.flush()

    rec = EmergencyContactRecord(
        id=f"ec-{uuid4().hex[:10]}",
        user_id=current_user.id,
        full_name=payload.name.strip(),
        relationship=payload.relationship.strip(),
        phone_primary=payload.phone.strip(),
        phone_alternate=payload.alternate_phone.strip(),
        email=payload.email.strip(),
        notes=payload.notes.strip(),
        is_primary=payload.is_primary,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="emergency_contact.create",
        resource_type="emergency_contact",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _ec_out(rec)


@router.patch("/emergency-contacts/{contact_id}", response_model=EmergencyContactOut)
async def update_emergency_contact(
    contact_id: str,
    payload: EmergencyContactPayload,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> EmergencyContactOut:
    rec = await db.get(EmergencyContactRecord, contact_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Emergency contact not found.")

    if payload.is_primary and not rec.is_primary:
        await db.execute(
            update(EmergencyContactRecord)
            .where(
                EmergencyContactRecord.user_id == current_user.id,
                EmergencyContactRecord.is_primary.is_(True),
                EmergencyContactRecord.id != contact_id,
            )
            .values(is_primary=False)
        )
        await db.flush()

    rec.full_name = payload.name.strip()
    rec.relationship = payload.relationship.strip()
    rec.phone_primary = payload.phone.strip()
    rec.phone_alternate = payload.alternate_phone.strip()
    rec.email = payload.email.strip()
    rec.notes = payload.notes.strip()
    rec.is_primary = payload.is_primary
    rec.updated_at = datetime.now(timezone.utc)

    await record_audit(
        db,
        user_id=current_user.id,
        action="emergency_contact.update",
        resource_type="emergency_contact",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _ec_out(rec)


@router.delete("/emergency-contacts/{contact_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_emergency_contact(
    contact_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.get(EmergencyContactRecord, contact_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Emergency contact not found.")
    await db.delete(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="emergency_contact.delete",
        resource_type="emergency_contact",
        resource_id=contact_id,
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/emergency-contacts/{contact_id}/primary", response_model=EmergencyContactOut)
async def set_primary_emergency_contact(
    contact_id: str,
    is_primary: bool = Query(default=True),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> EmergencyContactOut:
    rec = await db.get(EmergencyContactRecord, contact_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Emergency contact not found.")

    if is_primary:
        await db.execute(
            update(EmergencyContactRecord)
            .where(
                EmergencyContactRecord.user_id == current_user.id,
                EmergencyContactRecord.id != contact_id,
            )
            .values(is_primary=False)
        )
        await db.flush()
    rec.is_primary = is_primary
    rec.updated_at = datetime.now(timezone.utc)
    await db.commit()
    await db.refresh(rec)
    return _ec_out(rec)


# ---------------- Saved Addresses ----------------


@router.get("/addresses", response_model=list[PatientAddressOut])
async def list_addresses(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[PatientAddressOut]:
    rows = (
        await db.scalars(
            select(PatientAddressRecord)
            .where(PatientAddressRecord.user_id == current_user.id)
            .order_by(PatientAddressRecord.is_default.desc(), PatientAddressRecord.created_at.asc())
        )
    ).all()
    return [_addr_out(r) for r in rows]


@router.post(
    "/addresses",
    response_model=PatientAddressOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_address(
    payload: PatientAddressPayload,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientAddressOut:
    count = (
        await db.scalar(
            select(func.count(PatientAddressRecord.id)).where(
                PatientAddressRecord.user_id == current_user.id
            )
        )
    ) or 0
    if count >= MAX_ADDRESSES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Maximum of 5 addresses reached. Remove an existing address to add a new one.",
        )

    if payload.is_default:
        await db.execute(
            update(PatientAddressRecord)
            .where(
                PatientAddressRecord.user_id == current_user.id,
                PatientAddressRecord.is_default.is_(True),
            )
            .values(is_default=False)
        )
        await db.flush()

    rec = PatientAddressRecord(
        id=f"addr-{uuid4().hex[:10]}",
        user_id=current_user.id,
        label=payload.label.strip(),
        category=payload.category,
        recipient_name=payload.recipient_name.strip(),
        house_building=payload.address_line.strip(),
        street_road=payload.street_road.strip(),
        area_locality=payload.area_locality.strip(),
        city=payload.city.strip(),
        state_name=payload.state_name.strip(),
        country=payload.country.strip() or "India",
        pincode=payload.pincode.strip(),
        landmark=payload.landmark.strip(),
        phone=payload.phone.strip(),
        is_default=payload.is_default,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="address.create",
        resource_type="address",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _addr_out(rec)


@router.patch("/addresses/{address_id}", response_model=PatientAddressOut)
async def update_address(
    address_id: str,
    payload: PatientAddressPayload,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientAddressOut:
    rec = await db.get(PatientAddressRecord, address_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Address not found.")

    if payload.is_default and not rec.is_default:
        await db.execute(
            update(PatientAddressRecord)
            .where(
                PatientAddressRecord.user_id == current_user.id,
                PatientAddressRecord.is_default.is_(True),
                PatientAddressRecord.id != address_id,
            )
            .values(is_default=False)
        )
        await db.flush()

    rec.label = payload.label.strip()
    rec.category = payload.category
    rec.recipient_name = payload.recipient_name.strip()
    rec.house_building = payload.address_line.strip()
    rec.street_road = payload.street_road.strip()
    rec.area_locality = payload.area_locality.strip()
    rec.city = payload.city.strip()
    rec.state_name = payload.state_name.strip()
    rec.country = payload.country.strip() or "India"
    rec.pincode = payload.pincode.strip()
    rec.landmark = payload.landmark.strip()
    rec.phone = payload.phone.strip()
    rec.is_default = payload.is_default
    rec.updated_at = datetime.now(timezone.utc)

    await record_audit(
        db,
        user_id=current_user.id,
        action="address.update",
        resource_type="address",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return _addr_out(rec)


@router.delete("/addresses/{address_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_address(
    address_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.get(PatientAddressRecord, address_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Address not found.")
    await db.delete(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="address.delete",
        resource_type="address",
        resource_id=address_id,
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/addresses/{address_id}/default", response_model=PatientAddressOut)
async def set_default_address(
    address_id: str,
    is_default: bool = Query(default=True),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientAddressOut:
    rec = await db.get(PatientAddressRecord, address_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Address not found.")

    if is_default:
        await db.execute(
            update(PatientAddressRecord)
            .where(
                PatientAddressRecord.user_id == current_user.id,
                PatientAddressRecord.id != address_id,
            )
            .values(is_default=False)
        )
        await db.flush()
    rec.is_default = is_default
    rec.updated_at = datetime.now(timezone.utc)
    await db.commit()
    await db.refresh(rec)
    return _addr_out(rec)


# ---------------- Privacy & Data Exports ----------------


@router.get("/privacy/preference-history", response_model=list[PrivacyHistoryItemOut])
async def list_privacy_preference_history(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[PrivacyHistoryItemOut]:
    rows = (
        await db.scalars(
            select(PrivacyPreferenceHistoryRecord)
            .where(PrivacyPreferenceHistoryRecord.user_id == current_user.id)
            .order_by(PrivacyPreferenceHistoryRecord.recorded_at.desc())
        )
    ).all()
    return [
        PrivacyHistoryItemOut(
            id=r.id,
            preference_key=r.preference_key,
            title=r.title,
            enabled=r.enabled,
            policy_version=r.policy_version,
            recorded_at=r.recorded_at,
        )
        for r in rows
    ]


@router.get("/privacy/exports", response_model=list[DataExportOut])
async def list_data_exports(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DataExportOut]:
    rows = (
        await db.scalars(
            select(DataExportRequestRecord)
            .where(DataExportRequestRecord.user_id == current_user.id)
            .order_by(DataExportRequestRecord.created_at.desc())
        )
    ).all()
    return [DataExportOut.model_validate(r) for r in rows]


@router.post(
    "/privacy/exports",
    response_model=DataExportOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_data_export(
    payload: DataExportCreateRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DataExportOut:
    now = datetime.now(timezone.utc)
    size_mb = max(0.3, len(payload.categories) * 0.48)
    rec = DataExportRequestRecord(
        id=f"exp-{uuid4().hex[:10]}",
        user_id=current_user.id,
        format=payload.format,
        format_label=payload.format_label.strip() or payload.format.upper(),
        categories=payload.categories,
        categories_count=len(payload.categories),
        status="ready",
        size_label=f"{size_mb:.1f} MB",
        expires_at=now + timedelta(days=7),
        created_at=now,
    )
    db.add(rec)
    await record_audit(
        db,
        user_id=current_user.id,
        action="privacy.export.create",
        resource_type="data_export",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return DataExportOut.model_validate(rec)


@router.get("/privacy/exports/{export_id}", response_model=DataExportOut)
async def get_data_export(
    export_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DataExportOut:
    rec = await db.get(DataExportRequestRecord, export_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Data export not found.")
    return DataExportOut.model_validate(rec)


@router.get("/privacy/exports/{export_id}/download")
async def download_data_export(
    export_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.get(DataExportRequestRecord, export_id)
    if rec is None or rec.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Data export not found.")

    hp = await _build_health_profile_out(db, current_user)
    contacts = await list_emergency_contacts(current_user=current_user, db=db)
    addresses = await list_addresses(current_user=current_user, db=db)
    appts = (
        await db.scalars(
            select(AppointmentRecord).where(AppointmentRecord.user_id == current_user.id)
        )
    ).all()
    meds = (
        await db.scalars(
            select(MedicationScheduleRecord).where(MedicationScheduleRecord.user_id == current_user.id)
        )
    ).all()

    bundle = {
        "export_id": rec.id,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "format": rec.format,
        "categories": rec.categories,
        "profile": {
            "id": current_user.id,
            "full_name": current_user.full_name,
            "email": current_user.email,
            "phone": current_user.phone,
            "blood_group": current_user.blood_group,
        },
        "health_profile": hp.model_dump(mode="json"),
        "emergency_contacts": [c.model_dump(mode="json") for c in contacts],
        "addresses": [a.model_dump(mode="json") for a in addresses],
        "appointments": [
            {
                "id": a.id,
                "doctor_name": a.doctor_name,
                "doctor_specialty": a.doctor_specialty,
                "scheduled_at": a.scheduled_at.isoformat(),
                "visit_type": a.visit_type,
                "status": a.status,
            }
            for a in appts
        ],
        "medications": [
            {
                "id": m.id,
                "medication_name": m.medication_name,
                "dosage": m.dosage,
                "time_slot": m.time_slot,
            }
            for m in meds
        ],
    }

    rec.downloaded_at = datetime.now(timezone.utc)
    await db.commit()

    return JSONResponse(
        content=bundle,
        headers={
            "Content-Disposition": f'attachment; filename="healora-export-{rec.id}.json"'
        },
    )


# ---------------- Account Deletion & Security Status ----------------


@router.get("/account/deletion/summary", response_model=AccountDeletionSummaryOut)
async def get_account_deletion_summary(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AccountDeletionSummaryOut:
    now = datetime.now(timezone.utc)
    upcoming_count = (
        await db.scalar(
            select(func.count(AppointmentRecord.id)).where(
                AppointmentRecord.user_id == current_user.id,
                AppointmentRecord.status.in_(["confirmed", "rescheduled"]),
                AppointmentRecord.scheduled_at >= now,
            )
        )
    ) or 0
    recent_export = await db.scalar(
        select(DataExportRequestRecord.id).where(
            DataExportRequestRecord.user_id == current_user.id
        )
    )
    return AccountDeletionSummaryOut(
        upcoming_appointments_count=int(upcoming_count),
        has_recent_export=recent_export is not None,
        is_google_account=(current_user.password_hash == "GOOGLE_OAUTH_ONLY"),
        email=current_user.email,
    )


@router.post("/account/deletion/authorize", response_model=AccountDeletionAuthorizeOut)
async def authorize_account_deletion(
    payload: AccountDeletionAuthorizeRequest,
    current_user: Profile = Depends(get_current_user),
) -> AccountDeletionAuthorizeOut:
    is_google = current_user.password_hash == "GOOGLE_OAUTH_ONLY"
    if not is_google:
        if not payload.current_password or not verify_password(
            payload.current_password, current_user.password_hash
        ):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The password you entered is incorrect. Please try again.",
            )
    token = create_access_token(
        f"reauth:{current_user.id}",
        current_user.email,
        expires_delta=timedelta(minutes=10),
    )
    return AccountDeletionAuthorizeOut(authorized=True, reauth_token=token)


@router.post("/account/deletion/requests", response_model=AccountDeletionResultOut)
async def execute_account_deletion_request(
    payload: AccountDeletionExecuteRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AccountDeletionResultOut:
    is_google = current_user.password_hash == "GOOGLE_OAUTH_ONLY"
    authorized = is_google

    if payload.reauth_token:
        try:
            decoded = decode_token(payload.reauth_token)
            if decoded.get("sub") == f"reauth:{current_user.id}":
                authorized = True
        except Exception:
            authorized = False

    if not authorized and payload.current_password is not None:
        if not verify_password(payload.current_password, current_user.password_hash):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The password you entered is incorrect. Please try again.",
            )
        authorized = True

    if not authorized:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Identity verification is required before deleting your account.",
        )

    now = datetime.now(timezone.utc)
    req_id = f"del-{uuid4().hex[:10]}"
    req_ref = f"DEL-{str(int(now.timestamp()))[-6:]}"

    del_req = AccountDeletionRequestRecord(
        id=req_id,
        request_ref=req_ref,
        user_id=None,  # User profile is being removed; keep anonymous reference only
        reason=payload.reason,
        feedback=payload.feedback,
        status="completed",
        requested_at=now,
        completed_at=now,
    )
    db.add(del_req)
    steps_data = [
        ("revoke_sessions", "completed", "Active authentication sessions ended."),
        ("remove_preferences", "completed", "Notification, theme, and privacy preferences cleared."),
        ("purge_health_profile", "completed", "Health profile, allergies, contacts, and addresses purged."),
        ("purge_records", "completed", "Appointments, medications, and support data removed."),
        ("delete_identity", "completed", "Patient profile permanently deleted."),
    ]
    steps = [
        AccountDeletionStepRecord(
            id=f"dels-{uuid4().hex[:10]}",
            request_id=req_id,
            step_key=key,
            status=st,
            detail=detail,
            updated_at=now,
        )
        for key, st, detail in steps_data
    ]
    db.add_all(steps)
    await db.delete(current_user)
    await db.commit()

    return AccountDeletionResultOut(
        request_ref=req_ref,
        status="completed",
        requested_at=now,
        completed_at=now,
        steps=[
            AccountDeletionStepOut(step_key=k, status=s, detail=d)
            for k, s, d in steps_data
        ],
    )


@router.get("/account/deletion/requests/{request_ref}", response_model=AccountDeletionResultOut)
async def get_account_deletion_status(
    request_ref: str,
    db: AsyncSession = Depends(get_db),
) -> AccountDeletionResultOut:
    rec = await db.scalar(
        select(AccountDeletionRequestRecord).where(
            (AccountDeletionRequestRecord.request_ref == request_ref)
            | (AccountDeletionRequestRecord.id == request_ref)
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Deletion request not found.",
        )
    steps = (
        await db.scalars(
            select(AccountDeletionStepRecord).where(
                AccountDeletionStepRecord.request_id == rec.id
            )
        )
    ).all()
    return AccountDeletionResultOut(
        request_ref=rec.request_ref,
        status=rec.status,
        requested_at=rec.requested_at,
        completed_at=rec.completed_at,
        steps=[
            AccountDeletionStepOut(
                step_key=s.step_key,
                status=s.status,
                detail=s.detail,
            )
            for s in steps
        ],
    )


@router.get("/account/status", response_model=AccountStatusOut)
async def get_account_status(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AccountStatusOut:
    prefs = await db.get(UserPreference, current_user.id)
    activity_rows = (
        await db.scalars(
            select(SecurityActivityRecord)
            .where(SecurityActivityRecord.user_id == current_user.id)
            .order_by(SecurityActivityRecord.created_at.desc())
            .limit(10)
        )
    ).all()
    return AccountStatusOut(
        active=True,
        email=current_user.email,
        is_email_verified=current_user.is_email_verified,
        app_lock_enabled=prefs.app_lock_enabled if prefs else False,
        auto_lock_timing=prefs.auto_lock_timing if prefs else "immediately",
        recent_activity=[
            SecurityActivityOut(
                id=a.id,
                event_type=a.event_type,
                description=a.description,
                device_label=a.device_label,
                platform_label=a.platform_label,
                created_at=a.created_at,
            )
            for a in activity_rows
        ],
    )


# ---------------- India City / Pincode -> State Lookup ----------------

_STATE_ALIASES = {
    "nct of delhi": "Delhi",
    "new delhi": "Delhi",
    "orissa": "Odisha",
    "pondicherry": "Puducherry",
    "jammu and kashmir": "Jammu & Kashmir",
    "uttaranchal": "Uttarakhand",
    "andaman & nicobar islands": "Andaman and Nicobar Islands",
}


def _normalize_indian_state(raw: str | None) -> str | None:
    if not raw:
        return None
    cleaned = raw.strip()
    if not cleaned:
        return None
    return _STATE_ALIASES.get(cleaned.lower(), cleaned)


@router.get("/geo/india/resolve")
async def resolve_indian_city_state(
    city: str = Query(default="", max_length=100),
    pincode: str = Query(default="", max_length=12),
) -> dict[str, str | None]:
    clean_city = city.strip()
    clean_pin = pincode.strip()

    async with httpx.AsyncClient(timeout=5.0) as client:
        # 1. Exact 6-digit Indian PIN code lookup via India Post API
        if len(clean_pin) == 6 and clean_pin.isdigit():
            try:
                r = await client.get(f"https://api.postalpincode.in/pincode/{clean_pin}")
                if r.status_code == 200:
                    payload = r.json()
                    if isinstance(payload, list) and payload and payload[0].get("Status") == "Success":
                        offices = payload[0].get("PostOffice") or []
                        if offices:
                            first = offices[0]
                            return {
                                "city": (first.get("District") or first.get("Block") or clean_city or None),
                                "state": _normalize_indian_state(first.get("State")),
                                "country": "India",
                                "source": "postalpincode",
                            }
            except Exception:
                pass

        # 2. City name lookup via India Post API
        if len(clean_city) >= 2:
            try:
                r = await client.get(
                    f"https://api.postalpincode.in/postoffice/{quote(clean_city)}"
                )
                if r.status_code == 200:
                    payload = r.json()
                    if isinstance(payload, list) and payload and payload[0].get("Status") == "Success":
                        offices = payload[0].get("PostOffice") or []
                        if offices:
                            lower_city = clean_city.lower()
                            best = next(
                                (
                                    o
                                    for o in offices
                                    if (o.get("District") or "").strip().lower() == lower_city
                                    or (o.get("Region") or "").strip().lower() == lower_city
                                    or (o.get("Name") or "").strip().lower() == lower_city
                                ),
                                offices[0],
                            )
                            return {
                                "city": best.get("District") or clean_city,
                                "state": _normalize_indian_state(best.get("State")),
                                "country": "India",
                                "source": "postalpincode",
                            }
            except Exception:
                pass

            # 3. Fallback via OpenStreetMap Nominatim (free, covers towns/cities too)
            try:
                r = await client.get(
                    "https://nominatim.openstreetmap.org/search",
                    params={
                        "city": clean_city,
                        "country": "India",
                        "format": "json",
                        "addressdetails": 1,
                        "limit": 1,
                    },
                    headers={"User-Agent": "HealoraApp/1.0"},
                )
                if r.status_code == 200:
                    items = r.json()
                    if isinstance(items, list) and items:
                        addr = items[0].get("address") or {}
                        state = _normalize_indian_state(addr.get("state"))
                        if state:
                            return {
                                "city": addr.get("city") or addr.get("town") or clean_city,
                                "state": state,
                                "country": "India",
                                "source": "nominatim",
                            }
            except Exception:
                pass

    return {"city": clean_city or None, "state": None, "country": "India", "source": None}
