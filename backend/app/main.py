"""Point d'entrée de l'API FastAPI (base /api/v1)."""

import logging
import time

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware

from . import errors
from .config import get_settings
from .routers import admin, auth, contribute, me, public

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
log = logging.getLogger("gsf.api")


def create_app() -> FastAPI:
    s = get_settings()
    if s.sentry_dsn:  # pragma: no cover
        try:
            import sentry_sdk  # type: ignore

            sentry_sdk.init(dsn=s.sentry_dsn, send_default_pii=False, environment=s.env)
        except ImportError:
            log.warning("sentry_sdk non installé")
    app = FastAPI(
        title="Gao senni firiji — API de collecte",
        version="1.0.0",
        description="Collecte bénévole de données sonray (songhay de Gao) ↔ français. Erreurs au format RFC 9457.",
        openapi_url="/api/v1/openapi.json",
        docs_url="/api/v1/docs",
        redoc_url=None,
    )
    app.add_middleware(GZipMiddleware, minimum_size=500)  # NF-02 : < 50 Ko par lot
    origins = [o.strip() for o in s.cors_origins.split(",")] if s.cors_origins else []
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_methods=["*"],
        allow_headers=["*"],
        expose_headers=["Content-Disposition"],
    )
    errors.install(app)

    @app.middleware("http")
    async def security_headers(request: Request, call_next):
        start = time.perf_counter()
        response = await call_next(request)
        if s.is_prod:
            response.headers["Strict-Transport-Security"] = "max-age=63072000; includeSubDomains"  # SEC-01
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Response-Time-ms"] = f"{(time.perf_counter() - start) * 1000:.1f}"
        return response

    for r in (public.router, auth.router, auth.backoffice_router, me.router, contribute.router, admin.router):
        app.include_router(r, prefix="/api/v1")
    return app


app = create_app()
