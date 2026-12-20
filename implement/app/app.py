"""Minimal Flask target application for the TLS/SSL Pentest starter lab."""

import logging
import os
import secrets
import sys
import tempfile
from functools import wraps
from pathlib import Path

from flask import (
    Flask,
    jsonify,
    make_response,
    redirect,
    render_template_string,
    request,
    session,
    url_for,
)
from flask.sessions import SecureCookieSessionInterface
from werkzeug.middleware.proxy_fix import ProxyFix
from werkzeug.security import check_password_hash, generate_password_hash

DEMO_USERS = {
    "student01": {
        "name": "Nguyen Van A",
        "password_hash": generate_password_hash("DemoPass@2026"),
    },
    "student02": {
        "name": "Tran Thi B",
        "password_hash": generate_password_hash("LabDemo#2026"),
    },
}

TIMETABLE_DATA = [
    {"code": "SEC-301", "title": "Web Security", "slot": "Mon 08:00-10:00", "room": "A2-304"},
    {"code": "NET-305", "title": "Penetration Testing", "slot": "Wed 13:30-15:30", "room": "B1-201"},
    {"code": "CRY-204", "title": "Applied Cryptography", "slot": "Fri 09:00-11:00", "room": "A1-105"},
]


def _lab_profile() -> str:
    """Return active proxy profile ('hardened' or 'baseline')."""
    profile = request.headers.get("X-Lab-Profile", "").strip().lower()
    if profile in {"hardened", "baseline"}:
        return profile
    return "hardened" if request.is_secure else "baseline"


def _is_hardened() -> bool:
    """Check whether the current request arrived via a hardened TLS proxy."""
    return _lab_profile() == "hardened"


class ProfileAwareSessionInterface(SecureCookieSessionInterface):
    """Adjust session cookie security attributes per proxy lab profile."""

    def get_cookie_secure(self, app: Flask) -> bool:
        return _is_hardened()

    def get_cookie_httponly(self, app: Flask) -> bool:
        return _is_hardened()

    def get_cookie_samesite(self, app: Flask) -> str | None:
        return "Lax" if _is_hardened() else None


_PLACEHOLDER_SECRET_KEYS = {
    "",
    "change-me-local-dev-only",
    "dev-insecure-fallback-change-me",
}
_logger = logging.getLogger(__name__)


def _resolve_secret_key() -> str:
    """Load APP_SECRET_KEY from env or generate a random runtime key."""
    configured = os.environ.get("APP_SECRET_KEY", "").strip()
    if configured not in _PLACEHOLDER_SECRET_KEYS:
        return configured

    _logger.warning(
        "APP_SECRET_KEY is unset or uses a placeholder value; generating a random runtime SECRET_KEY."
    )
    key = secrets.token_hex(32)
    # Share a single ephemeral runtime key across Gunicorn workers in the same container.
    if os.name == "posix" and "gunicorn" in Path(sys.argv[0]).name:
        key_path = Path(tempfile.gettempdir()) / f".portal-secret-{os.getppid()}"
        tmp_path = Path(tempfile.gettempdir()) / f".portal-secret-{os.getppid()}.{os.getpid()}"
        try:
            fd = os.open(tmp_path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
            with os.fdopen(fd, "w", encoding="ascii") as handle:
                handle.write(key)
            try:
                os.link(tmp_path, key_path)
            except FileExistsError:
                return key_path.read_text(encoding="ascii").strip()
        except OSError:
            pass
        finally:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass
    return key


app = Flask(__name__)
app.config["SECRET_KEY"] = _resolve_secret_key()
app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1, x_proto=1, x_host=1, x_prefix=1)
app.session_interface = ProfileAwareSessionInterface()


LOGIN_TEMPLATE = """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Student Portal - TLS Pentest Lab</title>
</head>
<body>
  <h1>Student Portal ({{ profile }} / {{ scheme }})</h1>
  {% if error %}<p style="color: #b00020;">{{ error }}</p>{% endif %}
  <form method="post" action="{{ url_for('login') }}">
    <input type="hidden" name="csrf_token" value="{{ csrf_token }}">
    <label>Student ID: <input type="text" name="student_id" value="{{ prefill }}" required></label><br>
    <label>Password: <input type="password" name="password" required></label><br>
    <button type="submit">Sign In</button>
  </form>
  <p><small>Demo account (synthetic): <code>student01</code> / <code>DemoPass@2026</code></small></p>
</body>
</html>
"""

