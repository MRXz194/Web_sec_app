# Web Security & Pentest: SSL/TLS Assessment

Repository phục vụ song song hai đầu mục đồ án:
- **Web Security:** Nghiên cứu giao thức SSL/TLS và thiết kế cổng sinh viên HTTPS dùng Nginx, Apache, HAProxy trên WSL 2.
- **Pentest:** *TLS/SSL Configuration Assessment of Web Servers with testssl.sh* — đánh giá cấu hình yếu (baseline) và cấu hình chuẩn hóa (hardened) trên Nginx và Apache, đồng thời tự động hóa đánh giá trên cụm Web-Sec Portal.

## Tài liệu chính (Web Security & Kiến trúc hệ thống)

| Tài liệu | Nội dung |
|---|---|
| [Giới thiệu Web-Sec](implement/Gioi-Thieu-Web-Sec.md) | Chức năng, kiến trúc và tình huống đăng ký chỗ cuối |
| [Report](Docs/Report.md) | Kiến trúc, cơ chế hoạt động và ứng dụng của SSL/TLS (Ch. 1–5) |
| [Tech Stack](implement/Tech-Stack.md) | Công nghệ đề xuất cho cổng sinh viên và bộ công cụ đánh giá TLS |
| [System Design](implement/System-Design.md) | Kiến trúc cổng sinh viên, luồng dữ liệu và tiêu chí nghiệm thu |
| [Research Archive](Docs/research/README.md) | Kho lưu trữ bản nháp Giai đoạn 1 (`layout.md`, `notes.md`, 3 bài lý thuyết, SVG) |
| [Pentest](implement/System-Design.md#73-báo-cáo-pentest) | Phạm vi báo cáo riêng của môn Pentest: [báo cáo chính](Docs/Pentest-Report.md) · [hướng dẫn testssl.sh](implement/Pentest-Testssl.md) · [triển khai và bằng chứng](implement/infra/pentest/README.md) |

## Tài liệu Pentest, Thực hành Lab & Quy trình Nhóm (Giai đoạn 3)

| Tài liệu | Nội dung |
|---|---|
| [Pentest Report](Docs/Pentest-Report.md) | Báo cáo chính môn Pentest (Scope, `testssl.sh` matrix, Findings, Remediation) |
| [Rules of Engagement](Docs/Pentest-Rules-of-Engagement.md) | Phạm vi mục tiêu hợp lệ, chuẩn đánh giá (OWASP WSTG, RFC 9325), quy tắc chấm điểm |
| [Isolated Lab Guide](implement/README.md) | Hướng dẫn chạy lab đối chiếu Baseline vs. Hardened (`implement/compose.yaml`), tạo CA và chạy `testssl.sh` |
| [Portal Infra Guide](implement/infra/README.md) | Hướng dẫn dựng cổng sinh viên HTTPS (`implement/infra/compose.yaml`) và kiểm tra hệ thống |
| [Portal Pentest Automation](implement/infra/pentest/README.md) | Hướng dẫn chạy `implement/infra/pentest/run.py` và phân tích bằng chứng (`analyze.py`) |
| [Repository & Agent Rules](AGENTS.md) | Quy tắc kỹ thuật, chuẩn Secure Engineering và quy tắc kiểm thử `testssl.sh` |

## Quy tắc commit và merge

- Tạo nhánh riêng cho mỗi thay đổi, ví dụ `docs/tls-handshake` hoặc `lab/nginx-tls`.
- Commit ngắn gọn, mô tả thay đổi; dùng tiền tố như `docs:`, `fix:`, `lab:`, `pentest:` hoặc `feat:`. Ví dụ: `docs: update TLS handshake`.
- Mở pull request vào `main`, mô tả nội dung thay đổi và kiểm tra tài liệu, liên kết, line ending (`LF`), hình ảnh liên quan.
- Chỉ merge sau khi được review và các kiểm tra cần thiết đã đạt; ưu tiên squash merge khi nhánh có nhiều commit nhỏ.

## Chạy thử

- **Cổng sinh viên HTTPS (`implement/infra/compose.yaml`):** Xem [hướng dẫn dựng cổng sinh viên và kết quả kiểm tra](implement/infra/README.md).
  - [Bộ 34 ca kiểm thử](implement/infra/tests/Test-Cases.md) · [Phiếu ghi kết quả](implement/infra/tests/Test-Run.csv)
  - [Chạy kiểm thử tự động và xuất báo cáo HTML](implement/infra/tests/README.md)
- **Lab đối chiếu Baseline vs. Hardened (`implement/compose.yaml`):** Xem [hướng dẫn lab thực nghiệm testssl.sh](implement/README.md).
