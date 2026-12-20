import json
import logging
from datetime import datetime, timezone
from time import perf_counter

from flask import g, render_template, request

from .database import branch

# Keep machine-readable audit records separate from Gunicorn diagnostics.
audit_logger = logging.getLogger("campus.audit")
audit_logger.propagate = False
audit_logger.setLevel(logging.INFO)
if not audit_logger.handlers:
    audit_logger.addHandler(logging.StreamHandler())


def log_event(event: str, status: int, **fields) -> None:
    audit_logger.info(
        json.dumps(
            dict(
                schema_version=1,
                source="portal",
                timestamp=datetime.now(timezone.utc).isoformat(),
                request_id=g.get("request_id"),
                branch=branch,
                endpoint=request.endpoint,
                event=event,
                status=status,
                **fields
            ),
            ensure_ascii=False,
        )
    )


def audit(response):
    if request.endpoint == "static":
        response.headers["Cache-Control"] = (
            "public, max-age=3600"
            if request.path.endswith((".jpg", ".woff2"))
            else "no-cache"
        )
        return response
    response.headers.update(
        {
            "Cache-Control": "no-store",
            "X-Branch": branch,
            "Content-Security-Policy": "default-src 'self'; frame-ancestors 'none'; form-action 'self'",
            "X-Content-Type-Options": "nosniff",
            "X-Frame-Options": "DENY",
            "Referrer-Policy": "strict-origin-when-cross-origin",
        }
    )

    response.headers["X-Request-ID"] = g.request_id
    status = response.status_code
    event = {
        400: "invalid_input",
        401: "authentication_failed",
        403: "access_denied",
        409: "conflict",
        413: "too_large",
        429: "rate_limited",
    }.get(status, "request")
    log_event(event, status, elapsed_ms=round((perf_counter() - g.started) * 1000))
    return response


def unavailable(error):
    log_event(
        "database_error",
        503,
        kind=type(error).__name__,
        sqlstate=getattr(getattr(error, "orig", None), "sqlstate", None),
    )
    return render_template("index.html", page="error"), 503


def unexpected(error):
    log_event("internal_error", 500, kind=type(error).__name__)
    return issue("Không thể xử lý yêu cầu.", 500)


def issue(message, status=409):
    return render_template("index.html", page="error", message=message), status


def invalid_data(error):
    state = getattr(error.orig, "sqlstate", None)
    if state not in {"23505", "23514", "23503", "23502"}:
        return unavailable(error)
    log_event("integrity_conflict", 409, sqlstate=state)
    return issue("Dữ liệu không phù hợp với mã, lịch học hoặc sĩ số hiện tại.")


def client_error(error):
    messages = {
        400: "Dữ liệu gửi lên không hợp lệ.",
        403: "Bạn không có quyền thực hiện thao tác này hoặc phiên đã thay đổi.",
        404: "Không tìm thấy nội dung.",
        413: "Biểu mẫu vượt quá giới hạn cho phép.",
        429: "Bạn đã thử quá nhiều lần. Vui lòng chờ một phút.",
    }
    response, status = issue(messages.get(error.code, error.description), error.code)
    if status == 429:
        return response, status, {"Retry-After": "60"}
    return response, status
