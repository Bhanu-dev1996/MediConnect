from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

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
