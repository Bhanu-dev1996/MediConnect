import base64
from datetime import datetime, timedelta, timezone
import secrets
from urllib.parse import quote
from uuid import uuid4

from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile, status
import httpx
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.deps import get_current_user, record_audit
from app.core.email_service import (
    EmailDeliveryError,
    is_email_configured,
    send_password_changed_email,
    send_password_reset_email,
    send_verification_email,
    send_welcome_email,
)
from app.core.security import (
    create_access_token,
    create_refresh_token,
    hash_password,
    verify_password,
)
from app.db.database import get_db
from app.db.models import (
    FamilyMemberRecord,
    PrivacyPreferenceHistoryRecord,
    Profile,
    SecurityActivityRecord,
    UserPreference,
)
from app.db.seed import DEMO_USER_EMAIL
from app.schemas.models import (
    AuthTokenResponse,
    ChangeEmailRequestPayload,
    ChangePasswordRequest,
    ChangePasswordResponse,
    CompleteProfileRequest,
    ConfirmChangeEmailRequest,
    DeleteAccountRequest,
    FamilyMemberCreate,
    FamilyMemberOut,
    ForgotPasswordRequest,
    GoogleAuthRequest,
    LoginRequest,
    MessageResponse,
    PatientProfileOut,
    PreferencesOut,
    PreferencesUpdateRequest,
    RevokeSessionsOut,
    RegisterRequest,
    ResetPasswordRequest,
    VerifyEmailRequest,
)

router = APIRouter(tags=["Phase 1: Auth & Profile"])


async def _build_profile_out(db: AsyncSession, user: Profile) -> PatientProfileOut:
    members = (
        await db.scalars(
            select(FamilyMemberRecord)
            .where(FamilyMemberRecord.user_id == user.id)
            .order_by(FamilyMemberRecord.created_at.asc())
        )
    ).all()
    return PatientProfileOut(
        id=user.id,
        full_name=user.full_name,
        email=user.email,
        phone=user.phone,
        date_of_birth=user.date_of_birth,
        gender=user.gender,
        blood_group=user.blood_group,
        allergies=list(user.allergies or []),
        avatar_url=user.avatar_url,
        is_email_verified=user.is_email_verified,
        is_profile_completed=user.is_profile_completed,
        family_members=[FamilyMemberOut.model_validate(m) for m in members],
    )


def _generate_verification_otp() -> str:
    if is_email_configured():
        return f"{secrets.randbelow(900000) + 100000}"
    return "123456"


async def _send_user_verification(
    user: Profile, request: Request, otp: str
) -> bool:
    settings = get_settings()
    base_url = (
        settings.public_base_url.strip() or str(request.base_url)
    ).rstrip("/")
    verify_link = (
        f"{base_url}/verify-email"
        f"?email={quote(user.email)}&code={quote(otp)}"
    )
    app_link = (
        f"healora://verify-email"
        f"?email={quote(user.email)}&code={quote(otp)}"
    )
    return await send_verification_email(
        to_email=user.email,
        full_name=user.full_name,
        verify_link=verify_link,
        otp_code=otp,
        app_link=app_link,
    )


@router.post(
    "/auth/register",
    response_model=AuthTokenResponse,
    status_code=status.HTTP_201_CREATED,
)
async def register(
    payload: RegisterRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    normalized_email = payload.email.strip().lower()
    existing = await db.scalar(
        select(Profile).where(Profile.email == normalized_email)
    )
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )

    otp = _generate_verification_otp()
    user = Profile(
        full_name=payload.full_name.strip(),
        email=normalized_email,
        password_hash=hash_password(payload.password),
        phone=payload.phone.strip(),
        is_email_verified=False,
        is_profile_completed=False,
        verification_otp=otp,
    )
    db.add(user)
    await db.flush()
    db.add(UserPreference(user_id=user.id))
    await record_audit(
        db, user_id=user.id, action="auth.register", resource_type="profile", resource_id=user.id
    )
    await db.commit()
    await db.refresh(user)

    sent = False
    try:
        sent = await _send_user_verification(user, request, otp)
    except EmailDeliveryError:
        sent = False

    return AuthTokenResponse(
        access_token=create_access_token(
            user.id, user.email, token_version=user.token_version or 1
        ),
        refresh_token=create_refresh_token(user.id, user.email),
        patient=await _build_profile_out(db, user),
        demo_otp=None if sent else otp,
    )


