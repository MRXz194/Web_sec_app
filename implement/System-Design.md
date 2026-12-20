# Giai đoạn 2 — Thiết kế cổng sinh viên với Nginx và Apache

Một sinh viên đăng nhập, xem thời khóa biểu rồi đăng ký học phần còn đúng một chỗ. Trong lúc đó, một máy chủ web tạm dừng để bảo trì. Hệ thống cần nhận ra sinh viên khi trình duyệt kết nối lại qua máy chủ còn lại, đồng thời chỉ ghi nhận một lần đăng ký.

Tình huống này nối ba câu hỏi của đồ án. Trình duyệt xác thực ai khi mở HTTPS? Dữ liệu được giải mã ở đâu? Khi kết nối TLS thay đổi, điều gì giữ cho giao dịch và phiên đăng nhập của sinh viên vẫn nhất quán?

Đây là thiết kế đề xuất cho phòng thực hành. Các tiêu chí bên dưới là kết quả mong đợi, chưa phải số liệu đo.

## 1. Kiến trúc hệ thống

### 1.1. Kiến trúc tổng thể

HAProxy chuyển mỗi kết nối HTTPS đến Nginx hoặc Apache. Máy chủ web được chọn kết thúc TLS và chuyển yêu cầu đến ứng dụng Flask tương ứng qua Unix socket. Cả hai ứng dụng kết nối đến cùng một cơ sở dữ liệu PostgreSQL bằng TLS hai chiều (mTLS).

```mermaid
flowchart TB
    browser[Web Browser] -->|HTTPS| balancer[HAProxy Load Balancer]

    subgraph web[Web Server Layer]
        nginx[Nginx Web Server]
        apache[Apache HTTP Server]
    end

    subgraph apps[Application Layer]
        app_a[Flask Application A]
        app_b[Flask Application B]
    end

    subgraph data[Database Layer]
        db[(PostgreSQL Database)]
        volume[(Persistent Volume)]
    end

    subgraph pki[Certificate Management]
        openssl[OpenSSL Toolkit]
        cert[Self-Signed Server Certificate]
        ca[Internal Certificate Authority]
        openssl -->|Generates| cert
        openssl -->|Initializes| ca
    end

    balancer -->|TLS Passthrough| nginx
    balancer -->|TLS Passthrough| apache
    nginx -->|Unix Socket A| app_a
    apache -->|Unix Socket B| app_b
    app_a -->|mTLS| db
    app_b -->|mTLS| db
    db -->|Database Files| volume

    cert -.-> web
    ca -.->|Client Certificates| apps
    ca -.->|Server Certificate| db
```

*Hình 1. Kiến trúc tổng thể của cổng sinh viên. Các mũi tên nét đứt cho biết thành phần nào sử dụng từng loại chứng chỉ.*

Nhóm dùng OpenSSL để tạo chứng chỉ tự ký chung cho hai máy chủ web và thiết lập tổ chức chứng thực nội bộ (CA). CA nội bộ cấp chứng chỉ riêng cho từng ứng dụng và PostgreSQL để hai đầu kết nối xác thực lẫn nhau. Việc cấp chứng chỉ diễn ra ngoài luồng xử lý yêu cầu của sinh viên.

### 1.2. Kiến trúc triển khai

Trình duyệt chạy trên Windows. Nhóm dùng Ubuntu trên WSL 2 để làm việc với mã nguồn và chạy Docker Compose qua Docker Desktop. Xem [danh sách công nghệ đề xuất](Tech-Stack.md) cho từng thành phần.

Sáu dịch vụ Linux gồm HAProxy, Nginx, Apache HTTP Server, hai bản ứng dụng Flask chạy bằng Gunicorn và một PostgreSQL. Hai nhánh web cùng hoạt động, dùng chung một phiên bản ứng dụng và cùng phục vụ `https://localhost`.

```mermaid
flowchart TB
    connection[/New TCP Connection/] -->|Port 443| select_backend

    subgraph lb[HAProxy Load Balancer]
        select_backend[Select Ready Backend] --> selected{Which Backend?}
        selected -->|None| close_connection[Close TCP Connection]
    end

    subgraph branch_a[Nginx + Flask A]
        tls_a[Terminate TLS] -->|Unix Socket A| read_a[Query Timetable]
    end

    subgraph branch_b[Apache + Flask B]
        tls_b[Terminate TLS] -->|Unix Socket B| read_b[Query Timetable]
    end

    selected -->|Nginx| tls_a
    selected -->|Apache| tls_b
    read_a -->|mTLS| db[(PostgreSQL Database)]
    read_b -->|mTLS| db
    db -->|Timetable Rows| render_page[Render Timetable]
    render_page --> timetable[/HTML Response/]
```

