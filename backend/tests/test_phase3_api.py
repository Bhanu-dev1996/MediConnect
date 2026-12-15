from pathlib import Path
import pytest
from fastapi.testclient import TestClient

from app.db.database import reset_engine
from app.main import create_app


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch):
    from app.core import email_service
    from app.routers import auth as auth_router

    monkeypatch.setattr(email_service, "is_email_configured", lambda _=None: False)
    monkeypatch.setattr(auth_router, "is_email_configured", lambda: False)
    db_file = tmp_path / "test_healora_phase3.db"
    reset_engine(f"sqlite+aiosqlite:///{db_file.as_posix()}")
    app = create_app()
    with TestClient(app) as test_client:
        yield test_client


def _register_and_auth(client: TestClient, email: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Priya Sharma",
            "email": email,
            "password": "StrongPass1!",
            "phone": "+91 98765 43210",
        },
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_phase3_health_profile_contacts_addresses_and_completion(client: TestClient):
    headers_a = _register_and_auth(client, "priya.a@healora.demo")
    headers_b = _register_and_auth(client, "rohan.b@healora.demo")

    comp0 = client.get("/api/v1/profile/completion", headers=headers_a)
    assert comp0.status_code == 200
    assert comp0.json()["has_health_profile"] is False

    # Upsert Health Profile atomically
    hp_get = client.get("/api/v1/health-profile", headers=headers_a)
    assert hp_get.status_code == 200
    assert hp_get.json()["version"] == 1

    hp_put = client.put(
        "/api/v1/health-profile",
        headers=headers_a,
        json={
            "blood_group": "B+",
            "height_cm": 165.0,
            "weight_kg": 60.5,
            "no_known_allergies_confirmed": False,
            "allergies": [
                {
                    "name": "Peanuts",
                    "category": "Food",
                    "reaction": "Hives",
                    "severity": "Severe",
                    "notes": "Carries epinephrine",
                }
            ],
            "conditions_reporting_status": "yes",
            "conditions": [{"name": "Asthma", "reported_since": "2019", "status": "Managed"}],
            "surgeries_reporting_status": "none",
            "surgeries": [],
            "family_reporting_status": "yes",
            "family_history": [{"condition": "Hypertension", "relationship": "Mother"}],
            "physical_activity": "Moderate (3-4 days/week)",
            "smoking_status": "Never smoked",
            "alcohol_consumption": "Never",
            "dietary_preference": "Vegetarian",
            "average_sleep": "7-8 hours",
            "lifestyle_notes": "Yoga 3x weekly",
            "expected_version": 1,
        },
    )
    assert hp_put.status_code == 200, hp_put.text
    body = hp_put.json()
    assert body["blood_group"] == "B+"
    assert body["height_cm"] == 165.0
    assert body["allergies"][0]["severity"] == "Severe"
    assert body["surgeries_reporting_status"] == "none"

    # Profile summary stays in sync
    me = client.get("/api/v1/profile/me", headers=headers_a).json()
    assert me["blood_group"] == "B+"
    assert me["allergies"] == ["Peanuts"]

    # Optimistic concurrency conflict
    conflict = client.put(
        "/api/v1/health-profile",
        headers=headers_a,
        json={"blood_group": "O+", "expected_version": 999},
    )
    assert conflict.status_code == 409

    # Emergency contacts CRUD, atomic primary, max 5, owner isolation
    ec_ids: list[str] = []
    for idx in range(5):
        res = client.post(
            "/api/v1/emergency-contacts",
            headers=headers_a,
            json={
                "name": f"Contact {idx}",
                "relationship": "Friend",
                "phone": f"+91 98000 0000{idx}",
                "is_primary": idx == 0,
            },
        )
        assert res.status_code == 201, res.text
        ec_ids.append(res.json()["id"])

    ec_limit = client.post(
        "/api/v1/emergency-contacts",
        headers=headers_a,
        json={
            "name": "Sixth Contact",
            "relationship": "Other",
            "phone": "+91 98000 99999",
        },
    )
    assert ec_limit.status_code == 422

    # Switch primary atomically to second contact
    sw = client.post(
        f"/api/v1/emergency-contacts/{ec_ids[1]}/primary",
        headers=headers_a,
    )
    assert sw.status_code == 200
    assert sw.json()["is_primary"] is True
    ecs = client.get("/api/v1/emergency-contacts", headers=headers_a).json()
    assert sum(1 for c in ecs if c["is_primary"]) == 1
    assert ecs[0]["id"] == ec_ids[1]

    # User B cannot access/modify User A's contact
    forbidden_ec = client.delete(
        f"/api/v1/emergency-contacts/{ec_ids[0]}",
        headers=headers_b,
    )
    assert forbidden_ec.status_code == 404

    # Addresses CRUD, atomic default, max 5, owner isolation
    addr_ids: list[str] = []
    for idx in range(5):
        res = client.post(
            "/api/v1/addresses",
            headers=headers_a,
            json={
                "label": f"Place {idx}",
                "category": "Home" if idx == 0 else "Other",
                "address_line": f"Flat {100 + idx}",
                "city": "Hyderabad",
                "state_name": "Telangana",
                "country": "India",
                "pincode": "500034",
                "is_default": idx == 0,
            },
        )
        assert res.status_code == 201, res.text
        addr_ids.append(res.json()["id"])

    addr_limit = client.post(
        "/api/v1/addresses",
        headers=headers_a,
        json={
            "label": "Sixth",
            "category": "Other",
            "address_line": "Flat 999",
            "city": "Hyderabad",
            "pincode": "500034",
        },
    )
    assert addr_limit.status_code == 422

    def_sw = client.post(
        f"/api/v1/addresses/{addr_ids[2]}/default",
        headers=headers_a,
    )
    assert def_sw.status_code == 200
    assert def_sw.json()["is_default"] is True
    addrs = client.get("/api/v1/addresses", headers=headers_a).json()
    assert sum(1 for a in addrs if a["is_default"]) == 1
    assert addrs[0]["id"] == addr_ids[2]

    comp1 = client.get("/api/v1/profile/completion", headers=headers_a).json()
    assert comp1["has_health_profile"] is True
    assert comp1["emergency_contacts_count"] == 5
    assert comp1["addresses_count"] == 5


