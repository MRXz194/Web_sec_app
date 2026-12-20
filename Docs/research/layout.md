# SSL/TLS: Architecture, Operation, Applications, and HTTPS Website Implementation with a Self-Signed Certificate

**Bố cục báo cáo tiếng Anh · 30 trang nội dung chính**

Trang 1 bắt đầu từ *Introduction*. Trang 30 kết thúc ở *Conclusion*. Số trang từng chương đã bao gồm hình, bảng, đoạn cấu hình và ảnh minh họa.

| Phần | Chương | Trang | Số trang |
|---|---|:---:|---:|
| Mở đầu | 1. Introduction | 1 | 1 |
| Lý thuyết | 2. SSL/TLS Fundamentals and Architecture | 2–4 | 3 |
| | 3. Cryptography and Digital Certificates | 5–7 | 3 |
| | 4. TLS Connection Lifecycle | 8–11 | 4 |
| | 5. Applications, Advantages, and Limitations | 12–14 | 3 |
| Thực hành | 6. System Design and Installation | 15–18 | 4 |
| | 7. Self-Signed Certificate and HTTPS Configuration | 19–23 | 5 |
| | 8. Demonstration, Testing, and Evaluation | 24–29 | 6 |
| Kết luận | 9. Conclusion | 30 | 1 |
| | **Tổng cộng** | **1–30** | **30** |

## Front Matter — Ngoài 30 trang

- **Cover Page** — Tên trường, học phần, giảng viên, tên đề tài, số nhóm, họ tên và mã sinh viên của cả 4 thành viên, ngày nộp.
- **Table of Contents** — Mục lục hai cấp gồm tên chương, tên mục và số trang tương ứng.

## 1. Introduction — Trang 1

| Mục | Nội dung |
|---|---|
| 1.1 Background and Motivation | Rủi ro khi gửi dữ liệu qua HTTP và lý do cần nghiên cứu HTTPS. |
| 1.2 Project Objectives | Nghiên cứu kiến trúc, hoạt động và ứng dụng của TLS. Xây dựng website HTTPS sử dụng chứng chỉ tự ký và đánh giá kết quả. |
| 1.3 Scope and Methodology | Phạm vi TLS 1.2 và TLS 1.3, môi trường thử nghiệm, phương pháp so sánh HTTP với HTTPS và kiểm tra danh tính máy chủ. |

## Part I. Theoretical Foundations — Trang 2–14 · 13 trang

### 2. SSL/TLS Fundamentals and Architecture — Trang 2–4

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 2 | 2.1 Overview, Security Objectives, and Evolution | Định nghĩa SSL/TLS, quan hệ với HTTPS và ba mục tiêu bảo mật. Gộp lịch sử và so sánh SSL 2.0 đến TLS 1.3 vào một bảng gồm năm ra đời, thay đổi chính và trạng thái sử dụng. |
| 3 | 2.2 TLS in the Network Stack | Một sơ đồ thể hiện vị trí TLS giữa HTTP và TCP, quan hệ giữa các giao thức điều khiển, Application Data và Record Layer. Ghi chú ngắn về DTLS và QUIC. |
| 4 | 2.3 Protocol Components and State | Bảng chức năng của Record, Handshake, Alert và Change Cipher Spec. Phân biệt vai trò CCS giữa hai phiên bản, phân biệt session và connection để dẫn sang cơ chế nối lại phiên ở mục 4.4. |

### 3. Cryptography and Digital Certificates — Trang 5–7

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 5 | 3.1 Cryptographic Mechanisms and Cipher Suites | Bảng liên kết AES-GCM, ChaCha20-Poly1305, RSA, ECC, DH/ECDHE, SHA-256/384, HMAC và HKDF với chức năng trong TLS. Phân tích một tên cipher suite của mỗi phiên bản để làm rõ sự khác biệt. |
| 6 | 3.2 PKI, X.509, and Certificate Validation | Một sơ đồ Root CA → Intermediate CA → Leaf Certificate. Liên hệ các trường X.509 với kiểm tra chuỗi tin cậy, chữ ký, thời hạn, SAN, mục đích sử dụng và trạng thái thu hồi. Tóm tắt CRL và OCSP. |
| 7 | 3.3 Self-Signed Certificates and Trust Models | So sánh chứng chỉ máy chủ tự ký, chứng chỉ do CA nội bộ cấp và chứng chỉ do CA công cộng cấp. Phân biệt chữ ký hợp lệ, danh tính khớp và sự tin cậy của client. Giải thích cảnh báo trình duyệt và điều kiện tin cậy trong môi trường thử nghiệm. |

