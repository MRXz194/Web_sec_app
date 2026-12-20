**CHUYÊN ĐỀ AN NINH MẠNG & BẢO MẬT WEB — TOPIC 10**

# CƠ CHẾ HOẠT ĐỘNG CỦA SSL/TLS

**(SSL/TLS OPERATION)**

Phân tích chuyên sâu quy trình bắt tay, xác thực, dẫn xuất khóa, mã hóa Record Layer, PFS, Session Resumption, 0-RTT & Replay Attack và cơ chế đóng kết nối theo chuẩn RFC 5246 & RFC 8446.

| Thông tin báo cáo | Chi tiết |
|---|---|
| Đề tài (Topic 10) | Study the SSL/TLS security protocol: architecture, operation and applications |
| Phần phân công | Hoàng Lê Phan — SSL/TLS Operation (Cơ chế hoạt động của SSL/TLS) |
| Chuẩn kỹ thuật tham chiếu | IETF RFC 5246 (TLS 1.2), RFC 8446 (TLS 1.3), RFC 5077, RFC 6066, RFC 7507, RFC 8470 |
| Phạm vi tài liệu | 11 mục chuyên đề về khái niệm, luồng giao thức, toán học mật mã và phân tích bảo mật |

### Cấu trúc nội dung theo phân công (11 mục)

1. Quy trình thiết lập kết nối TLS
2. Phân tích chi tiết TLS 1.2 Handshake
3. Phân tích chi tiết TLS 1.3 Handshake
4. So sánh quá trình bắt tay giữa hai phiên bản
5. Cơ chế xác thực Client và Server
6. Quá trình tạo và sử dụng Session Key
7. Quá trình mã hóa, truyền và giải mã dữ liệu
8. Perfect Forward Secrecy (PFS)
9. Session Resumption
10. Cơ chế 0-RTT và nguy cơ Replay Attack
11. Cơ chế đóng kết nối TLS

---

## 1. Quy trình thiết lập kết nối TLS

### 1.1. Khái niệm và vị trí của TLS trong ngăn xếp mạng

TLS (Transport Layer Security) là giao thức mật mã kế thừa từ SSL (Secure Sockets Layer — các phiên bản SSL 1.0/2.0/3.0 đã bị khai tử do lỗ hổng nghiêm trọng), nằm ở ranh giới giữa tầng Giao vận (Transport Layer — TCP) và tầng Ứng dụng (Application Layer — HTTP, SMTP, IMAP, FTP...). Khi kết hợp HTTP chạy trên TLS, ta có giao thức HTTPS.

Mục tiêu bảo mật cốt lõi của một kết nối TLS gồm 3 thuộc tính (CIA + Auth):

- **Tính bí mật (Confidentiality):** Dữ liệu truyền giữa Client và Server được mã hóa đối xứng, kẻ nghe lén thụ động trên đường mạng không thể đọc được nội dung.
- **Tính toàn vẹn (Integrity):** Mỗi bản tin được gắn mã xác thực thông điệp (MAC hoặc thẻ xác thực AEAD) nhằm phát hiện mọi hành vi sửa đổi, cắt xén hoặc chèn gói tin trên đường truyền.
- **Tính xác thực (Authentication):** Đảm bảo Client đang nói chuyện đúng với Server hợp lệ (thông qua chứng chỉ số X.509 và PKI), và tùy chọn Server xác thực ngược lại Client (Mutual TLS).

### 1.2. Cấu trúc phân lớp nội tại của giao thức TLS

TLS không phải là một khối đơn nhất mà gồm 2 lớp chính phối hợp với nhau:

- **Lớp trên (Upper Sub-protocols):** Gồm Handshake Protocol (thương lượng thông số, xác thực, trao đổi khóa), Alert Protocol (báo lỗi hoặc đóng kết nối), ChangeCipherSpec Protocol (chỉ thực chất dùng ở TLS <= 1.2 để chuyển trạng thái mã hóa) và Application Data Protocol (chuyển tiếp dữ liệu ứng dụng).
- **Lớp dưới (TLS Record Protocol):** Đóng gói, phân mảnh, mã hóa và gắn thẻ xác thực cho mọi thông điệp từ lớp trên trước khi đẩy xuống TCP socket.

### 1.3. Quy trình tổng thể 4 giai đoạn của một phiên TLS

Để truyền được byte dữ liệu ứng dụng đầu tiên một cách an toàn và kết thúc phiên sạch sẽ, Client và Server trải qua 4 giai đoạn tuần tự:

- **Giai đoạn 1 — Thiết lập kết nối TCP (TCP 3-Way Handshake):** Client và Server trao đổi SYN → SYN-ACK → ACK (mất 1 RTT). TLS yêu cầu kênh truyền tin cậy, có thứ tự gói tin như TCP (với UDP phải dùng biến thể DTLS hoặc QUIC tích hợp TLS 1.3).
- **Giai đoạn 2 — Bắt tay TLS (TLS Handshake):** Hai bên thỏa thuận phiên bản TLS, bộ mã hóa (Cipher Suite), tiện ích mở rộng (SNI chọn tên miền ảo, ALPN chọn HTTP/2 hay HTTP/1.1), xác thực chứng chỉ số và tính toán khóa phiên dùng chung (Session Keys). Kết thúc bằng thông điệp Finished để chống giả mạo quá trình bắt tay.
- **Giai đoạn 3 — Truyền tải dữ liệu ứng dụng (Application Data Transfer):** Toàn bộ HTTP Request/Response được đẩy qua Record Layer, phân mảnh tối đa 16 KB/record, mã hóa đối xứng (AES-GCM hoặc ChaCha20-Poly1305) kèm bộ đếm sequence number để chống phát lại trong phiên.
- **Giai đoạn 4 — Đóng kết nối an toàn (Graceful Shutdown):** Hai bên gửi cảnh báo close_notify được mã hóa và xác thực trước khi đóng socket TCP (FIN/ACK), ngăn chặn kẻ tấn công cắt cụt luồng dữ liệu.

![Hình 1.1: Vòng đời tổng quát của một kết nối HTTPS/TLS qua 4 giai đoạn.](images/hinh_1_1_vong_doi_ket_noi_tls.png)

*Hình 1.1: Vòng đời tổng quát của một kết nối HTTPS/TLS qua 4 giai đoạn.*

---

## 2. Phân tích chi tiết TLS 1.2 Handshake (RFC 5246)

### 2.1. Đặc điểm tổng quan

TLS 1.2 (chuẩn hóa năm 2008 trong RFC 5246) là phiên bản phổ biến suốt hơn một thập kỷ trước khi TLS 1.3 ra đời. Một phiên bắt tay đầy đủ (Full Handshake) của TLS 1.2 cần 2 Round-Trip Times (2-RTT) hoàn chỉnh trước khi Client có thể gửi dữ liệu ứng dụng đầu tiên. TLS 1.2 cho phép tính linh hoạt rất cao (hỗ trợ cả RSA tĩnh, DHE, ECDHE, CBC lẫn AEAD), nhưng chính sự linh hoạt này đòi hỏi quản trị viên phải cấu hình tắt các thuật toán yếu.

