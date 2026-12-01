import json
import sys
from pathlib import Path
from http import HTTPStatus

APP_DIR = Path(__file__).parents[1] / "platform" / "app"
sys.path.insert(0, str(APP_DIR))

from app import application, response_for  # noqa: E402


def test_liveness_is_independent_of_readiness():
    status, content_type, body = response_for("/healthz", ready=False)
    assert status == HTTPStatus.OK
    assert content_type == "application/json"
    assert json.loads(body)["status"] == "alive"


def test_readiness_returns_503_when_dependencies_are_not_ready():
    status, _, body = response_for("/readyz", ready=False)
    assert status == HTTPStatus.SERVICE_UNAVAILABLE
    assert json.loads(body)["status"] == "not_ready"


def test_root_identifies_service():
    status, _, body = response_for("/")
    assert status == HTTPStatus.OK
    assert json.loads(body)["service"] == "platform-api"


def test_unknown_route_returns_json_404():
    status, content_type, body = response_for("/does-not-exist")
    assert status == HTTPStatus.NOT_FOUND
    assert content_type == "application/json"
    assert json.loads(body)["error"] == "not_found"


def test_metrics_endpoint_exposes_prometheus_format():
    status, content_type, body = response_for("/metrics")
    assert status == HTTPStatus.OK
    assert content_type.startswith("text/plain")
    assert "platform_api_requests_total" in body
    assert "platform_api_uptime_seconds" in body


def test_wsgi_application_sets_content_length_and_status():
    captured = {}
    environ = {"PATH_INFO": "/healthz"}
    def start_response(status, headers):
        captured["status"] = status
        captured["headers"] = dict(headers)
    body = b"".join(application(environ, start_response))
    assert captured["status"].startswith("200")
    assert int(captured["headers"]["Content-Length"]) == len(body)
