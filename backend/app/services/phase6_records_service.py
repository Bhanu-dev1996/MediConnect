from __future__ import annotations

import hashlib
import hmac
import io
import json
import os
import re
import time
import zipfile
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote
from uuid import uuid4

import httpx
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.db.models import (
    MedicalRecordAttachmentRecord,
    MedicalRecordDeletionRequestRecord,
    MedicalRecordEntry,
    PatientStorageQuotaRecord,
    RecordCategoryRecord,
    RecordUploadSessionRecord,
)
from app.schemas.models import MedicalRecordOut, RecordAttachmentOut, RecordFindingSchema
from app.schemas.phase6_records import (
    DeletionRequestOut,
    RecordCategoryOut,
    RecordSummaryOut,
    StorageSummaryOut,
)

STORAGE_ROOT = Path(__file__).resolve().parents[2] / "storage" / "medical_records"

DEFAULT_QUOTA_BYTES = 250_000_000
MAX_FILE_BYTES = 10_000_000
MAX_RECORD_BYTES = 50_000_000
MAX_FILES_PER_RECORD = 5

ALLOWED_MIME_BY_EXT = {
    ".pdf": "application/pdf",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
}

CANONICAL_CATEGORIES: list[tuple[str, str, str, str, int]] = [
    ("prescription", "Prescriptions", "Medications & dosage orders", "pill", 1),
    ("lab_result", "Lab Reports", "Blood tests & clinical panels", "flaskConical", 2),
    ("imaging", "Radiology", "X-rays, MRI, CT & ultrasound", "scanLine", 3),
    ("discharge_summary", "Discharge Summaries", "Hospital discharge & inpatient reports", "fileText", 4),
    ("visit_summary", "Consultation Notes", "Doctor consultation & visit summaries", "stethoscope", 5),
    ("vaccination", "Vaccinations", "Immunization & vaccine certificates", "syringe", 6),
    ("health_checkup", "Health Checkups", "Annual wellness & preventive exams", "heartPulse", 7),
    ("medical_certificate", "Medical Certificates", "Fitness, leave & clinical certificates", "fileCheck", 8),
    ("other", "Other Documents", "Health insurance & other records", "folder", 9),
]

CATEGORY_MAP = {slug: (name, desc, icon_key, order) for slug, name, desc, icon_key, order in CANONICAL_CATEGORIES}


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def sanitize_filename(raw: str) -> str:
    clean = Path(raw.strip()).name
    clean = re.sub(r"[^A-Za-z0-9._-]+", "_", clean).strip("._")
    return clean or f"document_{uuid4().hex[:6]}.pdf"


def parse_notes_and_tags(raw_summary: str, stored_notes: str = "", stored_tags: list[str] | None = None) -> tuple[str, list[str]]:
    if stored_notes or (stored_tags and len(stored_tags) > 0):
        return stored_notes or raw_summary, list(stored_tags or [])
    working = (raw_summary or "").strip()
    tags: list[str] = []
    marker = "• Tags:"
    idx = working.rfind(marker)
    if idx != -1:
        raw_tags = working[idx + len(marker) :].strip()
        working = working[:idx].strip()
        for part in raw_tags.split(","):
            t = part.strip()
            if t and t.lower() not in {x.lower() for x in tags}:
                tags.append(t)
    return working, tags[:10]


def format_summary_with_tags(notes: str, tags: list[str]) -> str:
    clean = (notes or "").strip()
    clean_tags = [t.strip() for t in tags if t.strip()][:10]
    if not clean_tags:
        return clean or "Patient uploaded medical record."
    joined = ", ".join(clean_tags)
    return f"{clean} • Tags: {joined}" if clean else f"• Tags: {joined}"


def validate_upload_bytes(filename: str, mime_type: str | None, content: bytes) -> tuple[str, str, str]:
    if not content:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Uploaded file cannot be empty.",
        )
    if len(content) > MAX_FILE_BYTES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="File exceeds 10 MB maximum limit.",
        )
    safe_name = sanitize_filename(filename)
    ext = Path(safe_name).suffix.lower()
    if ext not in ALLOWED_MIME_BY_EXT:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Unsupported file format. Upload PDF, JPG, PNG, or WEBP.",
        )
    resolved_mime = ALLOWED_MIME_BY_EXT[ext]
    if mime_type and mime_type.strip().lower() not in (
        resolved_mime,
        "image/jpg",
        "application/octet-stream",
    ):
        if not mime_type.strip().lower().startswith(("application/pdf", "image/")):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Unsupported MIME type.",
            )
    checksum = hashlib.sha256(content).hexdigest()
    return safe_name, resolved_mime, checksum