### 2.2. Chi tiết từng lượt thông điệp (Flight 1 đến Flight 4)

#### Flight 1 (Client → Server): ClientHello

Client khởi xướng bắt tay bằng bản tin ClientHello ở dạng bản rõ (plaintext), gồm các trường:

- **client_version:** Phiên bản cao nhất client hỗ trợ, giá trị 0x0303 đại diện cho TLS 1.2 (vì TLS 1.0 là 0x0301, TLS 1.1 là 0x0302).
- **random (client_random):** Chuỗi 32 bytes (4 bytes Unix timestamp + 28 bytes sinh từ bộ tạo số ngẫu nhiên mật mã CSPRNG) dùng để đảm bảo tính tươi mới (freshness) cho khóa phiên.
- **session_id:** Để trống (0 byte) nếu tạo phiên mới, hoặc chứa ID cũ nếu muốn thực hiện Session Resumption.
- **cipher_suites:** Danh sách các bộ mã hóa client hỗ trợ xếp theo thứ tự ưu tiên (ví dụ TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256).
- **compression_methods:** Phương thức nén dữ liệu; hiện nay bắt buộc chỉ gửi null (0x00) nhằm vô hiệu hóa lỗ hổng CRIME.
- **extensions:** Chứa server_name (SNI) giúp server biết client đang truy cập domain nào khi nhiều website dùng chung 1 IP; supported_groups (x25519, secp256r1); signature_algorithms; alpn.

#### Flight 2 (Server → Client): ServerHello → ServerHelloDone

- **ServerHello:** Server chốt 1 phiên bản TLS, sinh server_random (32 bytes), gán session_id, chọn 1 cipher_suite duy nhất từ danh sách của client.
- **Certificate:** Server gửi chuỗi chứng chỉ số X.509 (Leaf Certificate → Intermediate CA). Lưu ý: Trong TLS 1.2, thông điệp này gửi ở dạng bản rõ (plaintext).
- **ServerKeyExchange:** Chỉ gửi khi dùng thuật toán trao đổi khóa tạm thời như DHE hoặc ECDHE (bị bỏ qua nếu dùng RSA tĩnh). Chứa khóa công khai DH tạm thời của server kèm chữ ký số (digital signature) ký bằng Private Key của chứng chỉ server trên (client_random + server_random + server_params).
- **CertificateRequest (tùy chọn):** Chỉ gửi nếu server yêu cầu xác thực hai chiều (mTLS), chỉ rõ các CA và thuật toán chữ ký được chấp nhận.
- **ServerHelloDone:** Bản tin rỗng báo hiệu server đã kết thúc lượt gửi thông số ban đầu.

#### Flight 3 (Client → Server): ClientKeyExchange → Finished

- **Certificate (tùy chọn, nếu có mTLS):** Client gửi chuỗi chứng chỉ X.509 của mình (vẫn ở dạng bản rõ — nhược điểm lộ danh tính client trong TLS 1.2).
- **ClientKeyExchange:** Thành phần quyết định pre_master_secret: nếu dùng RSA tĩnh, client tạo 48 byte ngẫu nhiên và mã hóa bằng Public Key trong chứng chỉ server; nếu dùng ECDHE, client gửi khóa công khai ECDH tạm thời của mình để cả hai bên tự tính điểm chung bí mật.
- **CertificateVerify (chỉ có ở client khi mTLS):** Client dùng Private Key tương ứng chứng chỉ của mình để ký lên toàn bộ bản băm (hash) của các thông điệp handshake trước đó nhằm chứng minh quyền sở hữu khóa bí mật.
- **ChangeCipherSpec:** Bản tin 1 byte (0x01) thuộc giao thức riêng, thông báo mọi bản ghi kể từ ngay sau đây sẽ được mã hóa và xác thực bằng khóa phiên vừa tính.
- **Finished:** Thông điệp handshake đầu tiên được mã hóa. Chứa trường verify_data (12 bytes) tính bằng hàm PRF trên master_secret và bản băm toàn bộ thông điệp bắt tay trước đó. Giúp phát hiện nếu kẻ tấn công đã sửa bất kỳ gói tin bản rõ nào (như hạ cấp Cipher Suite).

#### Flight 4 (Server → Client): ChangeCipherSpec & Finished

Server giải mã/tính toán master_secret, kiểm tra Finished của client. Nếu khớp, server gửi ChangeCipherSpec và Finished (đã mã hóa) của phía server. Sau khi client kiểm tra xong Finished từ server, quá trình bắt tay 2-RTT hoàn tất và dữ liệu HTTP bắt đầu được truyền.

![Hình 2.1: Sơ đồ tuần tự TLS 1.2 Full Handshake (2-RTT).](images/hinh_2_1_tls12_full_handshake.png)

*Hình 2.1: Sơ đồ tuần tự TLS 1.2 Full Handshake (2-RTT).*

> **Rủi ro bảo mật thường gặp nếu cấu hình TLS 1.2 chưa tối ưu**
>
> TLS 1.2 không ép buộc các chuẩn hiện đại: nếu bật bộ mã RSA tĩnh thì mất PFS; nếu bật AES-CBC dễ dính Padding Oracle (Lucky 13); nếu bật nén TLS dễ dính CRIME; nếu không dùng cơ chế TLS_FALLBACK_SCSV (RFC 7507) có thể bị ép hạ cấp xuống SSL 3.0 để khai thác POODLE.

---

## 3. Phân tích chi tiết TLS 1.3 Handshake (RFC 8446)

### 3.1. Triết lý thiết kế lại từ gốc

TLS 1.3 (chuẩn hóa tháng 8/2018 trong RFC 8446) không phải bản vá nhỏ mà là cuộc tái cấu trúc toàn diện sau bài học từ hàng loạt lỗ hổng lịch sử (BEAST, CRIME, BREACH, POODLE, FREAK, Logjam, DROWN). Ba mục tiêu lớn nhất của TLS 1.3 là: (1) Rút gọn Full Handshake còn 1-RTT, (2) Xóa sổ hoàn toàn các thuật toán yếu và bắt buộc PFS, và (3) Mã hóa tối đa thông điệp bắt tay để bảo vệ quyền riêng tư.

### 3.2. Phân tích từng bước quá trình bắt tay 1-RTT

#### Bước 1 (Client → Server): ClientHello kèm đoán trước Key Share

