import os
from pathlib import Path
import pytest
from fastapi.testclient import TestClient

from app.db.database import Base, get_engine, get_session_factory, reset_engine
from app.main import create_app


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch):
    from app.core import email_service
    from app.routers import auth as auth_router

    # Keep unit tests hermetic regardless of real SMTP/Brevo keys in backend/.env.
    monkeypatch.setattr(email_service, "is_email_configured", lambda _=None: False)
    monkeypatch.setattr(auth_router, "is_email_configured", lambda: False)
    db_file = tmp_path / "test_healora.db"
    reset_engine(f"sqlite+aiosqlite:///{db_file.as_posix()}")
    app = create_app()
    with TestClient(app) as test_client:
        yield test_client


def _register_and_auth_headers(client: TestClient, email: str, password: str = "StrongPass1!") -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Test Patient",
            "email": email,
            "password": password,
            "phone": "+1 512 555 0199",
        },
    )
    assert res.status_code == 201, res.text
    token = res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_healthcheck_and_auth_guard(client: TestClient):
    res = client.get("/health")
    assert res.status_code == 200
    assert res.json()["status"] == "ok"

    unauth = client.get("/api/v1/dashboard")
    assert unauth.status_code == 401
    assert unauth.json()["error"]["code"] == "http_401"

    cors = client.options(
        "/api/v1/auth/login",
        headers={
            "Origin": "http://localhost:54321",
            "Access-Control-Request-Method": "POST",
        },
    )
    assert cors.status_code == 200
    assert cors.headers.get("access-control-allow-origin") == "http://localhost:54321"


def test_phase1_auth_verify_complete_profile_recovery_and_family(client: TestClient):
    email = "jane.doe@healora.demo"
    headers = _register_and_auth_headers(client, email)

    me = client.get("/api/v1/profile/me", headers=headers)
    assert me.status_code == 200
    assert me.json()["is_email_verified"] is False
    assert me.json()["is_profile_completed"] is False

    bad_otp = client.post(
        "/api/v1/auth/verify-email",
        json={"email": email, "otp_code": "000000"},
    )
    assert bad_otp.status_code == 400

    verified = client.post(
        "/api/v1/auth/verify-email",
        json={"email": email, "otp_code": "123456"},
    )
    assert verified.status_code == 200
    assert verified.json()["is_email_verified"] is True

    completed = client.post(
        "/api/v1/profile/complete",
        headers=headers,
        json={
            "full_name": "Jane Doe",
            "phone": "+1 512 555 0100",
            "date_of_birth": "1994-03-20",
            "gender": "Female",
            "blood_group": "A+",
            "allergies": ["Peanuts"],
        },
    )
    assert completed.status_code == 200
    body = completed.json()
    assert body["is_profile_completed"] is True
    assert body["blood_group"] == "A+"

    fam = client.post(
        "/api/v1/profile/family",
        headers=headers,
        json={
            "full_name": "Sam Doe",
            "relationship": "Sibling",
            "blood_group": "O+",
            "age": 29,
        },
    )
    assert fam.status_code == 201
    fam_id = fam.json()["id"]

    delete_fam = client.delete(f"/api/v1/profile/family/{fam_id}", headers=headers)
    assert delete_fam.status_code == 204

    # Forgot password always returns generic non-enumerating success
    forgot_unknown = client.post(
        "/api/v1/auth/forgot-password",
        json={"email": "nonexistent@healora.demo"},
    )
    assert forgot_unknown.status_code == 200


