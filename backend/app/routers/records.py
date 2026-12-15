from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import uuid4

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Response, UploadFile, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.deps import get_current_user, record_audit
from app.db.database import get_db
from app.db.models import (
    MedicalRecordAttachmentRecord,
    MedicalRecordDeletionFileRecord,
    MedicalRecordDeletionRequestRecord,
    MedicalRecordEntry,
    Profile,
    RecordCategoryRecord,
    RecordUploadFileRecord,
    RecordUploadSessionRecord,
)
from app.schemas.models import MedicalRecordCreate, MedicalRecordOut, MedicalRecordUpdate
from app.schemas.phase6_records import (
    AttachmentAccessIn,
    AttachmentAccessOut,
    DeletionRequestOut,
    ExportZipIn,
    RecordCategoryOut,
    RecordFilterCountOut,
    RecordFilterOptionsOut,
    RecordFilterOptionsSearchIn,
    RecordMetadataPatchIn,
    RecordsDashboardOut,
    RecordSearchIn,
    RecordSearchOut,
    RecordSearchSuggestionIn,
    RecordSummaryOut,
    StorageBreakdownItemOut,
    StorageBreakdownOut,
    StorageDocumentItemOut,
    StorageDocumentsOut,
    StorageDocumentsSearchIn,
    StorageSummaryOut,
    UploadConfigOut,
    UploadSessionCreateIn,
    UploadSessionFileOut,
    UploadSessionFinalizeIn,
    UploadSessionOut,
)
from app.services.phase6_records_service import (
    ALLOWED_MIME_BY_EXT,
    CANONICAL_CATEGORIES,
    CATEGORY_MAP,
    DEFAULT_QUOTA_BYTES,
    MAX_FILES_PER_RECORD,
    MAX_FILE_BYTES,
    MAX_RECORD_BYTES,
    build_storage_summary,
    build_zip_archive,
    create_signed_access_token,
    delete_physical_file,
    deletion_to_out,
    ensure_record_attachments,
    format_summary_with_tags,
    get_or_reconcile_quota,
    parse_notes_and_tags,
    read_or_synthesize_bytes,
    sanitize_filename,
    save_file_bytes,
    to_record_out,
    utcnow,
    validate_upload_bytes,
    verify_signed_access_token,
)

router = APIRouter(prefix="/records", tags=["Phase 6: Medical Records & Documents"])


def _session_to_out(
    session_row: RecordUploadSessionRecord,
    files: list[RecordUploadFileRecord],
) -> UploadSessionOut:
    return UploadSessionOut(
        id=session_row.id,
        client_submission_id=session_row.client_submission_id,
        record_id=session_row.record_id,
        expected_attachment_count=session_row.expected_attachment_count,
        status=session_row.status,
        reserved_bytes=session_row.reserved_bytes,
        cleanup_status=session_row.cleanup_status,
        expires_at=session_row.expires_at,
        created_at=session_row.created_at,
        files=[
            UploadSessionFileOut(
                id=f.id,
                client_attachment_id=f.client_attachment_id,
                file_name=f.file_name,
                mime_type=f.mime_type,
                file_size_bytes=f.file_size_bytes,
                checksum_sha256=f.checksum_sha256,
                display_order=f.display_order,
                status=f.status,
            )
            for f in sorted(files, key=lambda x: x.display_order)
        ],
    )


async def _active_records(db: AsyncSession, user_id: str) -> list[MedicalRecordEntry]:
    return list(
        (
            await db.scalars(
                select(MedicalRecordEntry)
                .where(
                    MedicalRecordEntry.user_id == user_id,
                    MedicalRecordEntry.status == "active",
                )
                .order_by(MedicalRecordEntry.recorded_date.desc())
            )
        ).all()
    )


async def _categories_with_counts(
    db: AsyncSession, user_id: str
) -> list[RecordCategoryOut]:
    cat_rows = list(
        (
            await db.scalars(
                select(RecordCategoryRecord)
                .where(RecordCategoryRecord.is_active == True)  # noqa: E712
                .order_by(RecordCategoryRecord.sort_order.asc())
            )
        ).all()
    )
    recs = await _active_records(db, user_id)
    counts: dict[str, int] = {}
    bytes_by_cat: dict[str, int] = {}
    for r in recs:
        counts[r.category] = counts.get(r.category, 0) + 1
        atts = await ensure_record_attachments(db, r)
        bytes_by_cat[r.category] = bytes_by_cat.get(r.category, 0) + sum(
            a.file_size_bytes for a in atts
        )

    if not cat_rows:
        return [
            RecordCategoryOut(
                id=f"cat-{slug}",
                slug=slug,
                name=name,
                description=desc,
                icon_key=icon_key,
                sort_order=order,
                record_count=counts.get(slug, 0),
                total_bytes=bytes_by_cat.get(slug, 0),
            )
            for slug, name, desc, icon_key, order in CANONICAL_CATEGORIES
        ]

    return [
        RecordCategoryOut(
            id=c.id,
            slug=c.slug,
            name=c.name,
            description=c.description,
            icon_key=c.icon_key,
            sort_order=c.sort_order,
            record_count=counts.get(c.slug, 0),
            total_bytes=bytes_by_cat.get(c.slug, 0),
        )
        for c in cat_rows
    ]