Thay vì chờ server chọn thuật toán trao đổi khóa rồi mới gửi khóa công khai DH như TLS 1.2, trong TLS 1.3, Client chủ động tạo sẵn cặp khóa tạm thời (Ephemeral ECDHE) cho các nhóm đường cong phổ biến nhất (thường là x25519 hoặc secp256r1) và đính kèm ngay trong extension key_share của ClientHello.

- **legacy_version:** Vẫn đặt là 0x0303 (TLS 1.2) nhằm đánh lừa các firewall/proxy cũ vốn hay ngắt gói tin nếu thấy số phiên bản lạ.
- **supported_versions extension:** Trường mới thực sự xác định phiên bản, chứa giá trị 0x0304 (TLS 1.3).
- **cipher_suites:** Chỉ còn tối đa 5 bộ mã AEAD được chuẩn hóa: TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384, TLS_CHACHA20_POLY1305_SHA256, TLS_AES_128_CCM_SHA256, TLS_AES_128_CCM_8_SHA256.
- **Các extension quan trọng khác:** supported_groups, signature_algorithms, psk_key_exchange_modes, pre_shared_key (nếu resume).

**Nhánh ngoại lệ: HelloRetryRequest (nếu Client đoán sai nhóm key_share)**

Nếu nhóm đường cong trong key_share mà client đoán không nằm trong danh sách server chấp nhận (nhưng có nhóm chung trong supported_groups), server phản hồi một thông điệp HelloRetryRequest (cấu trúc là ServerHello với giá trị random hằng số đặc biệt CF 21 AD 74 E5 9A 61 11 ...). Client sẽ gửi lại ClientHello mới chứa key_share đúng nhóm server yêu cầu — lúc này tổng độ trễ tăng lên 2-RTT.

#### Bước 2 (Server → Client): ServerHello + Khối thông điệp bắt tay ĐÃ MÃ HÓA

Khi đoán đúng key_share (xảy ra trên >99% kết nối web hiện đại), Server chỉ gửi ServerHello ở dạng bản rõ (chứa server_random, chosen_cipher_suite, supported_versions = 0x0304, và key_share của server). Ngay tại thời điểm này, cả Server và Client đều đã có đủ hai nửa (EC)DHE để tính ra Handshake Traffic Keys!

*(Tùy chọn Middlebox Compatibility Mode: Server có thể gửi 1 gói ChangeCipherSpec giả chỉ để các thiết bị mạng trung gian cũ không rớt kết nối, hoàn toàn không có ý nghĩa mật mã trong TLS 1.3.)*

Ngay sau ServerHello, toàn bộ các bản tin bắt tay tiếp theo đều được MÃ HÓA bằng server_handshake_traffic_secret:

- **EncryptedExtensions:** Chứa các extension không cần thiết cho việc giải mã ServerHello (như ALPN, SNI ack, max_fragment_length) giúp che giấu khỏi kẻ nghe lén.
- **CertificateRequest (tùy chọn):** Yêu cầu client xuất trình chứng chỉ nếu bật mTLS.
- **Certificate:** Chuỗi chứng chỉ số X.509 của server (cùng phản hồi OCSP Stapling đi kèm) — được mã hóa hoàn toàn, ngăn kẻ nghe lén thụ động đọc tên tổ chức/chứng chỉ.
- **CertificateVerify:** Chữ ký số của server dùng Private Key ký lên toàn bộ Transcript Hash (băm từ ClientHello đến Certificate) kèm chuỗi ngữ cảnh "TLS 1.3, server CertificateVerify".
- **Finished:** Mã MAC (HMAC) trên toàn bộ lịch sử handshake chứng minh tính toàn vẹn tuyệt đối.

#### Bước 3 (Client → Server): Finished và dữ liệu ứng dụng ngay lập tức (1-RTT)

Client nhận và giải mã loạt bản tin trên, xác thực chuỗi chứng chỉ X.509, kiểm tra chữ ký CertificateVerify và MAC Finished của server. Tiếp theo:

- Nếu server yêu cầu mTLS, client gửi Certificate và CertificateVerify (đều được mã hóa bằng client_handshake_traffic_secret).
- Client gửi Finished (mã hóa bằng handshake key).
- Ngay trong cùng lượt gửi đó (không cần đợi Finished phản hồi từ server), client chuyển sang khóa client_application_traffic_secret_0 và gửi luôn dữ liệu ứng dụng (HTTP Request). Do vậy tổng thời gian bắt tay chỉ mất 1-RTT.

#### Bước 4 (Hậu bắt tay — Post-Handshake Messages)

Sau khi kết nối đã thông suốt, Server có thể gửi bản tin NewSessionTicket (được mã hóa bằng Application Key) để cấp vé phiên cho các lần kết nối lại (Resumption / 0-RTT), hoặc hai bên có thể trao đổi KeyUpdate để xoay vòng khóa ứng dụng định kỳ.

![Hình 3.1: Sơ đồ tuần tự TLS 1.3 Full Handshake (1-RTT). Ký hiệu ngoặc nhọn là mã hóa bằng Handshake Key, ngoặc vuông là mã hóa bằng Application Key.](images/hinh_3_1_tls13_full_handshake.png)

*Hình 3.1: Sơ đồ tuần tự TLS 1.3 Full Handshake (1-RTT). Ký hiệu {...} là mã hóa bằng Handshake Key, [...] bằng Application Key.*

---

## 4. So sánh quá trình bắt tay giữa hai phiên bản (TLS 1.2 vs TLS 1.3)

Sự chuyển dịch từ TLS 1.2 sang TLS 1.3 giải quyết đồng thời hai bài toán vốn thường mâu thuẫn nhau trong an ninh mạng: tăng tốc độ kết nối (giảm 50% độ trễ bắt tay) và nâng cao chuẩn mực bảo mật (xóa bỏ bề mặt tấn công do cấu hình sai). Dưới đây là bảng đối chiếu chi tiết các khía cạnh kỹ thuật giữa hai phiên bản:

