import io
import json
import zipfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx
import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings
from app.db.database import reset_engine
from app.main import create_app


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch):
    from app.core import email_service
    from app.routers import auth as auth_router
    from app.services import phase6_records_service

    monkeypatch.setattr(email_service, "is_email_configured", lambda _=None: False)
    monkeypatch.setattr(auth_router, "is_email_configured", lambda: False)
    monkeypatch.setattr(phase6_records_service, "STORAGE_ROOT", tmp_path / "storage")

    db_file = tmp_path / "test_phase6.db"
    reset_engine(f"sqlite+aiosqlite:///{db_file.as_posix()}")
    app = create_app()
    with TestClient(app) as test_client:
        yield test_client


def _register_and_auth(client: TestClient, email: str, name: str = "Phase6 Patient") -> dict[str, str]:
    resp = client.post(
        "/api/v1/auth/register",
        json={
            "email": email,
            "password": "Password123!",
            "full_name": name,
            "phone": "+1 512 555 0199",
        },
    )
    assert resp.status_code in (200, 201), resp.text
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_phase6_full_records_and_storage_lifecycle(client: TestClient):
    headers_a = _register_and_auth(client, "phase6_a@mediconnect.demo", "Patient A")
    headers_b = _register_and_auth(client, "phase6_b@mediconnect.demo", "Patient B")

    # 1. Dashboard & categories
    dash = client.get("/api/v1/records/dashboard", headers=headers_a)
    assert dash.status_code == 200
    assert len(dash.json()["categories"]) == 9
    assert dash.json()["storage"]["quota_bytes"] == 250_000_000

    cfg = client.get("/api/v1/records/upload-config", headers=headers_a)
    assert cfg.status_code == 200
    assert cfg.json()["max_files"] == 5

    # 2. Upload Session reservation + idempotency
    sess_payload = {
        "client_submission_id": "sub-phase6-001",
        "expected_attachment_count": 2,
        "expected_total_bytes": 1024,
    }
    s1 = client.post("/api/v1/records/upload-sessions", headers=headers_a, json=sess_payload)
    assert s1.status_code == 201
    sess_id = s1.json()["id"]

    s2 = client.post("/api/v1/records/upload-sessions", headers=headers_a, json=sess_payload)
    assert s2.status_code == 201
    assert s2.json()["id"] == sess_id

    # Cross-account access rejected
    assert client.get(f"/api/v1/records/upload-sessions/{sess_id}", headers=headers_b).status_code == 404

    # 3. Upload 2 attachments (PDF + PNG) + reject duplicate checksum
    pdf_bytes = b"%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n"
    png_bytes = (
        b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01"
        b"\x08\x06\x00\x00\x00\x1f\x15c4\x00\x00\x00\rIDATx\x9cc```\xf8\x0f\x00"
        b"\x01\x04\x01\x00\x94\xa9\xd3\xd4\x00\x00\x00\x00IEND\xaeB`\x82"
    )
    u1 = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/attachments",
        headers=headers_a,
        files={"file": ("cbc_panel.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
        data={"client_attachment_id": "att-client-1", "display_order": "0"},
    )
    assert u1.status_code == 200
    att1_id = u1.json()["id"]

    # Duplicate checksum with different client_attachment_id should 409
    dup = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/attachments",
        headers=headers_a,
        files={"file": ("cbc_copy.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
        data={"client_attachment_id": "att-client-dup", "display_order": "1"},
    )
    assert dup.status_code == 409

    u2 = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/attachments",
        headers=headers_a,
        files={"file": ("receipt.png", io.BytesIO(png_bytes), "image/png")},
        data={"client_attachment_id": "att-client-2", "display_order": "1"},
    )
    assert u2.status_code == 200
    att2_id = u2.json()["id"]

    incomplete = client.get("/api/v1/records/upload-sessions", headers=headers_a)
    assert incomplete.status_code == 200
    assert any(row["id"] == sess_id for row in incomplete.json())

    # 4. Finalize upload session + verify future date guard
    future_date = (datetime.now(timezone.utc) + timedelta(days=5)).isoformat()
    bad_fin = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/finalize",
        headers=headers_a,
        json={
            "title": "Complete Blood Count",
            "category": "lab_result",
            "record_date": future_date,
            "doctor_name": "Dr. Arjun Mehta",
            "facility_name": "Nova Diagnostics",
            "notes": "Fasting CBC panel",
            "tags": ["Blood Test", "blood test", "Annual"],
            "attachment_ids": [att1_id, att2_id],
        },
    )
    assert bad_fin.status_code == 422

    valid_date = (datetime.now(timezone.utc) - timedelta(days=1)).isoformat()
    fin = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/finalize",
        headers=headers_a,
        json={
            "title": "Complete Blood Count",
            "category": "lab_result",
            "record_date": valid_date,
            "doctor_name": "Dr. Arjun Mehta",
            "facility_name": "Nova Diagnostics",
            "notes": "Fasting CBC panel",
            "tags": ["Blood Test", "blood test", "Annual"],
            "attachment_ids": [att1_id, att2_id],
        },
    )
    assert fin.status_code == 201
    rec = fin.json()
    rec_id = rec["id"]
    assert rec["version"] == 1
    assert rec["attachment_count"] == 2
    assert rec["tags"] == ["Blood Test", "Annual"]

    # 5. Search, suggestions & filter count
    sr = client.post(
        "/api/v1/records/search",
        headers=headers_a,
        json={"query": "Blood", "scope": "all", "filters": {"categories": ["lab_result"]}},
    )
    assert sr.status_code == 200
    assert sr.json()["total_count"] == 1

    sugg = client.post(
        "/api/v1/records/search/suggestions",
        headers=headers_a,
        json={"query": "Arj"},
    )
    assert sugg.status_code == 200
    assert "Dr. Arjun Mehta" in sugg.json()

    # 6. Metadata PATCH & 409 conflict on stale expected_version
    patch_ok = client.patch(
        f"/api/v1/records/{rec_id}",
        headers=headers_a,
        json={"expected_version": 1, "title": "CBC Follow-up", "notes": "Updated notes"},
    )
    assert patch_ok.status_code == 200
    assert patch_ok.json()["version"] == 2

    patch_stale = client.patch(
        f"/api/v1/records/{rec_id}",
        headers=headers_a,
        json={"expected_version": 1, "title": "Stale Overwrite"},
    )
    assert patch_stale.status_code == 409

    # 6b. Add a 3rd attachment during Edit via add_upload_session_id
    edit_sess = client.post(
        "/api/v1/records/upload-sessions",
        headers=headers_a,
        json={
            "client_submission_id": "sub-edit-add-001",
            "expected_attachment_count": 1,
            "expected_total_bytes": len(pdf_bytes),
        },
    )
    assert edit_sess.status_code == 201
    edit_sess_id = edit_sess.json()["id"]
    u3 = client.post(
        f"/api/v1/records/upload-sessions/{edit_sess_id}/attachments",
        headers=headers_a,
        files={"file": ("extra_notes.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
        data={"client_attachment_id": "att-edit-3", "display_order": "0"},
    )
    assert u3.status_code == 200
    patch_add = client.patch(
        f"/api/v1/records/{rec_id}",
        headers=headers_a,
        json={"expected_version": 2, "add_upload_session_id": edit_sess_id},
    )
    assert patch_add.status_code == 200
    assert patch_add.json()["version"] == 3
    assert patch_add.json()["attachment_count"] == 3
    # Remove the extra attachment cleanly so total matches pdf+png for step 8 assertions
    extra_att_id = patch_add.json()["attachments"][2]["id"]
    patch_rm = client.patch(
        f"/api/v1/records/{rec_id}",
        headers=headers_a,
        json={"expected_version": 3, "removed_attachment_ids": [extra_att_id]},
    )
    assert patch_rm.status_code == 200
    assert patch_rm.json()["attachment_count"] == 2
    patch_ok = patch_rm

    # 7. Signed attachment download & real ZIP export
    persisted_att_id = patch_ok.json()["attachments"][0]["id"]
    acc = client.post(
        f"/api/v1/records/{rec_id}/attachments/{persisted_att_id}/access",
        headers=headers_a,
        json={"purpose": "download"},
    )
    assert acc.status_code == 200
    dl = client.get(acc.json()["access_url"])
    assert dl.status_code == 200
    assert dl.content == pdf_bytes

    zip_resp = client.post(
        f"/api/v1/records/{rec_id}/export-zip",
        headers=headers_a,
        json={
            "attachment_ids": [a["id"] for a in patch_ok.json()["attachments"]],
            "include_summary": True,
            "include_provider": True,
            "include_notes": True,
            "include_tags": True,
            "file_name": "cbc-bundle",
        },
    )
    assert zip_resp.status_code == 200
    zf = zipfile.ZipFile(io.BytesIO(zip_resp.content))
    assert "record_summary.txt" in zf.namelist()

    # 8. Storage breakdown & documents search
    brk = client.get("/api/v1/records/storage/breakdown?group_by=category", headers=headers_a)
    assert brk.status_code == 200
    assert brk.json()["active_document_bytes"] == len(pdf_bytes) + len(png_bytes)

    sdocs = client.get("/api/v1/records/storage/documents?sort=largest", headers=headers_a)
    assert sdocs.status_code == 200
    assert sdocs.json()["total_count"] == 2

    # 9. Async deletion -> pending cleanup -> reconcile cleanup
    d_async = client.delete(f"/api/v1/records/{rec_id}?async_delete=true", headers=headers_a)
    assert d_async.status_code == 202
    del_req_id = d_async.json()["request_id"]
    assert d_async.json()["status"] == "pending"

    ss_pending = client.get("/api/v1/records/storage/summary", headers=headers_a)
    assert ss_pending.json()["pending_deletion_count"] == 1
    assert ss_pending.json()["pending_cleanup_bytes"] == len(pdf_bytes) + len(png_bytes)

    rec_done = client.post(f"/api/v1/records/deletions/{del_req_id}/reconcile", headers=headers_a)
    assert rec_done.status_code == 200
    assert rec_done.json()["status"] == "completed"
    assert rec_done.json()["remaining_bytes"] == 0

    ss_final = client.get("/api/v1/records/storage/summary", headers=headers_a)
    assert ss_final.json()["pending_cleanup_bytes"] == 0
    assert ss_final.json()["active_document_bytes"] == 0


def test_supabase_storage_bucket_roundtrip_and_cleanup(
    client: TestClient,
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
):
    from app.services import phase6_records_service

    buckets: set[str] = set()
    objects: dict[str, bytes] = {}
    fail_next_delete = {"value": True}

    def handler(request: httpx.Request) -> httpx.Response:
        path = request.url.path
        if request.method == "POST" and path == "/storage/v1/bucket":
            payload = json.loads(request.content.decode("utf-8"))
            buckets.add(payload["id"])
            return httpx.Response(200, json={"name": payload["id"]})

        prefix = "/storage/v1/object/medical-records"
        if request.method == "POST" and path.startswith(f"{prefix}/"):
            if "medical-records" not in buckets:
                return httpx.Response(404, json={"error": "Bucket not found"})
            key = path[len(f"{prefix}/") :]
            objects[key] = request.content
            return httpx.Response(200, json={"Key": f"medical-records/{key}"})

        if request.method == "GET" and path.startswith(f"{prefix}/"):
            key = path[len(f"{prefix}/") :]
            if key not in objects:
                return httpx.Response(404, json={"error": "Object not found"})
            return httpx.Response(200, content=objects[key])

        if request.method == "DELETE" and path == prefix:
            if fail_next_delete["value"]:
                fail_next_delete["value"] = False
                return httpx.Response(503, json={"error": "Temporary storage error"})
            payload = json.loads(request.content.decode("utf-8"))
            for key in payload.get("prefixes", []):
                objects.pop(key, None)
            return httpx.Response(200, json=[])

        return httpx.Response(404, json={"error": "Unexpected request"})

    supa_settings = Settings(
        supabase_url="https://example-project.supabase.co",
        supabase_service_role_key="service-role-test-key",
        supabase_storage_bucket="medical-records",
    )
    monkeypatch.setattr(phase6_records_service, "get_settings", lambda: supa_settings)
    monkeypatch.setattr(
        phase6_records_service,
        "_create_storage_http_client",
        lambda: httpx.AsyncClient(transport=httpx.MockTransport(handler)),
    )

    headers = _register_and_auth(client, "supa_p6@example.com")
    pdf_bytes = b"%PDF-1.4\n%SupabaseStorageTest\n%%EOF"

    sess = client.post(
        "/api/v1/records/upload-sessions",
        headers=headers,
        json={
            "client_submission_id": "sub-supa-001",
            "expected_attachment_count": 1,
            "expected_total_bytes": len(pdf_bytes),
        },
    )
    assert sess.status_code == 201
    sess_id = sess.json()["id"]

    up = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/attachments",
        headers=headers,
        files={"file": ("cloud_report.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
        data={"client_attachment_id": "att-supa-1", "display_order": "0"},
    )
    assert up.status_code == 200
    assert "medical-records" in buckets
    assert len(objects) == 1
    assert not list((tmp_path / "storage").rglob("*"))

    fin = client.post(
        f"/api/v1/records/upload-sessions/{sess_id}/finalize",
        headers=headers,
        json={
            "title": "Cloud MRI Scan",
            "category": "imaging",
            "record_date": "2026-12-10T10:00:00Z",
            "doctor_name": "Dr. Cloud",
            "facility_name": "Metro Diagnostics",
            "notes": "Persisted in Supabase bucket",
            "tags": ["MRI"],
        },
    )
    assert fin.status_code == 201
    rec = fin.json()
    att_id = rec["attachments"][0]["id"]

    acc = client.post(
        f"/api/v1/records/{rec['id']}/attachments/{att_id}/access",
        headers=headers,
        json={"purpose": "view"},
    )
    assert acc.status_code == 200
    dl = client.get(acc.json()["access_url"])
    assert dl.status_code == 200
    assert dl.content == pdf_bytes

    del_resp = client.delete(f"/api/v1/records/{rec['id']}?async_delete=true", headers=headers)
    assert del_resp.status_code == 202
    del_req_id = del_resp.json()["request_id"]

    # First reconcile hits transient 503 -> marks request delayed with remaining bytes intact
    rec_delayed = client.post(f"/api/v1/records/deletions/{del_req_id}/reconcile", headers=headers)
    assert rec_delayed.status_code == 200
    assert rec_delayed.json()["status"] == "delayed"
    assert rec_delayed.json()["remaining_bytes"] == len(pdf_bytes)
    assert len(objects) == 1

    # Retry reconcile completes and removes object from Supabase bucket
    rec_done = client.post(f"/api/v1/records/deletions/{del_req_id}/reconcile", headers=headers)
    assert rec_done.status_code == 200
    assert rec_done.json()["status"] == "completed"
    assert rec_done.json()["remaining_bytes"] == 0
    assert len(objects) == 0
