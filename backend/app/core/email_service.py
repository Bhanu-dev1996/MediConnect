import asyncio
from email.message import EmailMessage
import smtplib
import ssl

import httpx

from app.core.config import Settings, get_settings
# pyrefly: ignore[missing-import]
from app.core.email_templates import (
    render_appointment_confirmation_email,
    render_appointment_reminder_email,
    render_password_changed_email,
    render_password_reset_email,
    render_verification_email,
    render_welcome_email,
)


class EmailDeliveryError(RuntimeError):
    """Raised when an email provider is configured but fails to deliver."""


def is_email_configured(settings: Settings | None = None) -> bool:
    s = settings or get_settings()
    return bool(
        s.resend_api_key.strip()
        or s.brevo_api_key.strip()
        or (s.smtp_host.strip() and s.smtp_user.strip() and s.smtp_password.strip())
    )


def _send_via_smtp(
    settings: Settings,
    *,
    to_email: str,
    subject: str,
    text_body: str,
    html_body: str,
) -> None:
    sender = settings.smtp_from_email.strip() or settings.smtp_user.strip()
    msg = EmailMessage()
    msg["Subject"] = subject
    msg["From"] = f"Healora <{sender}>" if "<" not in sender else sender
    msg["To"] = to_email
    msg.set_content(text_body)
    msg.add_alternative(html_body, subtype="html")

    context = ssl.create_default_context()
    host = settings.smtp_host.strip()
    port = settings.smtp_port
    try:
        if port == 465:
            with smtplib.SMTP_SSL(host, port, timeout=15, context=context) as server:
                server.login(settings.smtp_user.strip(), settings.smtp_password)
                server.send_message(msg)
        else:
            with smtplib.SMTP(host, port, timeout=15) as server:
                server.ehlo()
                server.starttls(context=context)
                server.ehlo()
                server.login(settings.smtp_user.strip(), settings.smtp_password)
                server.send_message(msg)
    except Exception as exc:
        raise EmailDeliveryError(f"SMTP delivery failed: {exc}") from exc


async def _dispatch_email(
    *,
    to_email: str,
    subject: str,
    text_body: str,
    html_body: str,
) -> bool:
    settings = get_settings()
    if not is_email_configured(settings):
        return False

    sender = (
        settings.smtp_from_email.strip()
        or settings.smtp_user.strip()
        or "Healora <onboarding@resend.dev>"
    )

    if settings.resend_api_key.strip():
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.post(
                "https://api.resend.com/emails",
                headers={
                    "Authorization": f"Bearer {settings.resend_api_key.strip()}",
                    "Content-Type": "application/json",
                },
                json={
                    "from": sender,
                    "to": [to_email],
                    "subject": subject,
                    "html": html_body,
                    "text": text_body,
                },
            )
        if resp.status_code >= 400:
            raise EmailDeliveryError(
                f"Resend delivery failed ({resp.status_code}): {resp.text}"
            )
        return True

    if settings.brevo_api_key.strip():
        sender_email = (
            settings.smtp_from_email.strip()
            or settings.smtp_user.strip()
            or "noreply@healora.app"
        )
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.post(
                "https://api.brevo.com/v3/smtp/email",
                headers={
                    "api-key": settings.brevo_api_key.strip(),
                    "Content-Type": "application/json",
                },
                json={
                    "sender": {"name": "Healora", "email": sender_email},
                    "to": [{"email": to_email}],
                    "subject": subject,
                    "htmlContent": html_body,
                    "textContent": text_body,
                },
            )
        if resp.status_code >= 400:
            raise EmailDeliveryError(
                f"Brevo delivery failed ({resp.status_code}): {resp.text}"
            )
        return True

    await asyncio.to_thread(
        _send_via_smtp,
        settings,
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )
    return True


async def send_password_reset_email(
    *,
    to_email: str,
    reset_link: str,
    recovery_code: str = "",
    app_link: str,
    full_name: str = "",
) -> bool:
    """Send password reset email via Resend, Brevo, or SMTP."""
    _ = recovery_code
    subject, text_body, html_body = render_password_reset_email(
        to_email=to_email,
        reset_link=reset_link,
        app_link=app_link,
        full_name=full_name,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )


async def send_verification_email(
    *,
    to_email: str,
    full_name: str,
    verify_link: str,
    otp_code: str = "",
    app_link: str,
) -> bool:
    """Send account email verification link + OTP via Resend, Brevo, or SMTP."""
    subject, text_body, html_body = render_verification_email(
        to_email=to_email,
        full_name=full_name,
        verify_link=verify_link,
        app_link=app_link,
        otp_code=otp_code,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )


async def send_password_changed_email(
    *,
    to_email: str,
    full_name: str,
    changed_at: str | None = None,
    device_info: str = "Healora App (Verified Session)",
    security_url: str = "healora://login",
) -> bool:
    """Send password change security alert email."""
    subject, text_body, html_body = render_password_changed_email(
        to_email=to_email,
        full_name=full_name,
        changed_at=changed_at,
        device_info=device_info,
        security_url=security_url,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )


async def send_welcome_email(
    *,
    to_email: str,
    full_name: str,
) -> bool:
    """Send welcome email after account verification or Google onboarding."""
    subject, text_body, html_body = render_welcome_email(
        to_email=to_email,
        full_name=full_name,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )


async def send_appointment_confirmation_email(
    *,
    to_email: str,
    full_name: str,
    doctor_name: str,
    doctor_subtitle: str,
    specialty_label: str,
    appointment_date: str,
    appointment_time: str,
    visit_type: str,
    booking_id: str,
    view_url: str = "healora://appointments",
    reschedule_url: str = "healora://appointments",
) -> bool:
    """Send appointment confirmation email."""
    subject, text_body, html_body = render_appointment_confirmation_email(
        to_email=to_email,
        full_name=full_name,
        doctor_name=doctor_name,
        doctor_subtitle=doctor_subtitle,
        specialty_label=specialty_label,
        appointment_date=appointment_date,
        appointment_time=appointment_time,
        visit_type=visit_type,
        booking_id=booking_id,
        view_url=view_url,
        reschedule_url=reschedule_url,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )


async def send_appointment_reminder_email(
    *,
    to_email: str,
    full_name: str,
    doctor_name: str,
    clinic_name: str,
    appointment_time: str,
    details_url: str = "healora://appointments",
) -> bool:
    """Send 24-hour pre-visit reminder email."""
    subject, text_body, html_body = render_appointment_reminder_email(
        to_email=to_email,
        full_name=full_name,
        doctor_name=doctor_name,
        clinic_name=clinic_name,
        appointment_time=appointment_time,
        details_url=details_url,
    )
    return await _dispatch_email(
        to_email=to_email,
        subject=subject,
        text_body=text_body,
        html_body=html_body,
    )