*Hình 2. Luồng tải thời khóa biểu của sinh viên đã đăng nhập. HAProxy chọn một nhánh cho mỗi kết nối TCP mới. Nếu cả hai nhánh đều chưa sẵn sàng, HAProxy đóng kết nối.*

PostgreSQL trả dữ liệu qua kết nối mTLS của ứng dụng đã gửi truy vấn. Chính ứng dụng đó tạo trang HTML ở bước `Render Timetable` và trả trang qua cùng Unix socket. Máy chủ web mã hóa phản hồi và gửi lại cho trình duyệt qua HAProxy.

[HAProxy ở chế độ TCP](https://www.haproxy.com/documentation/haproxy-configuration-tutorials/protocol-support/tcp/) phân phối **kết nối TCP mới** theo vòng tròn giữa các nhánh sẵn sàng. Trình duyệt bắt tay TLS trực tiếp với [Nginx](https://nginx.org/en/docs/http/configuring_https_servers.html) hoặc [Apache mod_ssl](https://httpd.apache.org/docs/2.4/mod/mod_ssl.html). HAProxy không cần khóa riêng của website. Nhiều yêu cầu trên một kết nối còn mở vẫn đi cùng nhánh.

| Ranh giới | Thành phần được kết nối | Dữ liệu đi qua |
|---|---|---|
| Loopback của Windows | Trình duyệt và HAProxy | Docker Desktop chuyển tiếp cổng 80 và 443 từ loopback đến HAProxy. |
| Mạng web | HAProxy, Nginx và Apache | Luồng TLS trên cổng 443 của từng máy chủ. Chính sách cổng 80 được mô tả ở mục 5. |
| Hai volume socket riêng | Nginx với Portal A, Apache với Portal B | HTTP sau giải mã. Mỗi cặp tiến trình chỉ được truy cập socket của mình. |
| Mạng dữ liệu nội bộ | Portal A, Portal B và PostgreSQL | Kết nối PostgreSQL qua mTLS trên cổng 5432. Máy chủ web không tham gia mạng này. |

[Compose](https://docs.docker.com/compose/how-tos/networking/) tách mạng web và mạng dữ liệu. Mỗi ứng dụng chỉ cần tham gia mạng dữ liệu vì [Nginx](https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_pass) và [Apache](https://httpd.apache.org/docs/2.4/mod/mod_proxy.html#proxypass) chuyển HTTP qua Unix socket. Không công bố cổng ứng dụng hay cơ sở dữ liệu ra máy chủ. Socket nằm trên volume cục bộ có quyền truy cập giới hạn. Nginx và Apache đều đọc được nội dung sau giải mã.

## 2. Chứng chỉ và phạm vi tin cậy

| Kết nối | Bên chứng minh danh tính | Chính sách đề xuất |
|---|---|---|
| Trình duyệt → Nginx hoặc Apache | Máy chủ web | Cùng chứng chỉ máy chủ tự ký do OpenSSL tạo, SAN chỉ có `DNS:localhost`. Hỗ trợ TLS 1.2 và 1.3. |
| Portal A hoặc B → PostgreSQL | PostgreSQL | Chứng chỉ máy chủ do CA nội bộ cấp, SAN khớp tên dịch vụ `db`. Ứng dụng xác minh chuỗi và tên qua `sslmode=verify-full`. |
| PostgreSQL xác thực ứng dụng trên cùng kết nối | Từng bản ứng dụng | Hai chứng chỉ máy khách khác nhau. Danh tính `portal_a` và `portal_b` khớp hai vai trò đăng nhập có cùng quyền nghiệp vụ. |

Chứng chỉ tự ký của website đáp ứng đề Web Security. CA nội bộ chỉ phục vụ tầng dữ liệu. Xác thực hai chiều ở tầng này minh họa mTLS trong Chương 5. PostgreSQL dùng xác thực bằng chứng chỉ cho hai vai trò ứng dụng và chỉ chấp nhận kết nối đã mã hóa từ mạng dữ liệu. Quyền thay đổi cấu trúc bảng thuộc vai trò triển khai riêng. Xem tài liệu PostgreSQL về [xác minh máy chủ](https://www.postgresql.org/docs/current/libpq-ssl.html) và [xác minh máy khách](https://www.postgresql.org/docs/current/ssl-tcp.html).

Hai máy chủ web dùng chung khóa riêng để giữ nguyên dấu vân tay của chứng chỉ qua mọi lượt truy cập. Đổi lại, nếu một bản sao khóa bị lộ thì phải thay khóa và chứng chỉ trên cả hai nhánh. Chỉ hai dịch vụ web được gắn khóa này ở chế độ chỉ đọc. Khóa CA nằm ngoài các dịch vụ đang chạy. Không đưa khóa riêng vào Git, image hay báo cáo.

Khi thay chứng chỉ tự ký, phân phối bản công khai mới cho máy khách lab qua kênh tin cậy, đối chiếu dấu vân tay SHA-256 và cho phép cả hai chứng chỉ trong thời gian chuyển đổi. Lần lượt rút từng nhánh khỏi luồng kết nối mới, thay cặp khóa và chứng chỉ, xác nhận sẵn sàng rồi đưa nhánh trở lại. Chỉ gỡ tin cậy chứng chỉ cũ khi cả hai nhánh đã chuyển xong. Thực hiện ba lượt bên dưới sau khi cấu hình đã ổn định.

| Lượt theo Bảng 3.3 | URL | Tin cậy chứng chỉ | Kết quả dự kiến |
|---|---|---|---|
| 1 | `https://localhost/login` | Chưa | Tên khớp, máy khách cảnh báo về độ tin cậy. |
| 2 | `https://localhost/login` | Có | Xác minh thành công, biểu mẫu hiển thị. |
| 3 | `https://127.0.0.1/login` | Có | Xác minh địa chỉ thất bại vì thiếu SAN loại IP. |

Cả hai web server dùng chứng chỉ này làm mặc định, kể cả khi máy khách truy cập bằng IP. Dùng máy khách hỗ trợ tin cậy trực tiếp chứng chỉ máy chủ và vẫn kiểm tra tên. Bỏ qua cảnh báo không chứng minh xác minh thành công. [RFC 9525, mục 6.4](https://www.rfc-editor.org/rfc/rfc9525.html#section-6.4) giải thích vì sao địa chỉ IP cần mục SAN tương ứng.

## 3. Chức năng và mô hình dữ liệu

Cổng Web-Sec có hai vai trò Student và Admin. Flask kiểm tra phiên và quyền theo Blueprint trước khi xử lý yêu cầu. Các route dùng chung có danh sách cho phép riêng. Dữ liệu mẫu có hai sinh viên, một học kỳ và một lớp còn đúng một chỗ để minh họa cập nhật đồng thời.

| Yêu cầu | Xử lý tại ứng dụng | Phản hồi |
|---|---|---|
| `GET /login`, `POST /login` | Hiển thị biểu mẫu, xác thực tài khoản mẫu và tạo phiên mới khi thành công. | Chuyển đến /dashboard cho Student, /admin cho Admin hoặc hiển thị lỗi chung. |
| `GET /timetable` | Lấy sinh viên từ phiên đã xác thực và truy vấn lịch học của người đó. | Thời khóa biểu cá nhân. |
| `GET /sections` | Đọc lịch và số chỗ còn lại của từng lớp. | Danh sách lớp ở thời điểm tải trang. |
| `POST /enrollments` | Kiểm tra phiên, mã chống CSRF và xử lý đăng ký trong một giao dịch. | Trả biên nhận hoặc thông báo lớp đã đầy. |
| `GET /dashboard`, `GET /profile`, `GET /history` | Chỉ đọc dữ liệu của sinh viên trong phiên. | Tổng quan, hồ sơ, lịch sử. |
| `GET /receipts/<uuid>`, `POST /cancel/<uuid>` | Kiểm tra chủ biên nhận và trạng thái lớp khi hủy. | Biên nhận hoặc quay về /sections. |
| `POST /password` | Đổi mật khẩu và thu hồi các phiên khác. | Quay về hồ sơ hoặc tổng quan. |
| `GET /admin/*` | Admin xem sinh viên, học phần, danh sách lớp, nhật ký và thống kê. | HTML hoặc revision dạng JSON. |
| `POST /admin/save/<kind>`, `POST /admin/demo/<op>` | Kiểm tra vai trò, CSRF, dữ liệu và ràng buộc DB. | Quay về trang quản lý tương ứng. |
| `POST /logout` | Kiểm tra mã chống CSRF, thu hồi phiên trong PostgreSQL và xóa cookie. | Chuyển về trang đăng nhập. |

```mermaid
erDiagram
    STUDENT ||--o{ APP_SESSION : opens
    STUDENT ||--o{ ENROLLMENT : makes
    SECTION ||--o{ ENROLLMENT : accepts
    STUDENT ||--o{ ACTIVITY : performs
    STUDENT ||--o| AUTH_WINDOW : limits
    SECTION o|--o{ ACTIVITY : concerns
    ACTIVITY {
        bigint id PK
        datetime happened
        uuid actor FK
        string action
        string outcome
        string request_id
        int schema_version
        string source
        jsonb detail
    }
    STUDENT {
        string role
        boolean active
        uuid id PK
        string student_code UK
        string password_hash
    }
    APP_SESSION {
        string token_hash PK
        uuid student_id FK
        datetime expires_at
    }
    SECTION {
        uuid id PK
        string course_code
        string term
        string time_slot
        int weekday
        int start_minute
        int end_minute
        int capacity
    }
    ENROLLMENT {
        uuid receipt_id PK
        uuid student_id FK
        uuid section_id FK
        datetime created_at
    }
```

*Hình 3. Một bản ghi đăng ký liên kết sinh viên với lớp học phần. Biên nhận cho phép đối chiếu lại kết quả khi phản hồi bị gián đoạn.*

Hai ứng dụng dùng chung bảng phiên. Trình duyệt giữ mã phiên ngẫu nhiên trong [cookie](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Set-Cookie) có `Secure`, `HttpOnly`, `SameSite=Lax` và `Path=/`. Cơ sở dữ liệu chỉ lưu giá trị băm của mã phiên. Với thời hạn 30 phút kể từ lúc đăng nhập, cả hai nhánh phải từ chối phiên đã hết hạn hoặc đã đăng xuất. Định danh sinh viên luôn lấy từ phiên phía máy chủ.

**Phiên đăng nhập độc lập với kết nối TLS.** Trình duyệt có thể bắt tay TLS mới với Apache và tiếp tục xem thời khóa biểu đã mở qua Nginx. Hai web server không cần chia sẻ khóa vé phiên TLS. Việc đăng nhập lại chỉ phụ thuộc vào trạng thái phiên ứng dụng còn hợp lệ.

## 4. Giao dịch khi thay đổi máy chủ web

```mermaid
sequenceDiagram
    participant B as Browser
    participant A as Nginx + Portal A
    participant P as PostgreSQL
    participant C as Apache + Portal B
    B->>A: Sign in over HTTPS
    A->>P: Create session over mTLS
    P-->>A: Session stored
    A-->>B: Set secure cookie
    Note over B,C: New TCP connection after A goes offline
    B->>C: Open timetable over HTTPS
    C->>P: Validate session and load timetable
    P-->>C: Student timetable
    C-->>B: Display timetable
    B->>C: Enroll in section
    C->>P: Begin transaction and lock section
    alt Already enrolled
        P-->>C: Return existing receipt
    else Seat available
        C->>P: Insert enrollment and commit
        P-->>C: Confirm receipt
    else Section full
        C->>P: Record rejected request and commit without enrollment
        P-->>C: No seat available
    end
    C-->>B: Show outcome
```

*Hình 4. HAProxy được lược bỏ để làm rõ hai đầu của từng kết nối. Mỗi nhánh gộp máy chủ web và ứng dụng tương ứng.*

Trong giao dịch ở mức cô lập `READ COMMITTED`, ứng dụng [khóa hàng của lớp học phần](https://www.postgresql.org/docs/current/explicit-locking.html#LOCKING-ROWS) trước khi đọc lại số chỗ. Mọi thao tác thay đổi sĩ số phải theo cùng quy tắc. Ứng dụng ưu tiên tìm đăng ký đã tồn tại và kết thúc giao dịch trước khi trả biên nhận cũ. Nếu chưa đăng ký, ứng dụng đếm số bản ghi trong câu truy vấn tiếp theo và chỉ ghi khi còn chỗ. [Ràng buộc duy nhất](https://www.postgresql.org/docs/current/ddl-constraints.html#DDL-CONSTRAINTS-UNIQUE-CONSTRAINTS) trên cặp `(student_id, section_id)` ngăn hai biên nhận cho cùng một đăng ký.

Nếu mất kết nối sau khi cơ sở dữ liệu đã xác nhận giao dịch, người dùng cần kiểm tra lại lịch hoặc biên nhận khi có kết nối. Nếu người dùng gửi lại cùng yêu cầu, ứng dụng trả biên nhận đã có. HAProxy không tự phát lại giao dịch. Hệ thống không dùng TLS 0-RTT cho các thao tác thay đổi dữ liệu.

### Dữ liệu và nhật ký

- `section.time_slot` giữ nhãn đã phát hành. PostgreSQL kiểm tra định dạng và sinh ba cột số `weekday`, `start_minute` và `end_minute`. Hai khoảng có chung mốc kết thúc và bắt đầu được phép liền nhau.
- Đăng ký lấy advisory lock dùng chung cho chỉnh sửa lịch, khóa theo sinh viên rồi khóa lớp. Sửa lịch lấy khóa độc quyền và kiểm tra lịch của người đã đăng ký. Sự kiện đăng ký và bộ đếm `registration_totals` cập nhật trong cùng transaction. Revision tính cả yêu cầu không nhận được chỗ và hủy đăng ký.
- Log truy cập JSON v1 gồm `schema_version`, `source`, `timestamp` có múi giờ, `request_id`, `status` và `elapsed_ms`. Mỗi thành phần đo thời gian tại tầng của mình. Mã request nối sự kiện web, portal và `activity` khi có ghi nghiệp vụ. Log chẩn đoán lỗi DB có thêm loại lỗi và SQLSTATE khi có. Không lưu request body hay cookie trong log.
- `activity.source` phân biệt `portal`, `enrollment` khi phục dựng biên nhận và `legacy` với bản ghi cũ. Bản ghi cũ có thể thiếu request ID. Trường `detail` giữ snapshot học phần khi ghi. Thời gian hiển thị dùng Asia/Ho_Chi_Minh.
- Student và Admin có cửa sổ xác thực dùng chung giữa hai nhánh. Mỗi tài khoản có tối đa 10 lượt trong 60 giây kể từ lượt đầu. Sau giới hạn, trả HTTP 429 và Retry-After. Phiên hết hạn sau 30 phút.

## 5. Hai chế độ vận hành

| Chế độ | Cổng 80 | Cổng 443 | Trạng thái ứng dụng |
|---|---|---|---|
| Đối chứng HTTP và HTTPS | HAProxy chuyển đến biểu mẫu đối chứng. | Hai máy chủ phục vụ cùng biểu mẫu qua HTTPS. | Chỉ chấp nhận dữ liệu giả lập, trả cùng kết quả mẫu, không phát hành cookie phiên và không ghi đăng ký. |
| Cổng sinh viên | Chuyển hướng GET và HEAD sang địa chỉ HTTPS cố định. Từ chối POST ngay tại cổng HTTP. | Hai nhánh phục vụ đầy đủ chức năng. | Phiên dùng chung, dữ liệu lưu bền vững, mTLS đến PostgreSQL. |

Chế độ cổng sinh viên là mặc định. Chế độ đối chứng dùng riêng phiên bản biểu mẫu của cùng ứng dụng trong môi trường cục bộ. Để đối chiếu công bằng, giữ nguyên đường dẫn, phương thức, nội dung mẫu và nhánh web phục vụ trong hai lượt. Tạm chỉ đưa một nhánh vào nhóm phục vụ ở chế độ đối chứng. Trạng thái tin cậy của chứng chỉ phải ổn định trước khi so sánh.

Dùng hồ sơ trình duyệt riêng cho đối chứng vì [HSTS](https://www.rfc-editor.org/rfc/rfc6797.html) hoặc chế độ tự nâng cấp HTTPS có thể làm mất lượt HTTP. Chuyển hướng sau khi nhận POST không bảo vệ được dữ liệu đã gửi. Phần minh họa chỉ dùng dữ liệu hư cấu.

## 6. Vận hành và giới hạn chịu lỗi

HAProxy sử dụng [kiểm tra trạng thái qua HTTPS](https://www.haproxy.com/documentation/haproxy-configuration-tutorials/reliability/health-checks/) riêng cho từng nhánh với tên `localhost`. Đường dẫn nội bộ `/readyz` trả thành công khi web server chuyển được yêu cầu qua socket, ứng dụng sẵn sàng và truy vấn đọc tối thiểu tới PostgreSQL thành công. HAProxy dùng bản công khai của chứng chỉ cho kết nối kiểm tra riêng. Lưu lượng từ trình duyệt vẫn đi qua ở tầng TCP.

Thông số khởi điểm đề xuất là kiểm tra mỗi 2 giây, loại nhánh sau 3 lần lỗi liên tiếp và đưa trở lại sau 2 lần thành công. Mục tiêu là phục vụ được kết nối mới qua nhánh còn lại trong 10 giây khi một nhánh dừng. Cần đo thực tế vì thời gian chờ và thời điểm phát sinh lỗi ảnh hưởng đến kết quả.

| Sự cố | Hành vi mong đợi | Giới hạn |
|---|---|---|
| Một web server hoặc Gunicorn dừng | HAProxy ngừng cấp kết nối mới cho nhánh lỗi. Phiên còn hạn dùng được ở nhánh kia. | Kết nối đang mở có thể bị ngắt. |
| PostgreSQL ngừng phục vụ | Dừng xác nhận đăng nhập và đăng ký. Hai nhánh chuyển sang trạng thái chưa sẵn sàng. | Khi không còn nhánh phục vụ, trình duyệt có thể gặp lỗi kết nối trước khi có phản hồi HTTP. |
| HAProxy, Docker Engine hoặc máy Windows dừng | Dịch vụ gián đoạn cho đến khi khôi phục. | Kiến trúc chỉ dự phòng ở tầng web và ứng dụng trên cùng một máy. |

Mỗi web server tạo mã yêu cầu mới và chuyển cho ứng dụng. Nhật ký ghi thời điểm UTC, mã yêu cầu, tên nhánh, phiên bản TLS, bộ mã đã thương lượng, mã trạng thái và độ trễ. Ứng dụng ghi thêm kết quả nghiệp vụ và mã biên nhận khi giao dịch hoàn tất. Loại bỏ nội dung biểu mẫu, cookie và khóa riêng khỏi nhật ký. Một mã yêu cầu cho phép nối bản ghi của web server với bản ghi ứng dụng.

Volume PostgreSQL giữ dữ liệu khi tạo lại container. Trước buổi demo, lưu bản sao dữ liệu mẫu ngoài vùng lưu trữ của Docker Desktop và xác nhận có thể phục hồi vào một cơ sở dữ liệu trống. Khi phục hồi, vô hiệu hóa phiên cũ và đối chiếu số đăng ký, mã biên nhận và sĩ số trước khi mở lại dịch vụ.

## 7. Tiêu chí nghiệm thu và phạm vi báo cáo

### 7.1. Tiêu chí nghiệm thu dự kiến

Ở giai đoạn 2, bản thiết kế mới dừng ở mức đề xuất. Bảng dưới đây mô tả điều kiện đạt cho từng tình huống. Nhóm chưa có kết quả đo thực tế.

| Mã | Tình huống | Điều kiện đạt |
|---|---|---|
| WS-01 | Đăng nhập trên cổng HTTPS | Hiển thị đúng lịch học. Có bản ghi phục vụ thành công tại cả hai nhánh qua các kết nối khác nhau. |
| WS-02 | Ba lượt xác minh ở mục 2 | Phân biệt được thiếu tin cậy với sai địa chỉ, giữ nguyên dấu vân tay chứng chỉ. |
| WS-03 | Cùng biểu mẫu qua HTTP và HTTPS | Hai lượt có cùng dữ liệu mẫu. Giải thích được dữ liệu hiển thị ở hai đầu và phạm vi được TLS bảo vệ. |
| HA-01 | Bảo trì một nhánh sau khi đăng nhập | Kết nối mới qua nhánh còn lại trong mục tiêu 10 giây, phiên còn hạn vẫn dùng được. |
| DATA-01 | Hai sinh viên đăng ký chỗ cuối cùng | Chỉ một đăng ký mới được xác nhận. Sĩ số không vượt sức chứa. |
| DATA-02 | Phản hồi bị mất sau khi ghi thành công | Gửi lại cùng đăng ký trả đúng mã biên nhận cũ. |
| DATA-03 | Khôi phục dữ liệu mẫu | Đối chiếu được biên nhận và sĩ số, phiên trước khi phục hồi hết hiệu lực. |

### 7.2. Báo cáo Web Security

[Chương 1 và Bảng 3.3](../Docs/Report.md) xác định các tình huống thực nghiệm. Theo [đề cương](../Docs/research/layout.md), Chương 6 mô tả kiến trúc và chức năng, Chương 7 trình bày OpenSSL cùng hai mô hình tin cậy, Chương 8 ghi kết quả thực tế và giới hạn.

### 7.3. Báo cáo Pentest

Nhóm lập [Báo cáo Pentest](../Docs/Pentest-Report.md) riêng cho đề tài *TLS/SSL Configuration Assessment of Web Servers with testssl.sh*, tuân thủ [Phạm vi & Quy tắc kiểm thử (RoE)](../Docs/Pentest-Rules-of-Engagement.md), [hướng dẫn lab thực nghiệm](README.md), [hướng dẫn testssl.sh cho cổng sinh viên](Pentest-Testssl.md) và [tài liệu tự động hóa đánh giá](infra/pentest/README.md). Công cụ được nêu trong đề là **testssl.sh**.

Cần phân biệt ranh giới giữa hai học phần: HAProxy ở chế độ TCP vòng tròn trên cổng `:443` chỉ phục vụ minh họa khả năng sẵn sàng và chuyển nhánh (HA/failover) của mô hình Web Security, **không dùng làm mục tiêu quét chính cho `testssl.sh`**. Do `testssl.sh` mở hàng chục đến hàng trăm kết nối TCP riêng lẻ trong một lượt đánh giá, việc quét qua cổng `:443` của HAProxy sẽ trộn lẫn các probe giữa Nginx và Apache vào cùng một kết quả. Vì vậy, đánh giá cấu hình TLS bằng `testssl.sh` thực hiện trên hai lớp bổ trợ:
- **Lab đối chiếu độc lập ([implement/compose.yaml](compose.yaml))**: quét trực tiếp từng máy chủ độc lập (`nginx-baseline:8443`, `apache-baseline:8444`, `nginx-hardened:9443`, `apache-hardened:9444`) để tạo đối chiếu Baseline vs. Hardened rõ ràng.
- **Đánh giá tự động trên cụm Web-Sec Portal ([implement/infra/pentest/run.py](infra/pentest/run.py))**: quét trực tiếp cấp L1 tới từng container `nginx` và `apache` qua IP nội bộ trên mạng Docker (`--ip <container_ip>`) để tránh nhiễu round-robin của HAProxy, kết hợp kiểm tra tin cậy 3 lượt, kiểm tra L3 (chuyển hướng HTTP, cờ cookie, xác thực CSRF/đăng nhập) và đối chiếu mTLS PostgreSQL.

### 7.4. Cập nhật số liệu ở giai đoạn 3

Khi triển khai ở giai đoạn 3, nhóm phải thay mọi giá trị ghi “đề xuất” hoặc “chưa chốt” trong bản thiết kế và tài liệu báo cáo bằng số liệu đo thực tế hoặc thông số đã xác nhận trên hệ thống. Với mỗi tiêu chí, ghi kết quả quan sát được và đối chiếu với điều kiện đạt. Chẳng hạn, ở HA-01, 10 giây là ngưỡng nghiệm thu. Thời gian chuyển nhánh thực tế phải được ghi riêng để so sánh với ngưỡng này.

## 8. Thứ tự triển khai ở giai đoạn 3

1. Dựng PostgreSQL, dữ liệu mẫu, chứng chỉ nội bộ và một bản Portal. Hoàn thành đăng nhập, xem lịch, đăng ký và đăng xuất.
2. Đưa Nginx vào trước Portal A, tạo chứng chỉ tự ký bằng [OpenSSL](https://docs.openssl.org/3.5/man1/openssl-req/) và hoàn thành các tình huống của Bảng 3.3.
3. Dựng Apache với Portal B từ cùng image ứng dụng. Đưa HAProxy vào phục vụ địa chỉ chung và kết nối kiểm tra trạng thái.
4. Hoàn thiện hai chế độ vận hành, nhật ký theo mã yêu cầu, khôi phục dữ liệu và các tiêu chí nghiệm thu. Ghi rõ phiên bản thực tế khi triển khai.
