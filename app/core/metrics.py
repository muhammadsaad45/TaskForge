from fastapi import Request
from prometheus_client import Counter, Gauge, Histogram
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

HTTP_REQUESTS_TOTAL = Counter(
    "http_requests_total",
    "Total HTTP requests",
    ["method", "route", "status_code"],
)

HTTP_REQUEST_DURATION_SECONDS = Histogram(
    "http_request_duration_seconds",
    "HTTP request duration in seconds",
    ["method", "route"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0),
)

HTTP_REQUESTS_IN_PROGRESS = Gauge(
    "http_requests_in_progress",
    "HTTP requests currently in progress",
    ["method"],
)

DB_UP = Gauge(
    "taskforge_db_up",
    "Database availability (1 = connected, 0 = unavailable)",
)


def get_route_label(request: Request) -> str:
    """Return normalized FastAPI route template to avoid high-cardinality labels."""
    route = request.scope.get("route")
    if route is not None and hasattr(route, "path"):
        return str(route.path)
    return "unmatched"


def refresh_db_metric(db: Session) -> bool:
    """Execute SELECT 1 and update the taskforge_db_up Prometheus gauge."""
    try:
        db.execute(text("SELECT 1"))
        DB_UP.set(1)
        return True
    except SQLAlchemyError:
        DB_UP.set(0)
        return False