### 4. TLS Connection Lifecycle — Trang 8–11

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 8 | 4.1 Connection Establishment and TLS 1.2 Handshake | Từ kết nối TCP đến yêu cầu HTTP đầu tiên. Sơ đồ bắt tay đầy đủ với ECDHE, các thông điệp chính, thời điểm kích hoạt khóa và kiểm tra Finished. |
| 9 | 4.2 TLS 1.3 Handshake and Peer Authentication | Sơ đồ bắt tay TLS 1.3. Giải thích Key Share, CertificateVerify, Finished và nhánh xác thực client. So sánh trực tiếp với trang 8 về số RTT, thời điểm mã hóa và các thông điệp được thay đổi. |
| 10 | 4.3 Key Derivation and Record Protection | Theo dõi dữ liệu từ shared secret đến traffic secret, khóa và IV riêng cho từng chiều. Một sơ đồ gửi–nhận record thể hiện sequence number, nonce, AEAD và kiểm tra authentication tag. |
| 11 | 4.4 Forward Secrecy, Resumption, and Connection Closure | Liên hệ PFS với khóa tạm thời. So sánh Session ID, Session Ticket và PSK. Giải thích giới hạn của 0-RTT, nguy cơ phát lại và cách kết thúc kết nối bằng `close_notify` hoặc fatal alert. |

### 5. Applications, Advantages, and Limitations — Trang 12–14

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 12 | 5.1 TLS in Web, Email, VPN, and API Services | Bảng ứng dụng nêu hai đầu kết nối, dữ liệu được bảo vệ và điểm kết thúc TLS. So sánh one-way TLS với mTLS qua ví dụ website công cộng và API nội bộ. Lồng ghép vai trò của mTLS trong Zero Trust. |
| 13 | 5.2 HTTP vs. HTTPS: Advantages, Costs, and Limitations | So sánh khả năng bảo mật, dữ liệu còn quan sát được, chi phí thiết lập kết nối và quản lý chứng chỉ. Dùng sơ đồ reverse proxy để chỉ rõ nơi dữ liệu được giải mã. Phân biệt xác thực kết nối với phân quyền ứng dụng. |
| 14 | 5.3 Security Risks and Deployment Practices | Một bảng tổng hợp MITM, SSL stripping, downgrade, replay, Heartbleed, POODLE và BEAST theo nguyên nhân, tác động và biện pháp phòng vệ. Liên hệ với kiểm tra chứng chỉ, HSTS, chính sách phiên bản, cipher suite và 0-RTT. |

## Part II. Practical Implementation — Trang 15–29 · 15 trang

### 6. System Design and Installation — Trang 15–18

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 15 | 6.1 Experimental Design and System Architecture | Sơ đồ trình duyệt, web server, ứng dụng và vị trí kết thúc TLS. Xác định cách so sánh cùng một website qua HTTP và HTTPS, cùng các tiêu chí đánh giá. |
| 16 | 6.2 Environment and Software Requirements | Bảng hệ điều hành, web server, môi trường chạy ứng dụng, OpenSSL, trình duyệt và công cụ quan sát lưu lượng. Ghi phiên bản thực tế, tên máy, địa chỉ và cổng sử dụng. |
| 17 | 6.3 Installation and Environment Verification | Các bước cài đặt thành phần cần thiết, lệnh chính và kết quả kiểm tra phiên bản hoặc trạng thái dịch vụ. |
| 18 | 6.4 Sample Website and HTTP Baseline | Cấu trúc ứng dụng, chức năng mẫu, dữ liệu giả lập và luồng request/response. Ảnh website chạy qua HTTP trước khi cấu hình HTTPS. |