def _filter_records_in_memory(
    items: list[MedicalRecordOut],
    payload: RecordSearchIn,
) -> list[MedicalRecordOut]:
    q = payload.query.strip().lower()
    f = payload.filters
    results: list[MedicalRecordOut] = []
    for item in items:
        if f.categories and item.category not in f.categories:
            continue
        if f.provider and f.provider.strip().lower() not in item.provider_name.lower():
            continue
        if f.tag:
            t_low = f.tag.strip().lower()
            if not any(t_low in t.lower() for t in item.tags):
                continue
        if f.date_from is not None:
            df = f.date_from if f.date_from.tzinfo else f.date_from.replace(tzinfo=timezone.utc)
            rd = item.recorded_date if item.recorded_date.tzinfo else item.recorded_date.replace(tzinfo=timezone.utc)
            if rd < df:
                continue
        if f.date_to is not None:
            dt = f.date_to if f.date_to.tzinfo else f.date_to.replace(tzinfo=timezone.utc)
            rd = item.recorded_date if item.recorded_date.tzinfo else item.recorded_date.replace(tzinfo=timezone.utc)
            if rd > dt:
                continue
        if f.file_types:
            wants_pdf = any(ft.lower() == "pdf" for ft in f.file_types)
            wants_img = any(ft.lower() in ("image", "images", "jpg", "jpeg", "png", "webp") for ft in f.file_types)
            has_match = any(
                (wants_pdf and att.mime_type == "application/pdf")
                or (wants_img and att.mime_type.startswith("image/"))
                for att in item.attachments
            )
            if not has_match:
                continue
        if q:
            if payload.scope == "title" and q not in item.title.lower():
                continue
            elif payload.scope == "provider" and (
                q not in item.provider_name.lower() and q not in item.facility_name.lower()
            ):
                continue
            elif payload.scope == "notes" and q not in item.notes.lower() and q not in item.summary.lower():
                continue
            elif payload.scope == "tags" and not any(q in t.lower() for t in item.tags):
                continue
            elif payload.scope == "all":
                haystack = " ".join(
                    [
                        item.title,
                        item.provider_name,
                        item.facility_name,
                        item.summary,
                        item.notes,
                        item.category,
                        item.attachment_label or "",
                        " ".join(item.tags),
                    ]
                ).lower()
                if q not in haystack:
                    continue
        results.append(item)

    if payload.sort == "oldest":
        results.sort(key=lambda x: x.recorded_date)
    elif payload.sort == "title_asc":
        results.sort(key=lambda x: x.title.lower())
    elif payload.sort == "size_desc":
        results.sort(key=lambda x: x.total_size_bytes, reverse=True)
    else:
        results.sort(key=lambda x: x.recorded_date, reverse=True)
    return results


# ---------------------------------------------------------------------------
# Phase 6 Static & Dashboard Routes (MUST precede /{record_id})
# ---------------------------------------------------------------------------