| Tiêu chí so sánh | TLS 1.2 (RFC 5246 - 2008) | TLS 1.3 (RFC 8446 - 2018) |
|---|---|---|
| Độ trễ Full Handshake | 2-RTT trước khi gửi được Application Data. | 1-RTT (giảm 50% độ trễ); hỗ trợ 0-RTT khi Resume. |
| Cấu trúc Cipher Suite | Gộp 4 yếu tố: KeyExchange + Auth + Bulk Cipher + MAC/Hash (hàng trăm tổ hợp, dễ cấu hình nhầm). | Tách biệt hoàn toàn: Cipher Suite chỉ còn 2 yếu tố (AEAD + HKDF Hash), chỉ có 5 bộ mã chuẩn. |
| Thuật toán bị loại bỏ | Vẫn cho phép cấu hình RSA tĩnh, DH tĩnh, RC4, 3DES, AES-CBC, MD5, SHA-1, Nén (Compression). | Loại bỏ 100% các thuật toán yếu/cũ, chỉ giữ lại AEAD (AES-GCM, ChaCha20-Poly1305, AES-CCM). |
| Perfect Forward Secrecy (PFS) | Tùy chọn (chỉ có khi chọn DHE/ECDHE; mất PFS nếu dùng RSA tĩnh). | Bắt buộc mặc định cho mọi phiên Full Handshake (xóa bỏ RSA tĩnh và DH tĩnh). |
| Quyền riêng tư (Handshake Privacy) | Server Certificate, CertificateRequest và Client Certificate gửi dạng bản rõ (plaintext). | Mọi thông điệp sau ServerHello (Certificate, Extensions, Client Cert...) đều được MÃ HÓA. |
| Xác thực Server & Client | Server chứng minh sở hữu Private Key qua ServerKeyExchange (ECDHE) hoặc giải mã PMS (RSA). CertificateVerify chỉ dùng cho Client. | Bỏ ServerKeyExchange. Thống nhất dùng CertificateVerify (ký lên Transcript Hash) cho cả Server và Client. |
| Hàm dẫn xuất khóa (KDF) | Dùng TLS PRF dựa trên P_hash (HMAC-SHA256/384). | Dùng HKDF phân tầng rõ ràng (Early Secret → Handshake Secret → Master Secret). |
| Chống tấn công hạ cấp (Downgrade) | Phụ thuộc phần lớn vào TLS_FALLBACK_SCSV (tùy chọn mở rộng). | Tích hợp sẵn vào giao thức: nhúng giá trị sentinel vào 8 byte cuối của ServerHello.random. |
| Renegotiation & Key Rotation | Hỗ trợ Renegotiation (từng gây lỗi Prefix Injection CVE-2009-3555). | Bỏ Renegotiation; thay bằng KeyUpdate (xoay khóa) và Post-Handshake Client Auth. |
| ChangeCipherSpec | Bắt buộc dùng bản tin ChangeCipherSpec để báo hiệu chuyển sang mã hóa. | Loại bỏ khỏi logic mật mã (chỉ giữ tùy chọn gửi gói giả cho tương thích middlebox). |

> **Cơ chế chống Downgrade Attack thông minh trong TLS 1.3 (RFC 8446 Section 4.1.3)**
>
> Nếu kẻ tấn công (MitM) sửa ClientHello để giả vờ client chỉ hỗ trợ TLS 1.2, Server (có hỗ trợ TLS 1.3) khi buộc phải trả lời ServerHello theo chuẩn TLS 1.2 sẽ ghi đè 8 byte cuối của ServerHello.random bằng chuỗi đặc biệt 44 4F 57 4E 47 52 44 01 ("DOWNGRD\x01"). Khi Client nhận thấy server hỗ trợ 1.3 nhưng lại bị ép về 1.2 (và chữ ký handshake bảo vệ ServerHello.random không thể bị sửa), Client lập tức phát hiện hành vi hạ cấp và ngắt kết nối bằng lỗi illegal_parameter.

---

## 5. Cơ chế xác thực Client và Server

### 5.1. Hai mô hình xác thực trong TLS

- **Xác thực một chiều (Server Authentication):** Mô hình mặc định trên Web HTTPS. Chỉ Client kiểm tra danh tính Server; Server không xác thực danh tính tầng TLS của Client (mà xác thực người dùng ở tầng ứng dụng qua mật khẩu/cookie/OAuth).
- **Xác thực hai chiều — Mutual TLS (mTLS):** Cả Client và Server đều phải xuất trình chứng chỉ X.509 và chứng minh sở hữu Private Key. Phổ biến trong kiến trúc Zero Trust, giao tiếp giữa microservices, API ngân hàng (Open Banking), VPN và thiết bị IoT.

### 5.2. Nền tảng PKI và Chuỗi tin cậy chứng chỉ X.509

Một chứng chỉ số X.509 v3 là cấu trúc dữ liệu liên kết một danh tính (tên miền trong trường Subject Alternative Name — SAN) với một Khóa công khai (Public Key), được ký xác nhận bởi một Tổ chức cấp chứng chỉ uy tín (Certificate Authority — CA). Khi xác thực đối phương, bên kiểm tra thực hiện 4 bước:

- **1. Kiểm tra Chuỗi tin cậy (Chain of Trust):** Xác minh chữ ký của Intermediate CA trên Leaf Certificate, rồi chữ ký của Root CA trên Intermediate CA, cho đến khi gặp Root CA có sẵn trong Trust Store cục bộ (hệ điều hành/trình duyệt).
- **2. Kiểm tra Thời hạn & Mục đích sử dụng:** Thời gian hiện tại phải nằm giữa NotBefore và NotAfter; trường Extended Key Usage (EKU) phải phù hợp (id-kp-serverAuth cho server hoặc id-kp-clientAuth cho client).
- **3. Kiểm tra Khớp danh tính (Hostname Verification):** Tên miền client đang truy cập phải khớp với giá trị DNS/IP trong phần mở rộng SAN của chứng chỉ server.
- **4. Kiểm tra Trạng thái thu hồi (Revocation):** Kiểm tra xem chứng chỉ có bị thu hồi trước hạn (do lộ Private Key) hay không thông qua danh sách CRL, giao thức OCSP hoặc tối ưu hơn là OCSP Stapling (Server tự lấy bằng chứng OCSP có chữ ký của CA và đính kèm ngay vào thông điệp Certificate trong TLS Handshake, giúp không tốn thêm RTT và không làm lộ cho CA biết user đang truy cập trang nào).

### 5.3. Chứng minh quyền sở hữu Private Key (Proof of Possession)

Chứng chỉ X.509 là dữ liệu công khai: bất kỳ kẻ tấn công nào cũng có thể tải chứng chỉ của ngân hàng về và gửi giả cho nạn nhân. Vì vậy, bước quyết định không phải là có chứng chỉ mà là chứng minh đang nắm giữ Private Key tương ứng:

- **Phía Server trong TLS 1.2:** Nếu dùng ECDHE/DHE, server dùng Private Key để ký lên tham số khóa tạm thời trong bản tin ServerKeyExchange. Nếu dùng RSA tĩnh, server chứng minh gián tiếp bằng cách giải mã đúng pre_master_secret để tính ra Finished hợp lệ.
- **Phía Server trong TLS 1.3:** Server gửi bản tin CertificateVerify (đã mã hóa), chứa chữ ký số ký bằng Private Key lên toàn bộ Transcript Hash của cuộc bắt tay từ đầu đến hết Certificate.
- **Phía Client trong mTLS (TLS 1.2 & TLS 1.3):** Khi nhận được CertificateRequest, Client gửi bản tin Certificate của mình kèm theo CertificateVerify (chữ ký số bằng Private Key của client lên lịch sử handshake). Điểm khác biệt lớn: ở TLS 1.2, chứng chỉ client bị gửi dạng bản rõ; còn ở TLS 1.3, cả Certificate và CertificateVerify của client đều được mã hóa — bảo vệ bí mật danh tính client trước kẻ nghe lén.

