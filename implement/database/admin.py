"""Create the initial lab account once, never overwrite an existing password."""

import os
import secrets
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
password = secrets.token_urlsafe(18)
path = root / "secrets/admin.local.md"
fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
with os.fdopen(fd, "w", encoding="utf8") as file:
    file.write(f"ADMIN\n{password}\n")
query = """INSERT INTO student(student_code,full_name,role,password_hash)
VALUES ('ADMIN','Quản trị viên','admin',crypt(:'pw',gen_salt('bf',11)))
ON CONFLICT DO NOTHING RETURNING student_code;"""
result = subprocess.run(
    [
        "docker",
        "compose",
        "-f",
        "infra/compose.yaml",
        "exec",
        "-T",
        "-u",
        "postgres",
        "db",
        "psql",
        "-XAtq",
        "-v",
        f"pw={password}",
        "-d",
        "campus",
    ],
    cwd=root,
    input=query.encode(),
    capture_output=True,
)
if result.returncode or result.stdout.strip() != b"ADMIN":
    path.unlink()
    raise SystemExit("Admin already exists or DB unavailable. No password changed.")
print("Read secrets/admin.local.md and change password after login.")
