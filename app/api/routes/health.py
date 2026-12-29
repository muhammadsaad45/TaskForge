import logging

from fastapi import APIRouter, Depends, status
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import Settings, get_settings
from app.core.metrics import DB_UP
from app.database.session import get_db

logger = logging.getLogger("taskforge.health")

router = APIRouter(tags=["Health"])


@router.get("/health", summary="Liveness health check")
def health_check(settings: Settings = Depends(get_settings)) -> dict[str, str]:
    """Return basic service liveness and metadata."""
    return {
        "status": "ok",
        "service": settings.app_name,
        "version": settings.app_version,
        "environment": settings.app_env,
    }


@router.get("/health/db", summary="Database readiness check")
def database_health_check(db: Session = Depends(get_db)) -> JSONResponse:
    """Verify database connectivity by executing a lightweight SELECT 1 query."""
    try:
        db.execute(text("SELECT 1"))
        DB_UP.set(1)
        return JSONResponse(
            status_code=status.HTTP_200_OK,
            content={"status": "ok", "database": "connected"},
        )
    except SQLAlchemyError:
        DB_UP.set(0)
        logger.exception("Database readiness check failed")
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={"status": "degraded", "database": "unavailable"},
        )