---

## 6. Quá trình tạo và sử dụng Session Key (Key Derivation)

### 6.1. Tại sao phải dẫn xuất Session Key đối xứng?

Các thuật toán mật mã bất đối xứng (RSA, ECDSA, ECDHE) đòi hỏi phép toán số lớn nên tốc độ rất chậm (chậm hơn mã hóa đối xứng từ vài trăm đến hàng nghìn lần) và không phù hợp để mã hóa luồng dữ liệu lớn. Do đó, Handshake chỉ dùng mật mã bất đối xứng để thiết lập một bí mật chung ban đầu (Shared Secret), sau đó mở rộng thành các Session Key (Khóa phiên đối xứng) riêng biệt cho từng chiều truyền (Client → Server và Server → Client) dùng trong AES-GCM hoặc ChaCha20-Poly1305.

### 6.2. Cơ chế tạo khóa trong TLS 1.2 (PRF & Key Block)

Trong RFC 5246, quá trình dẫn xuất khóa gồm 3 bước tuần tự sử dụng hàm giả ngẫu nhiên PRF (Pseudo-Random Function) dựa trên HMAC-SHA256 (hoặc HMAC-SHA384):

- **Bước 1 — Tạo Pre-Master Secret (PMS):** Từ giải mã RSA (48 bytes) hoặc tọa độ X của phép trao đổi Diffie-Hellman (ECDHE/DHE).
- **Bước 2 — Tính Master Secret (48 bytes):** Kết hợp PMS với hai chuỗi ngẫu nhiên của hai bên để chống phát lại và đảm bảo mỗi phiên đều khác nhau.
- **Bước 3 — Mở rộng thành Key Block:** Cắt tuần tự key_block thành 4 hoặc 6 thành phần cho hai chiều truyền.

![Hình 6.1: Chuỗi công thức tạo Master Secret và Key Block trong TLS 1.2.](images/hinh_6_1_master_secret_key_block_tls12.png)

*Hình 6.1: Chuỗi công thức tạo Master Secret và Key Block trong TLS 1.2.*

### 6.3. Cơ chế tạo khóa phân tầng trong TLS 1.3 (HKDF Key Schedule)

TLS 1.3 (RFC 8446 Section 7.1) thay PRF bằng chuẩn HKDF (HMAC-based Extract-and-Expand Key Derivation Function — RFC 5869), tổ chức thành đồ thị dẫn xuất 3 tầng rõ rệt. Mỗi khóa được gắn chặt với Transcript-Hash (bản băm cộng dồn các thông điệp handshake đến thời điểm đó), giúp bất kỳ thay đổi nào trên gói tin bắt tay cũng làm hai bên ra khóa khác nhau và thất bại ngay lập tức:

- **Tầng 1 — Early Secret:** Rút trích từ PSK (bằng chuỗi byte 0 nếu là Full Handshake). Sinh ra client_early_traffic_secret (nếu dùng 0-RTT) và binder_key.
- **Tầng 2 — Handshake Secret:** Kết hợp Early Secret (đã derive) với (EC)DHE Shared Secret. Sinh ra client_handshake_traffic_secret và server_handshake_traffic_secret dùng để mã hóa phần còn lại của Handshake.
- **Tầng 3 — Master Secret:** Dẫn xuất tiếp từ Handshake Secret. Sinh ra bộ khóa chính gồm: client_application_traffic_secret_0, server_application_traffic_secret_0 (mã hóa dữ liệu ứng dụng), exporter_master_secret và resumption_master_secret (dùng tạo PSK cho Session Ticket).

![Hình 6.2: Sơ đồ Key Schedule phân tầng trong TLS 1.3 (RFC 8446).](images/hinh_6_2_key_schedule_tls13.png)

*Hình 6.2: Sơ đồ Key Schedule phân tầng trong TLS 1.3 (RFC 8446).*

### 6.4. Xoay vòng khóa trong phiên sống lâu (KeyUpdate — TLS 1.3)

Với các kết nối truyền dữ liệu cực lớn (hàng gigabyte) hoặc giữ kết nối dài ngày, thuật toán AES-GCM có giới hạn an toàn về số lượng bản ghi tối đa trên một khóa. TLS 1.3 cho phép một bên gửi thông điệp KeyUpdate (đã mã hóa) để nâng cấp thế hệ khóa ứng dụng mà không cần bắt tay lại:

```
application_traffic_secret_{N+1} = HKDF-Expand-Label(application_traffic_secret_N, "traffic update", "", Hash.length)
```

Khóa cũ bị xóa ngay sau khi chuyển, đảm bảo ngay cả khóa hiện tại bị lộ trong RAM cũng không giải mã được dữ liệu trước lần KeyUpdate đó.

---

## 7. Quá trình mã hóa, truyền và giải mã dữ liệu (Record Protocol)

### 7.1. Vai trò và cấu trúc bản ghi TLS Record

TLS Record Protocol là tầng trực tiếp thực hiện đóng gói và bảo vệ dữ liệu truyền qua TCP. Dữ liệu từ tầng ứng dụng (HTTP) được cắt thành các mảnh (fragments) có kích thước tối đa 2^14 bytes (16.384 bytes / 16 KB) cho mỗi bản ghi.

- **Cấu trúc TLS 1.2 Record:** Header 5 bytes gồm ContentType (1B) + ProtocolVersion (2B: 0x0303) + Length (2B), theo sau là payload đã mã hóa.
- **Cấu trúc TLS 1.3 Record (TLSCiphertext):** Header 5 bytes bên ngoài luôn cố định opaque_type = 23 (application_data) và legacy_record_version = 0x0303 để tránh lỗi middlebox. Loại bản tin thực sự (ContentType: Handshake/Alert/AppData) được giấu vào cuối phần plaintext bên trong (TLSInnerPlaintext) kèm theo chuỗi byte 0x00 padding tùy chọn nhằm chống phân tích độ dài lưu lượng (Traffic Analysis), rồi mới đem mã hóa toàn bộ.

### 7.2. So sánh cơ chế bảo vệ cũ (MAC-then-Encrypt) và hiện đại (AEAD)