def test_phase3_preferences_privacy_exports_and_account_deletion(client: TestClient):
    headers = _register_and_auth(client, "privacy.user@healora.demo")

    # Update typed preferences + privacy + app lock
    upd = client.patch(
        "/api/v1/preferences",
        headers=headers,
        json={
            "theme_mode": "dark",
            "text_scale": "large",
            "reduce_motion": True,
            "language_code": "te",
            "app_lock_enabled": True,
            "auto_lock_timing": "after1Min",
            "notification_preferences": {
                "appointmentReminders": False,
                "doNotDisturb": True,
                "quietStartMinutes": 1320,
            },
            "privacy_preferences": {
                "optionalAnalytics": True,
                "personalizedExperience": False,
                "diagnosticReports": True,
            },
        },
    )
    assert upd.status_code == 200, upd.text
    prefs = upd.json()
    assert prefs["theme_mode"] == "dark"
    assert prefs["text_scale"] == "large"
    assert prefs["language_code"] == "te"
    assert prefs["app_lock_enabled"] is True
    assert prefs["appointment_reminders"] is False
    assert prefs["version"] >= 2

    # Privacy preference history logged automatically
    hist = client.get("/api/v1/privacy/preference-history", headers=headers)
    assert hist.status_code == 200
    titles = {h["title"] for h in hist.json()}
    assert "Optional Usage Analytics" in titles
    assert "Optional Diagnostic Reports" in titles

    # Account status & security activity
    status_res = client.get("/api/v1/account/status", headers=headers)
    assert status_res.status_code == 200
    assert status_res.json()["app_lock_enabled"] is True
    assert len(status_res.json()["recent_activity"]) >= 1

    # Data export create & download bundle
    exp = client.post(
        "/api/v1/privacy/exports",
        headers=headers,
        json={
            "format": "zip",
            "format_label": "ZIP Archive",
            "categories": ["Personal Profile", "Health Profile"],
        },
    )
    assert exp.status_code == 201, exp.text
    exp_id = exp.json()["id"]

    exports = client.get("/api/v1/privacy/exports", headers=headers).json()
    assert len(exports) == 1

    dl = client.get(f"/api/v1/privacy/exports/{exp_id}/download", headers=headers)
    assert dl.status_code == 200
    assert dl.json()["profile"]["email"] == "privacy.user@healora.demo"

    # Deletion summary + authorize + execute
    summary = client.get("/api/v1/account/deletion/summary", headers=headers)
    assert summary.status_code == 200
    assert summary.json()["has_recent_export"] is True

    bad_auth = client.post(
        "/api/v1/account/deletion/authorize",
        headers=headers,
        json={"current_password": "WrongPassword!"},
    )
    assert bad_auth.status_code == 400

    good_auth = client.post(
        "/api/v1/account/deletion/authorize",
        headers=headers,
        json={"current_password": "StrongPass1!"},
    )
    assert good_auth.status_code == 200
    reauth_token = good_auth.json()["reauth_token"]

    deleted = client.post(
        "/api/v1/account/deletion/requests",
        headers=headers,
        json={
            "reauth_token": reauth_token,
            "reason": "I no longer need Healora.",
        },
    )
    assert deleted.status_code == 200, deleted.text
    req_ref = deleted.json()["request_ref"]
    assert req_ref.startswith("DEL-")
    assert len(deleted.json()["steps"]) == 5

    # Deletion status lookup by request_ref
    del_status = client.get(f"/api/v1/account/deletion/requests/{req_ref}")
    assert del_status.status_code == 200
    assert del_status.json()["status"] == "completed"
    assert len(del_status.json()["steps"]) == 5

    # Token no longer valid after profile deletion
    after = client.get("/api/v1/profile/me", headers=headers)
    assert after.status_code == 401