TIMETABLE_TEMPLATE = """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Timetable - Student Portal</title>
</head>
<body>
  <h1>Timetable for {{ student_name }} ({{ student_id }})</h1>
  <p>Profile: <strong>{{ profile }}</strong> | Scheme: <strong>{{ scheme }}</strong></p>
  <p>Session ID Preview: <code>{{ session_id_preview }}</code></p>
  <form method="get" action="{{ url_for('timetable') }}">
    <label>Filter course: <input type="text" name="q" value="{{ query }}"></label>
    <button type="submit">Filter</button>
  </form>
  <table border="1" cellpadding="6">
    <tr><th>Code</th><th>Course</th><th>Time Slot</th><th>Room</th></tr>
    {% for row in rows %}
    <tr>
      <td>{{ row.code }}</td>
      <td>{{ row.title }}</td>
      <td>{{ row.slot }}</td>
      <td>{{ row.room }}</td>
    </tr>
    {% endfor %}
  </table>
  <form method="post" action="{{ url_for('logout') }}" style="margin-top: 12px;">
    <input type="hidden" name="csrf_token" value="{{ csrf_token }}">
    <button type="submit">Sign Out</button>
  </form>
</body>
</html>
"""


def login_required(view):
    """Require an authenticated demo student session."""

    @wraps(view)
    def wrapped(*args, **kwargs):
        if "student_id" not in session:
            return redirect(url_for("login"))
        return view(*args, **kwargs)

    return wrapped


def _get_csrf_token() -> str:
    """Return the per-session CSRF token, initializing one if absent."""
    token = session.get("csrf_token")
    if not isinstance(token, str) or not token:
        token = secrets.token_hex(16)
        session["csrf_token"] = token
    return token


def _validate_csrf() -> bool:
    """Verify submitted form CSRF token against the session CSRF token."""
    expected = session.get("csrf_token")
    submitted = request.form.get("csrf_token", "")
    return (
        isinstance(expected, str)
        and bool(expected)
        and isinstance(submitted, str)
        and secrets.compare_digest(expected, submitted)
    )


def _set_profile_cookie(response) -> None:
    """Emit a demonstration cookie showing Secure/HttpOnly differences across profiles."""
    hardened = _is_hardened()
    response.set_cookie(
        "portal_pref",
        value=_lab_profile(),
        path="/",
        secure=hardened,
        httponly=hardened,
        samesite="Lax" if hardened else None,
    )


@app.route("/", methods=["GET"])
def index():
    if "student_id" in session:
        return redirect(url_for("timetable"))
    token = _get_csrf_token()
    prefill = request.args.get("course", "")[:32]
    resp = make_response(
        render_template_string(
            LOGIN_TEMPLATE,
            profile=_lab_profile(),
            scheme=request.scheme,
            error=None,
            csrf_token=token,
            prefill=prefill,
        )
    )
    _set_profile_cookie(resp)
    return resp


@app.route("/login", methods=["GET", "POST"])
def login():
    error = None
    status_code = 200
    if request.method == "POST":
        if not _validate_csrf():
            error = "Invalid or missing CSRF token."
            status_code = 403
        else:
            student_id = request.form.get("student_id", "").strip()
            password = request.form.get("password", "")
            user = DEMO_USERS.get(student_id)
            if user and check_password_hash(user["password_hash"], password):
                session.clear()
                session["student_id"] = student_id
                session["student_name"] = user["name"]
                session["session_id_preview"] = f"sess-{secrets.token_hex(3)}***"
                session["csrf_token"] = secrets.token_hex(16)
                return redirect(url_for("timetable"))
            error = "Invalid demo credentials."
            status_code = 401

    token = _get_csrf_token()
    prefill = request.args.get("course", "")[:32]
    resp = make_response(
        render_template_string(
            LOGIN_TEMPLATE,
            profile=_lab_profile(),
            scheme=request.scheme,
            error=error,
            csrf_token=token,
            prefill=prefill,
        ),
        status_code,
    )
    _set_profile_cookie(resp)
    return resp


@app.route("/timetable", methods=["GET"])
@login_required
def timetable():
    query = request.args.get("q", "").strip()
    if query:
        q_lower = query.lower()
        rows = [
            item
            for item in TIMETABLE_DATA
            if q_lower in item["code"].lower() or q_lower in item["title"].lower()
        ]
    else:
        rows = TIMETABLE_DATA

    preview = session.get("session_id_preview", "")
    payload = {
        "student_id": session["student_id"],
        "profile": _lab_profile(),
        "scheme": request.scheme,
        "query": query,
        "session_id_preview": preview,
        "rows": rows,
    }
    if request.args.get("format") == "json" or (
        request.accept_mimetypes.best == "application/json"
    ):
        return jsonify(payload)

    return render_template_string(
        TIMETABLE_TEMPLATE,
        student_id=session["student_id"],
        student_name=session["student_name"],
        profile=_lab_profile(),
        scheme=request.scheme,
        session_id_preview=preview,
        csrf_token=_get_csrf_token(),
        query=query,
        rows=rows,
    )


@app.route("/logout", methods=["POST"])
def logout():
    if not _validate_csrf():
        return make_response("Forbidden: invalid or missing CSRF token.", 403)
    session.clear()
    return redirect(url_for("login"))


@app.route("/healthz", methods=["GET"])
def healthz():
    return jsonify({"status": "ok"}), 200
