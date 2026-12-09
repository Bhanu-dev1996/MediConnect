from datetime import datetime, timezone
from html import escape

_FONT_STACK = "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif"
_BRAND_TEAL = "#0D7A72"
_BRAND_DARK = "#0F172A"
_TEXT_MUTED = "#475569"
_TEXT_LIGHT = "#64748B"


def _format_otp_display(otp_code: str) -> str:
    digits = "".join(ch for ch in otp_code.strip() if ch.isalnum())
    if len(digits) == 6:
        return f"{digits[:3]} {digits[3:]}"
    return digits or "------"


def _render_button(
    *,
    label: str,
    url: str,
    primary: bool = True,
) -> str:
    safe_url = escape(url, quote=True)
    safe_label = escape(label)
    if primary:
        return (
            f'<a href="{safe_url}" target="_blank" '
            f'style="display:inline-block;padding:12px 22px;border-radius:8px;'
            f"background-color:{_BRAND_TEAL};border:1px solid {_BRAND_TEAL};"
            f"font-family:{_FONT_STACK};font-size:13.5px;font-weight:700;"
            f'color:#FFFFFF;text-decoration:none;line-height:1.2;">{safe_label}</a>'
        )
    return (
        f'<a href="{safe_url}" target="_blank" '
        f'style="display:inline-block;padding:12px 20px;border-radius:8px;'
        f"background-color:#FFFFFF;border:1px solid #CBD5E1;"
        f"font-family:{_FONT_STACK};font-size:13.5px;font-weight:600;"
        f'color:#0F172A;text-decoration:none;line-height:1.2;">{safe_label}</a>'
    )


def _render_soft_icon_square(
    symbol: str,
    *,
    bg: str = "#E6F7F6",
    border: str = "#BFEAE6",
    fg: str = _BRAND_TEAL,
) -> str:
    return f"""
              <tr>
                <td style="padding-bottom:14px;">
                  <table role="presentation" cellspacing="0" cellpadding="0" border="0">
                    <tr>
                      <td align="center" valign="middle" width="38" height="38" bgcolor="{bg}" style="width:38px;height:38px;border-radius:10px;background-color:{bg};border:1px solid {border};font-family:{_FONT_STACK};font-size:17px;font-weight:700;color:{fg};line-height:38px;text-align:center;">
                        {symbol}
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>"""