@router.get("/dashboard", response_model=RecordsDashboardOut)
async def records_dashboard(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RecordsDashboardOut:
    recs = await _active_records(db, current_user.id)
    categories = await _categories_with_counts(db, current_user.id)
    storage = await build_storage_summary(db, current_user.id)
    recent = [await to_record_out(db, r) for r in recs[:5]]
    await db.commit()
    return RecordsDashboardOut(
        summary=RecordSummaryOut(
            active_record_count=storage.active_record_count,
            active_attachment_count=storage.active_attachment_count,
            active_document_bytes=storage.active_document_bytes,
        ),
        categories=categories,
        recent_records=recent,
        storage=storage,
    )


@router.get("/summary", response_model=RecordSummaryOut)
async def records_summary(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RecordSummaryOut:
    storage = await build_storage_summary(db, current_user.id)
    await db.commit()
    return RecordSummaryOut(
        active_record_count=storage.active_record_count,
        active_attachment_count=storage.active_attachment_count,
        active_document_bytes=storage.active_document_bytes,
    )


@router.get("/categories", response_model=list[RecordCategoryOut])
async def list_record_categories(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[RecordCategoryOut]:
    cats = await _categories_with_counts(db, current_user.id)
    await db.commit()
    return cats


@router.post("/search", response_model=RecordSearchOut)
async def search_records(
    payload: RecordSearchIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RecordSearchOut:
    recs = await _active_records(db, current_user.id)
    outs = [await to_record_out(db, r) for r in recs]
    filtered = _filter_records_in_memory(outs, payload)
    slice_end = payload.cursor + payload.limit
    page = filtered[payload.cursor : slice_end]
    next_cursor = slice_end if slice_end < len(filtered) else None
    return RecordSearchOut(items=page, next_cursor=next_cursor, total_count=len(filtered))


@router.post("/search/suggestions", response_model=list[str])
async def search_suggestions(
    payload: RecordSearchSuggestionIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[str]:
    q = payload.query.strip().lower()
    if len(q) < 2:
        return []
    recs = await _active_records(db, current_user.id)
    suggestions: list[str] = []
    seen: set[str] = set()
    for r in recs:
        _, tags = parse_notes_and_tags(r.summary, r.notes, r.tags)
        candidates = [r.title, r.provider_name, r.facility_name, *tags]
        for c in candidates:
            clean = (c or "").strip()
            if clean and q in clean.lower() and clean.lower() not in seen:
                seen.add(clean.lower())
                suggestions.append(clean)
                if len(suggestions) >= 8:
                    return suggestions
    return suggestions


@router.get("/filter-options", response_model=RecordFilterOptionsOut)
async def get_filter_options(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RecordFilterOptionsOut:
    recs = await _active_records(db, current_user.id)
    cats = await _categories_with_counts(db, current_user.id)
    providers = sorted({r.provider_name.strip() for r in recs if r.provider_name.strip()})
    facilities = sorted({r.facility_name.strip() for r in recs if r.facility_name.strip()})
    tags_set: set[str] = set()
    for r in recs:
        _, tags = parse_notes_and_tags(r.summary, r.notes, r.tags)
        tags_set.update(tags)
    return RecordFilterOptionsOut(
        categories=cats,
        providers=providers,
        facilities=facilities,
        tags=sorted(tags_set),
        file_types=["PDF", "Images"],
    )


@router.post("/filter-options/search", response_model=list[str])
async def search_filter_options(
    payload: RecordFilterOptionsSearchIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[str]:
    opts = await get_filter_options(current_user=current_user, db=db)
    source = (
        opts.providers
        if payload.type == "provider"
        else (opts.facilities if payload.type == "facility" else opts.tags)
    )
    q = payload.query.strip().lower()
    matched = [s for s in source if not q or q in s.lower()]
    return matched[payload.cursor : payload.cursor + payload.limit]


@router.post("/filter-count", response_model=RecordFilterCountOut)
async def filter_match_count(
    payload: RecordSearchIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RecordFilterCountOut:
    recs = await _active_records(db, current_user.id)
    outs = [await to_record_out(db, r) for r in recs]
    filtered = _filter_records_in_memory(outs, payload)
    return RecordFilterCountOut(matching_count=len(filtered))


@router.get("/upload-config", response_model=UploadConfigOut)
async def get_upload_config() -> UploadConfigOut:
    return UploadConfigOut(
        max_files=MAX_FILES_PER_RECORD,
        max_file_size_bytes=MAX_FILE_BYTES,
        max_record_bytes=MAX_RECORD_BYTES,
        quota_bytes=DEFAULT_QUOTA_BYTES,
        allowed_mime_types=sorted(set(ALLOWED_MIME_BY_EXT.values())),
        allowed_extensions=["pdf", "jpg", "jpeg", "png", "webp"],
        session_ttl_seconds=86400,
    )


@router.post("/upload-sessions", response_model=UploadSessionOut, status_code=status.HTTP_201_CREATED)
async def create_upload_session(
    payload: UploadSessionCreateIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UploadSessionOut:
    existing = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.user_id == current_user.id,
            RecordUploadSessionRecord.client_submission_id == payload.client_submission_id.strip(),
        )
    )
    if existing is not None:
        files = list(
            (
                await db.scalars(
                    select(RecordUploadFileRecord).where(
                        RecordUploadFileRecord.session_id == existing.id
                    )
                )
            ).all()
        )
        return _session_to_out(existing, files)

    quota = await get_or_reconcile_quota(db, current_user.id)
    allocated = quota.active_bytes + quota.pending_cleanup_bytes + quota.staged_bytes + quota.reserved_bytes
    available = max(0, quota.quota_bytes - allocated)
    if payload.expected_total_bytes > available:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Storage quota exceeded. Free up space before uploading.",
        )

    session_row = RecordUploadSessionRecord(
        id=f"ups-{uuid4().hex[:12]}",
        user_id=current_user.id,
        client_submission_id=payload.client_submission_id.strip(),
        expected_attachment_count=payload.expected_attachment_count,
        status="created",
        reserved_bytes=payload.expected_total_bytes,
        cleanup_status="none",
        expires_at=utcnow() + timedelta(hours=24),
    )
    quota.reserved_bytes += payload.expected_total_bytes
    db.add(session_row)
    await db.commit()
    await db.refresh(session_row)
    return _session_to_out(session_row, [])


@router.get("/upload-sessions", response_model=list[UploadSessionOut])
async def list_incomplete_upload_sessions(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[UploadSessionOut]:
    rows = (
        await db.scalars(
            select(RecordUploadSessionRecord)
            .where(
                RecordUploadSessionRecord.user_id == current_user.id,
                RecordUploadSessionRecord.status.in_(["created", "uploading"]),
            )
            .order_by(RecordUploadSessionRecord.created_at.desc())
        )
    ).all()
    out: list[UploadSessionOut] = []
    for row in rows:
        files = list(
            (
                await db.scalars(
                    select(RecordUploadFileRecord).where(
                        RecordUploadFileRecord.session_id == row.id
                    )
                )
            ).all()
        )
        out.append(_session_to_out(row, files))
    return out


@router.get("/upload-sessions/{session_id}", response_model=UploadSessionOut)
async def get_upload_session(
    session_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UploadSessionOut:
    row = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.id == session_id,
            RecordUploadSessionRecord.user_id == current_user.id,
        )
    )
    if row is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found.")
    files = list(
        (
            await db.scalars(
                select(RecordUploadFileRecord).where(RecordUploadFileRecord.session_id == row.id)
            )
        ).all()
    )
    return _session_to_out(row, files)


@router.post("/upload-sessions/{session_id}/attachments", response_model=UploadSessionFileOut)
async def upload_session_attachment(
    session_id: str,
    file: UploadFile = File(...),
    client_attachment_id: str = Form(...),
    display_order: int = Form(0),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UploadSessionFileOut:
    session_row = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.id == session_id,
            RecordUploadSessionRecord.user_id == current_user.id,
        )
    )
    if session_row is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found.")
    if session_row.status in ("finalized", "cancelled", "expired"):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Upload session is already {session_row.status}.",
        )

    existing_client = await db.scalar(
        select(RecordUploadFileRecord).where(
            RecordUploadFileRecord.session_id == session_id,
            RecordUploadFileRecord.client_attachment_id == client_attachment_id.strip(),
        )
    )
    if existing_client is not None:
        return UploadSessionFileOut(
            id=existing_client.id,
            client_attachment_id=existing_client.client_attachment_id,
            file_name=existing_client.file_name,
            mime_type=existing_client.mime_type,
            file_size_bytes=existing_client.file_size_bytes,
            checksum_sha256=existing_client.checksum_sha256,
            display_order=existing_client.display_order,
            status=existing_client.status,
        )

    existing_files = list(
        (
            await db.scalars(
                select(RecordUploadFileRecord).where(
                    RecordUploadFileRecord.session_id == session_id,
                    RecordUploadFileRecord.status == "staged",
                )
            )
        ).all()
    )
    if len(existing_files) >= MAX_FILES_PER_RECORD:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Maximum 5 attachments allowed per medical record.",
        )

    raw_bytes = await file.read()
    safe_name, mime_type, checksum = validate_upload_bytes(
        file.filename or "document.pdf",
        file.content_type,
        raw_bytes,
    )
    if any(f.checksum_sha256 == checksum for f in existing_files):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Duplicate document already uploaded in this session.",
        )
    if sum(f.file_size_bytes for f in existing_files) + len(raw_bytes) > MAX_RECORD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Combined attachment size exceeds 50 MB record limit.",
        )

    file_id = f"upf-{uuid4().hex[:12]}"
    rel_path = f"users/{current_user.id}/uploads/{session_id}/{file_id}_{safe_name}"
    await save_file_bytes(rel_path, raw_bytes, mime_type=mime_type)

    quota = await get_or_reconcile_quota(db, current_user.id)
    delta = len(raw_bytes)
    session_row.status = "uploading"
    if session_row.reserved_bytes >= delta:
        session_row.reserved_bytes -= delta
        quota.reserved_bytes = max(0, quota.reserved_bytes - delta)
    else:
        session_row.reserved_bytes = 0
    quota.staged_bytes += delta

    up_file = RecordUploadFileRecord(
        id=file_id,
        session_id=session_id,
        client_attachment_id=client_attachment_id.strip(),
        file_name=safe_name,
        mime_type=mime_type,
        file_size_bytes=delta,
        storage_path=rel_path,
        checksum_sha256=checksum,
        display_order=display_order,
        status="staged",
    )
    db.add(up_file)
    await db.commit()
    await db.refresh(up_file)

    return UploadSessionFileOut(
        id=up_file.id,
        client_attachment_id=up_file.client_attachment_id,
        file_name=up_file.file_name,
        mime_type=up_file.mime_type,
        file_size_bytes=up_file.file_size_bytes,
        checksum_sha256=up_file.checksum_sha256,
        display_order=up_file.display_order,
        status=up_file.status,
    )


@router.delete("/upload-sessions/{session_id}/attachments/{attachment_id}", status_code=status.HTTP_204_NO_CONTENT)
async def remove_upload_session_attachment(
    session_id: str,
    attachment_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    session_row = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.id == session_id,
            RecordUploadSessionRecord.user_id == current_user.id,
        )
    )
    if session_row is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found.")
    up_file = await db.scalar(
        select(RecordUploadFileRecord).where(
            RecordUploadFileRecord.id == attachment_id,
            RecordUploadFileRecord.session_id == session_id,
        )
    )
    if up_file is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment not found.")

    quota = await get_or_reconcile_quota(db, current_user.id)
    quota.staged_bytes = max(0, quota.staged_bytes - up_file.file_size_bytes)
    await delete_physical_file(up_file.storage_path)
    await db.delete(up_file)
    await db.commit()