- **MAC-then-Encrypt (chế độ CBC cũ trên TLS 1.2):** Tính MAC trước → nối MAC vào sau plaintext → thêm padding cho tròn bội số khối → mã hóa AES-CBC. Cơ chế này tồn tại nhiều biến thể Padding Oracle khác nhau: (1) **SSL 3.0 POODLE (CVE-2014-3566)** khai thác việc đặc tả SSL 3.0 không xác minh nội dung các byte padding trước byte cuối, tạo oracle tất định xác suất 1/256 (không cần kênh kề thời gian); (2) **TLS POODLE (CVE-2014-8730)** xảy ra trên các máy chủ TLS 1.0–1.2 cài đặt thiếu kiểm tra toàn bộ byte padding; và (3) **Lucky 13 (CVE-2013-0169)** khai thác chênh lệch thời gian vài micro-giây khi tính HMAC trên độ dài thay đổi sau giải mã. Trong TLS 1.2, tiện ích **Encrypt-then-MAC (RFC 7366)** giúp giảm thiểu các lỗ hổng này khi bắt buộc phải dùng CBC, nhưng giải pháp chuẩn vẫn là loại bỏ hoàn toàn CBC.
- **AEAD — Authenticated Encryption with Associated Data (bắt buộc ở TLS 1.3):** Các thuật toán như AES-GCM (tối ưu trên CPU có tập lệnh phần cứng AES-NI) và ChaCha20-Poly1305 (tối ưu trên điện thoại ARM/IoT không có AES-NI) kết hợp mã hóa và tính thẻ xác thực toàn vẹn (Authentication Tag 16 bytes) trong một phép toán nguyên tử. Khi giải mã, thẻ xác thực được kiểm tra trước/đồng thời — nếu sai 1 bit, gói tin bị từ chối ngay lập tức.

### 7.3. Cơ chế tạo Nonce duy nhất từ Sequence Number

Trong mật mã AEAD (đặc biệt là AES-GCM), tái sử dụng cặp (Key, Nonce) là thảm họa mật mã học vì kẻ tấn công có thể XOR hai bản mã để triệt tiêu luồng khóa và khôi phục khóa xác thực GHASH. TLS 1.3 giải quyết triệt để vấn đề này mà không cần tốn băng thông gửi Nonce trong mỗi gói tin:

- Mỗi đầu cuối duy trì 2 bộ đếm Sequence Number (64-bit) độc lập: 1 bộ đếm cho chiều gửi, 1 bộ đếm cho chiều nhận. Khởi tạo bằng 0 khi vừa thiết lập (hoặc vừa KeyUpdate) bộ khóa mới, và tự động tăng +1 sau mỗi record. Sequence Number không bao giờ truyền qua mạng.
- Công thức tính Nonce dài 12 bytes (96-bit) cho mỗi bản ghi: `Nonce = static_write_iv XOR LeftPad_12bytes(sequence_number)`.

### 7.4. Luồng xử lý chi tiết ở bên Gửi và bên Nhận

![Hình 7.1: Quy trình mã hóa và giải mã từng Record trong TLS 1.3 AEAD.](images/hinh_7_1_ma_hoa_giai_ma_record_aead.png)

*Hình 7.1: Quy trình mã hóa và giải mã từng Record trong TLS 1.3 AEAD.*

---

## 8. Perfect Forward Secrecy (PFS)

### 8.1. Khái niệm và mô hình đe dọa "Harvest Now, Decrypt Later"

Perfect Forward Secrecy (PFS) (còn gọi là Forward Secrecy — FS) là tính chất bảo mật đảm bảo rằng ngay cả khi Khóa bí mật dài hạn (Long-term Private Key trong chứng chỉ SSL/TLS của server) bị đánh cắp hoặc rò rỉ trong tương lai, kẻ tấn công vẫn KHÔNG THỂ giải mã được các phiên giao tiếp đã được ghi âm từ quá khứ.

Trên thực tế, các tổ chức gián điệp mạng hoặc tin tặc thường triển khai chiến thuật "Harvest Now, Decrypt Later" (Thu thập hôm nay, Giải mã mai sau): chúng nghe lén và lưu trữ toàn bộ gói tin HTTPS mã hóa trên đường trục mạng; nhiều năm sau, nếu xâm nhập được vào server lấy Private Key (hoặc khai thác lỗi rò rỉ bộ nhớ như Heartbleed), chúng quay lại giải mã kho dữ liệu cũ.

### 8.2. Cơ chế hoạt động: Static RSA vs. Ephemeral Diffie-Hellman (ECDHE)

| Tiêu chí | Không có PFS (Static RSA — TLS <= 1.2) | Có PFS (DHE / ECDHE — Chuẩn hiện đại) |
|---|---|---|
| Vai trò Private Key của chứng chỉ Server | Trực tiếp dùng để giải mã pre_master_secret do Client mã hóa bằng Public Key gửi lên. | CHỈ dùng để ký xác thực (Digital Signature) lên các tham số trao đổi khóa tạm thời. |
| Khóa sinh cho mỗi phiên | Không có khóa bất đối xứng tạm thời; toàn bộ bí mật phiên phụ thuộc vào khóa dài hạn của server. | Mỗi kết nối sinh một cặp khóa (EC)DHE tạm thời (ephemeral) mới trên RAM, tính xong khóa phiên rồi XÓA NGAY. |
| Hậu quả khi lộ Private Key dài hạn | THẢM HỌA: Kẻ tấn công giải mã được toàn bộ lưu lượng HTTPS đã ghi âm trong quá khứ. | KHÔNG giải mã được dữ liệu quá khứ (chỉ có thể thực hiện tấn công MitM chủ động lên kết nối tương lai nếu chưa kịp thu hồi cert). |
| Hỗ trợ theo phiên bản | Chỉ tồn tại từ TLS 1.2 trở xuống (với các bộ mã TLS_RSA_*). | Tùy chọn trên TLS 1.2 (TLS_ECDHE_*); BẮT BUỘC trên mọi kết nối Full Handshake TLS 1.3. |

> **Lưu ý ngoại lệ tinh tế về PFS trong TLS 1.3**
>
> Mặc dù TLS 1.3 bắt buộc PFS cho mọi phiên bắt tay đầy đủ, hai ngoại lệ khi dùng Session Resumption cần lưu ý là: (1) chế độ psk_ke (chỉ dùng Pre-Shared Key mà không kết hợp ECDHE) và (2) dữ liệu 0-RTT Early Data. Nếu khóa mã hóa vé phiên (STEK) bị lộ và không xoay vòng, các gói dữ liệu thuộc 2 trường hợp này có thể bị giải mã.

---

## 9. Session Resumption (Khôi phục / Tiếp tục phiên)

### 9.1. Khái niệm và lý do cần Session Resumption

Một phiên Full Handshake tiêu tốn chi phí CPU đáng kể (tính toán chữ ký số RSA/ECDSA, xác minh chuỗi chứng chỉ X.509) và độ trễ 1–2 RTT. Khi trình duyệt mở nhiều kết nối tới cùng một tên miền (hoặc người dùng quay lại sau vài phút), Session Resumption cho phép hai bên tái sử dụng bí mật phiên đã thỏa thuận từ trước để thiết lập phiên mới bằng Abbreviated Handshake (bắt tay rút gọn) — bỏ qua bước truyền và xác thực chứng chỉ.

### 9.2. Hai cơ chế Session Resumption trong TLS 1.2