def _render_figma_email_frame(
    *,
    preheader: str,
    page_title: str,
    header_pill: str | None = None,
    hero_title: str | None = None,
    hero_subtitle: str | None = None,
    body_rows_html: str,
    footer_note: str,
    footer_links: tuple[tuple[str, str], ...] = (
        ("Privacy Policy", "https://mediconnect-e922.onrender.com/docs"),
        ("Terms of Service", "https://mediconnect-e922.onrender.com/docs"),
        ("Help Center", "healora://home"),
    ),
) -> str:
    """Render the shared Figma-aligned dark-teal header + white card + footer shell."""
    safe_preheader = escape(preheader)

    pill_cell = ""
    if header_pill:
        pill_cell = f"""
                      <td align="right" valign="middle">
                        <span style="display:inline-block;padding:5px 12px;border-radius:999px;background-color:#FFFFFF;font-family:{_FONT_STACK};font-size:10px;font-weight:700;letter-spacing:0.6px;text-transform:uppercase;color:{_BRAND_TEAL};white-space:nowrap;">
                          {escape(header_pill)}
                        </span>
                      </td>"""

    hero_block = ""
    if hero_title:
        hero_sub_html = (
            f'<p style="margin:8px 0 0;font-family:{_FONT_STACK};font-size:13.5px;line-height:1.5;color:#D9F4F1;">{escape(hero_subtitle)}</p>'
            if hero_subtitle
            else ""
        )
        hero_block = f"""
                  <tr>
                    <td style="padding-top:16px;">
                      <h1 style="margin:0;font-family:{_FONT_STACK};font-size:23px;font-weight:800;line-height:1.25;letter-spacing:-0.3px;color:#FFFFFF;">
                        {escape(hero_title)}
                      </h1>
                      {hero_sub_html}
                    </td>
                  </tr>"""

    subtitle_under_brand = ""
    if not hero_title:
        subtitle_under_brand = f"""
                                <div style="font-family:{_FONT_STACK};font-size:11.5px;color:#CBECE8;line-height:1.3;margin-top:2px;">
                                  Healthcare, closer to you.
                                </div>"""

    links_html = " &middot; ".join(
        f'<a href="{escape(url, quote=True)}" style="color:{_BRAND_TEAL};text-decoration:none;font-weight:600;">{escape(label)}</a>'
        for label, url in footer_links
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1.0" />
  <title>{escape(page_title)} - Healora</title>
</head>
<body style="margin:0;padding:0;background-color:#EEF3F2;-webkit-font-smoothing:antialiased;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;color:transparent;">{safe_preheader}</div>
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#EEF3F2;padding:28px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px;background-color:#FFFFFF;border-radius:16px;border:1px solid #DCE5E3;overflow:hidden;">
          <!-- Dark Teal Brand Header -->
          <tr>
            <td bgcolor="{_BRAND_TEAL}" style="background-color:{_BRAND_TEAL};padding:20px 28px;">
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0">
                <tr>
                  <td align="left" valign="middle">
                    <table role="presentation" cellspacing="0" cellpadding="0" border="0">
                      <tr>
                        <td align="center" valign="middle" width="28" height="28" style="width:28px;height:28px;border:2px solid #FFFFFF;border-radius:7px 7px 11px 11px;color:#FFFFFF;font-family:{_FONT_STACK};font-size:14px;font-weight:800;line-height:24px;text-align:center;">
                          &#9829;
                        </td>
                        <td valign="middle" style="padding-left:10px;">
                          <div style="font-family:{_FONT_STACK};font-size:19px;font-weight:800;letter-spacing:-0.4px;color:#FFFFFF;line-height:1.1;">
                            healora.
                          </div>{subtitle_under_brand}
                        </td>
                      </tr>
                    </table>
                  </td>{pill_cell}
                </tr>{hero_block}
              </table>
            </td>
          </tr>

          <!-- Main Body -->
          <tr>
            <td style="padding:28px 28px 24px;">
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0">
                {body_rows_html}
              </table>
            </td>
          </tr>
        </table>

        <!-- Footer -->
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px;">
          <tr>
            <td align="center" style="padding:18px 16px 4px;font-family:{_FONT_STACK};font-size:12px;color:#334155;">
              <strong style="color:{_BRAND_DARK};">healora</strong> &middot; Healthcare, closer to you.
            </td>
          </tr>
          <tr>
            <td align="center" style="padding:2px 16px 8px;font-family:{_FONT_STACK};font-size:11px;line-height:1.5;color:#94A3B8;">
              {escape(footer_note)}
            </td>
          </tr>
          <tr>
            <td align="center" style="padding:0 16px 6px;font-family:{_FONT_STACK};font-size:11px;">
              {links_html}
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>"""


def render_verification_email(
    *,
    to_email: str,
    full_name: str,
    verify_link: str,
    app_link: str,
    otp_code: str = "",
) -> tuple[str, str, str]:
    """Template 1: Email — Verify Account."""
    _ = app_link
    first_name = escape(full_name.strip().split(" ", 1)[0] or "there")
    safe_email = escape(to_email)
    safe_link = escape(verify_link, quote=True)
    formatted_code = _format_otp_display(otp_code)

    subject = "Verify your Healora email address"
    text_body = (
        f"Hi {full_name.strip().split(' ', 1)[0] or 'there'},\n\n"
        f"Thank you for creating a Healora account. Please confirm {to_email} by clicking below:\n"
        f"{verify_link}\n\n"
        + (f"Or enter this 6-digit verification code in the app: {formatted_code}\n\n" if otp_code.strip() else "")
        + "Didn't sign up for Healora? You can safely ignore this email."
    )

    otp_card = ""
    if otp_code.strip():
        otp_card = f"""
              <tr>
                <td style="padding:6px 0 18px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F8FAFC;border:1px solid #E2E8F0;border-radius:12px;">
                    <tr>
                      <td align="center" style="padding:18px 16px;">
                        <div style="font-family:{_FONT_STACK};font-size:10.5px;font-weight:700;letter-spacing:0.9px;text-transform:uppercase;color:{_TEXT_LIGHT};margin-bottom:8px;">
                          OR ENTER THIS 6-DIGIT VERIFICATION CODE
                        </div>
                        <div style="font-family:'SFMono-Regular',Consolas,'Liberation Mono',Menlo,monospace;font-size:28px;font-weight:800;letter-spacing:6px;color:{_BRAND_DARK};line-height:1.2;">
                          {escape(formatted_code)}
                        </div>
                        <div style="font-family:{_FONT_STACK};font-size:11.5px;color:{_TEXT_LIGHT};margin-top:8px;">
                          This code expires automatically in <strong style="color:#334155;">15 minutes</strong>.
                        </div>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>"""

    body_rows = f"""
              {_render_soft_icon_square("&#9993;")}
              <tr>
                <td style="padding-bottom:10px;font-family:{_FONT_STACK};font-size:22px;font-weight:800;letter-spacing:-0.3px;color:{_BRAND_DARK};line-height:1.25;">
                  Verify your email address
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;font-family:{_FONT_STACK};font-size:14px;line-height:1.6;color:{_TEXT_MUTED};">
                  Hi {first_name}, thank you for creating a <strong style="color:{_BRAND_DARK};">healora.</strong> account.
                  Please confirm that <strong style="color:{_BRAND_DARK};">{safe_email}</strong> is your email address so we can keep your health profile and appointment updates secure.
                </td>
              </tr>
              <tr>
                <td align="left" style="padding-bottom:18px;">
                  {_render_button(label="Verify Email Address", url=verify_link, primary=True)}
                </td>
              </tr>
              {otp_card}
              <tr>
                <td style="padding-bottom:16px;font-family:{_FONT_STACK};font-size:12px;line-height:1.55;color:{_TEXT_LIGHT};word-break:break-all;">
                  If the button doesn&rsquo;t work, copy and paste this link into your browser:<br />
                  <a href="{safe_link}" style="color:{_BRAND_TEAL};text-decoration:underline;">{escape(verify_link)}</a>
                </td>
              </tr>
              <tr>
                <td style="padding-top:14px;border-top:1px solid #E2E8F0;font-family:{_FONT_STACK};font-size:12px;line-height:1.5;color:{_TEXT_LIGHT};">
                  Didn&rsquo;t sign up for Healora? You can safely ignore this email &mdash; no account will be activated without verification.
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader="Confirm your email address to activate your Healora account.",
        page_title="Verify your email address",
        header_pill="ACCOUNT SECURITY",
        body_rows_html=body_rows,
        footer_note="This is an automated security email from Healora. Please do not reply to this message.",
    )
    return subject, text_body, html_body