def test_phase3_session_revocation_on_password_change_and_revoke_endpoints(client: TestClient):
    headers_old = _register_and_auth(client, "sessions.user@healora.demo")

    # Change password with sign_out_other_sessions=True -> revokes old token, returns fresh token
    cp = client.post(
        "/api/v1/auth/change-password",
        headers=headers_old,
        json={
            "current_password": "StrongPass1!",
            "new_password": "EvenStrongerPass2!",
            "sign_out_other_sessions": True,
        },
    )
    assert cp.status_code == 200, cp.text
    fresh_token = cp.json()["access_token"]
    assert fresh_token

    # Old token is now rejected
    assert client.get("/api/v1/profile/me", headers=headers_old).status_code == 401

    # Fresh token works
    headers_new = {"Authorization": f"Bearer {fresh_token}"}
    assert client.get("/api/v1/profile/me", headers=headers_new).status_code == 200

    # Revoke other sessions endpoint
    rev = client.post("/api/v1/auth/sessions/revoke-others", headers=headers_new)
    assert rev.status_code == 200
    headers_latest = {"Authorization": f"Bearer {rev.json()['access_token']}"}
    assert client.get("/api/v1/profile/me", headers=headers_new).status_code == 401
    assert client.get("/api/v1/profile/me", headers=headers_latest).status_code == 200

    # Revoke all sessions endpoint
    rev_all = client.post("/api/v1/auth/sessions/revoke-all", headers=headers_latest)
    assert rev_all.status_code == 200
    assert client.get("/api/v1/profile/me", headers=headers_latest).status_code == 401