@router.post("/upload-sessions/{session_id}/finalize", response_model=MedicalRecordOut, status_code=status.HTTP_201_CREATED)
async def finalize_upload_session(
    session_id: str,
    payload: UploadSessionFinalizeIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    session_row = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.id == session_id,
            RecordUploadSessionRecord.user_id == current_user.id,
        )
    )
    if session_row is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found.")

    if session_row.status == "finalized" and session_row.record_id:
        existing_rec = await db.get(MedicalRecordEntry, session_row.record_id)
        if existing_rec is not None:
            return await to_record_out(db, existing_rec)

    rec_date = (
        payload.record_date.replace(tzinfo=timezone.utc)
        if payload.record_date.tzinfo is None
        else payload.record_date.astimezone(timezone.utc)
    )
    if rec_date.date() > (utcnow() + timedelta(hours=14)).date():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Record date cannot be in the future.",
        )

    staged_files = list(
        (
            await db.scalars(
                select(RecordUploadFileRecord)
                .where(
                    RecordUploadFileRecord.session_id == session_id,
                    RecordUploadFileRecord.status == "staged",
                )
                .order_by(RecordUploadFileRecord.display_order.asc())
            )
        ).all()
    )
    if not staged_files:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="At least one uploaded document is required to finalize.",
        )

    if payload.attachment_ids:
        order_map = {aid: idx for idx, aid in enumerate(payload.attachment_ids)}
        staged_files.sort(key=lambda f: order_map.get(f.id, f.display_order + 100))

    dedup_tags: list[str] = []
    for raw_tag in payload.tags:
        clean = raw_tag.strip()[:30]
        if clean and clean.lower() not in {t.lower() for t in dedup_tags}:
            dedup_tags.append(clean)
        if len(dedup_tags) >= 10:
            break

    notes = (payload.notes or "").strip()
    summary = format_summary_with_tags(notes, dedup_tags)

    rec_id = f"rec-{uuid4().hex[:10]}"
    rec = MedicalRecordEntry(
        id=rec_id,
        user_id=current_user.id,
        title=payload.title.strip(),
        category=payload.category,
        provider_name=(payload.doctor_name or "").strip() or "Self Uploaded",
        facility_name=(payload.facility_name or "").strip() or "Patient Uploaded",
        recorded_date=rec_date,
        summary=summary,
        notes=notes,
        tags=dedup_tags,
        status="active",
        is_demo=False,
        version=1,
        findings=[],
        attachment_label=", ".join(f.file_name for f in staged_files),
    )
    db.add(rec)
    await db.flush()

    total_staged_bytes = 0
    for idx, sf in enumerate(staged_files):
        total_staged_bytes += sf.file_size_bytes
        sf.status = "finalized"
        db.add(
            MedicalRecordAttachmentRecord(
                id=f"att-{uuid4().hex[:10]}",
                record_id=rec_id,
                user_id=current_user.id,
                storage_path=sf.storage_path,
                original_filename=sf.file_name,
                mime_type=sf.mime_type,
                file_size_bytes=sf.file_size_bytes,
                checksum_sha256=sf.checksum_sha256,
                sort_order=idx,
            )
        )

    quota = await get_or_reconcile_quota(db, current_user.id)
    quota.staged_bytes = max(0, quota.staged_bytes - total_staged_bytes)
    quota.reserved_bytes = max(0, quota.reserved_bytes - session_row.reserved_bytes)
    quota.active_bytes += total_staged_bytes

    session_row.status = "finalized"
    session_row.record_id = rec_id
    session_row.reserved_bytes = 0

    await record_audit(
        db,
        user_id=current_user.id,
        action="records.finalize_upload",
        resource_type="medical_record",
        resource_id=rec_id,
    )
    await db.commit()
    await db.refresh(rec)
    return await to_record_out(db, rec)