def render_password_reset_email(
    *,
    to_email: str,
    reset_link: str,
    app_link: str,
    full_name: str = "",
) -> tuple[str, str, str]:
    """Template 2: Email — Reset Password."""
    _ = app_link
    first_name = escape(full_name.strip().split(" ", 1)[0] or "there")
    safe_email = escape(to_email)
    safe_link = escape(reset_link, quote=True)

    subject = "Reset your Healora password"
    text_body = (
        f"Hi {full_name.strip().split(' ', 1)[0] or 'there'},\n\n"
        f"We received a request to reset the password for your Healora account ({to_email}).\n"
        f"Open this link to choose a new password (expires in 30 minutes):\n{reset_link}\n\n"
        "Didn't request a password reset? Your current password has not been changed."
    )

    body_rows = f"""
              {_render_soft_icon_square("&#128274;")}
              <tr>
                <td style="padding-bottom:10px;font-family:{_FONT_STACK};font-size:22px;font-weight:800;letter-spacing:-0.3px;color:{_BRAND_DARK};line-height:1.25;">
                  Reset your password
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;font-family:{_FONT_STACK};font-size:14px;line-height:1.6;color:{_TEXT_MUTED};">
                  Hi {first_name}, we received a request to reset the password for your <strong style="color:{_BRAND_DARK};">healora.</strong> account (<strong style="color:{_BRAND_DARK};">{safe_email}</strong>). Tap the button below to choose a new password.
                </td>
              </tr>
              <tr>
                <td align="left" style="padding-bottom:18px;">
                  {_render_button(label="Create New Password", url=reset_link, primary=True)}
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#FFFBEB;border:1px solid #FDE68A;border-left:4px solid #F59E0B;border-radius:10px;">
                    <tr>
                      <td style="padding:13px 16px;font-family:{_FONT_STACK};">
                        <div style="font-size:12.5px;font-weight:700;color:#92400E;margin-bottom:3px;">
                          Time-sensitive link
                        </div>
                        <div style="font-size:12.5px;line-height:1.45;color:#78350F;">
                          For your protection, this recovery link expires in <strong>30 minutes</strong> and can only be used once.
                        </div>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:16px;font-family:{_FONT_STACK};font-size:12px;line-height:1.55;color:{_TEXT_LIGHT};word-break:break-all;">
                  If the button doesn&rsquo;t work, copy and paste this link into your browser:<br />
                  <a href="{safe_link}" style="color:{_BRAND_TEAL};text-decoration:underline;">{escape(reset_link)}</a>
                </td>
              </tr>
              <tr>
                <td style="padding-top:14px;border-top:1px solid #E2E8F0;font-family:{_FONT_STACK};">
                  <div style="font-size:12.5px;font-weight:700;color:{_BRAND_DARK};margin-bottom:3px;">
                    Didn&rsquo;t request a password reset?
                  </div>
                  <div style="font-size:12px;line-height:1.5;color:{_TEXT_LIGHT};">
                    Your current password has not been changed. You can safely ignore this email or review your security settings inside the Healora app.
                  </div>
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader="Use this link within 30 minutes to reset your Healora password.",
        page_title="Reset your password",
        header_pill="PASSWORD RECOVERY",
        body_rows_html=body_rows,
        footer_note="This is an automated security email from Healora. Please do not reply to this message.",
    )
    return subject, text_body, html_body


def render_welcome_email(*, to_email: str, full_name: str) -> tuple[str, str, str]:
    """Template 3: Email — Welcome Patient."""
    _ = to_email
    raw_first = full_name.strip().split(" ", 1)[0] or "there"
    subject = f"Welcome to calmer care, {raw_first}."
    text_body = (
        f"Welcome to calmer care, {raw_first}.\n\n"
        "Your email is verified. Everything you need to find trusted doctors, book visits, "
        "and track your daily health is now in one place.\n\n"
        "Three ways to get started:\n"
        "1. Complete your health profile\n"
        "2. Explore specialists & nearby clinics\n"
        "3. Track vitals & read wellness guides\n"
    )

    steps = (
        (
            "1",
            "Complete your health profile",
            "Add your blood group, emergency contact, and allergies so doctors stay informed.",
        ),
        (
            "2",
            "Explore specialists & nearby clinics",
            "Browse 15+ medical specialties and compare verified physicians at a glance.",
        ),
        (
            "3",
            "Track vitals & read wellness guides",
            "Log blood pressure, heart rate, and save doctor-reviewed health articles.",
        ),
    )

    step_cards = ""
    for num, heading, desc in steps:
        step_cards += f"""
              <tr>
                <td style="padding-bottom:10px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F8FAFC;border:1px solid #E2E8F0;border-radius:12px;">
                    <tr>
                      <td valign="top" width="44" style="padding:14px 0 14px 14px;">
                        <table role="presentation" cellspacing="0" cellpadding="0" border="0">
                          <tr>
                            <td align="center" valign="middle" width="28" height="28" bgcolor="#DDF3F0" style="width:28px;height:28px;border-radius:8px;background-color:#DDF3F0;font-family:{_FONT_STACK};font-size:13px;font-weight:800;color:{_BRAND_TEAL};line-height:28px;text-align:center;">
                              {num}
                            </td>
                          </tr>
                        </table>
                      </td>
                      <td valign="middle" style="padding:14px 14px 14px 4px;font-family:{_FONT_STACK};">
                        <div style="font-size:13.5px;font-weight:700;color:{_BRAND_DARK};margin-bottom:2px;">
                          {escape(heading)}
                        </div>
                        <div style="font-size:12.5px;line-height:1.45;color:{_TEXT_MUTED};">
                          {escape(desc)}
                        </div>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>"""

    body_rows = f"""
              <tr>
                <td style="padding-bottom:12px;font-family:{_FONT_STACK};font-size:11px;font-weight:700;letter-spacing:0.9px;text-transform:uppercase;color:{_BRAND_TEAL};">
                  THREE WAYS TO GET STARTED
                </td>
              </tr>
              {step_cards}
              <tr>
                <td align="left" style="padding-top:10px;">
                  {_render_button(label="Open Healora Dashboard", url="healora://home", primary=True)}
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader="Your Healora account is verified and ready.",
        page_title="Welcome to Healora",
        hero_title=f"Welcome to calmer care, {raw_first}.",
        hero_subtitle=(
            "Your email is verified. Everything you need to find trusted doctors, "
            "book visits, and track your daily health is now in one place."
        ),
        body_rows_html=body_rows,
        footer_note="This is an automated welcome email from Healora. Please do not reply to this message.",
        footer_links=(
            ("Privacy Policy", "https://mediconnect-e922.onrender.com/docs"),
            ("Terms of Service", "https://mediconnect-e922.onrender.com/docs"),
            ("Manage Preferences", "healora://home"),
        ),
    )
    return subject, text_body, html_body