### 7. Self-Signed Certificate and HTTPS Configuration — Trang 19–23

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 19 | 7.1 Server Identity and Private Key Generation | Xác định tên miền hoặc địa chỉ IP dùng để truy cập website. Nêu lựa chọn thuật toán, tham số khóa, lệnh tạo khóa và cách bảo vệ tệp khóa riêng. |
| 20 | 7.2 Self-Signed Certificate Generation with OpenSSL | Lệnh tạo chứng chỉ tự ký, ý nghĩa các tham số Subject, SAN, thời hạn và mục đích sử dụng. Phân biệt SAN cho `localhost` và `127.0.0.1`. |
| 21 | 7.3 Inspection of the Generated Certificate | Trích kết quả OpenSSL từ chứng chỉ vừa tạo. Đối chiếu Subject, Issuer, SAN, thời hạn, khóa công khai, thuật toán chữ ký và fingerprint với cấu hình dự kiến. |
| 22 | 7.4 HTTPS Server Configuration | Trích cấu hình listener HTTPS, đường dẫn chứng chỉ và khóa riêng, phiên bản TLS và cipher suite. Nêu cách kiểm tra cấu hình và áp dụng thay đổi. |
| 23 | 7.5 Client Trust and HTTPS Policy | Cách xác minh và thiết lập tin cậy cho chứng chỉ trong môi trường thử nghiệm. Trình bày chính sách chuyển hướng HTTP sang HTTPS và lý do áp dụng hoặc chưa áp dụng HSTS. |

### 8. Demonstration, Testing, and Evaluation — Trang 24–29

| Trang | Mục | Nội dung và minh họa |
|:---:|---|---|
| 24 | 8.1 HTTPS Website Demonstration | Trình diễn một thao tác trên website qua HTTPS. Ảnh giao diện, URL, thông tin kết nối và kết quả ứng dụng trả về. |
| 25 | 8.2 Certificate Trust and Identity Verification | Đặt cạnh nhau kết quả trước và sau khi client tin cậy chứng chỉ. Đối chiếu trường hợp tên truy cập khớp và không khớp SAN để phân biệt hai nguyên nhân cảnh báo. |
| 26 | 8.3 HTTP and HTTPS Traffic Comparison | Hai ảnh quan sát cùng một yêu cầu với dữ liệu giả lập qua HTTP và HTTPS. Chú thích nội dung đọc được, nội dung đã mã hóa và metadata vẫn quan sát được. |
| 27 | 8.4 TLS Handshake Analysis | Đối chiếu ClientHello, ServerHello, phiên bản và cipher suite thực tế với sơ đồ tương ứng ở Chương 4. Nêu giới hạn khi quan sát các thông điệp đã mã hóa. |
| 28 | 8.5 Test Cases and Results | Bảng gồm mã kiểm thử, điều kiện, kết quả mong đợi, kết quả thực tế, trạng thái và tham chiếu hình minh chứng. Bao gồm truy cập website, xác minh chứng chỉ, bảo vệ nội dung và chính sách TLS. |
| 29 | 8.6 Evaluation and Experimental Limitations | Giải thích kết quả theo ba mục tiêu bảo mật, chỉ rõ điều đã quan sát trực tiếp và điều chưa kiểm chứng. Đánh giá giới hạn của chứng chỉ tự ký và khác biệt so với triển khai công khai. |

## 9. Conclusion — Trang 30

| Mục | Nội dung |
|---|---|
| 9.1 Summary of Findings | Tóm tắt mối liên hệ giữa kiến trúc, cơ chế hoạt động, ứng dụng TLS và website đã triển khai. |
| 9.2 Achievement of Project Objectives | Đối chiếu kết quả thực nghiệm với mục tiêu ở mục 1.2. Chốt những gì website minh họa được về mã hóa, tính toàn vẹn và xác thực máy chủ. |
| 9.3 Limitations and Future Improvements | Tóm tắt giới hạn chính và hướng mở rộng phù hợp như CA công cộng, tự động gia hạn hoặc mTLS. |

## References — Ngoài 30 trang

Một danh mục chung cho toàn báo cáo, đánh số theo thứ tự trích dẫn. Mỗi nguồn xuất hiện một lần, gồm tác giả hoặc tổ chức, tên tài liệu hoặc bài viết, năm xuất bản, mã tiêu chuẩn nếu có và URL trực tiếp. Bao gồm các RFC, tiêu chuẩn mật mã, tài liệu OpenSSL, web server và công cụ thực nghiệm thực sự được sử dụng.