@router.delete("/upload-sessions/{session_id}", status_code=status.HTTP_202_ACCEPTED)
async def cancel_upload_session(
    session_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    session_row = await db.scalar(
        select(RecordUploadSessionRecord).where(
            RecordUploadSessionRecord.id == session_id,
            RecordUploadSessionRecord.user_id == current_user.id,
        )
    )
    if session_row is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found.")
    if session_row.status == "finalized":
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Session already finalized.")

    staged_files = list(
        (
            await db.scalars(
                select(RecordUploadFileRecord).where(
                    RecordUploadFileRecord.session_id == session_id
                )
            )
        ).all()
    )
    staged_bytes = sum(f.file_size_bytes for f in staged_files)
    for f in staged_files:
        await delete_physical_file(f.storage_path)
        f.status = "cleaned"

    quota = await get_or_reconcile_quota(db, current_user.id)
    quota.staged_bytes = max(0, quota.staged_bytes - staged_bytes)
    quota.reserved_bytes = max(0, quota.reserved_bytes - session_row.reserved_bytes)
    session_row.reserved_bytes = 0
    session_row.status = "cancelled"
    session_row.cleanup_status = "completed"
    await db.commit()
    return {"id": session_row.id, "status": "cancelled", "cleanup_status": "completed"}


@router.get("/attachments/download/{token}")
async def download_signed_attachment(
    token: str,
    db: AsyncSession = Depends(get_db),
) -> Response:
    att_id, user_id = verify_signed_access_token(token)
    att = await db.scalar(
        select(MedicalRecordAttachmentRecord).where(
            MedicalRecordAttachmentRecord.id == att_id,
            MedicalRecordAttachmentRecord.user_id == user_id,
        )
    )
    if att is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found.")
    rec = await db.get(MedicalRecordEntry, att.record_id)
    if rec is None or rec.status != "active":
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document is no longer active.")

    data = await read_or_synthesize_bytes(
        att.storage_path,
        filename=att.original_filename,
        record_title=rec.title,
        mime_type=att.mime_type,
    )
    safe_name = sanitize_filename(att.original_filename)
    return Response(
        content=data,
        media_type=att.mime_type,
        headers={
            "Content-Disposition": f'attachment; filename="{safe_name}"',
            "Cache-Control": "no-store",
        },
    )


@router.get("/deletions/{request_id}", response_model=DeletionRequestOut)
async def get_deletion_request_status(
    request_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DeletionRequestOut:
    req = await db.scalar(
        select(MedicalRecordDeletionRequestRecord).where(
            MedicalRecordDeletionRequestRecord.id == request_id,
            MedicalRecordDeletionRequestRecord.user_id == current_user.id,
        )
    )
    if req is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Deletion request not found.")
    return deletion_to_out(req)


@router.post("/deletions/{request_id}/reconcile", response_model=DeletionRequestOut)
async def reconcile_deletion_request(
    request_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DeletionRequestOut:
    req = await db.scalar(
        select(MedicalRecordDeletionRequestRecord).where(
            MedicalRecordDeletionRequestRecord.id == request_id,
            MedicalRecordDeletionRequestRecord.user_id == current_user.id,
        )
    )
    if req is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Deletion request not found.")

    files = list(
        (
            await db.scalars(
                select(MedicalRecordDeletionFileRecord).where(
                    MedicalRecordDeletionFileRecord.request_id == req.id
                )
            )
        ).all()
    )
    any_failed = False
    deleted_count = 0
    released_bytes = 0
    remaining_bytes = 0
    for f in files:
        if f.cleanup_status == "deleted":
            deleted_count += 1
            released_bytes += f.file_size_bytes
            continue
        try:
            await delete_physical_file(f.storage_path)
        except HTTPException:
            any_failed = True
            f.retry_count += 1
            f.cleanup_status = "failed"
            remaining_bytes += f.file_size_bytes
        else:
            f.cleanup_status = "deleted"
            f.confirmed_deleted_at = utcnow()
            deleted_count += 1
            released_bytes += f.file_size_bytes

    req.deleted_documents = deleted_count
    req.remaining_documents = max(0, req.staged_documents - deleted_count)
    req.released_bytes = released_bytes
    req.remaining_bytes = remaining_bytes
    if any_failed or req.remaining_documents > 0:
        req.status = "delayed"
    else:
        req.status = "completed"
        req.completed_at = utcnow()

    await get_or_reconcile_quota(db, current_user.id)
    await db.commit()
    await db.refresh(req)
    return deletion_to_out(req)


@router.get("/storage/summary", response_model=StorageSummaryOut)
async def get_storage_summary(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> StorageSummaryOut:
    summary = await build_storage_summary(db, current_user.id)
    await db.commit()
    return summary


@router.get("/storage/breakdown", response_model=StorageBreakdownOut)
async def get_storage_breakdown(
    group_by: str = Query(default="category"),
    include_empty: bool = Query(default=True),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> StorageBreakdownOut:
    recs = await _active_records(db, current_user.id)
    mode = "file_type" if group_by == "file_type" else "category"
    total_active = 0
    items: list[StorageBreakdownItemOut] = []

    if mode == "category":
        cat_bytes: dict[str, int] = {}
        cat_docs: dict[str, int] = {}
        for r in recs:
            atts = await ensure_record_attachments(db, r)
            b = sum(a.file_size_bytes for a in atts)
            total_active += b
            cat_bytes[r.category] = cat_bytes.get(r.category, 0) + b
            cat_docs[r.category] = cat_docs.get(r.category, 0) + len(atts)
        denom = max(1, total_active)
        for slug, name, _desc, _icon, _order in CANONICAL_CATEGORIES:
            used = cat_bytes.get(slug, 0)
            if used == 0 and not include_empty:
                continue
            items.append(
                StorageBreakdownItemOut(
                    key=slug,
                    label=name,
                    bytes_used=used,
                    percentage=round((used / denom) * 100, 1) if total_active > 0 else 0.0,
                    document_count=cat_docs.get(slug, 0),
                )
            )
        items.sort(key=lambda x: x.bytes_used, reverse=True)
    else:
        ft_bytes: dict[str, int] = {"PDF": 0, "JPEG": 0, "PNG": 0, "WEBP": 0}
        ft_docs: dict[str, int] = {"PDF": 0, "JPEG": 0, "PNG": 0, "WEBP": 0}
        for r in recs:
            atts = await ensure_record_attachments(db, r)
            for a in atts:
                ext = Path(a.original_filename).suffix.lower()
                key = (
                    "JPEG"
                    if ext in (".jpg", ".jpeg") or a.mime_type == "image/jpeg"
                    else (
                        "PNG"
                        if ext == ".png" or a.mime_type == "image/png"
                        else ("WEBP" if ext == ".webp" else "PDF")
                    )
                )
                ft_bytes[key] += a.file_size_bytes
                ft_docs[key] += 1
                total_active += a.file_size_bytes
        denom = max(1, total_active)
        for k in ("PDF", "JPEG", "PNG", "WEBP"):
            used = ft_bytes[k]
            if used == 0 and not include_empty:
                continue
            items.append(
                StorageBreakdownItemOut(
                    key=k,
                    label=k,
                    bytes_used=used,
                    percentage=round((used / denom) * 100, 1) if total_active > 0 else 0.0,
                    document_count=ft_docs[k],
                )
            )

    await db.commit()
    return StorageBreakdownOut(
        group_by=mode,  # type: ignore[arg-type]
        active_document_bytes=total_active,
        items=items,
    )


@router.get("/storage/documents", response_model=StorageDocumentsOut)
async def list_storage_documents(
    sort: str = Query(default="largest"),
    file_type: str | None = Query(default=None),
    cursor: int = Query(default=0, ge=0),
    limit: int = Query(default=30, ge=1, le=100),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> StorageDocumentsOut:
    return await _query_storage_documents(
        db,
        user_id=current_user.id,
        query="",
        file_type=file_type,
        sort="smallest" if sort == "smallest" else "largest",
        cursor=cursor,
        limit=limit,
    )


@router.post("/storage/documents/search", response_model=StorageDocumentsOut)
async def search_storage_documents(
    payload: StorageDocumentsSearchIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> StorageDocumentsOut:
    return await _query_storage_documents(
        db,
        user_id=current_user.id,
        query=payload.query,
        file_type=payload.file_type,
        sort=payload.sort,
        cursor=payload.cursor,
        limit=payload.limit,
    )


async def _query_storage_documents(
    db: AsyncSession,
    *,
    user_id: str,
    query: str,
    file_type: str | None,
    sort: str,
    cursor: int,
    limit: int,
) -> StorageDocumentsOut:
    recs = await _active_records(db, user_id)
    q = query.strip().lower()
    ft = (file_type or "").strip().upper()
    docs: list[StorageDocumentItemOut] = []

    for r in recs:
        atts = await ensure_record_attachments(db, r)
        for a in atts:
            ext = Path(a.original_filename).suffix.lower()
            resolved_ft = (
                "JPEG"
                if ext in (".jpg", ".jpeg") or a.mime_type == "image/jpeg"
                else ("PNG" if ext == ".png" else ("WEBP" if ext == ".webp" else "PDF"))
            )
            if ft and ft != "ALL" and resolved_ft != ft:
                continue
            if q and q not in a.original_filename.lower() and q not in r.title.lower():
                continue
            docs.append(
                StorageDocumentItemOut(
                    attachment_id=a.id,
                    record_id=r.id,
                    record_title=r.title,
                    category=r.category,
                    original_filename=a.original_filename,
                    mime_type=a.mime_type,
                    file_size_bytes=a.file_size_bytes,
                    created_at=a.created_at,
                )
            )

    docs.sort(key=lambda d: d.file_size_bytes, reverse=(sort != "smallest"))
    total_bytes = sum(d.file_size_bytes for d in docs)
    page = docs[cursor : cursor + limit]
    next_cursor = cursor + limit if (cursor + limit) < len(docs) else None
    await db.commit()
    return StorageDocumentsOut(
        items=page,
        next_cursor=next_cursor,
        total_count=len(docs),
        total_bytes=total_bytes,
    )


@router.get("/storage/pending-cleanup", response_model=list[DeletionRequestOut])
async def list_pending_cleanup(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DeletionRequestOut]:
    rows = (
        await db.scalars(
            select(MedicalRecordDeletionRequestRecord)
            .where(MedicalRecordDeletionRequestRecord.user_id == current_user.id)
            .order_by(MedicalRecordDeletionRequestRecord.requested_at.desc())
            .limit(10)
        )
    ).all()
    return [deletion_to_out(r) for r in rows]


# ---------------------------------------------------------------------------
# Collection & Record Item Routes (with backward compatibility)
# ---------------------------------------------------------------------------


@router.get("", response_model=list[MedicalRecordOut])
async def list_records(
    category: str | None = Query(default=None),
    q: str = Query(default=""),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[MedicalRecordOut]:
    stmt = (
        select(MedicalRecordEntry)
        .where(
            MedicalRecordEntry.user_id == current_user.id,
            MedicalRecordEntry.status == "active",
        )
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
    outs = [await to_record_out(db, r) for r in rows]
    await db.commit()
    return outs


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
            MedicalRecordEntry.status == "active",
        )
    )
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medical record not found.",
        )
    out = await to_record_out(db, rec)
    await db.commit()
    return out


@router.post("", response_model=MedicalRecordOut, status_code=status.HTTP_201_CREATED)
async def create_record(
    payload: MedicalRecordCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    recorded_at = payload.recorded_date or utcnow()
    if recorded_at.tzinfo is None:
        recorded_at = recorded_at.replace(tzinfo=timezone.utc)

    notes, tags = parse_notes_and_tags(payload.summary)
    rec = MedicalRecordEntry(
        id=f"rec-{uuid4().hex[:8]}",
        user_id=current_user.id,
        title=payload.title.strip(),
        category=payload.category,
        provider_name=payload.provider_name.strip(),
        facility_name=(payload.facility_name or "").strip() or "Patient Uploaded",
        recorded_date=recorded_at,
        summary=payload.summary.strip(),
        notes=notes,
        tags=tags,
        status="active",
        version=1,
        findings=[f.model_dump() for f in payload.findings],
        attachment_label=(payload.attachment_label or "").strip() or None,
    )
    db.add(rec)
    await db.flush()
    await ensure_record_attachments(db, rec)
    await get_or_reconcile_quota(db, current_user.id)
    await record_audit(
        db,
        user_id=current_user.id,
        action="records.create",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return await to_record_out(db, rec)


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
            MedicalRecordEntry.status == "active",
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
    notes, tags = parse_notes_and_tags(payload.summary)
    rec.title = payload.title.strip()
    rec.category = payload.category
    rec.provider_name = payload.provider_name.strip()
    rec.facility_name = (payload.facility_name or "").strip() or "Patient Uploaded"
    rec.recorded_date = recorded_at
    rec.summary = payload.summary.strip()
    rec.notes = notes
    rec.tags = tags
    rec.version += 1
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
    return await to_record_out(db, rec)


@router.patch("/{record_id}", response_model=MedicalRecordOut)
async def patch_record_metadata(
    record_id: str,
    payload: RecordMetadataPatchIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicalRecordOut:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
            MedicalRecordEntry.status == "active",
        )
    )
    if rec is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Medical record not found.")

    if payload.expected_version is not None and rec.version != payload.expected_version:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Medical record has changed. Refresh to review the latest version.",
        )

    fields_set = payload.model_fields_set
    if "title" in fields_set:
        clean_title = (payload.title or "").strip()
        if not clean_title:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Record title cannot be blank.",
            )
        rec.title = clean_title
    if "category" in fields_set and payload.category is not None:
        rec.category = payload.category
    if "record_date" in fields_set and payload.record_date is not None:
        rd = (
            payload.record_date.replace(tzinfo=timezone.utc)
            if payload.record_date.tzinfo is None
            else payload.record_date.astimezone(timezone.utc)
        )
        if rd.date() > (utcnow() + timedelta(hours=14)).date():
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Record date cannot be in the future.",
            )
        rec.recorded_date = rd
    if "doctor_name" in fields_set:
        rec.provider_name = (payload.doctor_name or "").strip()
    if "facility_name" in fields_set:
        rec.facility_name = (payload.facility_name or "").strip()

    cur_notes, cur_tags = parse_notes_and_tags(rec.summary, rec.notes, rec.tags)
    if "notes" in fields_set:
        cur_notes = (payload.notes or "").strip()
    if "tags" in fields_set:
        dedup: list[str] = []
        for raw_t in payload.tags or []:
            t = raw_t.strip()[:30]
            if t and t.lower() not in {x.lower() for x in dedup}:
                dedup.append(t)
        cur_tags = dedup[:10]

    rec.notes = cur_notes
    rec.tags = cur_tags
    rec.summary = format_summary_with_tags(cur_notes, cur_tags)

    atts = await ensure_record_attachments(db, rec)
    if payload.removed_attachment_ids:
        remaining = [a for a in atts if a.id not in set(payload.removed_attachment_ids)]
        if not remaining and not payload.add_upload_session_id:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="At least one document is required on this record.",
            )
        for a in atts:
            if a.id in set(payload.removed_attachment_ids):
                await delete_physical_file(a.storage_path)
                await db.delete(a)
        atts = remaining

    if payload.attachment_order_ids:
        order_idx = {aid: idx for idx, aid in enumerate(payload.attachment_order_ids)}
        for a in atts:
            if a.id in order_idx:
                a.sort_order = order_idx[a.id]
        atts.sort(key=lambda x: x.sort_order)

    if payload.add_upload_session_id:
        add_sess = await db.scalar(
            select(RecordUploadSessionRecord).where(
                RecordUploadSessionRecord.id == payload.add_upload_session_id,
                RecordUploadSessionRecord.user_id == current_user.id,
            )
        )
        if add_sess is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Upload session not found.",
            )
        if add_sess.status not in ("created", "uploading"):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Upload session cannot be attached in its current state.",
            )
        staged = list(
            (
                await db.scalars(
                    select(RecordUploadFileRecord)
                    .where(
                        RecordUploadFileRecord.session_id == add_sess.id,
                        RecordUploadFileRecord.status == "staged",
                    )
                    .order_by(RecordUploadFileRecord.display_order.asc())
                )
            ).all()
        )
        if len(atts) + len(staged) > MAX_FILES_PER_RECORD:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Maximum 5 attachments allowed per medical record.",
            )
        if not atts and not staged:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="At least one document is required on this record.",
            )
        next_sort = (max((a.sort_order for a in atts), default=-1) + 1)
        added_bytes = 0
        for sf in staged:
            added_bytes += sf.file_size_bytes
            sf.status = "finalized"
            new_att = MedicalRecordAttachmentRecord(
                id=f"att-{uuid4().hex[:10]}",
                record_id=rec.id,
                user_id=current_user.id,
                storage_path=sf.storage_path,
                original_filename=sf.file_name,
                mime_type=sf.mime_type,
                file_size_bytes=sf.file_size_bytes,
                checksum_sha256=sf.checksum_sha256,
                sort_order=next_sort,
            )
            next_sort += 1
            db.add(new_att)
            atts.append(new_att)
        add_sess.status = "finalized"
        add_sess.record_id = rec.id
        await db.flush()
        quota = await get_or_reconcile_quota(db, current_user.id)
        quota.staged_bytes = max(0, quota.staged_bytes - added_bytes)
        quota.reserved_bytes = max(0, quota.reserved_bytes - add_sess.reserved_bytes)
        add_sess.reserved_bytes = 0

    rec.attachment_label = ", ".join(a.original_filename for a in atts)
    rec.version += 1

    await db.flush()
    await get_or_reconcile_quota(db, current_user.id)
    await record_audit(
        db,
        user_id=current_user.id,
        action="records.patch_metadata",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(rec)
    return await to_record_out(db, rec)


@router.post("/{record_id}/attachments/{attachment_id}/access", response_model=AttachmentAccessOut)
async def generate_attachment_access_url(
    record_id: str,
    attachment_id: str,
    _: AttachmentAccessIn | None = None,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AttachmentAccessOut:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
            MedicalRecordEntry.status == "active",
        )
    )
    if rec is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Medical record not found.")

    atts = await ensure_record_attachments(db, rec)
    att = next((a for a in atts if a.id == attachment_id), None)
    if att is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment not found.")

    token, expires_at = create_signed_access_token(att.id, current_user.id, ttl_seconds=300)
    prefix = get_settings().api_v1_prefix
    await db.commit()
    return AttachmentAccessOut(
        attachment_id=att.id,
        original_filename=att.original_filename,
        mime_type=att.mime_type,
        file_size_bytes=att.file_size_bytes,
        access_url=f"{prefix}/records/attachments/download/{token}",
        expires_in=300,
        expires_at=expires_at,
    )


