# Tech stack đề xuất cho cổng sinh viên HTTPS

| Thành phần | Công nghệ |
|---|---|
| Môi trường phát triển | Windows, WSL 2, Ubuntu 26.04 LTS |
| Container | Docker Desktop, Docker Compose |
| Cân bằng tải | HAProxy 3.4 LTS |
| Máy chủ web | Nginx 1.30, Apache HTTP Server 2.4 |
| Giao diện | HTML, CSS, JavaScript, Jinja |
| Backend | Python 3.14, Flask 3.1, Gunicorn |
| Cơ sở dữ liệu | PostgreSQL 18 |
| Truy cập dữ liệu và quản lý lược đồ | SQLAlchemy 2.0, Psycopg 3, psql với `database/upgrade.sql` |
| Chứng chỉ và giao thức | OpenSSL 3.5, HTTPS, TLS 1.2, TLS 1.3, mTLS |
| Kiểm thử ứng dụng | pytest, Flask test client, Playwright, Docker Compose riêng |
| Đánh giá cấu hình TLS/SSL | testssl.sh |
| Xác minh PoC và xử lý kết quả | curl, jq |
| Phân tích lưu lượng mạng | Wireshark / tshark |
| Quản lý mã nguồn | Git, GitHub |
