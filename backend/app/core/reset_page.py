from html import escape
import json


def render_reset_password_html(
    *,
    email: str,
    token: str,
    api_prefix: str,
    link_status: str,  # "valid", "expired", or "invalid"
) -> str:
    """Render the hosted Reset Password web page matching the Healora Figma design."""
    clean_email = email.strip()
    clean_token = token.strip()
    email_js = json.dumps(clean_email)
    token_js = json.dumps(clean_token)
    prefix_js = json.dumps(api_prefix)
    safe_email = escape(clean_email)

    header_bar = """
      <div class="topbar" id="topBar">
        <a class="back-btn" href="healora://login" aria-label="Open Healora App">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 12H5"/><path d="m12 19-7-7 7-7"/></svg>
        </a>
        <div class="brand-wrap">
          <div class="brand-badge">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/><path d="M3.22 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.27"/></svg>
          </div>
          <span class="brand-name">healora</span>
        </div>
      </div>
    """

    if link_status in ("expired", "invalid"):
        is_expired = link_status == "expired"
        badge_color = "#D97706" if is_expired else "#DC2626"
        eyebrow = "SESSION EXPIRED" if is_expired else "INVALID LINK"
        heading = "Reset link expired" if is_expired else "Invalid reset link"
        subtitle = (
            "This password reset link has expired. Open the Healora app to request a new link."
            if is_expired
            else "This password reset link is invalid or has already been used. Open Healora to request a fresh link."
        )
        notice_title = "Security notice" if is_expired else "Single-use links"
        notice_body = (
            "For your protection, password reset links expire after 30 minutes."
            if is_expired
            else "Each password reset link can only be used once. Request a fresh link if needed."
        )
        content_html = f"""
          {header_bar}
          <div class="hero">
            <div class="hero-circle hero-circle-muted"></div>
            <div class="hero-card">
              <svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#64748B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="M12 8v4"/><path d="M12 16h.01"/></svg>
            </div>
            <div class="hero-mini" style="color:{badge_color};">
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M12 6v6l4 2"/></svg>
            </div>
          </div>
          <div class="center-text">
            <div class="eyebrow" style="color:{badge_color};">{eyebrow}</div>
            <h1 class="h1">{heading}</h1>
            <p class="sub">{subtitle}</p>
          </div>
          <a class="cta" href="healora://forgot-password">
            Request New Reset Link
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
          </a>
          <a class="cta-outline" href="healora://login">Back to Login</a>
          <div class="info-card info-card-muted">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="#64748B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="m9 12 2 2 4-4"/></svg>
            <div>
              <div class="info-title">{notice_title}</div>
              <div class="info-body">{notice_body}</div>
            </div>
          </div>
          <div class="footer-label">Account &amp; Security Settings</div>
        """
    else:
        content_html = f"""
          {header_bar}
          <div id="formScreen">
            <div class="hero">
              <div class="hero-circle"></div>
              <div class="hero-card">
                <svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#0F8B8D" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/><circle cx="12" cy="16" r="1"/></svg>
              </div>
              <div class="hero-mini" id="heroMini">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m15.5 7.5 2.3 2.3a1 1 0 0 0 1.4 0l2.1-2.1a1 1 0 0 0 0-1.4L19 4"/><path d="m21 2-9.6 9.6"/><circle cx="7.5" cy="15.5" r="5.5"/></svg>
              </div>
            </div>

            <div class="eyebrow">SECURE YOUR ACCOUNT</div>
            <h1 class="h1">Create a <span>new password</span></h1>
            <p class="sub">Choose a strong password for <strong>{safe_email}</strong> to keep your Healora account safe and secure.</p>

            <form id="resetForm" novalidate>
              <label class="field-label" for="pw">New password</label>
              <div class="input-wrap" id="pwWrap">
                <span class="input-icon">
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>
                </span>
                <input id="pw" type="password" minlength="8" maxlength="72" placeholder="Enter your new password" autocomplete="new-password" />
                <button type="button" class="eye-btn" data-target="pw" aria-label="Show password">
                  <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"/><circle cx="12" cy="12" r="3"/></svg>
                </button>
              </div>
              <div class="field-err" id="pwErr" style="display:none;"></div>

              <div id="emptyHint" class="helper-hint">
                Must be at least 8 characters with uppercase, lowercase, number and symbol.
              </div>

              <div id="strengthBox" class="strength-box" style="display:none;">
                <div class="strength-bars">
                  <div class="sbar" id="sb1"></div>
                  <div class="sbar" id="sb2"></div>
                  <div class="sbar" id="sb3"></div>
                  <span class="slabel" id="slabel">Weak password</span>
                </div>
                <div class="rules-grid">
                  <div class="rule" id="r-len"><span class="dot"></span> At least 8 characters</div>
                  <div class="rule" id="r-up"><span class="dot"></span> Uppercase letter (A-Z)</div>
                  <div class="rule" id="r-low"><span class="dot"></span> Lowercase letter (a-z)</div>
                  <div class="rule" id="r-num"><span class="dot"></span> Number (0-9)</div>
                  <div class="rule" id="r-sym"><span class="dot"></span> Special character (!@#$)</div>
                </div>
              </div>

              <label class="field-label" for="cpw">Confirm new password</label>
              <div class="input-wrap" id="cpwWrap">
                <span class="input-icon">
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>
                </span>
                <input id="cpw" type="password" minlength="8" maxlength="72" placeholder="Re-enter your new password" autocomplete="new-password" />
                <button type="button" class="eye-btn" data-target="cpw" aria-label="Show confirm password">
                  <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"/><circle cx="12" cy="12" r="3"/></svg>
                </button>
              </div>
              <div class="field-err" id="cpwErr" style="display:none;"></div>

              <div class="match-status match-ok" id="matchOk" style="display:none;">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 10 10A10 10 0 0 0 12 2Zm-1 14.41-4.2-4.2 1.4-1.42L11 13.59l5.8-5.8 1.4 1.42Z"/></svg>
                Passwords match
              </div>
              <div class="match-status match-bad" id="matchBad" style="display:none;">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><circle cx="12" cy="12" r="10"/><path d="M12 8v4"/><path d="M12 16h.01"/></svg>
                Passwords do not match
              </div>

              <div id="serverErr" class="err-banner" style="display:none;">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg>
                <span id="serverErrText"></span>
              </div>

              <button id="submitBtn" class="cta" type="submit">
                <span id="submitLabel">Reset Password</span>
                <svg id="submitArrow" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
              </button>
            </form>

            <div id="protectCard" class="info-card">
              <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#0F8B8D" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="m9 12 2 2 4-4"/></svg>
              <div>
                <div class="info-title">Keep your account protected</div>
                <div class="info-body">Choose a unique password you haven't used before. You'll use it next time you log in to Healora.</div>
              </div>
            </div>
            <div class="footer-label">Account &amp; Security Settings</div>
          </div>

          <div id="successScreen" style="display:none;">
            <div class="brand-center">
              <div class="brand-wrap">
                <div class="brand-badge">
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/><path d="M3.22 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.27"/></svg>
                </div>
                <span class="brand-name">healora</span>
              </div>
            </div>

            <div class="success-hero">
              <div class="success-outer"></div>
              <div class="success-inner"></div>
              <div class="success-shield">
                <svg width="74" height="74" viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 4 5v6.09c0 5.05 3.41 9.76 8 10.91 4.59-1.15 8-5.86 8-10.91V5l-8-3Z"/></svg>
                <svg class="shield-check" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>
              </div>
              <div class="success-check-badge">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>
              </div>
              <div class="success-lock-badge">
                <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/><circle cx="12" cy="16" r="1"/></svg>
              </div>
              <span class="dot-tl"></span>
              <span class="dot-bl"></span>
            </div>

            <div class="center-text">
              <div class="eyebrow">ALL SET!</div>
              <h1 class="h1">Password reset<br /><span>successful!</span></h1>
              <p class="sub">Your password has been successfully updated. You can now log in to your Healora account using your new password.</p>
            </div>

            <div class="info-card" style="margin-top:20px;">
              <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="#0F8B8D" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="m9 12 2 2 4-4"/></svg>
              <div>
                <div class="info-title">Password updated</div>
                <div class="info-body">Your new password is ready to use. Keep it private to help protect your account.</div>
              </div>
            </div>

            <a class="cta" href="healora://login" style="margin-top:24px;">
              Back to Login
              <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
            </a>
            <div class="footer-label">Log in with your new password to continue your health journey.</div>
          </div>

          <script>
            const pw = document.getElementById('pw');
            const cpw = document.getElementById('cpw');
            const pwWrap = document.getElementById('pwWrap');
            const cpwWrap = document.getElementById('cpwWrap');
            const pwErr = document.getElementById('pwErr');
            const cpwErr = document.getElementById('cpwErr');
            const emptyHint = document.getElementById('emptyHint');
            const protectCard = document.getElementById('protectCard');
            const strengthBox = document.getElementById('strengthBox');
            const matchOk = document.getElementById('matchOk');
            const matchBad = document.getElementById('matchBad');
            const serverErr = document.getElementById('serverErr');
            const serverErrText = document.getElementById('serverErrText');
            const submitBtn = document.getElementById('submitBtn');
            const submitLabel = document.getElementById('submitLabel');
            const form = document.getElementById('resetForm');
            const formScreen = document.getElementById('formScreen');
            const successScreen = document.getElementById('successScreen');

            document.querySelectorAll('.eye-btn').forEach((btn) => {{
              btn.addEventListener('click', () => {{
                const target = document.getElementById(btn.dataset.target);
                target.type = target.type === 'password' ? 'text' : 'password';
              }});
            }});

            function updateUI() {{
              const val = pw.value;
              const cval = cpw.value;
              serverErr.style.display = 'none';
              pwErr.style.display = 'none';
              cpwErr.style.display = 'none';
              pwWrap.classList.remove('err');
              cpwWrap.classList.remove('err');

              if (!val) {{
                emptyHint.style.display = 'block';
                protectCard.style.display = 'flex';
                strengthBox.style.display = 'none';
              }} else {{
                emptyHint.style.display = 'none';
                protectCard.style.display = 'none';
                strengthBox.style.display = 'block';
                const checks = {{
                  len: val.length >= 8,
                  up: /[A-Z]/.test(val),
                  low: /[a-z]/.test(val),
                  num: /[0-9]/.test(val),
                  sym: /[^A-Za-z0-9]/.test(val),
                }};
                const score = Object.values(checks).filter(Boolean).length;
                Object.entries(checks).forEach(([k, ok]) => {{
                  document.getElementById('r-' + k).classList.toggle('met', ok);
                }});
                const color = score >= 5 ? '#0F8B8D' : score >= 3 ? '#D97706' : '#DC2626';
                const label = score >= 5 ? 'Strong password' : score >= 3 ? 'Medium password' : 'Weak password';
                document.getElementById('sb1').style.background = score >= 1 ? color : '#E2E8F0';
                document.getElementById('sb2').style.background = score >= 3 ? color : '#E2E8F0';
                document.getElementById('sb3').style.background = score >= 5 ? color : '#E2E8F0';
                const sl = document.getElementById('slabel');
                sl.textContent = label;
                sl.style.color = color;
              }}

              const lenOk = val.length >= 8 && val.length <= 72;
              if (cval.length > 0 && cval === val && lenOk) {{
                matchOk.style.display = 'flex';
                matchBad.style.display = 'none';
              }} else if (cval.length > 0 && cval !== val) {{
                matchOk.style.display = 'none';
                matchBad.style.display = 'flex';
              }} else {{
                matchOk.style.display = 'none';
                matchBad.style.display = 'none';
              }}
            }}

            pw.addEventListener('input', updateUI);
            cpw.addEventListener('input', updateUI);

            form.addEventListener('submit', async (e) => {{
              e.preventDefault();
              let valid = true;
              if (pw.value.length < 8 || pw.value.length > 72) {{
                pwErr.textContent = 'Password must be between 8 and 72 characters.';
                pwErr.style.display = 'block';
                pwWrap.classList.add('err');
                valid = false;
              }}
              if (!cpw.value) {{
                cpwErr.textContent = 'Please confirm your new password.';
                cpwErr.style.display = 'block';
                cpwWrap.classList.add('err');
                valid = false;
              }} else if (cpw.value !== pw.value) {{
                cpwErr.textContent = 'Passwords do not match.';
                cpwErr.style.display = 'block';
                cpwWrap.classList.add('err');
                valid = false;
              }}
              if (!valid) return;

              submitBtn.disabled = true;
              submitLabel.textContent = 'Resetting password...';
              serverErr.style.display = 'none';
              try {{
                const res = await fetch({prefix_js} + '/auth/reset-password', {{
                  method: 'POST',
                  headers: {{ 'Content-Type': 'application/json' }},
                  body: JSON.stringify({{
                    email: {email_js},
                    recovery_token: {token_js},
                    new_password: pw.value,
                  }}),
                }});
                const data = await res.json().catch(() => ({{}}));
                if (!res.ok) {{
                  const msg = (data.error && data.error.message) || data.detail || 'Reset link is invalid or expired.';
                  throw new Error(msg);
                }}
                formScreen.style.display = 'none';
                const tb = document.getElementById('topBar');
                if (tb) tb.style.display = 'none';
                successScreen.style.display = 'block';
              }} catch (err) {{
                serverErrText.textContent = err.message || 'Unable to reset your password. Please try again.';
                serverErr.style.display = 'flex';
                submitBtn.disabled = false;
                submitLabel.textContent = 'Try Again';
              }}
            }});
          </script>
        """

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Reset Password - Healora</title>
  <style>
    :root {{
      --bg: #FFFFFF;
      --surface: #F8FAFC;
      --border: #E2E8F0;
      --text: #0F172A;
      --sub: #64748B;
      --primary: #0F8B8D;
      --primary-tint: #D6F7EE;
      --info-bg: #E6F7F6;
      --err: #DC2626;
      --err-bg: #FEF2F2;
    }}
    @media (prefers-color-scheme: dark) {{
      :root {{
        --bg: #0B141A;
        --surface: #132029;
        --border: #1F323D;
        --text: #F8FAFC;
        --sub: #94A3B8;
        --primary: #2DD4BF;
        --primary-tint: rgba(15,139,141,.22);
        --info-bg: #0E3E3A;
        --err: #F87171;
        --err-bg: #3E1818;
      }}
    }}
    * {{ box-sizing: border-box; }}
    body {{ margin:0; padding:16px 24px 36px; min-height:100vh; background:var(--bg); font-family:'Inter',-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif; color:var(--text); display:flex; justify-content:center; }}
    .shell {{ width:100%; max-width:440px; }}
    .topbar {{ display:flex; align-items:center; justify-content:space-between; padding:8px 0 22px; }}
    .back-btn {{ width:40px; height:40px; border-radius:12px; background:var(--surface); border:1px solid var(--border); display:flex; align-items:center; justify-content:center; color:var(--text); text-decoration:none; }}
    .brand-wrap {{ display:flex; align-items:center; gap:8px; }}
    .brand-badge {{ width:32px; height:32px; border-radius:10px; background:#0F8B8D; display:flex; align-items:center; justify-content:center; }}
    .brand-name {{ font-weight:700; font-size:18px; letter-spacing:-0.3px; }}
    .hero {{ width:124px; height:124px; margin:0 auto 22px; position:relative; display:flex; align-items:center; justify-content:center; }}
    .hero-circle {{ width:112px; height:112px; border-radius:50%; background:var(--primary-tint); position:absolute; }}
    .hero-circle-muted {{ background:var(--surface); border:1px solid var(--border); }}
    .hero-card {{ width:72px; height:72px; border-radius:20px; background:var(--surface); border:1px solid var(--border); box-shadow:0 8px 20px rgba(0,0,0,.06); display:flex; align-items:center; justify-content:center; position:relative; }}
    .hero-mini {{ position:absolute; top:10px; right:10px; width:28px; height:28px; border-radius:50%; background:var(--surface); border:1px solid var(--border); color:var(--primary); display:flex; align-items:center; justify-content:center; }}
    .eyebrow {{ font-size:12px; font-weight:700; letter-spacing:1.1px; color:var(--primary); margin-bottom:6px; }}
    .h1 {{ font-size:28px; font-weight:700; line-height:1.2; margin:0 0 8px; letter-spacing:-0.4px; }}
    .h1 span {{ color:var(--primary); }}
    .sub {{ font-size:14px; color:var(--sub); line-height:1.45; margin:0 0 22px; word-break:break-word; }}
    .center-text {{ text-align:center; }}
    .field-label {{ display:block; font-size:13.5px; font-weight:600; margin:14px 0 8px; }}
    .input-wrap {{ display:flex; align-items:center; gap:8px; padding:0 10px 0 14px; height:52px; border-radius:14px; background:var(--surface); border:1.2px solid var(--border); }}
    .input-wrap:focus-within {{ border-color:var(--primary); box-shadow:0 0 0 3px rgba(15,139,141,.14); }}
    .input-wrap.err {{ border-color:var(--err); }}
    .input-icon {{ color:var(--sub); display:flex; align-items:center; }}
    input {{ flex:1; border:none; background:transparent; color:var(--text); font-size:15px; outline:none; min-width:0; }}
    .eye-btn {{ border:none; background:transparent; color:var(--sub); padding:6px; cursor:pointer; display:flex; align-items:center; }}
    .field-err {{ color:var(--err); font-size:12px; font-weight:600; margin-top:6px; }}
    .helper-hint {{ font-size:12px; color:var(--sub); margin-top:6px; line-height:1.4; }}
    .strength-box {{ margin-top:10px; padding:12px; border-radius:12px; background:var(--surface); border:1px solid var(--border); }}
    .strength-bars {{ display:flex; align-items:center; gap:6px; margin-bottom:10px; }}
    .sbar {{ flex:1; height:5px; border-radius:99px; background:#E2E8F0; transition:background .15s; }}
    .slabel {{ font-size:12px; font-weight:700; margin-left:4px; white-space:nowrap; }}
    .rules-grid {{ display:grid; grid-template-columns:1fr; gap:5px; }}
    .rule {{ display:flex; align-items:center; gap:7px; font-size:12px; color:var(--sub); }}
    .rule .dot {{ width:8px; height:8px; border-radius:50%; background:var(--border); display:inline-block; }}
    .rule.met {{ color:var(--primary); font-weight:600; }}
    .rule.met .dot {{ background:var(--primary); }}
    .match-status {{ display:flex; align-items:center; gap:6px; font-size:12px; font-weight:600; margin-top:6px; }}
    .match-ok {{ color:var(--primary); }}
    .match-bad {{ color:var(--err); }}
    .err-banner {{ margin-top:14px; padding:12px; border-radius:12px; background:var(--err-bg); border:1px solid rgba(220,38,38,.45); color:var(--err); font-size:12.5px; display:flex; align-items:center; gap:8px; }}
    .cta {{ width:100%; height:52px; margin-top:20px; border:none; border-radius:14px; background:#0F8B8D; color:#FFFFFF; font-size:15.5px; font-weight:700; display:flex; align-items:center; justify-content:center; gap:8px; text-decoration:none; cursor:pointer; }}
    .cta:disabled {{ opacity:.65; cursor:default; }}
    .cta-outline {{ width:100%; height:48px; margin-top:10px; border-radius:14px; border:1px solid var(--border); background:transparent; color:var(--text); font-size:15px; font-weight:600; display:flex; align-items:center; justify-content:center; text-decoration:none; }}
    .info-card {{ margin-top:16px; padding:14px; border-radius:14px; background:var(--info-bg); border:1px solid rgba(15,139,141,.25); display:flex; align-items:flex-start; gap:10px; }}
    .info-card-muted {{ background:var(--surface); border-color:var(--border); }}
    .info-title {{ font-size:12.5px; font-weight:700; margin-bottom:3px; }}
    .info-body {{ font-size:12px; color:var(--sub); line-height:1.4; }}
    .footer-label {{ text-align:center; font-size:12px; color:var(--sub); margin-top:26px; }}
    .brand-center {{ display:flex; justify-content:center; padding:8px 0 30px; }}
    .success-hero {{ width:152px; height:152px; margin:0 auto 28px; position:relative; display:flex; align-items:center; justify-content:center; }}
    .success-outer {{ width:140px; height:140px; border-radius:50%; background:var(--primary-tint); opacity:.65; position:absolute; }}
    .success-inner {{ width:108px; height:108px; border-radius:50%; background:var(--primary-tint); position:absolute; }}
    .success-shield {{ position:relative; width:74px; height:74px; color:var(--primary); display:flex; align-items:center; justify-content:center; }}
    .shield-check {{ position:absolute; }}
    .success-check-badge {{ position:absolute; top:12px; right:14px; width:24px; height:24px; border-radius:50%; background:#16A34A; display:flex; align-items:center; justify-content:center; }}
    .success-lock-badge {{ position:absolute; bottom:14px; right:16px; width:26px; height:26px; border-radius:50%; background:var(--surface); border:1px solid var(--border); color:var(--primary); box-shadow:0 4px 10px rgba(0,0,0,.08); display:flex; align-items:center; justify-content:center; }}
    .dot-tl {{ position:absolute; top:18px; left:20px; width:7px; height:7px; border-radius:50%; background:var(--primary); opacity:.45; }}
    .dot-bl {{ position:absolute; bottom:22px; left:16px; width:6px; height:6px; border-radius:50%; background:#16A34A; opacity:.55; }}
  </style>
</head>
<body>
  <main class="shell">
    {content_html}
  </main>
</body>
</html>"""


def render_verify_email_html(*, email: str, is_valid: bool) -> str:
    """Render the hosted email verification confirmation page matching Healora UI."""
    safe_email = escape(email.strip())
    if is_valid:
        body = f"""
          <div class="brand-center">
            <div class="brand-wrap">
              <div class="brand-badge">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/><path d="M3.22 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.27"/></svg>
              </div>
              <span class="brand-name">healora</span>
            </div>
          </div>
          <div class="hero">
            <div class="hero-circle"></div>
            <div class="hero-card" style="color:#0F8B8D;">
              <svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="m9 12 2 2 4-4"/></svg>
            </div>
            <div class="success-check-badge" style="top:10px;right:12px;">
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>
            </div>
          </div>
          <div class="center-text">
            <div class="eyebrow">VERIFICATION COMPLETE</div>
            <h1 class="h1">Email verified!</h1>
            <p class="sub">Your email address has been successfully verified. Return to the Healora app and tap <strong>I've Verified My Email</strong> to continue.</p>
            <div class="email-pill">{safe_email}</div>
          </div>
          <a class="cta" href="healora://verify-email?email={safe_email}">
            Open Healora App
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
          </a>
          <div class="footer-label">Account &amp; Security Settings</div>
        """
    else:
        body = """
          <div class="brand-center">
            <div class="brand-wrap">
              <div class="brand-badge">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/><path d="M3.22 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.27"/></svg>
              </div>
              <span class="brand-name">healora</span>
            </div>
          </div>
          <div class="hero">
            <div class="hero-circle hero-circle-muted"></div>
            <div class="hero-card" style="color:#DC2626;">
              <svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/><line x1="2" x2="22" y1="2" y2="22"/></svg>
            </div>
          </div>
          <div class="center-text">
            <div class="eyebrow" style="color:#DC2626;">LINK EXPIRED</div>
            <h1 class="h1">Verification link expired</h1>
            <p class="sub">This verification link is invalid or has already been used. Request a fresh verification email in the Healora app.</p>
          </div>
          <a class="cta" href="healora://login">
            Open Healora App
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
          </a>
        """

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Verify Email - Healora</title>
  <style>
    :root {{
      --bg: #FFFFFF; --surface: #F8FAFC; --border: #E2E8F0;
      --text: #0F172A; --sub: #64748B; --primary: #0F8B8D;
      --primary-tint: #D6F7EE; --info-bg: #E6F7F6;
    }}
    @media (prefers-color-scheme: dark) {{
      :root {{
        --bg: #0B141A; --surface: #132029; --border: #1F323D;
        --text: #F8FAFC; --sub: #94A3B8; --primary: #2DD4BF;
        --primary-tint: rgba(15,139,141,.22); --info-bg: #0E3E3A;
      }}
    }}
    * {{ box-sizing: border-box; }}
    body {{ margin:0; padding:16px 24px 36px; min-height:100vh; background:var(--bg); font-family:'Inter',-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif; color:var(--text); display:flex; justify-content:center; }}
    .shell {{ width:100%; max-width:440px; }}
    .brand-center {{ display:flex; justify-content:center; padding:8px 0 30px; }}
    .brand-wrap {{ display:flex; align-items:center; gap:8px; }}
    .brand-badge {{ width:32px; height:32px; border-radius:10px; background:#0F8B8D; display:flex; align-items:center; justify-content:center; }}
    .brand-name {{ font-weight:700; font-size:18px; letter-spacing:-0.3px; }}
    .hero {{ width:124px; height:124px; margin:0 auto 22px; position:relative; display:flex; align-items:center; justify-content:center; }}
    .hero-circle {{ width:112px; height:112px; border-radius:50%; background:var(--primary-tint); position:absolute; }}
    .hero-circle-muted {{ background:var(--surface); border:1px solid var(--border); }}
    .hero-card {{ width:72px; height:72px; border-radius:20px; background:var(--surface); border:1px solid var(--border); box-shadow:0 8px 20px rgba(0,0,0,.06); display:flex; align-items:center; justify-content:center; position:relative; }}
    .success-check-badge {{ position:absolute; width:24px; height:24px; border-radius:50%; background:#16A34A; display:flex; align-items:center; justify-content:center; }}
    .center-text {{ text-align:center; }}
    .eyebrow {{ font-size:12px; font-weight:700; letter-spacing:1.1px; color:var(--primary); margin-bottom:6px; }}
    .h1 {{ font-size:28px; font-weight:700; line-height:1.2; margin:0 0 8px; letter-spacing:-0.4px; }}
    .sub {{ font-size:14px; color:var(--sub); line-height:1.45; margin:0 0 18px; }}
    .email-pill {{ display:inline-flex; align-items:center; justify-content:center; padding:10px 14px; border-radius:12px; background:var(--info-bg); color:var(--primary); font-weight:600; font-size:13px; margin:0 auto 22px; max-width:100%; word-break:break-all; }}
    .cta {{ width:100%; height:52px; margin-top:8px; border:none; border-radius:14px; background:#0F8B8D; color:#FFFFFF; font-size:15.5px; font-weight:700; display:flex; align-items:center; justify-content:center; gap:8px; text-decoration:none; }}
    .footer-label {{ text-align:center; font-size:12px; color:var(--sub); margin-top:26px; }}
  </style>
</head>
<body>
  <main class="shell">
    {body}
  </main>
</body>
</html>"""