@router.post("/auth/login", response_model=AuthTokenResponse)
async def login(
    payload: LoginRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    normalized_email = payload.email.strip().lower()
    user = await db.scalar(
        select(Profile).where(Profile.email == normalized_email)
    )
    if user is None or not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
        )

    expires = timedelta(days=7) if payload.remember_me else timedelta(hours=1)
    await record_audit(
        db, user_id=user.id, action="auth.login", resource_type="profile", resource_id=user.id
    )
    await db.commit()
    return AuthTokenResponse(
        access_token=create_access_token(
            user.id,
            user.email,
            expires_delta=expires,
            token_version=user.token_version or 1,
        ),
        refresh_token=create_refresh_token(user.id, user.email),
        patient=await _build_profile_out(db, user),
    )


@router.post("/auth/demo-login", response_model=AuthTokenResponse)
async def demo_login(db: AsyncSession = Depends(get_db)) -> AuthTokenResponse:
    user = await db.scalar(
        select(Profile).where(Profile.email == DEMO_USER_EMAIL)
    )
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Demo patient profile is not seeded.",
        )
    return AuthTokenResponse(
        access_token=create_access_token(
            user.id, user.email, token_version=user.token_version or 1
        ),
        refresh_token=create_refresh_token(user.id, user.email),
        patient=await _build_profile_out(db, user),
    )


async def _verify_google_tokens(payload: GoogleAuthRequest) -> dict[str, object]:
    """Validate a Google ID token or access token via Google OAuth endpoints."""
    settings = get_settings()
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            if payload.id_token and payload.id_token.strip():
                resp = await client.get(
                    "https://oauth2.googleapis.com/tokeninfo",
                    params={"id_token": payload.id_token.strip()},
                )
            else:
                resp = await client.get(
                    "https://www.googleapis.com/oauth2/v3/userinfo",
                    headers={
                        "Authorization": f"Bearer {(payload.access_token or '').strip()}"
                    },
                )
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Unable to verify Google credentials right now.",
        ) from exc

    if resp.status_code != 200:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Google sign-in token.",
        )

    info: dict[str, object] = resp.json()
    aud = str(info.get("aud") or "")
    allowed_clients = settings.google_client_id_list
    if allowed_clients and aud and aud not in allowed_clients:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google token audience does not match this application.",
        )

    verified = info.get("email_verified")
    is_verified = verified is True or str(verified).lower() == "true"
    email = str(info.get("email") or "").strip().lower()
    if not email or not is_verified:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google account email must be verified.",
        )
    return info