def _validate_relative_path(relative_storage_path: str) -> str:
    clean = (relative_storage_path or "").strip().replace("\\", "/").lstrip("/")
    if not clean or "\x00" in clean:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Invalid storage path.",
        )
    parts = [p for p in clean.split("/") if p]
    if not parts or any(p in (".", "..") for p in parts):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Invalid storage path.",
        )
    return "/".join(parts)


def _supabase_object_key(relative_storage_path: str, bucket: str) -> tuple[str, str]:
    clean = _validate_relative_path(relative_storage_path)
    prefix = f"{bucket.strip('/')}/"
    raw_key = clean[len(prefix) :] if clean.startswith(prefix) else clean
    encoded_key = "/".join(quote(seg, safe="-_.~") for seg in raw_key.split("/"))
    return raw_key, encoded_key


def _supabase_headers(settings: Settings, content_type: str | None = None) -> dict[str, str]:
    key = settings.supabase_service_role_key.strip()
    headers = {
        "Authorization": f"Bearer {key}",
        "apikey": key,
    }
    if content_type:
        headers["Content-Type"] = content_type
    return headers


def _create_storage_http_client() -> httpx.AsyncClient:
    return httpx.AsyncClient(timeout=20.0)


async def _ensure_supabase_bucket(client: httpx.AsyncClient, settings: Settings) -> None:
    base = settings.supabase_url.strip().rstrip("/")
    bucket = settings.supabase_storage_bucket.strip()
    try:
        resp = await client.post(
            f"{base}/storage/v1/bucket",
            headers=_supabase_headers(settings, "application/json"),
            json={
                "id": bucket,
                "name": bucket,
                "public": False,
                "file_size_limit": MAX_FILE_BYTES,
            },
        )
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Unable to reach cloud document storage.",
        ) from exc
    if resp.status_code not in (200, 201, 409):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Unable to initialize cloud storage bucket ({resp.status_code}).",
        )


def _is_not_found_storage_response(resp: httpx.Response) -> bool:
    if resp.status_code == 404:
        return True
    if resp.status_code == 400 and "not found" in resp.text.lower():
        return True
    return False


def _synthesize_placeholder_bytes(
    *,
    filename: str,
    record_title: str,
    mime_type: str,
) -> bytes:
    # For seeded/demo attachments with metadata only, produce real valid minimal bytes
    if mime_type == "application/pdf" or filename.lower().endswith(".pdf"):
        safe_title = re.sub(r"[()\\]", "", f"{record_title} - {filename}")[:70]
        stream = f"BT /F1 14 Tf 50 740 Td ({safe_title}) Tj ET".encode("latin-1", "ignore")
        return (
            b"%PDF-1.4\n"
            b"1 0 obj<< /Type /Catalog /Pages 2 0 R >>endobj\n"
            b"2 0 obj<< /Type /Pages /Kids [3 0 R] /Count 1 >>endobj\n"
            b"3 0 obj<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>endobj\n"
            b"4 0 obj<< /Length " + str(len(stream)).encode() + b" >>stream\n" + stream + b"\nendstream\nendobj\n"
            b"5 0 obj<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>endobj\n"
            b"xref\n0 6\n0000000000 65535 f \ntrailer<< /Size 6 /Root 1 0 R >>\nstartxref\n9\n%%EOF\n"
        )
    # Minimal valid 1x1 PNG fallback
    return (
        b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01"
        b"\x08\x06\x00\x00\x00\x1f\x15c4\x00\x00\x00\rIDATx\x9cc```\xf8\x0f\x00"
        b"\x01\x04\x01\x00\x94\xa9\xd3\xd4\x00\x00\x00\x00IEND\xaeB`\x82"
    )


async def save_file_bytes(
    relative_storage_path: str,
    content: bytes,
    *,
    mime_type: str = "application/octet-stream",
) -> None:
    clean_rel = _validate_relative_path(relative_storage_path)
    settings = get_settings()
    if settings.has_supabase_storage:
        base = settings.supabase_url.strip().rstrip("/")
        bucket = settings.supabase_storage_bucket.strip()
        _, encoded_key = _supabase_object_key(clean_rel, bucket)
        url = f"{base}/storage/v1/object/{bucket}/{encoded_key}"
        headers = {
            **_supabase_headers(settings, mime_type),
            "x-upsert": "true",
        }
        try:
            async with _create_storage_http_client() as client:
                resp = await client.post(url, headers=headers, content=content)
                if _is_not_found_storage_response(resp) and "bucket" in resp.text.lower():
                    await _ensure_supabase_bucket(client, settings)
                    resp = await client.post(url, headers=headers, content=content)
        except httpx.HTTPError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to store document in cloud storage.",
            ) from exc
        if resp.status_code >= 400:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Cloud storage upload failed ({resp.status_code}).",
            )
        return

    target = (STORAGE_ROOT / clean_rel).resolve()
    if not str(target).startswith(str(STORAGE_ROOT.resolve())):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Invalid storage path.",
        )
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(content)