def test_phase3_help_centre_support_tickets_and_app_feedback(client: TestClient):
    headers = _register_and_auth(client, "support.user@healora.demo")

    # Help Centre home, categories, articles, search
    home = client.get("/api/v1/support/home", headers=headers)
    assert home.status_code == 200
    assert len(home.json()["categories"]) >= 3
    assert len(home.json()["popular_articles"]) >= 2

    art = client.get("/api/v1/support/articles/reset-or-change-password", headers=headers)
    assert art.status_code == 200
    art_id = art.json()["id"]

    # Article & FAQ feedback upsert + delete
    art_fb = client.put(
        f"/api/v1/support/articles/{art_id}/feedback",
        headers=headers,
        json={"helpful": False, "reasons": ["Outdated"], "comment": "Need screenshot"},
    )
    assert art_fb.status_code == 200
    assert art_fb.json()["helpful"] is False

    faq_fb = client.put(
        "/api/v1/support/faqs/faq-1/feedback",
        headers=headers,
        json={"helpful": True},
    )
    assert faq_fb.status_code == 200
    fb_map = client.get("/api/v1/support/faqs/feedback/me", headers=headers).json()
    assert fb_map["faq-1"] is True

    search_res = client.get("/api/v1/support/search?q=password", headers=headers)
    assert search_res.status_code == 200
    assert len(search_res.json()["articles"]) >= 1

    # Support ticket create + idempotency
    created_1 = client.post(
        "/api/v1/support/tickets",
        headers=headers,
        json={
            "subject": "Cannot export PDF records",
            "category": "Privacy & Security",
            "issue_type": "Data Export",
            "message": "Export download button shows spinner twice before starting.",
            "idempotency_key": "idem-export-001",
        },
    )
    assert created_1.status_code == 201, created_1.text
    tid = created_1.json()["id"]

    created_dup = client.post(
        "/api/v1/support/tickets",
        headers=headers,
        json={
            "subject": "Cannot export PDF records",
            "category": "Privacy & Security",
            "issue_type": "Data Export",
            "message": "Export download button shows spinner twice before starting.",
            "idempotency_key": "idem-export-001",
        },
    )
    assert created_dup.status_code == 201
    assert created_dup.json()["id"] == tid

    # Ticket detail + reply + resolve + rating
    detail = client.get(f"/api/v1/support/tickets/{tid}", headers=headers)
    assert detail.status_code == 200
    assert len(detail.json()["messages"]) == 1

    reply = client.post(
        f"/api/v1/support/tickets/{tid}/messages",
        headers=headers,
        json={"body": "Attached console log screenshot.", "attachments": [{"name": "log.png"}]},
    )
    assert reply.status_code == 201
    assert len(reply.json()["messages"]) == 2

    resolved = client.patch(
        f"/api/v1/support/tickets/{tid}",
        headers=headers,
        json={"status": "Resolved", "rating": 5, "rating_comment": "Quick help"},
    )
    assert resolved.status_code == 200
    assert resolved.json()["status"] == "Resolved"
    assert resolved.json()["rating"] == 5

    summary = client.get("/api/v1/support/tickets/summary", headers=headers).json()
    assert summary["resolved"] == 1

    # App feedback (separate from tickets)
    fb = client.post(
        "/api/v1/support/feedback",
        headers=headers,
        json={
            "experience_rating": 5,
            "feedback_type": "Feature Suggestion",
            "module_name": "Health Profile",
            "subject": "Great dark mode",
            "details": "Dark mode contrast on Health Card looks very clean!",
            "allow_follow_up": True,
        },
    )
    assert fb.status_code == 201, fb.text
    assert fb.json()["feedback_ref"].startswith("HLR-FB-")


def test_phase3_geo_india_resolve(client: TestClient, monkeypatch: pytest.MonkeyPatch):
    from app.routers import phase3_profile

    class _FakeResp:
        def __init__(self, payload, status_code=200):
            self._payload = payload
            self.status_code = status_code

        def json(self):
            return self._payload

    class _FakeAsyncClient:
        def __init__(self, *args, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def get(self, url, **kwargs):
            if "pincode/500034" in url:
                return _FakeResp([{"Status": "Success", "PostOffice": [{"District": "Hyderabad", "State": "Telangana"}]}])
            if "postoffice/Vijayawada" in url:
                return _FakeResp([{"Status": "Success", "PostOffice": [{"District": "NTR", "Name": "Vijayawada", "State": "Andhra Pradesh"}]}])
            return _FakeResp([])

    monkeypatch.setattr(phase3_profile.httpx, "AsyncClient", _FakeAsyncClient)

    by_pin = client.get("/api/v1/geo/india/resolve?pincode=500034")
    assert by_pin.status_code == 200
    assert by_pin.json()["state"] == "Telangana"
    assert by_pin.json()["city"] == "Hyderabad"

    by_city = client.get("/api/v1/geo/india/resolve?city=Vijayawada")
    assert by_city.status_code == 200
    assert by_city.json()["state"] == "Andhra Pradesh"
