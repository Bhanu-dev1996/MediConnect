from contextlib import asynccontextmanager
from datetime import datetime, timezone

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, JSONResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.deps import record_audit
from app.core.email_service import EmailDeliveryError, send_welcome_email
from app.core.reset_page import render_reset_password_html, render_verify_email_html
from app.db.database import Base, get_db, get_engine, get_session_factory
from app.db.models import Profile
from app.db.schema_compat import ensure_phase3_column_compat
from app.db.seed import seed_demo_data
from app.routers import (
    appointments,
    articles,
    auth,
    care_hub,
    consultations,
    dashboard,
    discovery,
    health,
    medications,
    notifications,
    phase3_profile,
    records,
    search,
    support,
)


@asynccontextmanager
async def lifespan(_: FastAPI):
    engine = get_engine()
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    await ensure_phase3_column_compat(engine)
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
        allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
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
        db: AsyncSession = Depends(get_db),
    ) -> HTMLResponse:
        clean_email = email.strip().lower()
        clean_token = token.strip()
        if not clean_email or not clean_token:
            link_status = "invalid"
        else:
            user = await db.scalar(
                select(Profile).where(Profile.email == clean_email)
            )
            stored = user.recovery_token if user else None
            if not stored:
                link_status = "invalid"
            elif "." in stored:
                token_part, _, exp_part = stored.rpartition(".")
                try:
                    exp_ts = int(exp_part)
                except ValueError:
                    exp_ts = 0
                if token_part != clean_token:
                    link_status = "invalid"
                elif int(datetime.now(timezone.utc).timestamp()) > exp_ts:
                    link_status = "expired"
                else:
                    link_status = "valid"
            else:
                link_status = "valid" if stored == clean_token else "invalid"

        return HTMLResponse(
            content=render_reset_password_html(
                email=email,
                token=token,
                api_prefix=settings.api_v1_prefix,
                link_status=link_status,
            )
        )

    @app.get("/verify-email", response_class=HTMLResponse, tags=["System"])
    async def verify_email_page(
        email: str = Query(default=""),
        code: str = Query(default=""),
        db: AsyncSession = Depends(get_db),
    ) -> HTMLResponse:
        clean_email = email.strip().lower()
        clean_code = code.strip()
        is_valid = False
        if clean_email and clean_code:
            user = await db.scalar(
                select(Profile).where(Profile.email == clean_email)
            )
            if user is not None:
                if user.is_email_verified:
                    is_valid = True
                elif user.verification_otp and user.verification_otp == clean_code:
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
                    is_valid = True
                    try:
                        await send_welcome_email(
                            to_email=user.email,
                            full_name=user.full_name,
                        )
                    except EmailDeliveryError:
                        pass

        return HTMLResponse(
            content=render_verify_email_html(
                email=email,
                is_valid=is_valid,
            )
        )

    prefix = settings.api_v1_prefix
    app.include_router(auth.router, prefix=prefix)
    app.include_router(dashboard.router, prefix=prefix)
    app.include_router(search.router, prefix=prefix)
    app.include_router(discovery.router, prefix=prefix)
    app.include_router(notifications.router, prefix=prefix)
    app.include_router(health.router, prefix=prefix)
    app.include_router(articles.router, prefix=prefix)
    app.include_router(appointments.router, prefix=prefix)
    app.include_router(medications.router, prefix=prefix)
    app.include_router(records.router, prefix=prefix)
    app.include_router(consultations.router, prefix=prefix)
    app.include_router(care_hub.router, prefix=prefix)
    app.include_router(phase3_profile.router, prefix=prefix)
    app.include_router(support.router, prefix=prefix)

    return app


app = create_app()
