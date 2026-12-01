"""Minimal production-minded service used to verify platform deployment contracts.

This intentionally uses the Python standard library so local tests do not require
network access or third-party packages. In a production service, readiness would
also check real downstream dependencies such as databases and message brokers.
"""
from __future__ import annotations

import json
import os
import time
from http import HTTPStatus
from wsgiref.simple_server import make_server
from typing import Callable, Iterable

STARTED_AT = time.time()
REQUESTS = {"total": 0, "health": 0, "ready": 0, "other": 0}


def response_for(path: str, ready: bool = True) -> tuple[int, str, str]:
    """Return an HTTP status, content type, and response body for a route."""
    if path == "/healthz":
        REQUESTS["health"] += 1
        return HTTPStatus.OK, "application/json", json.dumps({"status": "alive"})
    if path == "/readyz":
        REQUESTS["ready"] += 1
        status = HTTPStatus.OK if ready else HTTPStatus.SERVICE_UNAVAILABLE
        body = {"status": "ready" if ready else "not_ready"}
        return status, "application/json", json.dumps(body)
    if path == "/metrics":
        uptime = max(0, int(time.time() - STARTED_AT))
        lines = [
            "# HELP platform_api_requests_total Total HTTP requests by route class.",
            "# TYPE platform_api_requests_total counter",
            f'platform_api_requests_total{{route="healthz"}} {REQUESTS["health"]}',
            f'platform_api_requests_total{{route="readyz"}} {REQUESTS["ready"]}',
            f'platform_api_requests_total{{route="other"}} {REQUESTS["other"]}',
            "# HELP platform_api_uptime_seconds Process uptime in seconds.",
            "# TYPE platform_api_uptime_seconds gauge",
            f"platform_api_uptime_seconds {uptime}",
        ]
        return HTTPStatus.OK, "text/plain; version=0.0.4", "\n".join(lines) + "\n"
    if path == "/":
        REQUESTS["other"] += 1
        return HTTPStatus.OK, "application/json", json.dumps({"service": "platform-api", "version": "1.0.0"})
    REQUESTS["other"] += 1
    return HTTPStatus.NOT_FOUND, "application/json", json.dumps({"error": "not_found"})


def application(environ: dict, start_response: Callable) -> Iterable[bytes]:
    REQUESTS["total"] += 1
    path = environ.get("PATH_INFO", "/")
    ready = os.getenv("APP_READY", "true").lower() == "true"
    status, content_type, body = response_for(path, ready=ready)
    start_response(f"{int(status)} {status.phrase}", [("Content-Type", content_type), ("Content-Length", str(len(body.encode())))])
    return [body.encode()]


if __name__ == "__main__":
    port = int(os.getenv("PORT", "8080"))
    with make_server("0.0.0.0", port, application) as server:
        print(f"platform-api listening on 0.0.0.0:{port}", flush=True)
        server.serve_forever()
