# Starter Pentest Lab — TLS/SSL Configuration Assessment

Thư mục `implement/` cung cấp bộ lab Docker Compose gọn nhẹ phục vụ học phần Pentest (*TLS/SSL Configuration Assessment of Web Servers with testssl.sh*), tách riêng khỏi kiến trúc HAProxy + PostgreSQL mở rộng trong [System-Design.md](System-Design.md).

## 1. Cảnh báo quan trọng về Windows / WSL 2

> [!WARNING]
> **Không chạy Docker bind mount trực tiếp từ `/mnt/c/...` nếu có thể.**
> Đường dẫn gốc trên Windows (`C:\Users\Administrator\Desktop\pentest prj\Web_sec_app`) nằm trên NTFS (DrvFs) và chứa khoảng trắng (`pentest prj`):
> - Quyền tệp trên `/mnt/c/...` thường ánh xạ thành `0777`, làm hỏng phân quyền khóa riêng (`chmod 600` trên `ca.key` / `server.key`) và không hỗ trợ tạo Unix domain socket.
> - Hiệu năng I/O qua 9P chậm và đường dẫn có khoảng trắng dễ gây lỗi nếu script không bọc ngoặc kép.

**Cách chạy khuyến nghị trên WSL 2:**

1. Bật tích hợp WSL 2 trong Docker Desktop (`Settings -> Resources -> WSL Integration`).
2. Sao chép hoặc clone repo sang hệ thống tệp `ext4` của Ubuntu WSL 2:
   ```bash
   mkdir -p ~/projects
   cp -r "/mnt/c/Users/Administrator/Desktop/pentest prj/Web_sec_app" ~/projects/Web_sec_app
   cd ~/projects/Web_sec_app/implement
   ```
3. Giữ nguyên xuống dòng `LF` (`\n`) cho toàn bộ tệp `.sh`, `.conf`, `.cnf`, `.yaml`, `.py` và `Dockerfile`.

## 2. Kiến trúc lab và lý do bỏ qua HAProxy `:443` round-robin

Trong [System-Design.md](System-Design.md), HAProxy ở chế độ TCP (`mode tcp`) phân phối từng kết nối TCP mới theo vòng tròn giữa Nginx và Apache trên cùng cổng `:443`. Một lần quét `testssl.sh` mở hàng chục đến hàng trăm kết nối TCP riêng lẻ, nên quét qua HAProxy `:443` sẽ **trộn lẫn kết quả giữa Nginx và Apache** trong cùng một báo cáo.

Do đó, bộ lab Pentest tách **4 endpoint độc lập** cùng trỏ về một ứng dụng Flask tối giản (`portal:8000` nội bộ):

| Dịch vụ | Cổng host | Hồ sơ TLS | Mục đích kiểm thử |
|---|---|---|---|
| `portal` | Nội bộ `:8000` | HTTP nội bộ | Ứng dụng Flask + Gunicorn mẫu (`/`, `/login`, `/timetable`, `/healthz`) |
| `nginx-baseline` | `:8443` (HTTPS), `:8080` (HTTP) | Yếu có chủ đích (`@SECLEVEL=0`) | TLS 1.0/1.1/1.2/1.3, cipher CBC/static RSA, `server.crt` thiếu intermediate, `gzip on`, `server_tokens on`, không HSTS, HTTP đối chứng |
| `apache-baseline` | `:8444` (HTTPS) | Yếu có chủ đích (`@SECLEVEL=0`) | TLS 1.0/1.1/1.2/1.3, cipher yếu, `server.crt` thiếu intermediate, `mod_deflate`, `ServerTokens Full`, không HSTS |
| `nginx-hardened` | `:9443` (HTTPS) | Chuẩn an toàn | Chỉ TLS 1.2 (ECDHE+AEAD) + TLS 1.3 (`ssl_early_data off`), `fullchain.pem`, HSTS, `gzip off`, `server_tokens off`, cookie `Secure` |
| `apache-hardened` | `:9444` (HTTPS) | Chuẩn an toàn | Chỉ TLS 1.2/1.3 AEAD+ECDHE, `SSLSessionTickets off`, `fullchain.pem`, HSTS, `ServerTokens Prod` |