def test_phase2_dashboard_search_and_discovery(client: TestClient):
    demo = client.post("/api/v1/auth/demo-login")
    assert demo.status_code == 200
    headers = {"Authorization": f"Bearer {demo.json()['access_token']}"}

    dash = client.get("/api/v1/dashboard", headers=headers)
    assert dash.status_code == 200
    d_json = dash.json()
    assert d_json["patient"]["first_name"] == "Alex"
    assert d_json["unread_notifications"] == 2
    assert len(d_json["specialties"]) >= 5
    assert len(d_json["featured_facilities"]) == 3
    assert len(d_json["featured_articles"]) == 3
    assert d_json["health_overview"]["heart_rate"]["value"] == 72

    # Search suggestions enforce 2-character minimum
    short_sug = client.get("/api/v1/search/suggestions?q=a", headers=headers)
    assert short_sug.status_code == 200
    assert short_sug.json() == {
        "doctors": [],
        "specialties": [],
        "facilities": [],
        "articles": [],
    }

    card_sug = client.get("/api/v1/search/suggestions?q=card", headers=headers)
    assert card_sug.status_code == 200
    assert len(card_sug.json()["doctors"]) >= 1
    assert len(card_sug.json()["specialties"]) >= 1

    # Full search + filters
    search_res = client.get(
        "/api/v1/search?q=&telehealth_only=true&sort=rating",
        headers=headers,
    )
    assert search_res.status_code == 200
    assert search_res.json()["counts"]["doctors"] >= 1
    for doc in search_res.json()["doctors"]:
        assert doc["supports_telehealth"] is True

    # Specialties (15 seeded, Pediatrics discovery-only)
    specs = client.get("/api/v1/specialties", headers=headers)
    assert specs.status_code == 200
    assert len(specs.json()) == 15
    ped = [s for s in specs.json() if s["name"] == "Pediatrics"][0]
    assert ped["is_discovery_only"] is True

    # Facilities + associated doctors
    facs = client.get("/api/v1/facilities?category=diagnostic_center", headers=headers)
    assert facs.status_code == 200
    assert facs.json()[0]["name"] == "Nova Diagnostics"

    fac_docs = client.get("/api/v1/facilities/fac-001/doctors", headers=headers)
    assert fac_docs.status_code == 200
    assert len(fac_docs.json()) >= 2


def test_phase2_notifications_health_and_articles_with_user_isolation(client: TestClient):
    demo = client.post("/api/v1/auth/demo-login")
    demo_headers = {"Authorization": f"Bearer {demo.json()['access_token']}"}

    # Separate registered user for authorization isolation checks
    other_headers = _register_and_auth_headers(client, "other.user@healora.demo")

    # Notifications unread count & mark all read
    inbox = client.get("/api/v1/notifications", headers=demo_headers)
    assert inbox.status_code == 200
    assert len(inbox.json()) == 4
    first_id = inbox.json()[0]["id"]

    # Other user cannot read/patch/delete demo user's notification
    isolated_patch = client.patch(
        f"/api/v1/notifications/{first_id}/read", headers=other_headers
    )
    assert isolated_patch.status_code == 404

    mark_one = client.patch(
        f"/api/v1/notifications/{first_id}/read", headers=demo_headers
    )
    assert mark_one.status_code == 200
    assert mark_one.json()["is_read"] is True

    unread = client.get("/api/v1/notifications/unread-count", headers=demo_headers)
    assert unread.json()["unread_count"] == 1

    # Health reading validation & CRUD
    bad_bp = client.post(
        "/api/v1/health/readings",
        headers=demo_headers,
        json={
            "metric_type": "blood_pressure",
            "unit": "mmHg",
            "value": 80,
            "secondary_value": 120,
        },
    )
    assert bad_bp.status_code == 422

    added_bp = client.post(
        "/api/v1/health/readings",
        headers=demo_headers,
        json={
            "metric_type": "blood_pressure",
            "unit": "mmHg",
            "value": 124,
            "secondary_value": 82,
            "measurement_context": "Resting",
        },
    )
    assert added_bp.status_code == 201
    bp_id = added_bp.json()["id"]

    # Other user cannot delete demo user's health reading
    isolated_del = client.delete(f"/api/v1/health/readings/{bp_id}", headers=other_headers)
    assert isolated_del.status_code == 404

    patched = client.patch(
        f"/api/v1/health/readings/{bp_id}",
        headers=demo_headers,
        json={"value": 119, "notes": "Retested"},
    )
    assert patched.status_code == 200
    assert patched.json()["value"] == 119

    # Articles & Bookmarks
    cats = client.get("/api/v1/articles/categories", headers=demo_headers)
    assert cats.status_code == 200
    assert len(cats.json()) == 8

    bm_add = client.post("/api/v1/articles/art-002/bookmark", headers=demo_headers)
    assert bm_add.status_code == 201
    assert bm_add.json()["is_bookmarked"] is True

    bms = client.get("/api/v1/articles/bookmarks", headers=demo_headers)
    assert bms.status_code == 200
    assert [a["id"] for a in bms.json()] == ["art-002"]

    bm_del = client.delete("/api/v1/articles/art-002/bookmark", headers=demo_headers)
    assert bm_del.status_code == 200
    assert bm_del.json()["is_bookmarked"] is False


