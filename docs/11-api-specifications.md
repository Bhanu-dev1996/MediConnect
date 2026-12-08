# 11 — API Specifications

All repository interfaces in `lib/data/repositories/` map 1:1 to this **Python FastAPI** RESTful JSON API contract consumed via the **Dio API Client** (`lib/core/network/api_client.dart`). Every protected endpoint requires `Authorization: Bearer <supabase_jwt>` and TLS 1.3. File attachments (lab PDFs, images) are stored in **Supabase Storage** with short-lived signed URLs.

## 1. Authentication
- **`POST /v1/auth/login`**
  - Request: `{ "email": "alex.morgan@example.com", "password": "••••••" }`
  - Response `200`: `{ "accessToken": "...", "refreshToken": "...", "patient": { "id": "patient-001", "fullName": "Alex Morgan", "email": "..." } }`
  - Errors: `401 Unauthorized`
- **`POST /v1/auth/logout`** -> `204 No Content`

## 2. Doctors
- **`GET /v1/doctors?q=&specialty=&telehealthOnly=`**
  - Response `200`: `{ "items": [ { "id": "doc-001", "fullName": "Dr. Elena Vance", "specialty": "Cardiology", "rating": 4.9, "consultationFee": 120.0, "supportsTelehealth": true, "availableSlots": ["2026-12-09T10:00:00Z"] } ] }`
- **`GET /v1/doctors/{doctorId}`**
  - Response `200` / `404 Not Found`

## 3. Appointments
- **`GET /v1/appointments?patientId={id}`** -> `200` list of appointments sorted by `scheduledAt`.
- **`POST /v1/appointments`**
  - Request: `{ "doctorId": "doc-001", "scheduledAt": "2026-12-09T10:00:00Z", "visitType": "video", "reason": "Annual blood pressure check" }`
  - Response `201 Created`: Created appointment object.
  - Errors: `400 Bad Request` (invalid reason), `409 Conflict` (`slotUnavailable`).
- **`PATCH /v1/appointments/{appointmentId}/reschedule`**
  - Request: `{ "newScheduledAt": "2026-12-10T14:30:00Z" }`
  - Response `200 OK` / `409 Conflict`
- **`POST /v1/appointments/{appointmentId}/cancel`**
  - Response `200 OK` (`status: "cancelled"`)

## 4. Medical Records
- **`GET /v1/records?category=&q=`** -> `200` list of patient records.
- **`GET /v1/records/{recordId}`** -> `200` full record with `findings[]` and signed download URL for attachments.
- **`POST /v1/records`**
  - Request: `{ "category": "labResult", "title": "Lipid Panel", "providerName": "Dr. Elena Vance", "facilityName": "Austin Heart Lab", "recordedDate": "2026-12-01", "summary": "LDL within optimal range", "attachmentLabel": "lipid_panel_dec2026.pdf" }`
  - Response `201 Created`

## 5. Prescriptions
- **`GET /v1/prescriptions`** -> `200` list of prescriptions.
- **`POST /v1/prescriptions/{prescriptionId}/refill`**
  - Response `200 OK`: Updated prescription (`status: "refillRequested"`, `refillsRemaining` decremented).
  - Errors: `422 Unprocessable Entity` if `refillsRemaining == 0` or not `active`.

## 6. Consultation
- **`GET /v1/consultations/{appointmentId}/messages`** -> `200` ordered message list.
- **`POST /v1/consultations/{appointmentId}/messages`**
  - Request: `{ "content": "I have had mild dizziness since Tuesday." }`
  - Response `201 Created`
- *(Phase 2 WebRTC)* **`POST /v1/consultations/{appointmentId}/session-token`** -> returns ephemeral room credentials.

## 7. Phase 1 & Phase 2 Implemented Backend (`/api/v1`)
The runnable FastAPI backend in `backend/app/` implements all Phase 1 Auth/Profile and Phase 2 Dashboard/Discovery endpoints under `/api/v1`:

### Phase 1 (`/api/v1/auth/*`, `/api/v1/profile/*`, `/api/v1/preferences`)
- `POST /api/v1/auth/register`, `POST /api/v1/auth/login`, `POST /api/v1/auth/demo-login`, `POST /api/v1/auth/logout`
- `POST /api/v1/auth/verify-email`, `POST /api/v1/auth/resend-verification`
- `POST /api/v1/auth/forgot-password` (non-enumerating generic response), `POST /api/v1/auth/reset-password`
- `GET /api/v1/profile/me`, `POST /api/v1/profile/complete`, `PATCH /api/v1/profile/me`
- `POST /api/v1/profile/family`, `DELETE /api/v1/profile/family/{member_id}`
- `GET /api/v1/preferences`, `PATCH /api/v1/preferences`

### Phase 2 (`/api/v1/dashboard`, `/search`, `/specialties`, `/doctors`, `/facilities`, `/notifications`, `/health`, `/articles`)
- `GET /api/v1/dashboard`: Personalized greeting profile summary, unread notification count, popular specialties, recommended doctors, latest health metrics (`heart_rate`, `blood_pressure`, `weight`), featured facilities, and featured articles.
- `GET /api/v1/search/suggestions` (`>= 2` char minimum, max 5 per category) & `GET /api/v1/search` (multi-category filters, sort, counts; excludes private medical records).
- `GET /api/v1/specialties`, `GET /api/v1/specialties/{specialty_id}`, `GET /api/v1/doctors`, `GET /api/v1/doctors/{doctor_id}`
- `GET /api/v1/facilities`, `GET /api/v1/facilities/{facility_id}`, `GET /api/v1/facilities/{facility_id}/doctors`
- `GET /api/v1/notifications`, `GET /api/v1/notifications/unread-count`, `PATCH /api/v1/notifications/{id}/read`, `PATCH /api/v1/notifications/read-all`, `DELETE /api/v1/notifications/{id}`
- `GET /api/v1/health/overview`, `GET /api/v1/health/readings`, `POST /api/v1/health/readings`, `PATCH /api/v1/health/readings/{id}`, `DELETE /api/v1/health/readings/{id}`
- `GET /api/v1/articles`, `GET /api/v1/articles/categories`, `GET /api/v1/articles/bookmarks`, `GET /api/v1/articles/{id}`, `POST /api/v1/articles/{id}/bookmark`, `DELETE /api/v1/articles/{id}/bookmark`

## 8. HL7 FHIR R4 Alignment Note
When integrating with hospital EHRs, models map cleanly to FHIR resources: `Patient`, `Practitioner`, `Appointment`, `DiagnosticReport`/`Observation`, and `MedicationRequest`.
