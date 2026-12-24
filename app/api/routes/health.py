from fastapi import APIRouter, Depends

from app.core.config import Settings, get_settings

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