async def read_or_synthesize_bytes(
    relative_storage_path: str,
    *,
    filename: str,
    record_title: str,
    mime_type: str,
) -> bytes:
    clean_rel = _validate_relative_path(relative_storage_path)
    settings = get_settings()
    if settings.has_supabase_storage:
        base = settings.supabase_url.strip().rstrip("/")
        bucket = settings.supabase_storage_bucket.strip()
        _, encoded_key = _supabase_object_key(clean_rel, bucket)
        url = f"{base}/storage/v1/object/{bucket}/{encoded_key}"
        try:
            async with _create_storage_http_client() as client:
                resp = await client.get(url, headers=_supabase_headers(settings))
        except httpx.HTTPError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Unable to retrieve stored document.",
            ) from exc
        if resp.status_code == 200:
            return resp.content
        if not _is_not_found_storage_response(resp):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Cloud storage download failed ({resp.status_code}).",
            )

    target = (STORAGE_ROOT / clean_rel).resolve()
    if str(target).startswith(str(STORAGE_ROOT.resolve())) and target.is_file():
        return target.read_bytes()

    return _synthesize_placeholder_bytes(
        filename=filename,
        record_title=record_title,
        mime_type=mime_type,
    )


async def delete_physical_file(relative_storage_path: str) -> None:
    clean_rel = _validate_relative_path(relative_storage_path)
    target = (STORAGE_ROOT / clean_rel).resolve()
    if str(target).startswith(str(STORAGE_ROOT.resolve())) and target.is_file():
        target.unlink(missing_ok=True)

    settings = get_settings()
    if settings.has_supabase_storage:
        base = settings.supabase_url.strip().rstrip("/")
        bucket = settings.supabase_storage_bucket.strip()
        raw_key, _ = _supabase_object_key(clean_rel, bucket)
        url = f"{base}/storage/v1/object/{bucket}"
        try:
            async with _create_storage_http_client() as client:
                resp = await client.request(
                    "DELETE",
                    url,
                    headers=_supabase_headers(settings, "application/json"),
                    json={"prefixes": [raw_key]},
                )
        except httpx.HTTPError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Cloud storage cleanup failed.",
            ) from exc
        if resp.status_code >= 400 and not _is_not_found_storage_response(resp):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Cloud storage cleanup failed ({resp.status_code}).",
            )


def create_signed_access_token(attachment_id: str, user_id: str, ttl_seconds: int = 300) -> tuple[str, datetime]:
    exp_ts = int(time.time()) + ttl_seconds
    expires_at = datetime.fromtimestamp(exp_ts, tz=timezone.utc)
    payload = f"{attachment_id}:{user_id}:{exp_ts}"
    secret = get_settings().jwt_secret.encode("utf-8")
    sig = hmac.new(secret, payload.encode("utf-8"), hashlib.sha256).hexdigest()
    token = f"{attachment_id}.{user_id}.{exp_ts}.{sig}"
    return token, expires_at