@router.post("/{record_id}/export-zip")
async def export_record_zip(
    record_id: str,
    payload: ExportZipIn,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Response:
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
            MedicalRecordEntry.status == "active",
        )
    )
    if rec is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Medical record not found.")

    atts = await ensure_record_attachments(db, rec)
    if payload.attachment_ids:
        chosen = [a for a in atts if a.id in set(payload.attachment_ids)]
    else:
        chosen = atts
    if not chosen:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Select at least one attachment to export.",
        )

    zip_bytes = await build_zip_archive(
        rec,
        chosen,
        include_summary=payload.include_summary,
        include_provider=payload.include_provider,
        include_notes=payload.include_notes,
        include_tags=payload.include_tags,
    )
    safe_name = sanitize_filename(payload.file_name)
    if not safe_name.lower().endswith(".zip"):
        safe_name = f"{safe_name}.zip"

    await record_audit(
        db,
        user_id=current_user.id,
        action="records.export_zip",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    return Response(
        content=zip_bytes,
        media_type="application/zip",
        headers={
            "Content-Disposition": f'attachment; filename="{safe_name}"',
            "Cache-Control": "no-store",
        },
    )


@router.delete("/{record_id}")
async def delete_record(
    record_id: str,
    async_delete: bool = Query(default=False),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    rec = await db.scalar(
        select(MedicalRecordEntry).where(
            MedicalRecordEntry.id == record_id,
            MedicalRecordEntry.user_id == current_user.id,
        )
    )
    if rec is None:
        if async_delete:
            existing_req = await db.scalar(
                select(MedicalRecordDeletionRequestRecord).where(
                    MedicalRecordDeletionRequestRecord.record_id == record_id,
                    MedicalRecordDeletionRequestRecord.user_id == current_user.id,
                )
            )
            if existing_req is not None:
                return Response(
                    content=deletion_to_out(existing_req).model_dump_json(),
                    media_type="application/json",
                    status_code=status.HTTP_202_ACCEPTED,
                )
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Medical record not found.",
        )

    atts = await ensure_record_attachments(db, rec)
    staged_bytes = sum(a.file_size_bytes for a in atts)

    if not async_delete:
        for a in atts:
            await delete_physical_file(a.storage_path)
        await record_audit(
            db,
            user_id=current_user.id,
            action="records.delete",
            resource_type="medical_record",
            resource_id=rec.id,
        )
        await db.delete(rec)
        await get_or_reconcile_quota(db, current_user.id)
        await db.commit()
        return Response(status_code=status.HTTP_204_NO_CONTENT)

    req = MedicalRecordDeletionRequestRecord(
        id=f"del-{uuid4().hex[:10]}",
        user_id=current_user.id,
        record_id=rec.id,
        record_title=rec.title,
        status="pending",
        staged_documents=len(atts),
        deleted_documents=0,
        remaining_documents=len(atts),
        staged_bytes=staged_bytes,
        released_bytes=0,
        remaining_bytes=staged_bytes,
    )
    db.add(req)
    await db.flush()

    for a in atts:
        db.add(
            MedicalRecordDeletionFileRecord(
                id=f"delf-{uuid4().hex[:10]}",
                request_id=req.id,
                storage_path=a.storage_path,
                file_name=a.original_filename,
                file_size_bytes=a.file_size_bytes,
                cleanup_status="pending",
            )
        )

    rec.status = "deletion_pending"
    rec.version += 1
    await get_or_reconcile_quota(db, current_user.id)
    await record_audit(
        db,
        user_id=current_user.id,
        action="records.delete_async",
        resource_type="medical_record",
        resource_id=rec.id,
    )
    await db.commit()
    await db.refresh(req)
    return Response(
        content=deletion_to_out(req).model_dump_json(),
        media_type="application/json",
        status_code=status.HTTP_202_ACCEPTED,
    )
