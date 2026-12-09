import asyncio
from email.message import EmailMessage
from html import escape
import smtplib
import ssl

import httpx

from app.core.config import Settings, get_settings


class EmailDeliveryError(RuntimeError):
    """Raised when an email provider is configured but fails to deliver."""


def is_email_configured(settings: Settings | None = None) -> bool:
    s = settings or get_settings()
    return bool(
        s.resend_api_key.strip()
        or s.brevo_api_key.strip()
        or (s.smtp_host.strip() and s.smtp_user.strip() and s.smtp_password.strip())
    )


def _build_reset_html(reset_link: str, recovery_code: str, app_link: str) -> str:
    safe_link = escape(reset_link, quote=True)
    safe_app_link = escape(app_link, quote=True)
    safe_code = escape(recovery_code)
    return f"""<!DOCTYPE html>
<html lang="en">
<body style="margin:0;padding:24px;background:#f4f7f8;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#111827;">
  <div style="max-width:520px;margin:0 auto;background:#ffffff;border-radius:16px;padding:32px;border:1px solid #e5e7eb;">
    <div style="font-size:13px;font-weight:700;letter-spacing:1.2px;color:#0f8b8d;text-transform:uppercase;">Healora Account Recovery</div>
    <h1 style="font-size:22px;margin:10px 0 12px;">Reset your password</h1>
    <p style="font-size:15px;line-height:1.55;color:#4b5563;margin:0 0 24px;">
      We received a request to reset the password for your Healora account. Click the button below to choose a new password. This link expires in 30 minutes.
    </p>
    <p style="margin:0 0 24px;">
      <a href="{safe_link}" style="display:inline-block;background:#0f8b8d;color:#ffffff;text-decoration:none;font-weight:600;font-size:15px;padding:13px 24px;border-radius:10px;">
        Reset Password
      </a>
    </p>
    <p style="font-size:13px;color:#6b7280;margin:0 0 14px;">
      Or open directly in the Healora Android app:
      <a href="{safe_app_link}" style="color:#0f8b8d;">Open Healora App</a>
    </p>
    <div style="background:#f9fafb;border:1px solid #e5e7eb;border-radius:10px;padding:12px 14px;margin:0 0 20px;">
      <div style="font-size:12px;color:#6b7280;margin-bottom:4px;">One-time recovery code (if entering manually in the app):</div>
      <div style="font-family:monospace;font-size:15px;font-weight:700;color:#111827;letter-spacing:0.6px;">{safe_code}</div>
    </div>
    <p style="font-size:12px;line-height:1.5;color:#9ca3af;margin:0;">
      If the button doesn't work, copy and paste this URL into your browser:<br />
      <span style="word-break:break-all;color:#4b5563;">{safe_link}</span>
    </p>
    <p style="font-size:12px;color:#9ca3af;margin:18px 0 0;">
      If you didn't request this reset, you can safely ignore this email.
    </p>
  </div>
</body>
</html>"""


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


async def send_password_reset_email(
    *,
    to_email: str,
    reset_link: str,
    recovery_code: str,
    app_link: str,
) -> bool:
    """Send password reset email via Resend, Brevo, or SMTP.

    Returns True if an email provider was configured and sent the email,
    or False when no email provider is configured (tests / local dev).
    """
    settings = get_settings()
    if not is_email_configured(settings):
        return False

    subject = "Reset your Healora password"
    text_body = (
        "Reset your Healora password\n\n"
        f"Open this link to choose a new password (expires in 30 minutes):\n{reset_link}\n\n"
        f"Or enter this one-time recovery code in the app: {recovery_code}\n\n"
        "If you did not request a password reset, you can safely ignore this email."
    )
    html_body = _build_reset_html(reset_link, recovery_code, app_link)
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