def test_google_sign_in_creates_and_authenticates_user(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
):
    from app.routers import auth as auth_router

    bad_req = client.post("/api/v1/auth/google", json={})
    assert bad_req.status_code == 422

    async def fake_verify(_payload):
        return {
            "email": "google.patient@healora.demo",
            "email_verified": "true",
            "name": "Google Patient",
            "picture": "https://example.com/avatar.png",
        }

    monkeypatch.setattr(auth_router, "_verify_google_tokens", fake_verify)

    first = client.post("/api/v1/auth/google", json={"id_token": "fake-id-token"})
    assert first.status_code == 200, first.text
    first_body = first.json()
    assert first_body["patient"]["email"] == "google.patient@healora.demo"
    assert first_body["patient"]["full_name"] == "Google Patient"
    assert first_body["patient"]["is_email_verified"] is True
    assert first_body["patient"]["is_profile_completed"] is False

    token = first_body["access_token"]
    me = client.get("/api/v1/profile/me", headers={"Authorization": f"Bearer {token}"})
    assert me.status_code == 200
    assert me.json()["avatar_url"] == "https://example.com/avatar.png"

    # Subsequent sign-in reuses the same profile
    second = client.post("/api/v1/auth/google", json={"access_token": "fake-access"})
    assert second.status_code == 200
    assert second.json()["patient"]["id"] == first_body["patient"]["id"]


def test_forgot_password_sends_reset_link_and_resets_password(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
):
    from app.routers import auth as auth_router

    email = "reset.user@healora.demo"
    _register_and_auth_headers(client, email, password="OldPassword1!")

    captured: dict[str, str] = {}

    async def fake_send_reset_email(
        *,
        to_email: str,
        reset_link: str,
        recovery_code: str,
        app_link: str,
        full_name: str = "",
    ) -> bool:
        _ = full_name
        captured["to_email"] = to_email
        captured["reset_link"] = reset_link
        captured["recovery_code"] = recovery_code
        captured["app_link"] = app_link
        return True

    monkeypatch.setattr(auth_router, "send_password_reset_email", fake_send_reset_email)

    forgot = client.post("/api/v1/auth/forgot-password", json={"email": email})
    assert forgot.status_code == 200
    assert captured["to_email"] == email
    assert "/reset-password?" in captured["reset_link"]
    assert captured["app_link"].startswith("healora://reset-password?")

    page = client.get(
        f"/reset-password?email={email}&token={captured['recovery_code']}"
    )
    assert page.status_code == 200
    assert "Create a" in page.text
    assert "Reset Password" in page.text
    assert "Password updated" in page.text
    assert "successful!" in page.text

    invalid_page = client.get(f"/reset-password?email={email}&token=wrong-token")
    assert invalid_page.status_code == 200
    assert "Invalid reset link" in invalid_page.text

    reset_res = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": email,
            "recovery_token": captured["recovery_code"],
            "new_password": "NewPassword2!",
        },
    )
    assert reset_res.status_code == 200

    # Token is single-use
    reuse = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": email,
            "recovery_token": captured["recovery_code"],
            "new_password": "NewPassword3!",
        },
    )
    assert reuse.status_code == 400

    # User can log in with new password
    login_res = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": "NewPassword2!", "remember_me": True},
    )
    assert login_res.status_code == 200