- **1. Session ID (Stateful — RFC 5246):** Ở phiên đầu tiên, Server gán một session_id (tối đa 32 bytes) và lưu trữ master_secret vào bộ nhớ RAM cục bộ. Lần kết nối sau, Client gửi lại session_id trong ClientHello. Nếu Server tìm thấy trong cache, Server bỏ qua Certificate/KeyExchange và nhảy thẳng tới ChangeCipherSpec + Finished (rút xuống 1-RTT). **Nhược điểm:** Tốn bộ nhớ RAM trên server và rất khó đồng bộ cache giữa nhiều máy chủ phía sau Load Balancer.
- **2. Session Ticket (Stateless — RFC 5077):** Để giải phóng RAM server, Server đóng gói trạng thái phiên (gồm master_secret, cipher suite, thời hạn), mã hóa và xác thực gói đó bằng một khóa bí mật nội bộ của cụm server gọi là STEK (Session Ticket Encryption Key), rồi gửi cho Client giữ dưới dạng NewSessionTicket. Lần sau, Client gửi lại vé trong extension SessionTicket. Server dùng STEK giải mã vé để khôi phục phiên mà không cần lưu bất kỳ trạng thái nào. **Rủi ro bảo mật:** Nếu admin quên xoay vòng STEK định kỳ (ví dụ vài giờ/ngày), khi STEK bị lộ sẽ làm lộ toàn bộ phiên từng dùng ticket (mất PFS).

### 9.3. Cơ chế hợp nhất bằng Pre-Shared Key (PSK) trong TLS 1.3

TLS 1.3 (RFC 8446) khai tử Session ID kiểu cũ và cơ chế RFC 5077, hợp nhất tất cả thành mô hình Pre-Shared Key (PSK):

- **Cấp phát vé hậu bắt tay:** Sau khi hoàn tất Full Handshake, Server tính resumption_master_secret và gửi một hoặc nhiều bản tin NewSessionTicket (đã mã hóa bằng Application Key). Mỗi vé có thời gian sống ticket_lifetime tối đa 7 ngày (604.800 giây) và tham số ticket_age_add ngẫu nhiên giúp che giấu thời điểm cấp vé thật.
- **Kết nối lại với hai chế độ psk_key_exchange_modes:** Client gửi ticket trong extension pre_shared_key kèm psk_binder (chữ ký HMAC chứng minh client sở hữu khóa PSK) và chọn 1 trong 2 chế độ:
  - **psk_ke (PSK-only):** Chỉ dùng PSK để sinh khóa mới. Nhanh nhưng không có PFS nếu vé/PSK bị lộ.
  - **psk_dhe_ke (PSK + ECDHE — Khuyến nghị mặc định):** Kết hợp PSK với một trao đổi khóa tạm thời (EC)DHE key_share hoàn toàn mới. Vừa tiết kiệm xác thực chứng chỉ, vừa đảm bảo trọn vẹn Perfect Forward Secrecy!

---

## 10. Cơ chế 0-RTT và nguy cơ Replay Attack

### 10.1. Khái niệm 0-RTT (Zero Round-Trip Time Early Data)

0-RTT Early Data là tính năng tối ưu hiệu năng đặc trưng của TLS 1.3 (RFC 8446 Section 2.3 & 4.2.10), cho phép Client quay lại kết nối có thể gửi ngay dữ liệu ứng dụng đã mã hóa đính kèm trong gói tin ClientHello đầu tiên mà không cần đợi Server phản hồi bất kỳ gói TLS nào (độ trễ thiết lập TLS = 0 RTT).

### 10.2. Cơ chế hoạt động của 0-RTT

- **1. Điều kiện tiên quyết:** Trong phiên trước, Server gửi NewSessionTicket có gắn extension early_data quy định max_early_data_size (số byte tối đa được phép gửi sớm).
- **2. Gửi gói 0-RTT (Flight 1):** Client tính Early Secret chỉ từ PSK, dẫn xuất `client_early_traffic_secret`, rồi gửi liền trong Flight 1: ClientHello (gồm `pre_shared_key`, `early_data`, `psk_binder`, kèm `key_share` để nâng cấp PFS cho các gói sau) + Application Data đã mã hóa (chưa gửi `EndOfEarlyData` ở bước này).
- **3. Xử lý phía Server & Kết thúc luồng 0-RTT:** Nếu chấp nhận 0-RTT, Server giải mã ticket, kiểm tra `psk_binder`, khôi phục `client_early_traffic_secret` để đọc ngay `early_data` và xác nhận lại bằng extension `early_data` trong `{EncryptedExtensions}`, sau đó gửi tiếp `{Finished}`. Theo RFC 8446 §2.3 & §4.5, **chỉ sau khi nhận được `{EncryptedExtensions}` xác nhận chấp nhận `early_data` và `{Finished}` của Server**, Client mới gửi bản tin `EndOfEarlyData` (được mã hóa bằng chính **`client_early_traffic_secret` / `Early Secret`** để báo hiệu Server chuyển khóa giải mã sang Handshake Key) ngay trước `{Finished}` của Client; nếu Server từ chối 0-RTT, Client bỏ qua dữ liệu sớm và tuyệt đối không gửi `EndOfEarlyData`.

![Hình 10.1: Luồng thiết lập và truyền dữ liệu 0-RTT trong TLS 1.3.](images/hinh_10_1_0rtt_tls13.png)

*Hình 10.1: Luồng thiết lập và truyền dữ liệu 0-RTT trong TLS 1.3. (Lưu ý kỹ thuật theo RFC 8446 §2.3 & §4.5: bản tin `EndOfEarlyData` ở cuối luồng 0-RTT được mã hóa bằng **`client_early_traffic_secret` (`Early Secret`)** chứ không phải `Handshake Key` như ký hiệu ngoặc nhọn xanh trên hình.)*

### 10.3. Nguy cơ Replay Attack (Tấn công phát lại) và giới hạn của 0-RTT

Tại sao 0-RTT bị dễ tổn thương trước Replay Attack? Khác với bắt tay 1-RTT (có ServerHello.random và key_share tươi mới từ Server tham gia sinh khóa), gói 0-RTT được mã hóa bằng client_early_traffic_secret vốn chỉ phụ thuộc vào PSK tĩnh cũ và ClientHello do một mình Client tạo ra. Hậu quả kép:

