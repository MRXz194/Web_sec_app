"""Flask test client acceptance and security regression tests for implement/app/app.py."""
import re

import pytest

import app as lab_app

CSRF_RE = re.compile(
    r'<input[^>]*name=["\']csrf_token["\'][^>]*value=["\']([^"\']+)["\']'
    r'|<input[^>]*value=["\']([^"\']+)["\'][^>]*name=["\']csrf_token["\']'
)


def _extract_csrf(html: str) -> str:
    match = CSRF_RE.search(html)
    assert match, "Expected hidden csrf_token input in HTML form"
    return match.group(1) or match.group(2)


@pytest.fixture()
def client():
    lab_app.app.config["TESTING"] = True
    with lab_app.app.test_client() as test_client:
        yield test_client


def test_healthz_returns_ok(client):
    resp = client.get("/healthz")
    assert resp.status_code == 200
    assert resp.get_json() == {"status": "ok"}


def test_cookie_flags_hardened_vs_baseline(client):
    resp_hardened = client.get("/login", headers={"X-Lab-Profile": "hardened"})
    assert resp_hardened.status_code == 200
    hardened_cookies = resp_hardened.headers.getlist("Set-Cookie")
    pref_hardened = next(c for c in hardened_cookies if c.startswith("portal_pref="))
    lower_hardened = pref_hardened.lower()
    assert "secure" in lower_hardened
    assert "httponly" in lower_hardened
    assert "samesite=lax" in lower_hardened

    csrf = _extract_csrf(resp_hardened.get_data(as_text=True))
    login_hardened = client.post(
        "/login",
        data={"student_id": "student01", "password": "DemoPass@2026", "csrf_token": csrf},
        headers={"X-Lab-Profile": "hardened"},
    )
    assert login_hardened.status_code == 302
    session_hardened = next(
        c for c in login_hardened.headers.getlist("Set-Cookie") if c.startswith("session=")
    ).lower()
    assert "secure" in session_hardened
    assert "httponly" in session_hardened
    assert "samesite=lax" in session_hardened

    with lab_app.app.test_client() as base_client:
        resp_base = base_client.get("/login", headers={"X-Lab-Profile": "baseline"})
        assert resp_base.status_code == 200
        pref_base = next(
            c for c in resp_base.headers.getlist("Set-Cookie") if c.startswith("portal_pref=")
        ).lower()
        assert "secure" not in pref_base
        assert "httponly" not in pref_base
        assert "samesite" not in pref_base

        csrf_base = _extract_csrf(resp_base.get_data(as_text=True))
        login_base = base_client.post(
            "/login",
            data={"student_id": "student01", "password": "DemoPass@2026", "csrf_token": csrf_base},
            headers={"X-Lab-Profile": "baseline"},
        )
        assert login_base.status_code == 302
        session_base = next(
            c for c in login_base.headers.getlist("Set-Cookie") if c.startswith("session=")
        ).lower()
        assert "secure" not in session_base
        assert "httponly" not in session_base
        assert "samesite" not in session_base


def test_csrf_enforced_on_login_and_logout(client):
    # Missing CSRF token on POST /login -> 403
    client.get("/login", headers={"X-Lab-Profile": "hardened"})
    missing = client.post(
        "/login",
        data={"student_id": "student01", "password": "DemoPass@2026"},
        headers={"X-Lab-Profile": "hardened"},
    )
    assert missing.status_code == 403

    # Mismatched CSRF token on POST /login -> 403
    bad = client.post(
        "/login",
        data={"student_id": "student01", "password": "DemoPass@2026", "csrf_token": "wrong-token"},
        headers={"X-Lab-Profile": "hardened"},
    )
    assert bad.status_code == 403

    # Valid session CSRF token -> login succeeds
    page = client.get("/login", headers={"X-Lab-Profile": "hardened"})
    valid_csrf = _extract_csrf(page.get_data(as_text=True))
    ok_login = client.post(
        "/login",
        data={"student_id": "student01", "password": "DemoPass@2026", "csrf_token": valid_csrf},
        headers={"X-Lab-Profile": "hardened"},
        follow_redirects=False,
    )
    assert ok_login.status_code == 302
    assert "/timetable" in ok_login.headers["Location"]

    # Missing CSRF token on POST /logout -> 403, session stays active
    bad_logout_missing = client.post("/logout", headers={"X-Lab-Profile": "hardened"})
    assert bad_logout_missing.status_code == 403
    assert client.get("/timetable", headers={"X-Lab-Profile": "hardened"}).status_code == 200

    # Bad CSRF token on POST /logout -> 403
    bad_logout_wrong = client.post(
        "/logout",
        data={"csrf_token": "invalid-logout-token"},
        headers={"X-Lab-Profile": "hardened"},
    )
    assert bad_logout_wrong.status_code == 403

    # Valid CSRF token from /timetable logout form -> logout succeeds
    tt_html = client.get("/timetable", headers={"X-Lab-Profile": "hardened"}).get_data(as_text=True)
    logout_csrf = _extract_csrf(tt_html)
    ok_logout = client.post(
        "/logout",
        data={"csrf_token": logout_csrf},
        headers={"X-Lab-Profile": "hardened"},
        follow_redirects=False,
    )
    assert ok_logout.status_code == 302
    assert "/login" in ok_logout.headers["Location"]
    after_logout = client.get("/timetable", headers={"X-Lab-Profile": "hardened"})
    assert after_logout.status_code == 302


def test_no_raw_session_token_leak_in_html_or_json(client):
    login_page = client.get("/login", headers={"X-Lab-Profile": "hardened"})
    csrf = _extract_csrf(login_page.get_data(as_text=True))
    resp = client.post(
        "/login",
        data={"student_id": "student01", "password": "DemoPass@2026", "csrf_token": csrf},
        headers={"X-Lab-Profile": "hardened"},
    )
    assert resp.status_code == 302

    with client.session_transaction() as sess:
        raw_token = sess.get("session_token")

    html_resp = client.get("/timetable", headers={"X-Lab-Profile": "hardened"})
    assert html_resp.status_code == 200
    html = html_resp.get_data(as_text=True)
    assert "Session Token (demo secret)" not in html
    if raw_token:
        assert raw_token not in html

    json_resp = client.get("/timetable?format=json", headers={"X-Lab-Profile": "hardened"})
    assert json_resp.status_code == 200
    data = json_resp.get_json()
    assert "session_token" not in data
    if raw_token:
        assert raw_token not in json_resp.get_data(as_text=True)