def test_email_verification_sends_email_and_verifies_via_link_or_otp(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
):
    from app.routers import auth as auth_router

    captured: dict[str, str] = {}

    async def fake_send_verify(
        *, to_email: str, full_name: str, verify_link: str, otp_code: str, app_link: str
    ) -> bool:
        captured["to_email"] = to_email
        captured["verify_link"] = verify_link
        captured["otp_code"] = otp_code
        captured["app_link"] = app_link
        return True

    monkeypatch.setattr(auth_router, "send_verification_email", fake_send_verify)
    monkeypatch.setattr(auth_router, "is_email_configured", lambda: True)

    email = "verify.me@healora.demo"
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Verify User",
            "email": email,
            "password": "StrongPass1!",
            "phone": "+1 512 555 0105",
        },
    )
    assert reg.status_code == 201
    token = reg.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}
    assert reg.json()["demo_otp"] is None
    assert captured["to_email"] == email
    assert len(captured["otp_code"]) == 6
    assert "/verify-email?" in captured["verify_link"]

    status_before = client.get("/api/v1/auth/verification-status", headers=headers)
    assert status_before.status_code == 200
    assert status_before.json()["is_email_verified"] is False

    bad_otp = client.post(
        "/api/v1/auth/verify-email",
        json={"email": email, "otp_code": "000000"},
    )
    assert bad_otp.status_code == 400

    # Simulate tapping the verification link in inbox
    page = client.get(f"/verify-email?email={email}&code={captured['otp_code']}")
    assert page.status_code == 200
    assert "Email verified!" in page.text

    status_after = client.get("/api/v1/auth/verification-status", headers=headers)
    assert status_after.status_code == 200
    assert status_after.json()["is_email_verified"] is True


def test_all_email_templates_render_with_healora_branding():
    from app.core.email_templates import (
        render_appointment_confirmation_email,
        render_appointment_reminder_email,
        render_password_changed_email,
        render_password_reset_email,
        render_verification_email,
        render_welcome_email,
    )

    v_subj, v_txt, v_html = render_verification_email(
        to_email="patient@healora.demo",
        full_name="Maya Chen",
        verify_link="https://mediconnect-e922.onrender.com/verify-email?email=patient%40healora.demo&code=482916",
        app_link="healora://verify-email?email=patient%40healora.demo&code=482916",
        # pyrefly: ignore[unexpected-keyword]
        otp_code="482916",
    )
    assert "Verify" in v_subj
    assert "482 916" in v_txt
    assert "ACCOUNT SECURITY" in v_html
    assert "Verify Email Address" in v_html
    assert "482 916" in v_html

    r_subj, r_txt, r_html = render_password_reset_email(
        to_email="patient@healora.demo",
        reset_link="https://mediconnect-e922.onrender.com/reset-password?email=patient%40healora.demo&token=abc",
        app_link="healora://reset-password?email=patient%40healora.demo&token=abc",
        # pyrefly: ignore[unexpected-keyword]
        full_name="Maya Chen",
    )
    assert "Reset" in r_subj
    assert "30 minutes" in r_txt
    assert "PASSWORD RECOVERY" in r_html
    assert "Create New Password" in r_html

    w_subj, _, w_html = render_welcome_email(
        to_email="patient@healora.demo",
        full_name="Alex Morgan",
    )
    assert "Welcome" in w_subj
    assert "Welcome to calmer care, Alex." in w_html
    assert "THREE WAYS TO GET STARTED" in w_html
    assert "Open Healora Dashboard" in w_html

    ac_subj, _, ac_html = render_appointment_confirmation_email(
        to_email="patient@healora.demo",
        full_name="Alex Morgan",
        doctor_name="Dr. Priya Sharma, MD",
        doctor_subtitle="Senior Interventional Cardiologist · Healora Care Centre",
        specialty_label="CARDIOLOGY CONSULTATION",
        appointment_date="Thu, Dec 12, 2026",
        appointment_time="10:30 AM (30 mins)",
        visit_type="In-Clinic Visit",
        booking_id="HLR-DEMO-4092",
    )
    assert "confirmed" in ac_subj
    assert "CONFIRMED" in ac_html
    assert "Your appointment is confirmed" in ac_html
    assert "HLR-DEMO-4092" in ac_html

    ar_subj, _, ar_html = render_appointment_reminder_email(
        to_email="patient@healora.demo",
        full_name="Alex Morgan",
        doctor_name="Dr. Priya Sharma, MD",
        clinic_name="Healora Care Centre",
        appointment_time="10:30 AM",
    )
    assert "10:30 AM" in ar_subj
    assert "24H REMINDER" in ar_html
    assert "QUICK PRE-VISIT CHECKLIST" in ar_html

    c_subj, _, c_html = render_password_changed_email(
        to_email="patient@healora.demo",
        full_name="Alex Morgan",
        # pyrefly: ignore[unexpected-keyword]
        changed_at="Dec 9, 2026 · 01:44 PM IST",
        # pyrefly: ignore[unexpected-keyword]
        device_info="Healora Mobile App (Android)",
    )
    assert "changed" in c_subj
    assert "SECURITY ALERT" in c_html
    assert "Your password was changed" in c_html
    assert "Review Account Security" in c_html


