from contextlib import asynccontextmanager
from html import escape
import json

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, JSONResponse

from app.core.config import get_settings
from app.db.database import Base, get_engine, get_session_factory
from app.db.seed import seed_demo_data
from app.routers import articles, auth, dashboard, discovery, health, notifications, search


@asynccontextmanager
async def lifespan(_: FastAPI):
    engine = get_engine()
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    async with get_session_factory()() as session:
        await seed_demo_data(session)
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title=settings.app_name,
        version="2.0.0",
        description="Healora (MediConnect) Phase 1 & Phase 2 REST API",
        lifespan=lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.exception_handler(HTTPException)
    async def http_exception_handler(_: Request, exc: HTTPException) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={
                "error": {
                    "code": f"http_{exc.status_code}",
                    "message": str(exc.detail),
                }
            },
        )

    @app.exception_handler(RequestValidationError)
    async def validation_exception_handler(
        _: Request, exc: RequestValidationError
    ) -> JSONResponse:
        first_err = exc.errors()[0] if exc.errors() else {}
        return JSONResponse(
            status_code=422,
            content={
                "error": {
                    "code": "validation_error",
                    "message": first_err.get("msg", "Invalid request payload"),
                }
            },
        )

    @app.get("/health", tags=["System"])
    async def healthcheck() -> dict[str, str]:
        return {"status": "ok", "service": "healora-api"}

    @app.get("/reset-password", response_class=HTMLResponse, tags=["System"])
    async def reset_password_page(
        email: str = Query(default=""),
        token: str = Query(default=""),
    ) -> HTMLResponse:
        clean_email = email.strip()
        clean_token = token.strip()
        has_params = bool(clean_email and clean_token)
        safe_email_html = escape(clean_email)
        email_js = json.dumps(clean_email)
        token_js = json.dumps(clean_token)
        prefix_js = json.dumps(settings.api_v1_prefix)

        body_html = (
            f"""
            <p class="sub">Choose a new password for <strong>{safe_email_html}</strong>.</p>
            <div id="err" class="msg err" style="display:none;"></div>
            <div id="ok" class="msg ok" style="display:none;"></div>
            <form id="resetForm">
              <label for="pw">New password</label>
              <input id="pw" type="password" minlength="8" maxlength="72" placeholder="At least 8 characters" required />
              <label for="cpw">Confirm new password</label>
              <input id="cpw" type="password" minlength="8" maxlength="72" placeholder="Re-enter your password" required />
              <button id="submitBtn" type="submit">Update Password</button>
            </form>
            <a id="openApp" class="app-link" href="healora://login" style="display:none;">Open Healora App</a>
            <script>
              const form = document.getElementById('resetForm');
              const errBox = document.getElementById('err');
              const okBox = document.getElementById('ok');
              const openApp = document.getElementById('openApp');
              const btn = document.getElementById('submitBtn');
              form.addEventListener('submit', async (e) => {{
                e.preventDefault();
                errBox.style.display = 'none';
                const pw = document.getElementById('pw').value;
                const cpw = document.getElementById('cpw').value;
                if (pw.length < 8) {{
                  errBox.textContent = 'Password must be at least 8 characters.';
                  errBox.style.display = 'block';
                  return;
                }}
                if (pw !== cpw) {{
                  errBox.textContent = 'Passwords do not match.';
                  errBox.style.display = 'block';
                  return;
                }}
                btn.disabled = true;
                btn.textContent = 'Updating password...';
                try {{
                  const res = await fetch({prefix_js} + '/auth/reset-password', {{
                    method: 'POST',
                    headers: {{ 'Content-Type': 'application/json' }},
                    body: JSON.stringify({{
                      email: {email_js},
                      recovery_token: {token_js},
                      new_password: pw
                    }})
                  }});
                  const data = await res.json().catch(() => ({{}}));
                  if (!res.ok) {{
                    const msg = (data.error && data.error.message) || data.detail || 'Reset link is invalid or expired.';
                    throw new Error(msg);
                  }}
                  form.style.display = 'none';
                  okBox.textContent = 'Password updated! Return to the Healora app and log in with your new password.';
                  okBox.style.display = 'block';
                  openApp.style.display = 'block';
                }} catch (err) {{
                  errBox.textContent = err.message || 'Unable to reset password.';
                  errBox.style.display = 'block';
                  btn.disabled = false;
                  btn.textContent = 'Update Password';
                }}
              }});
            </script>
            """
            if has_params
            else """
            <div class="msg err">Invalid or incomplete password reset link. Please request a new reset email from the Healora app.</div>
            """
        )

        html = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Reset Password - Healora</title>
  <style>
    * {{ box-sizing: border-box; }}
    body {{ margin:0; padding:24px; min-height:100vh; display:flex; align-items:center; justify-content:center; background:#f4f7f8; font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif; color:#0f172a; }}
    .card {{ width:100%; max-width:420px; background:#fff; border:1px solid #e2e8f0; border-radius:20px; padding:28px; box-shadow:0 12px 30px rgba(15,23,42,.06); }}
    .brand {{ font-size:12px; font-weight:700; letter-spacing:1.2px; text-transform:uppercase; color:#0f8b8d; margin-bottom:8px; }}
    h1 {{ font-size:22px; margin:0 0 8px; }}
    .sub {{ font-size:14px; color:#475569; margin:0 0 20px; line-height:1.45; word-break:break-word; }}
    label {{ display:block; font-size:13px; font-weight:600; margin:12px 0 6px; }}
    input {{ width:100%; padding:12px 14px; border:1px solid #cbd5e1; border-radius:12px; font-size:15px; outline:none; }}
    input:focus {{ border-color:#0f8b8d; box-shadow:0 0 0 3px rgba(15,139,141,.14); }}
    button, .app-link {{ display:block; width:100%; margin-top:18px; padding:13px; border:none; border-radius:12px; background:#0f8b8d; color:#fff; font-size:15px; font-weight:600; text-align:center; text-decoration:none; cursor:pointer; }}
    button:disabled {{ opacity:.65; cursor:default; }}
    .msg {{ padding:12px 14px; border-radius:12px; font-size:13.5px; line-height:1.45; margin-bottom:14px; }}
    .err {{ background:#fef2f2; color:#991b1b; border:1px solid #fecaca; }}
    .ok {{ background:#ecfdf5; color:#065f46; border:1px solid #a7f3d0; }}
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">Healora</div>
    <h1>Reset Password</h1>
    {body_html}
  </div>
</body>
</html>"""
        return HTMLResponse(content=html)

    prefix = settings.api_v1_prefix
    app.include_router(auth.router, prefix=prefix)
    app.include_router(dashboard.router, prefix=prefix)
    app.include_router(search.router, prefix=prefix)
    app.include_router(discovery.router, prefix=prefix)
    app.include_router(notifications.router, prefix=prefix)
    app.include_router(health.router, prefix=prefix)
    app.include_router(articles.router, prefix=prefix)

    return app


app = create_app()