- **Mất Forward Secrecy cho dữ liệu 0-RTT:** Nếu STEK bị lộ sau này, toàn bộ dữ liệu early data bị giải mã.
- **Lỗ hổng Replay Attack:** Kẻ tấn công đứng trên đường mạng bắt trọn gói TCP/TLS chứa ClientHello + 0-RTT Early Data, rồi gửi lặp lại (replay) nguyên văn gói tin đó nhiều lần tới Server (hoặc tới các node khác trong cụm máy chủ/CDN). Vì Server chưa có tương tác trước đó trong phiên mới này và thấy ticket + psk_binder đều hợp lệ, Server giải mã và thực thi lại yêu cầu đó nhiều lần!
- **Hậu quả thực tế:** Nếu dữ liệu 0-RTT chứa yêu cầu làm thay đổi trạng thái (non-idempotent) như POST /api/transfer (chuyển khoản) hay POST /checkout (đặt hàng), nạn nhân sẽ bị chuyển tiền hoặc trừ tiền nhiều lần.

### 10.4. Lý do tầng TLS không chặn triệt để Replay và các biện pháp phòng chống

Theo RFC 8446 Section 8, để chặn tuyệt đối Replay ở tầng TLS, mọi máy chủ trong cụm phân tán toàn cầu (CDN/Cloud) phải đồng bộ trạng thái bộ nhớ mọi ClientHello theo thời gian thực — điều bất khả thi về độ trễ và khả năng mở rộng. Do đó, các chuyên gia an ninh mạng phối hợp 3 lớp phòng vệ:

- **1. Giới hạn 0-RTT chỉ cho thao tác Idempotent (Quan trọng nhất):** Chỉ cho phép ứng dụng/Reverse Proxy (Nginx, HAProxy, Cloudflare) nhận 0-RTT đối với các HTTP method an toàn không thay đổi trạng thái như GET, HEAD, OPTIONS. Với POST, PUT, DELETE, Server từ chối xử lý 0-RTT hoặc trả mã HTTP 425 Too Early (RFC 8470) để buộc Client gửi lại sau khi hoàn tất bắt tay 1-RTT.
- **2. Vé dùng 1 lần & Bộ lọc chống phát lại (Single-use Tickets / Anti-Replay Cache):** Server cấp vé dùng một lần và lưu trữ bản ghi các psk_binder / nonce đã nhận trong khoảng thời gian ngắn vào bộ nhớ đệm hoặc cấu trúc dữ liệu Bloom Filter để loại bỏ các bản sao trùng lặp.
- **3. Kiểm tra độ tươi mới của vé (Freshness Check):** So sánh obfuscated_ticket_age do Client gửi lên với đồng hồ thực của Server; chỉ chấp nhận 0-RTT nếu sai lệch nằm trong cửa sổ thời gian hẹp (thường vài giây) và định tuyến vé về cùng một vùng máy chủ (Single-zone routing).

---

## 11. Cơ chế đóng kết nối TLS

### 11.1. Bản tin close_notify và hiểm họa Truncation Attack

Trong kết nối TCP thông thường, một bên kết thúc bằng cách gửi cờ TCP FIN hoặc TCP RST. Tuy nhiên, các cờ TCP ở tầng Giao vận không được mã hóa hay xác thực bởi TLS. Nếu ứng dụng chỉ dựa vào TCP FIN để biết dữ liệu đã hết, kẻ tấn công đứng giữa có thể giả mạo gói TCP FIN giữa chừng để thực hiện Truncation Attack (Tấn công cắt cụt dữ liệu) — khiến bên nhận tưởng dữ liệu đã truyền xong trong khi thực chất phần cuối (ví dụ số tiền hoặc điều khoản hợp đồng) đã bị cắt mất.

Để chống lại điều này, TLS định nghĩa bản tin close_notify thuộc Alert Protocol (ContentType = 21) với AlertLevel = warning (1) và AlertDescription = close_notify (0). Bản tin này được mã hóa và gắn thẻ xác thực AEAD/MAC như mọi bản ghi dữ liệu khác, mang ý nghĩa cam kết: "Tôi sẽ không gửi thêm bất kỳ dữ liệu nào nữa trên kết nối này."

### 11.2. So sánh cơ chế đóng kết nối giữa TLS 1.2 và TLS 1.3

| Đặc điểm | TLS 1.2 (RFC 5246 Section 7.2.1) | TLS 1.3 (RFC 8446 Section 6.1) |
|---|---|---|
| Mô hình đóng | Đóng song công chặt (Duplex-close): Khi một bên gửi close_notify, bên kia PHẢI lập tức ngừng gửi và trả lời close_notify trước khi đóng TCP. | Hỗ trợ đóng bán phần (Half-closed): Luồng đóng chiều đi và chiều về ĐỘC LẬP nhau (khớp với TCP shutdown(SHUT_WR)). |
| Khả năng đọc tiếp sau khi gửi close_notify | Không khuyến khích / nhiều thư viện coi là đóng toàn bộ kết nối ngay lập tức. | Hoàn toàn hợp lệ: Client gửi close_notify (hết gửi request) vẫn có thể đọc tiếp dữ liệu Server đang trả về cho đến khi Server gửi close_notify. |
| Ảnh hưởng tới Session Resumption | Nếu đóng TCP đột ngột mà chưa trao đổi close_notify, RFC 5246 khuyến cáo hủy khả năng resume phiên đó. | Không ảnh hưởng tới hiệu lực của NewSessionTicket đã cấp (trừ khi đóng do Fatal Alert). |

### 11.3. Phân biệt close_notify (Warning) với Fatal Alert

- **Đóng êm đẹp (close_notify — level=warning):** Phiên kết thúc bình thường; dữ liệu nhận được trước close_notify được đảm bảo nguyên vẹn; bất kỳ dữ liệu nào đến sau close_notify đều bị bỏ qua; vé phiên (Session Ticket) vẫn có giá trị dùng lại.
- **Ngắt kết nối do lỗi nghiêm trọng (Fatal Alert — level=2):** Khi phát hiện giả mạo, sai chữ ký hoặc vi phạm giao thức (vd: bad_record_mac, handshake_failure, certificate_expired, unexpected_message), bên phát hiện gửi ngay Fatal Alert và cắt kết nối ngay lập tức, đồng thời xóa sạch toàn bộ khóa phiên và vô hiệu hóa khả năng Session Resumption của phiên lỗi đó.

---

## Tài liệu tham khảo chuẩn kỹ thuật

- RFC 5246 — The Transport Layer Security (TLS) Protocol Version 1.2 (IETF, 2008).
- RFC 8446 — The Transport Layer Security (TLS) Protocol Version 1.3 (IETF, 2018).
- RFC 5077 — Transport Layer Security (TLS) Session Resumption without Server-Side State (IETF, 2008).
- RFC 6066 — Transport Layer Security (TLS) Extensions: Extension Definitions (SNI, OCSP Stapling).
- RFC 7507 — TLS Fallback Signaling Cipher Suite Value (SCSV) for Preventing Protocol Downgrade Attacks.
- RFC 8470 — Using Early Data in HTTP (HTTP 425 Too Early & Anti-Replay Considerations).
- NIST SP 800-52 Rev. 2 — Guidelines for the Selection, Configuration, and Use of Transport Layer Security (TLS) Implementations.
