from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.schemas.models import MedicalRecordOut, RecordCategoryLiteral


class RecordCategoryOut(BaseModel):
    id: str
    slug: str
    name: str
    description: str
    icon_key: str
    sort_order: int
    record_count: int = 0
    total_bytes: int = 0


class RecordSummaryOut(BaseModel):
    active_record_count: int
    active_attachment_count: int
    active_document_bytes: int


class StorageSummaryOut(BaseModel):
    quota_bytes: int
    used_bytes: int
    active_document_bytes: int
    pending_cleanup_bytes: int
    staged_upload_bytes: int
    reserved_bytes: int
    allocated_bytes: int
    available_bytes: int
    usage_percentage: float
    allocated_percentage: float
    storage_status: Literal["normal", "warning", "critical", "full"]
    active_record_count: int
    active_attachment_count: int
    pending_deletion_count: int
    incomplete_upload_count: int


class RecordsDashboardOut(BaseModel):
    summary: RecordSummaryOut
    categories: list[RecordCategoryOut]
    recent_records: list[MedicalRecordOut]
    storage: StorageSummaryOut


class RecordSearchFiltersIn(BaseModel):
    categories: list[str] = Field(default_factory=list)
    file_types: list[str] = Field(default_factory=list)
    date_from: datetime | None = None
    date_to: datetime | None = None
    provider: str | None = None
    tag: str | None = None


class RecordSearchIn(BaseModel):
    query: str = ""
    scope: Literal["all", "title", "provider", "notes", "tags"] = "all"
    filters: RecordSearchFiltersIn = Field(default_factory=RecordSearchFiltersIn)
    sort: Literal["newest", "oldest", "title_asc", "size_desc"] = "newest"
    cursor: int = Field(default=0, ge=0)
    limit: int = Field(default=20, ge=1, le=100)


class RecordSearchOut(BaseModel):
    items: list[MedicalRecordOut]
    next_cursor: int | None = None
    total_count: int


class RecordSearchSuggestionIn(BaseModel):
    query: str = ""
    scope: str = "all"


class RecordFilterOptionsOut(BaseModel):
    categories: list[RecordCategoryOut]
    providers: list[str]
    facilities: list[str]
    tags: list[str]
    file_types: list[str]


class RecordFilterOptionsSearchIn(BaseModel):
    type: Literal["provider", "facility", "tag"]
    query: str = ""
    cursor: int = Field(default=0, ge=0)
    limit: int = Field(default=20, ge=1, le=50)


class RecordFilterCountOut(BaseModel):
    matching_count: int


class UploadConfigOut(BaseModel):
    max_files: int = 5
    max_file_size_bytes: int = 10_000_000
    max_record_bytes: int = 50_000_000
    quota_bytes: int = 250_000_000
    allowed_mime_types: list[str]
    allowed_extensions: list[str]
    session_ttl_seconds: int = 86400


class UploadSessionCreateIn(BaseModel):
    client_submission_id: str = Field(min_length=4, max_length=120)
    expected_attachment_count: int = Field(default=1, ge=1, le=5)
    expected_total_bytes: int = Field(default=0, ge=0, le=50_000_000)


class UploadSessionFileOut(BaseModel):
    id: str
    client_attachment_id: str
    file_name: str
    mime_type: str
    file_size_bytes: int
    checksum_sha256: str
    display_order: int
    status: str


class UploadSessionOut(BaseModel):
    id: str
    client_submission_id: str
    record_id: str | None = None
    expected_attachment_count: int
    status: str
    reserved_bytes: int
    cleanup_status: str
    expires_at: datetime
    created_at: datetime
    files: list[UploadSessionFileOut] = Field(default_factory=list)


class UploadSessionFinalizeIn(BaseModel):
    title: str = Field(min_length=1, max_length=150)
    category: RecordCategoryLiteral
    record_date: datetime
    doctor_name: str | None = Field(default=None, max_length=150)
    facility_name: str | None = Field(default=None, max_length=150)
    notes: str = Field(default="", max_length=2000)
    tags: list[str] = Field(default_factory=list)
    attachment_ids: list[str] = Field(default_factory=list)


class RecordMetadataPatchIn(BaseModel):
    expected_version: int | None = None
    title: str | None = Field(default=None, max_length=150)
    category: RecordCategoryLiteral | None = None
    record_date: datetime | None = None
    doctor_name: str | None = Field(default=None, max_length=150)
    facility_name: str | None = Field(default=None, max_length=150)
    notes: str | None = Field(default=None, max_length=2000)
    tags: list[str] | None = None
    attachment_order_ids: list[str] | None = None
    removed_attachment_ids: list[str] = Field(default_factory=list)
    add_upload_session_id: str | None = None


class AttachmentAccessIn(BaseModel):
    purpose: Literal["view", "download", "share"] = "view"


class AttachmentAccessOut(BaseModel):
    attachment_id: str
    original_filename: str
    mime_type: str
    file_size_bytes: int
    access_url: str
    expires_in: int = 300
    expires_at: datetime


class ExportZipIn(BaseModel):
    attachment_ids: list[str] = Field(default_factory=list)
    include_summary: bool = False
    include_provider: bool = False
    include_notes: bool = False
    include_tags: bool = False
    file_name: str = Field(default="healora-export", min_length=1, max_length=120)


class DeletionRequestOut(BaseModel):
    request_id: str
    record_id: str
    record_title: str
    status: str
    staged_documents: int
    deleted_documents: int
    remaining_documents: int
    staged_bytes: int
    released_bytes: int
    remaining_bytes: int
    requested_at: datetime
    completed_at: datetime | None = None


class StorageBreakdownItemOut(BaseModel):
    key: str
    label: str
    bytes_used: int
    percentage: float
    document_count: int


class StorageBreakdownOut(BaseModel):
    group_by: Literal["category", "file_type"]
    active_document_bytes: int
    items: list[StorageBreakdownItemOut]


class StorageDocumentItemOut(BaseModel):
    attachment_id: str
    record_id: str
    record_title: str
    category: str
    original_filename: str
    mime_type: str
    file_size_bytes: int
    created_at: datetime


class StorageDocumentsOut(BaseModel):
    items: list[StorageDocumentItemOut]
    next_cursor: int | None = None
    total_count: int
    total_bytes: int


class StorageDocumentsSearchIn(BaseModel):
    query: str = ""
    file_type: str | None = None
    sort: Literal["largest", "smallest"] = "largest"
    cursor: int = Field(default=0, ge=0)
    limit: int = Field(default=30, ge=1, le=100)