def test_phase3_appointments_records_consultations_payments_and_support(
    client: TestClient,
):
    headers = _register_and_auth_headers(client, "phase3.user@healora.demo")

    # Book an appointment
    book = client.post(
        "/api/v1/appointments",
        headers=headers,
        json={
            "doctor_id": "doc-001",
            "scheduled_at": "2026-12-15T10:30:00Z",
            "visit_type": "video",
            "reason": "Annual preventive heart checkup",
        },
    )
    assert book.status_code == 201
    appt = book.json()
    appt_id = appt["id"]
    assert appt["doctor_name"] == "Dr. Elena Vance"
    assert appt["status"] == "confirmed"

    # Dashboard reflects booked upcoming appointment
    dash = client.get("/api/v1/dashboard", headers=headers)
    assert dash.status_code == 200
    assert dash.json()["upcoming_appointment"]["id"] == appt_id

    # Reschedule & cancel
    resched = client.patch(
        f"/api/v1/appointments/{appt_id}/reschedule",
        headers=headers,
        json={"scheduled_at": "2026-12-16T11:00:00Z"},
    )
    assert resched.status_code == 200
    assert "2026-12-16" in resched.json()["scheduled_at"]

    # Simulated payment checkout & invoice listing
    checkout = client.post(
        "/api/v1/payments/checkout",
        headers=headers,
        json={
            "appointment_id": appt_id,
            "title": "Cardiology (Video Consultation)",
            "doctor_name": "Dr. Elena Vance",
            "amount": 120.0,
            "method": "card",
            "method_detail": "Demo Card •••• 4242",
        },
    )
    assert checkout.status_code == 201
    invoices = client.get("/api/v1/payments/invoices", headers=headers)
    assert invoices.status_code == 200
    assert len(invoices.json()) == 1

    # Consultation messages & simulated doctor reply
    msgs = client.get(f"/api/v1/consultations/{appt_id}/messages", headers=headers)
    assert msgs.status_code == 200
    assert len(msgs.json()) == 1

    sent = client.post(
        f"/api/v1/consultations/{appt_id}/messages",
        headers=headers,
        json={"sender_name": "Phase3 User", "content": "Hello doctor!"},
    )
    assert sent.status_code == 201
    reply = client.post(
        f"/api/v1/consultations/{appt_id}/doctor-reply",
        headers=headers,
        json={"doctor_name": "Dr. Elena Vance", "patient_message": "Hello doctor!"},
    )
    assert reply.status_code == 201
    assert reply.json()["sender"] == "doctor"

    cancel = client.post(f"/api/v1/appointments/{appt_id}/cancel", headers=headers)
    assert cancel.status_code == 200
    assert cancel.json()["status"] == "cancelled"

    # Medical Records CRUD
    rec_create = client.post(
        "/api/v1/records",
        headers=headers,
        json={
            "title": "Lipid Panel",
            "category": "lab_result",
            "provider_name": "Dr. Elena Vance",
            "facility_name": "Healora Lab",
            "summary": "Total cholesterol normal at 182 mg/dL.",
            "attachment_label": "lipid_demo.pdf",
        },
    )
    assert rec_create.status_code == 201
    rec_id = rec_create.json()["id"]

    rec_update = client.put(
        f"/api/v1/records/{rec_id}",
        headers=headers,
        json={
            "title": "Updated Lipid Panel",
            "category": "lab_result",
            "provider_name": "Dr. Elena Vance",
            "facility_name": "Healora Lab",
            "recorded_date": "2026-12-09T10:00:00Z",
            "summary": "Updated summary after clinician review.",
        },
    )
    assert rec_update.status_code == 200
    assert rec_update.json()["title"] == "Updated Lipid Panel"

    rec_del = client.delete(f"/api/v1/records/{rec_id}", headers=headers)
    assert rec_del.status_code == 204

    # Support FAQs & ticket
    faqs = client.get("/api/v1/support/faqs")
    assert faqs.status_code == 200
    assert len(faqs.json()) >= 3
    ticket = client.post(
        "/api/v1/support/tickets",
        headers=headers,
        json={
            "subject": "Question on video call",
            "category": "Technical",
            "message": "Checking how to test my microphone before joining.",
        },
    )
    assert ticket.status_code == 201

    # Demo user has seeded medications & prescriptions
    demo_login = client.post(
        "/api/v1/auth/login",
        json={
            "email": "alex.morgan@mediconnect.demo",
            "password": "DemoPass123!",
            "remember_me": True,
        },
    )
    assert demo_login.status_code == 200
    demo_headers = {"Authorization": f"Bearer {demo_login.json()['access_token']}"}
    meds = client.get("/api/v1/medications", headers=demo_headers)
    assert meds.status_code == 200
    assert len(meds.json()) >= 2
    toggled = client.post(
        f"/api/v1/medications/{meds.json()[0]['id']}/toggle-taken",
        headers=demo_headers,
    )
    assert toggled.status_code == 200

    rx_list = client.get("/api/v1/prescriptions", headers=demo_headers)
    assert rx_list.status_code == 200
    assert len(rx_list.json()) >= 1
    refill = client.post(
        f"/api/v1/prescriptions/{rx_list.json()[0]['id']}/refill",
        headers=demo_headers,
    )
    assert refill.status_code == 200
    assert refill.json()["status"] == "refill_requested"