> [!NOTE]
> Vì OpenSSL 3.x trên Debian Bookworm chặn mặc định TLS 1.0/1.1 và cipher yếu ở `SECLEVEL=2`, hai dịch vụ `baseline` nạp `OPENSSL_CONF=/etc/ssl/openssl-legacy.cnf` (`MinProtocol = None`, `CipherString = DEFAULT@SECLEVEL=0`) để `testssl.sh` và `openssl s_client` tái hiện được cấu hình lỗi thời một cách thực tế.

> [!TIP]
> **Phân biệt hai bộ Docker Compose trong `implement/`:**
> - `implement/compose.yaml` (tài liệu này, cổng `:8443`, `:8444`, `:9443`, `:9444`, `:8080`): lab đối chiếu trực tiếp **Baseline vs. Hardened** trên Nginx & Apache cho đồ án Pentest.
> - `implement/infra/compose.yaml` (cổng `:80`, `:443`): cụm **Cổng sinh viên HTTPS** đầy đủ (HAProxy + Nginx + Apache + PostgreSQL 18 mTLS) phục vụ Web Security và kiểm chứng tự động đa pha — xem [Hướng dẫn dựng cổng sinh viên HTTPS (implement/infra/compose.yaml)](infra/README.md) và [Hướng dẫn tự động hóa Pentest trên cổng sinh viên (implement/infra/pentest/README.md)](infra/pentest/README.md). Có thể chạy song song hai cụm mà không xung đột cổng.

## 3. Các bước khởi chạy nhanh trong WSL 2

```bash
cd ~/projects/Web_sec_app/implement

# 1. Tạo tệp biến môi trường cục bộ (tùy chọn vì compose.yaml đã có giá trị mặc định)
cp .env.example .env

# 2. Cấp quyền thực thi cho các script
chmod +x certs/gen-certs.sh scripts/run-testssl.sh scripts/verify-poc.sh

# 3. Sinh PKI 2 tầng (Root CA -> Intermediate CA -> Server leaf, SAN: DNS:localhost, IP:127.0.0.1)
#    fullchain.pem gồm server.crt + intermediate.crt (không kèm ca.crt theo RFC 8446 §4.4.2)
./certs/gen-certs.sh

# 4. Build và khởi chạy 5 container
docker compose up -d --build
docker compose ps
```

## 4. Chạy đánh giá `testssl.sh` và PoC thủ công

```bash
# Kiểm tra nhanh PoC bằng openssl s_client và curl
./scripts/verify-poc.sh

# Quét nhanh (~30 giây/mục tiêu) phục vụ demo bảo vệ
./scripts/run-testssl.sh --fast

# Quét đầy đủ (-p -S -P -E -U -h) và lưu LOG/JSON/CSV/HTML vào implement/pentest-results/raw/
./scripts/run-testssl.sh --full
```

Nếu WSL 2 gặp hiện tượng `localhost` ưu tiên IPv6 `::1` không khớp Docker Desktop, truyền thêm `--ip 127.0.0.1`:

```bash
./scripts/run-testssl.sh --fast --ip 127.0.0.1
```

## 5. Tài liệu liên quan

- [Phạm vi và Quy tắc kiểm thử (RoE)](../Docs/Pentest-Rules-of-Engagement.md)
- [Báo cáo Pentest TLS/SSL](../Docs/Pentest-Report.md)
- [Kiến trúc hệ thống mở rộng (Web Security)](System-Design.md)
- [Hướng dẫn dựng cổng sinh viên HTTPS (implement/infra/compose.yaml)](infra/README.md)
- [Hướng dẫn tự động hóa Pentest trên cổng sinh viên (implement/infra/pentest/README.md)](infra/pentest/README.md)