def verify_signed_access_token(token: str) -> tuple[str, str]:
    parts = token.split(".")
    if len(parts) != 4:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Invalid access token.")
    att_id, user_id, exp_str, sig = parts
    try:
        exp_ts = int(exp_str)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Invalid access token.") from exc
    if exp_ts < int(time.time()):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Document link expired.")
    expected = hmac.new(
        get_settings().jwt_secret.encode("utf-8"),
        f"{att_id}:{user_id}:{exp_ts}".encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()
    if not hmac.compare_digest(expected, sig):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Invalid access signature.")
    return att_id, user_id


async def ensure_record_attachments(
    db: AsyncSession,
    rec: MedicalRecordEntry,
) -> list[MedicalRecordAttachmentRecord]:
    atts = (
        await db.scalars(
            select(MedicalRecordAttachmentRecord)
            .where(MedicalRecordAttachmentRecord.record_id == rec.id)
            .order_by(MedicalRecordAttachmentRecord.sort_order.asc())
        )
    ).all()
    if atts:
        return list(atts)

    raw_label = (rec.attachment_label or "").strip()
    names = [n.strip() for n in raw_label.split(",") if n.strip()] if raw_label else [f"{sanitize_filename(rec.title)}.pdf"]
    created: list[MedicalRecordAttachmentRecord] = []
    for idx, fname in enumerate(names):
        ext = Path(fname).suffix.lower()
        mime = ALLOWED_MIME_BY_EXT.get(ext, "application/pdf")
        size_b = 1_600_000 if mime.startswith("image/") else 2_000_000
        att = MedicalRecordAttachmentRecord(
            id=f"att-{rec.id}-{idx}-{uuid4().hex[:6]}",
            record_id=rec.id,
            user_id=rec.user_id,
            storage_path=f"users/{rec.user_id}/records/{rec.id}/{idx}_{sanitize_filename(fname)}",
            original_filename=fname,
            mime_type=mime,
            file_size_bytes=size_b,
            checksum_sha256="migrated",
            sort_order=idx,
        )
        db.add(att)
        created.append(att)
    await db.flush()
    return created


async def get_or_reconcile_quota(db: AsyncSession, user_id: str) -> PatientStorageQuotaRecord:
    quota = await db.get(PatientStorageQuotaRecord, user_id)
    active_recs = (
        await db.scalars(
            select(MedicalRecordEntry).where(
                MedicalRecordEntry.user_id == user_id,
                MedicalRecordEntry.status == "active",
            )
        )
    ).all()
    for r in active_recs:
        await ensure_record_attachments(db, r)

    active_atts = (
        await db.scalars(
            select(MedicalRecordAttachmentRecord)
            .join(MedicalRecordEntry, MedicalRecordAttachmentRecord.record_id == MedicalRecordEntry.id)
            .where(
                MedicalRecordAttachmentRecord.user_id == user_id,
                MedicalRecordEntry.status == "active",
            )
        )
    ).all()
    active_bytes = sum(max(0, a.file_size_bytes) for a in active_atts)

    open_deletions = (
        await db.scalars(
            select(MedicalRecordDeletionRequestRecord).where(
                MedicalRecordDeletionRequestRecord.user_id == user_id,
                MedicalRecordDeletionRequestRecord.status.in_(["pending", "processing", "delayed"]),
            )
        )
    ).all()
    pending_bytes = sum(max(0, d.remaining_bytes) for d in open_deletions)

    open_sessions = (
        await db.scalars(
            select(RecordUploadSessionRecord).where(
                RecordUploadSessionRecord.user_id == user_id,
                RecordUploadSessionRecord.status.in_(["created", "uploading"]),
                RecordUploadSessionRecord.expires_at > utcnow(),
            )
        )
    ).all()
    reserved_bytes = sum(max(0, s.reserved_bytes) for s in open_sessions)

    if quota is None:
        quota = PatientStorageQuotaRecord(
            user_id=user_id,
            quota_bytes=DEFAULT_QUOTA_BYTES,
            active_bytes=active_bytes,
            pending_cleanup_bytes=pending_bytes,
            staged_bytes=0,
            reserved_bytes=reserved_bytes,
            last_reconciled_at=utcnow(),
        )
        db.add(quota)
    else:
        quota.active_bytes = active_bytes
        quota.pending_cleanup_bytes = pending_bytes
        quota.reserved_bytes = reserved_bytes
        quota.last_reconciled_at = utcnow()

    await db.flush()
    return quota


async def build_storage_summary(db: AsyncSession, user_id: str) -> StorageSummaryOut:
    quota = await get_or_reconcile_quota(db, user_id)
    active_recs = (
        await db.scalars(
            select(MedicalRecordEntry).where(
                MedicalRecordEntry.user_id == user_id,
                MedicalRecordEntry.status == "active",
            )
        )
    ).all()
    active_atts = (
        await db.scalars(
            select(MedicalRecordAttachmentRecord)
            .join(MedicalRecordEntry, MedicalRecordAttachmentRecord.record_id == MedicalRecordEntry.id)
            .where(
                MedicalRecordAttachmentRecord.user_id == user_id,
                MedicalRecordEntry.status == "active",
            )
        )
    ).all()
    pending_del_count = len(
        (
            await db.scalars(
                select(MedicalRecordDeletionRequestRecord.id).where(
                    MedicalRecordDeletionRequestRecord.user_id == user_id,
                    MedicalRecordDeletionRequestRecord.status.in_(["pending", "processing", "delayed"]),
                )
            )
        ).all()
    )
    incomplete_count = len(
        (
            await db.scalars(
                select(RecordUploadSessionRecord.id).where(
                    RecordUploadSessionRecord.user_id == user_id,
                    RecordUploadSessionRecord.status.in_(["created", "uploading"]),
                    RecordUploadSessionRecord.expires_at > utcnow(),
                )
            )
        ).all()
    )

    used_bytes = quota.active_bytes + quota.pending_cleanup_bytes + quota.staged_bytes
    allocated_bytes = used_bytes + quota.reserved_bytes
    available_bytes = max(0, quota.quota_bytes - allocated_bytes)
    usage_pct = round((used_bytes / quota.quota_bytes) * 100, 1) if quota.quota_bytes > 0 else 0.0
    alloc_pct = round((allocated_bytes / quota.quota_bytes) * 100, 1) if quota.quota_bytes > 0 else 0.0
    storage_status = (
        "full"
        if alloc_pct >= 100.0
        else ("critical" if alloc_pct >= 95.0 else ("warning" if alloc_pct >= 80.0 else "normal"))
    )

    return StorageSummaryOut(
        quota_bytes=quota.quota_bytes,
        used_bytes=used_bytes,
        active_document_bytes=quota.active_bytes,
        pending_cleanup_bytes=quota.pending_cleanup_bytes,
        staged_upload_bytes=quota.staged_bytes,
        reserved_bytes=quota.reserved_bytes,
        allocated_bytes=allocated_bytes,
        available_bytes=available_bytes,
        usage_percentage=usage_pct,
        allocated_percentage=alloc_pct,
        storage_status=storage_status,
        active_record_count=len(active_recs),
        active_attachment_count=len(active_atts),
        pending_deletion_count=pending_del_count,
        incomplete_upload_count=incomplete_count,
    )


async def to_record_out(db: AsyncSession, rec: MedicalRecordEntry) -> MedicalRecordOut:
    atts = await ensure_record_attachments(db, rec)
    notes, tags = parse_notes_and_tags(rec.summary, rec.notes, rec.tags)
    findings = [RecordFindingSchema.model_validate(item) for item in (rec.findings or [])]
    att_outs = [
        RecordAttachmentOut(
            id=a.id,
            original_filename=a.original_filename,
            mime_type=a.mime_type,
            file_size_bytes=a.file_size_bytes,
            sort_order=a.sort_order,
        )
        for a in atts
    ]
    total_size = sum(a.file_size_bytes for a in atts)
    label = ", ".join(a.original_filename for a in atts) if atts else rec.attachment_label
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
        attachment_label=label,
        notes=notes,
        tags=tags,
        status=rec.status,
        is_demo=rec.is_demo,
        version=rec.version,
        attachment_count=len(att_outs),
        total_size_bytes=total_size,
        attachments=att_outs,
        created_at=rec.created_at,
        updated_at=rec.updated_at,
    )