def render_appointment_confirmation_email(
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
) -> tuple[str, str, str]:
    """Template 4: Email — Appointment Confirmation."""
    _ = to_email
    first_name = escape(full_name.strip().split(" ", 1)[0] or "there")
    subject = f"Appointment confirmed with {doctor_name}"
    text_body = (
        f"Hi {full_name.strip().split(' ', 1)[0] or 'there'},\n\n"
        f"Your appointment is confirmed with {doctor_name} ({specialty_label}).\n"
        f"Date: {appointment_date}\n"
        f"Time: {appointment_time}\n"
        f"Visit Type: {visit_type}\n"
        f"Booking ID: {booking_id}\n"
    )

    body_rows = f"""
              <tr>
                <td style="padding-bottom:8px;font-family:{_FONT_STACK};font-size:22px;font-weight:800;letter-spacing:-0.3px;color:{_BRAND_DARK};line-height:1.25;">
                  Your appointment is confirmed
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;font-family:{_FONT_STACK};font-size:14px;line-height:1.55;color:{_TEXT_MUTED};">
                  Hi {first_name}, here are the details for your upcoming consultation. Please arrive 10 minutes early for check-in.
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="border:1px solid #DCE5E3;border-radius:12px;overflow:hidden;">
                    <tr>
                      <td bgcolor="#F0FDFA" style="background-color:#F0FDFA;padding:14px 16px;border-bottom:1px solid #E2E8F0;font-family:{_FONT_STACK};">
                        <div style="font-size:10.5px;font-weight:700;letter-spacing:0.8px;text-transform:uppercase;color:{_BRAND_TEAL};margin-bottom:4px;">
                          {escape(specialty_label)}
                        </div>
                        <div style="font-size:16px;font-weight:800;color:{_BRAND_DARK};">
                          {escape(doctor_name)}
                        </div>
                        <div style="font-size:12px;color:{_TEXT_MUTED};margin-top:2px;">
                          {escape(doctor_subtitle)}
                        </div>
                      </td>
                    </tr>
                    <tr>
                      <td style="padding:14px 16px;background-color:#FFFFFF;">
                        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="font-family:{_FONT_STACK};">
                          <tr>
                            <td width="50%" valign="top" style="padding-bottom:12px;padding-right:8px;">
                              <div style="font-size:11px;color:{_TEXT_LIGHT};margin-bottom:2px;">Date</div>
                              <div style="font-size:13px;font-weight:700;color:{_BRAND_DARK};">{escape(appointment_date)}</div>
                            </td>
                            <td width="50%" valign="top" style="padding-bottom:12px;padding-left:8px;">
                              <div style="font-size:11px;color:{_TEXT_LIGHT};margin-bottom:2px;">Time</div>
                              <div style="font-size:13px;font-weight:700;color:{_BRAND_DARK};">{escape(appointment_time)}</div>
                            </td>
                          </tr>
                          <tr>
                            <td width="50%" valign="top" style="padding-right:8px;">
                              <div style="font-size:11px;color:{_TEXT_LIGHT};margin-bottom:2px;">Visit Type</div>
                              <div style="font-size:13px;font-weight:700;color:{_BRAND_DARK};">{escape(visit_type)}</div>
                            </td>
                            <td width="50%" valign="top" style="padding-left:8px;">
                              <div style="font-size:11px;color:{_TEXT_LIGHT};margin-bottom:2px;">Booking ID</div>
                              <div style="font-size:13px;font-weight:800;color:{_BRAND_TEAL};">{escape(booking_id)}</div>
                            </td>
                          </tr>
                        </table>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td align="left" style="padding-bottom:18px;">
                  {_render_button(label="View Appointment", url=view_url, primary=True)}
                  &nbsp;&nbsp;
                  {_render_button(label="Reschedule", url=reschedule_url, primary=False)}
                </td>
              </tr>
              <tr>
                <td style="font-family:{_FONT_STACK};font-size:12px;line-height:1.5;color:{_TEXT_LIGHT};">
                  Need to cancel or update your visit? You can manage your appointment anytime inside the Healora app up to 4 hours before your scheduled slot.
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader=f"Confirmed: {doctor_name} on {appointment_date} at {appointment_time}.",
        page_title="Appointment Confirmed",
        header_pill="CONFIRMED",
        body_rows_html=body_rows,
        footer_note="This is an automated appointment email from Healora. Please do not reply to this message.",
    )
    return subject, text_body, html_body


def render_appointment_reminder_email(
    *,
    to_email: str,
    full_name: str,
    doctor_name: str,
    clinic_name: str,
    appointment_time: str,
    details_url: str = "healora://appointments",
) -> tuple[str, str, str]:
    """Template 5: Email — Appointment Reminder."""
    _ = to_email
    first_name = escape(full_name.strip().split(" ", 1)[0] or "there")
    subject = f"Reminder: Your visit is tomorrow at {appointment_time}"
    text_body = (
        f"Hi {full_name.strip().split(' ', 1)[0] or 'there'},\n\n"
        f"Your visit is tomorrow at {appointment_time} with {doctor_name} at {clinic_name}.\n\n"
        "Quick pre-visit checklist:\n"
        "- Bring a valid photo ID and your digital check-in pass.\n"
        "- Keep recent lab reports or medication list handy.\n"
        "- Arrive 10 minutes early for a calm check-in.\n"
    )

    checklist_items = (
        "Bring a valid photo ID and your digital check-in pass.",
        "Keep recent lab reports or medication list handy.",
        "Arrive 10 minutes early for a calm check-in.",
    )
    checklist_rows = "".join(
        f"""
                      <tr>
                        <td valign="top" width="18" style="padding:3px 8px 3px 0;font-family:{_FONT_STACK};font-size:13px;font-weight:700;color:{_BRAND_TEAL};">&#10003;</td>
                        <td valign="top" style="padding:3px 0;font-family:{_FONT_STACK};font-size:13px;line-height:1.45;color:#1E293B;">{escape(item)}</td>
                      </tr>"""
        for item in checklist_items
    )

    body_rows = f"""
              <tr>
                <td style="padding-bottom:8px;font-family:{_FONT_STACK};font-size:22px;font-weight:800;letter-spacing:-0.3px;color:{_BRAND_DARK};line-height:1.25;">
                  Your visit is tomorrow at {escape(appointment_time)}
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;font-family:{_FONT_STACK};font-size:14px;line-height:1.55;color:{_TEXT_MUTED};">
                  Hi {first_name}, this is a gentle reminder about your upcoming consultation with <strong style="color:{_BRAND_DARK};">{escape(doctor_name)}</strong> at {escape(clinic_name)}.
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F0FDFA;border:1px solid #CCFBF1;border-radius:12px;">
                    <tr>
                      <td style="padding:15px 16px;">
                        <div style="font-family:{_FONT_STACK};font-size:10.5px;font-weight:700;letter-spacing:0.8px;text-transform:uppercase;color:{_BRAND_TEAL};margin-bottom:8px;">
                          QUICK PRE-VISIT CHECKLIST
                        </div>
                        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0">
                          {checklist_rows}
                        </table>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td align="left" style="padding-bottom:16px;">
                  {_render_button(label="View Visit Details", url=details_url, primary=True)}
                </td>
              </tr>
              <tr>
                <td style="font-family:{_FONT_STACK};font-size:12px;line-height:1.5;color:{_TEXT_LIGHT};">
                  Running late or need to reschedule? Open your appointment in the Healora app to update your time.
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader=f"Reminder: Your visit with {doctor_name} is tomorrow at {appointment_time}.",
        page_title=f"Your visit is tomorrow at {appointment_time}",
        header_pill="24H REMINDER",
        body_rows_html=body_rows,
        footer_note="This is an automated reminder email from Healora. Please do not reply to this message.",
        footer_links=(
            ("Notification Settings", "healora://home"),
            ("Privacy Policy", "https://mediconnect-e922.onrender.com/docs"),
            ("Help Center", "healora://home"),
        ),
    )
    return subject, text_body, html_body


