import os
import subprocess
import sys


def main() -> None:
    """Run custom command if provided, or optionally migrate and exec Uvicorn as PID 1."""
    if len(sys.argv) > 1:
        os.execvp(sys.argv[1], sys.argv[1:])

    run_migrations = os.getenv("RUN_MIGRATIONS", "true").strip().lower() in {
        "1",
        "true",
        "yes",
    }
    if run_migrations:
        subprocess.run(
            [sys.executable, "-m", "alembic", "upgrade", "head"],
            check=True,
        )

    host = os.getenv("APP_HOST", "0.0.0.0")
    port = os.getenv("APP_PORT", "8000")
    keep_alive = os.getenv("UVICORN_TIMEOUT_KEEP_ALIVE", "15")
    graceful_shutdown = os.getenv("UVICORN_TIMEOUT_GRACEFUL_SHUTDOWN", "15")
    forwarded_allow_ips = os.getenv("FORWARDED_ALLOW_IPS", "*")

    os.execvp(
        sys.executable,
        [
            sys.executable,
            "-m",
            "uvicorn",
            "app.main:app",
            "--host",
            host,
            "--port",
            port,
            "--proxy-headers",
            "--forwarded-allow-ips",
            forwarded_allow_ips,
            "--timeout-keep-alive",
            keep_alive,
            "--timeout-graceful-shutdown",
            graceful_shutdown,
        ],
    )


if __name__ == "__main__":
    main()