async def build_zip_archive(
    record: MedicalRecordEntry,
    attachments: list[MedicalRecordAttachmentRecord],
    *,
    include_summary: bool,
    include_provider: bool,
    include_notes: bool,
    include_tags: bool,
) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        used_names: set[str] = set()
        for att in attachments:
            name = sanitize_filename(att.original_filename)
            if name in used_names:
                stem, dot, ext = name.rpartition(".")
                name = f"{stem}_{att.sort_order}{dot}{ext}" if dot else f"{name}_{att.sort_order}"
            used_names.add(name)
            data = await read_or_synthesize_bytes(
                att.storage_path,
                filename=att.original_filename,
                record_title=record.title,
                mime_type=att.mime_type,
            )
            zf.writestr(name, data)

        if include_summary:
            notes, tags = parse_notes_and_tags(record.summary, record.notes, record.tags)
            lines = [
                f"Healora Medical Record Export",
                f"Title: {record.title}",
                f"Category: {CATEGORY_MAP.get(record.category, (record.category,))[0]}",
                f"Record Date: {record.recorded_date.date().isoformat()}",
                f"Documents Included: {len(attachments)}",
            ]
            if include_provider:
                lines.append(f"Doctor: {record.provider_name}")
                lines.append(f"Facility: {record.facility_name}")
            if include_notes and notes:
                lines.append(f"Notes: {notes}")
            if include_tags and tags:
                lines.append(f"Tags: {', '.join(tags)}")
            zf.writestr("record_summary.txt", "\n".join(lines).encode("utf-8"))
    return buf.getvalue()


def deletion_to_out(d: MedicalRecordDeletionRequestRecord) -> DeletionRequestOut:
    return DeletionRequestOut(
        request_id=d.id,
        record_id=d.record_id,
        record_title=d.record_title,
        status=d.status,
        staged_documents=d.staged_documents,
        deleted_documents=d.deleted_documents,
        remaining_documents=d.remaining_documents,
        staged_bytes=d.staged_bytes,
        released_bytes=d.released_bytes,
        remaining_bytes=d.remaining_bytes,
        requested_at=d.requested_at,
        completed_at=d.completed_at,
    )