def render_password_changed_email(
    *,
    to_email: str,
    full_name: str,
    changed_at: str | None = None,
    device_info: str = "Healora App (Verified Session)",
    security_url: str = "healora://login",
) -> tuple[str, str, str]:
    """Template 6: Email — Password Changed."""
    first_name = escape(full_name.strip().split(" ", 1)[0] or "there")
    safe_email = escape(to_email)
    timestamp_display = changed_at or datetime.now(timezone.utc).strftime("%b %d, %Y · %I:%M %p UTC")

    subject = "Your Healora password was changed"
    text_body = (
        f"Hi {full_name.strip().split(' ', 1)[0] or 'there'},\n\n"
        f"This is a confirmation that the password for your Healora account ({to_email}) was updated.\n"
        f"Date & Time: {timestamp_display}\n"
        f"Device: {device_info}\n\n"
        "Didn't make this change? Reset your password immediately and review your active sessions."
    )

    body_rows = f"""
              {_render_soft_icon_square("&#10003;", bg="#DCFCE7", border="#BBF7D0", fg="#15803D")}
              <tr>
                <td style="padding-bottom:10px;font-family:{_FONT_STACK};font-size:22px;font-weight:800;letter-spacing:-0.3px;color:{_BRAND_DARK};line-height:1.25;">
                  Your password was changed
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;font-family:{_FONT_STACK};font-size:14px;line-height:1.6;color:{_TEXT_MUTED};">
                  Hi {first_name}, this is a confirmation that the password for your <strong style="color:{_BRAND_DARK};">healora.</strong> account (<strong style="color:{_BRAND_DARK};">{safe_email}</strong>) was updated.
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:16px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F8FAFC;border:1px solid #E2E8F0;border-radius:12px;">
                    <tr>
                      <td style="padding:14px 16px;">
                        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="font-family:{_FONT_STACK};">
                          <tr>
                            <td align="left" style="padding-bottom:8px;font-size:12px;color:{_TEXT_LIGHT};">Date &amp; Time</td>
                            <td align="right" style="padding-bottom:8px;font-size:12.5px;font-weight:700;color:{_BRAND_DARK};">{escape(timestamp_display)}</td>
                          </tr>
                          <tr>
                            <td align="left" style="font-size:12px;color:{_TEXT_LIGHT};">Device</td>
                            <td align="right" style="font-size:12.5px;font-weight:700;color:{_BRAND_DARK};">{escape(device_info)}</td>
                          </tr>
                        </table>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td style="padding-bottom:18px;">
                  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#FEF2F2;border:1px solid #FECACA;border-left:4px solid #EF4444;border-radius:10px;">
                    <tr>
                      <td style="padding:13px 16px;font-family:{_FONT_STACK};">
                        <div style="font-size:12.5px;font-weight:700;color:#991B1B;margin-bottom:3px;">
                          Didn&rsquo;t make this change?
                        </div>
                        <div style="font-size:12.5px;line-height:1.45;color:#7F1D1D;">
                          If you did not update your password, reset it immediately and review your active sessions to protect your health data.
                        </div>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td align="left">
                  {_render_button(label="Review Account Security", url=security_url, primary=True)}
                </td>
              </tr>"""

    html_body = _render_figma_email_frame(
        preheader="Confirmation: your Healora account password was updated.",
        page_title="Your password was changed",
        header_pill="SECURITY ALERT",
        body_rows_html=body_rows,
        footer_note="This is an automated security email from Healora. Please do not reply to this message.",
    )
    return subject, text_body, html_body