def test_profile_avatar_upload_and_remove(client: TestClient):
    headers = _register_and_auth_headers(client, "avatar.user@healora.demo")

    # Reject invalid image payload
    bad_res = client.post(
        "/api/v1/profile/avatar",
        headers=headers,
        files={"file": ("not_an_image.txt", b"hello world", "text/plain")},
    )
    assert bad_res.status_code == 400

    # Upload valid minimal PNG bytes
    png_bytes = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15c4"
    upload_res = client.post(
        "/api/v1/profile/avatar",
        headers=headers,
        files={"file": ("avatar.png", png_bytes, "image/png")},
    )
    assert upload_res.status_code == 200, upload_res.text
    uploaded_avatar = upload_res.json()["avatar_url"]
    assert uploaded_avatar is not None
    assert uploaded_avatar.startswith("data:image/png;base64,")

    # Persists after completing profile without re-sending avatar_url
    complete_res = client.post(
        "/api/v1/profile/complete",
        headers=headers,
        json={
            "full_name": "Avatar User",
            "phone": "+91 9876543210",
            "blood_group": "O+",
            "allergies": [],
        },
    )
    assert complete_res.status_code == 200
    assert complete_res.json()["avatar_url"] == uploaded_avatar

    # Remove uploaded avatar
    del_res = client.delete("/api/v1/profile/avatar", headers=headers)
    assert del_res.status_code == 200
    assert del_res.json()["avatar_url"] is None