@router.post("/auth/google", response_model=AuthTokenResponse)
async def google_sign_in(
    payload: GoogleAuthRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    info = await _verify_google_tokens(payload)
    email = str(info["email"]).strip().lower()
    display_name = str(info.get("name") or "").strip()
    if len(display_name) < 2:
        display_name = email.split("@", 1)[0][:80]
    picture = info.get("picture")
    avatar_url = str(picture) if isinstance(picture, str) and picture else None

    user = await db.scalar(select(Profile).where(Profile.email == email))
    is_new_google_user = user is None
    if is_new_google_user:
        user = Profile(
            full_name=display_name[:80],
            email=email,
            password_hash=hash_password(secrets.token_urlsafe(32)),
            phone="",
            avatar_url=avatar_url,
            is_email_verified=True,
            is_profile_completed=False,
        )
        db.add(user)
        await db.flush()
        db.add(UserPreference(user_id=user.id))
        action = "auth.google_register"
    else:
        user.is_email_verified = True
        if avatar_url and not user.avatar_url:
            user.avatar_url = avatar_url
        action = "auth.google_login"

    await record_audit(
        db,
        user_id=user.id,
        action=action,
        resource_type="profile",
        resource_id=user.id,
    )
    await db.commit()
    await db.refresh(user)
    if is_new_google_user:
        try:
            await send_welcome_email(to_email=user.email, full_name=user.full_name)
        except EmailDeliveryError:
            pass
    return AuthTokenResponse(
        access_token=create_access_token(
            user.id,
            user.email,
            expires_delta=timedelta(days=7),
            token_version=user.token_version or 1,
        ),
        refresh_token=create_refresh_token(user.id, user.email),
        patient=await _build_profile_out(db, user),
    )


@router.post("/auth/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    await record_audit(
        db,
        user_id=current_user.id,
        action="auth.logout",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()


@router.post("/auth/sessions/revoke-others", response_model=RevokeSessionsOut)
async def revoke_other_sessions(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> RevokeSessionsOut:
    current_user.token_version = (current_user.token_version or 1) + 1
    db.add(
        SecurityActivityRecord(
            id=f"sec-{uuid4().hex[:10]}",
            user_id=current_user.id,
            event_type="sessions_revoked",
            description="Signed out other active sessions",
            device_label="Healora App",
            platform_label="Verified Session",
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="auth.sessions.revoke_others",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    new_token = create_access_token(
        current_user.id,
        current_user.email,
        token_version=current_user.token_version,
    )
    return RevokeSessionsOut(
        message="Other signed-in sessions have been revoked.",
        access_token=new_token,
    )


@router.post("/auth/sessions/revoke-all", response_model=MessageResponse)
async def revoke_all_sessions(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    current_user.token_version = (current_user.token_version or 1) + 1
    db.add(
        SecurityActivityRecord(
            id=f"sec-{uuid4().hex[:10]}",
            user_id=current_user.id,
            event_type="sessions_revoked_all",
            description="Signed out everywhere across all sessions",
            device_label="Healora App",
            platform_label="Verified Session",
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="auth.sessions.revoke_all",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    return MessageResponse(message="All sessions have been signed out.")


@router.get("/auth/verification-status", response_model=PatientProfileOut)
async def verification_status(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    return await _build_profile_out(db, current_user)


@router.post("/auth/verify-email", response_model=PatientProfileOut)
async def verify_email(
    payload: VerifyEmailRequest,
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    user = await db.scalar(
        select(Profile).where(Profile.email == payload.email.strip().lower())
    )
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Account not found.",
        )
    if user.is_email_verified:
        return await _build_profile_out(db, user)
    expected = user.verification_otp or ""
    if not expected or payload.otp_code.strip() != expected:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid verification code.",
        )
    user.is_email_verified = True
    user.verification_otp = None
    await record_audit(
        db,
        user_id=user.id,
        action="auth.verify_email",
        resource_type="profile",
        resource_id=user.id,
    )
    await db.commit()
    await db.refresh(user)
    try:
        await send_welcome_email(to_email=user.email, full_name=user.full_name)
    except EmailDeliveryError:
        pass
    return await _build_profile_out(db, user)


@router.post("/auth/resend-verification", response_model=MessageResponse)
async def resend_verification(
    payload: ForgotPasswordRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    user = await db.scalar(
        select(Profile).where(Profile.email == payload.email.strip().lower())
    )
    if user is not None and not user.is_email_verified:
        otp = _generate_verification_otp()
        user.verification_otp = otp
        await db.commit()
        try:
            await _send_user_verification(user, request, otp)
        except EmailDeliveryError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Unable to send verification email right now. Please try again later.",
            ) from exc
    return MessageResponse(
        message="If an unverified account exists for that email, a verification link has been sent."
    )


def _is_valid_recovery_token(stored: str | None, submitted: str) -> bool:
    if not stored:
        return False
    candidate = submitted.strip()
    if "." in stored:
        token_part, _, exp_part = stored.rpartition(".")
        if token_part != candidate:
            return False
        try:
            exp_ts = int(exp_part)
        except ValueError:
            return False
        return int(datetime.now(timezone.utc).timestamp()) <= exp_ts
    return stored == candidate


@router.post("/auth/forgot-password", response_model=MessageResponse)
async def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    settings = get_settings()
    user = await db.scalar(
        select(Profile).where(Profile.email == payload.email.strip().lower())
    )
    if user is not None:
        raw_code = secrets.token_urlsafe(12)
        exp_ts = int(
            (datetime.now(timezone.utc) + timedelta(minutes=30)).timestamp()
        )
        user.recovery_token = f"{raw_code}.{exp_ts}"
        await record_audit(
            db,
            user_id=user.id,
            action="auth.forgot_password",
            resource_type="profile",
            resource_id=user.id,
        )
        await db.commit()

        base_url = (
            settings.public_base_url.strip() or str(request.base_url)
        ).rstrip("/")
        reset_link = (
            f"{base_url}/reset-password"
            f"?email={quote(user.email)}&token={quote(raw_code)}"
        )
        app_link = (
            f"healora://reset-password"
            f"?email={quote(user.email)}&token={quote(raw_code)}"
        )
        try:
            await send_password_reset_email(
                to_email=user.email,
                reset_link=reset_link,
                recovery_code=raw_code,
                app_link=app_link,
                full_name=user.full_name,
            )
        except EmailDeliveryError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Unable to send reset email right now. Please try again later.",
            ) from exc

    return MessageResponse(
        message="If an account matches this email, password reset instructions have been sent."
    )


@router.post("/auth/reset-password", response_model=MessageResponse)
async def reset_password(
    payload: ResetPasswordRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    user = await db.scalar(
        select(Profile).where(Profile.email == payload.email.strip().lower())
    )
    if user is None or not _is_valid_recovery_token(
        user.recovery_token, payload.recovery_token
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Reset link is invalid or expired.",
        )
    user.password_hash = hash_password(payload.new_password)
    user.recovery_token = None
    await record_audit(
        db,
        user_id=user.id,
        action="auth.reset_password",
        resource_type="profile",
        resource_id=user.id,
    )
    await db.commit()
    ua = (request.headers.get("user-agent") or "").strip()
    device_label = ua[:48] if ua else "Healora App (Verified Session)"
    try:
        await send_password_changed_email(
            to_email=user.email,
            full_name=user.full_name,
            device_info=device_label,
        )
    except EmailDeliveryError:
        pass
    return MessageResponse(message="Password updated successfully.")


@router.post("/auth/change-password", response_model=ChangePasswordResponse)
async def change_password(
    payload: ChangePasswordRequest,
    request: Request,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ChangePasswordResponse:
    if not verify_password(payload.current_password, current_user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The current password is incorrect.",
        )
    if payload.current_password == payload.new_password:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New password must differ from the current password.",
        )
    current_user.password_hash = hash_password(payload.new_password)
    fresh_token: str | None = None
    if payload.sign_out_other_sessions:
        current_user.token_version = (current_user.token_version or 1) + 1
    db.add(
        SecurityActivityRecord(
            id=f"sec-{uuid4().hex[:10]}",
            user_id=current_user.id,
            event_type="password_changed",
            description="Password updated",
            device_label="Healora App",
            platform_label="Verified Session",
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="auth.change_password",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    if payload.sign_out_other_sessions:
        fresh_token = create_access_token(
            current_user.id,
            current_user.email,
            token_version=current_user.token_version,
        )
    ua = (request.headers.get("user-agent") or "").strip()
    device_label = ua[:48] if ua else "Healora App (Verified Session)"
    try:
        await send_password_changed_email(
            to_email=current_user.email,
            full_name=current_user.full_name,
            device_info=device_label,
        )
    except EmailDeliveryError:
        pass
    return ChangePasswordResponse(
        message="Password updated successfully.",
        access_token=fresh_token,
    )


_pending_email_changes: dict[str, tuple[str, str, int]] = {}


@router.post("/auth/change-email/request", response_model=MessageResponse)
async def request_change_email(
    payload: ChangeEmailRequestPayload,
    request: Request,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    new_email = payload.new_email.strip().lower()
    if new_email == current_user.email.strip().lower():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New email must differ from your current registered email.",
        )
    if payload.current_password is not None:
        if not verify_password(payload.current_password, current_user.password_hash):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The current password is incorrect.",
            )
    existing = await db.scalar(select(Profile).where(Profile.email == new_email))
    if existing is not None and existing.id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="We couldn't use this email address. Try another address or contact support.",
        )

    otp = _generate_verification_otp()
    exp_ts = int(datetime.now(timezone.utc).timestamp()) + 900
    _pending_email_changes[current_user.id] = (new_email, otp, exp_ts)

    settings = get_settings()
    base_url = (
        settings.public_base_url.strip() or str(request.base_url)
    ).rstrip("/")
    verify_link = (
        f"{base_url}/verify-email?email={quote(new_email)}&code={quote(otp)}"
    )
    app_link = (
        f"healora://verify-email?email={quote(new_email)}&code={quote(otp)}"
    )
    try:
        await send_verification_email(
            to_email=new_email,
            full_name=current_user.full_name,
            verify_link=verify_link,
            otp_code=otp,
            app_link=app_link,
        )
    except EmailDeliveryError:
        pass
    return MessageResponse(
        message="Verification instructions sent to your new email address."
    )


@router.post("/auth/change-email/confirm", response_model=PatientProfileOut)
async def confirm_change_email(
    payload: ConfirmChangeEmailRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    new_email = payload.new_email.strip().lower()
    pending = _pending_email_changes.get(current_user.id)
    if pending is None or pending[0] != new_email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid verification code. Please check and try again.",
        )
    _, expected_otp, exp_ts = pending
    if int(datetime.now(timezone.utc).timestamp()) > exp_ts:
        _pending_email_changes.pop(current_user.id, None)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="This verification code has expired. Request a new code to continue.",
        )
    if payload.otp_code.strip() != expected_otp:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid verification code. Please check and try again.",
        )

    existing = await db.scalar(select(Profile).where(Profile.email == new_email))
    if existing is not None and existing.id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="We couldn't use this email address. Try another address or contact support.",
        )

    current_user.email = new_email
    current_user.is_email_verified = True
    db.add(
        SecurityActivityRecord(
            id=f"sec-{uuid4().hex[:10]}",
            user_id=current_user.id,
            event_type="email_changed",
            description=f"Registered email updated to {new_email}",
            device_label="Healora App",
            platform_label="Verified Session",
        )
    )
    await record_audit(
        db,
        user_id=current_user.id,
        action="auth.change_email",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    await db.refresh(current_user)
    _pending_email_changes.pop(current_user.id, None)
    return await _build_profile_out(db, current_user)


@router.post("/auth/account/delete", response_model=MessageResponse)
async def delete_account(
    payload: DeleteAccountRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MessageResponse:
    if payload.current_password is not None:
        if not verify_password(payload.current_password, current_user.password_hash):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The password you entered is incorrect. Please try again.",
            )
    _pending_email_changes.pop(current_user.id, None)
    await db.delete(current_user)
    await db.commit()
    return MessageResponse(message="Account deleted successfully.")


@router.get("/profile/me", response_model=PatientProfileOut)
async def get_my_profile(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    return await _build_profile_out(db, current_user)


@router.post("/profile/complete", response_model=PatientProfileOut)
@router.patch("/profile/me", response_model=PatientProfileOut)
async def complete_or_update_profile(
    payload: CompleteProfileRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    current_user.full_name = payload.full_name.strip()
    current_user.phone = payload.phone.strip()
    if payload.date_of_birth is not None:
        current_user.date_of_birth = payload.date_of_birth
    if payload.gender is not None:
        current_user.gender = payload.gender
    current_user.blood_group = payload.blood_group
    current_user.allergies = payload.allergies
    if payload.remove_avatar:
        current_user.avatar_url = None
    elif payload.avatar_url is not None:
        cleaned_avatar = payload.avatar_url.strip()
        if cleaned_avatar and not (
            cleaned_avatar.startswith("https://")
            or cleaned_avatar.startswith("http://")
            or cleaned_avatar.startswith("data:image/")
        ):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid avatar URL format.",
            )
        current_user.avatar_url = cleaned_avatar or None
    current_user.is_profile_completed = True
    await record_audit(
        db,
        user_id=current_user.id,
        action="profile.update",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    await db.refresh(current_user)
    return await _build_profile_out(db, current_user)


MAX_AVATAR_BYTES = 2 * 1024 * 1024


def _detect_image_mime(raw: bytes) -> str | None:
    if raw.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(raw) >= 12 and raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
        return "image/webp"
    return None


@router.post("/profile/avatar", response_model=PatientProfileOut)
async def upload_profile_avatar(
    file: UploadFile = File(...),
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    raw = await file.read(MAX_AVATAR_BYTES + 1)
    if not raw:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded image file is empty.",
        )
    if len(raw) > MAX_AVATAR_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Profile photo must be 2 MB or smaller.",
        )
    mime = _detect_image_mime(raw)
    if mime is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported image format. Please upload a JPEG, PNG, or WebP photo.",
        )
    encoded = base64.b64encode(raw).decode("ascii")
    current_user.avatar_url = f"data:{mime};base64,{encoded}"
    await record_audit(
        db,
        user_id=current_user.id,
        action="profile.avatar.upload",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    await db.refresh(current_user)
    return await _build_profile_out(db, current_user)


@router.delete("/profile/avatar", response_model=PatientProfileOut)
async def remove_profile_avatar(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PatientProfileOut:
    current_user.avatar_url = None
    await record_audit(
        db,
        user_id=current_user.id,
        action="profile.avatar.remove",
        resource_type="profile",
        resource_id=current_user.id,
    )
    await db.commit()
    await db.refresh(current_user)
    return await _build_profile_out(db, current_user)


@router.post(
    "/profile/family",
    response_model=FamilyMemberOut,
    status_code=status.HTTP_201_CREATED,
)
async def add_family_member(
    payload: FamilyMemberCreate,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FamilyMemberOut:
    member = FamilyMemberRecord(
        user_id=current_user.id,
        full_name=payload.full_name.strip(),
        relationship=payload.relationship.strip(),
        blood_group=payload.blood_group,
        age=payload.age,
    )
    db.add(member)
    await db.commit()
    await db.refresh(member)
    return FamilyMemberOut.model_validate(member)


@router.delete(
    "/profile/family/{member_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
async def remove_family_member(
    member_id: str,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    member = await db.get(FamilyMemberRecord, member_id)
    if member is None or member.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Family member not found.",
        )
    await db.delete(member)
    await db.commit()


@router.get("/preferences", response_model=PreferencesOut)
async def get_preferences(
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PreferencesOut:
    prefs = await db.get(UserPreference, current_user.id)
    if prefs is None:
        prefs = UserPreference(user_id=current_user.id)
        db.add(prefs)
        await db.commit()
        await db.refresh(prefs)
    return PreferencesOut.model_validate(prefs)


@router.patch("/preferences", response_model=PreferencesOut)
async def update_preferences(
    payload: PreferencesUpdateRequest,
    current_user: Profile = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> PreferencesOut:
    prefs = await db.get(UserPreference, current_user.id)
    if prefs is None:
        prefs = UserPreference(user_id=current_user.id, version=1)
        db.add(prefs)
    else:
        if payload.expected_version is not None and prefs.version != payload.expected_version:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Preferences were updated elsewhere. Please refresh and try again.",
            )
        prefs.version = (prefs.version or 1) + 1

    if payload.theme_mode is not None:
        prefs.theme_mode = payload.theme_mode
    if payload.selected_city is not None:
        prefs.selected_city = payload.selected_city
    if payload.appointment_reminders is not None:
        prefs.appointment_reminders = payload.appointment_reminders
    if payload.medication_reminders is not None:
        prefs.medication_reminders = payload.medication_reminders
    if payload.text_scale is not None:
        prefs.text_scale = payload.text_scale
    if payload.reduce_motion is not None:
        prefs.reduce_motion = payload.reduce_motion
    if payload.language_code is not None:
        prefs.language_code = payload.language_code
    if payload.app_lock_enabled is not None:
        if payload.app_lock_enabled != prefs.app_lock_enabled:
            db.add(
                SecurityActivityRecord(
                    id=f"sec-{uuid4().hex[:10]}",
                    user_id=current_user.id,
                    event_type="app_lock_toggled",
                    description="Biometric App Lock enabled"
                    if payload.app_lock_enabled
                    else "Biometric App Lock turned off",
                )
            )
        prefs.app_lock_enabled = payload.app_lock_enabled
    if payload.auto_lock_timing is not None:
        prefs.auto_lock_timing = payload.auto_lock_timing

    if payload.notification_preferences is not None:
        merged_notif = dict(prefs.notification_preferences or {})
        merged_notif.update(payload.notification_preferences)
        prefs.notification_preferences = merged_notif
        if "appointmentReminders" in merged_notif:
            prefs.appointment_reminders = bool(merged_notif["appointmentReminders"])
        if "medicationReminders" in merged_notif:
            prefs.medication_reminders = bool(merged_notif["medicationReminders"])

    if payload.privacy_preferences is not None:
        old_privacy = dict(prefs.privacy_preferences or {})
        merged_privacy = dict(old_privacy)
        merged_privacy.update(payload.privacy_preferences)
        prefs.privacy_preferences = merged_privacy
        label_map = {
            "optionalAnalytics": "Optional Usage Analytics",
            "personalizedExperience": "Personalized Experience",
            "diagnosticReports": "Optional Diagnostic Reports",
        }
        for key, label in label_map.items():
            if key in payload.privacy_preferences:
                new_val = bool(payload.privacy_preferences[key])
                old_val = bool(old_privacy.get(key, False))
                if new_val != old_val or key not in old_privacy:
                    db.add(
                        PrivacyPreferenceHistoryRecord(
                            id=f"privh-{uuid4().hex[:10]}",
                            user_id=current_user.id,
                            preference_key=key,
                            title=label,
                            enabled=new_val,
                            policy_version="Policy v2.1",
                        )
                    )

    await db.commit()
    await db.refresh(prefs)
    return PreferencesOut.model_validate(prefs)
