# Kiểm thử cổng sinh viên HTTPS

**Bắt đầu từ giao diện hiện tại.** Nếu SV001 đã có cả ba môn như ảnh, chạy F05 rồi dùng SV002 trong hồ sơ khác để chạy F04 và UI02. Kiểm tra Q1 trước vì dữ liệu có thể đã thay đổi. IT303 đã đầy thì đánh dấu DB01 và DB02 là Bị chặn trên bộ dữ liệu này.

[Thiết kế](../../System-Design.md) · [Cài đặt và kết quả lần chạy trước](../README.md) · [Phiếu ghi kết quả CSV](Test-Run.csv)

## Chạy tự động

Từ PowerShell tại thư mục gốc repo, sau khi [cài môi trường kiểm thử](README.md), chạy như sau.

```powershell
Set-Location implement/infra/tests
.\.venv\Scripts\python.exe -m pytest -v
```

Mở `report.html` trong thư mục vừa chạy. Pytest tự tạo lab riêng, không cần dừng campus hoặc thực hiện phần chuẩn bị thủ công. Các bài kết hợp dùng chung mã trong bảng dưới đây. Ví dụ DB01, DB02 và DB04 cùng kiểm tra một lượt đăng ký đồng thời. Xem hướng dẫn để biết phần nào còn cần đánh giá bằng mắt.

## Chuẩn bị một lượt chạy

- Dùng Ubuntu WSL 2, vào thư mục `implement` và làm theo hướng dẫn cài đặt. Mặc định dùng https://localhost. Hồ sơ A dùng SV001, hồ sơ B dùng SV002. Dùng mật khẩu riêng của mỗi tài khoản theo [hướng dẫn lab](../README.md). Dùng hai hồ sơ trình duyệt độc lập.
- Mở Network, bật Preserve log để phân biệt phản hồi 303 với trang đích 200. Ghi mã trạng thái, X-Branch và thời điểm. Chỉ lưu thông tin cần thiết, che mật khẩu, cookie và dữ liệu phiên.
- P0 là các ca cần đạt trước demo. P1 kiểm tra các luồng bổ sung và phục hồi. P2 kiểm tra trình bày. Mỗi lần chạy dùng bản sao CSV riêng, ghi môi trường, người chạy và bằng chứng theo ID.
- Chọn **Đạt** khi mọi điều kiện đúng, **Không đạt** khi có sai lệch, **Bị chặn** khi thiếu điều kiện và **Chưa chạy** nếu chưa thực hiện. Với ca nhiều nhánh, ghi từng kết quả. Không dùng kết quả cũ thay cho lần chạy mới.

### Dữ liệu và thứ tự

| Lớp | Sức chứa | Đăng ký lúc khởi tạo | Chỗ còn |
|---|---:|---|---:|
| IT101 | 30 | SV001 | 29 |
| IT205 | 25 | SV002 | 24 |
| IT303 | 1 | Chưa có | 1 |

1. Chạy ca chỉ đọc trước, đặc biệt F08. Chạy F07 riêng để tránh bị gián đoạn do chuyển chế độ.
2. Trên lab mới, chạy HA07 trước F03. Chạy F03 với IT205, sau đó UI05. Giữ IT303 cho DB01.
3. Chọn DB01 tự động kèm DB02 hoặc DB01 thủ công kèm UI03. Muốn chạy cả hai cách cần hai bộ dữ liệu mới. Sau đó chạy F04, DB04, DB03 và DB05.
4. Chạy các ca dừng dịch vụ lần lượt trên lab riêng. Chạy TLS05 cuối cùng rồi trả về portal.

Trong mọi terminal dùng để thử, khai báo hàm viết tắt `dc() { docker compose -f infra/compose.yaml "$@"; }` từ thư mục `implement`.

### Lab mới không ghi đè dữ liệu cũ

Chỉ dùng khi cần bộ dữ liệu mới và có thể tạm dừng lab hiện tại. Compose dùng chung cổng 80 và 443. Trong một terminal WSL ở thư mục implement, chạy các lệnh sau. Giữ nguyên terminal để các script cũng nhận đúng tên dự án.

```sh
dc() { docker compose -f infra/compose.yaml "$@"; }
dc ps
# Nếu dự án campus đang chạy, tạm dừng trong thời gian thử nghiệm
docker compose -p campus -f infra/compose.yaml stop
export COMPOSE_PROJECT_NAME="campusqa$(date +%s)"
echo "$COMPOSE_PROJECT_NAME"
dc up -d --build
dc logs --tail 12 lb
```

Chờ db healthy và cả hai nhánh UP. Tên dự án mới tạo volume riêng. Kết thúc lượt thử bằng các lệnh dưới. Chỉ chạy trong terminal đã đặt COMPOSE_PROJECT_NAME cho lab mới.

```sh
case "$COMPOSE_PROJECT_NAME" in
  campusqa[0-9]*) dc down && unset COMPOSE_PROJECT_NAME ;;
esac
# Nếu campus đã chạy trước khi thử
docker compose -p campus -f infra/compose.yaml start
```

Volume thử nghiệm được giữ lại. Không xóa volume dữ liệu hiện tại.

## Kịch bản chi tiết · DB01 và DB02

**Mục tiêu** — Hai sinh viên cùng chọn IT303 khi còn một chỗ. Chỉ một người có biên nhận, kể cả khi người đó gửi lại đăng ký.

**Điều kiện** — Q3 cho IT303 là 0/1. Hai nhánh UP, không có người khác sử dụng lab. Không giả định SV001 luôn thắng.

| Bước | Thao tác thủ công | Cần quan sát |
|---|---|---|
| 1 | Đăng nhập A và B. Mở /sections ở cả hai cửa sổ. | Mỗi cửa sổ hiện đúng mã sinh viên, IT303 còn 1 chỗ. |
| 2 | Giữ nguyên hai trang. Nhờ hai người cùng bấm Xác nhận đăng ký IT303 theo hiệu lệnh. | Hai POST /enrollments. Một phản hồi 200 có UUID, một phản hồi 409 báo lớp đầy. |
| 3 | Tải lại /timetable ở cả hai hồ sơ. | Chỉ người thắng thấy IT303. UUID khớp bước 2. |
| 4 | Chạy Q1 và Q3. | Một dòng IT303 đúng sinh viên và UUID. Sĩ số 1/1. Các lớp khác không đổi. |
| 5 | Mở lại /sections của người còn lại. | IT303 đã đầy. Không còn nút đăng ký cho lớp này. |

**Cách tự động** — Thay cho bước 1–2, chạy `python3 infra/check.py` một lần trên lab mới. Script đăng nhập cả hai, gửi đồng thời hai yêu cầu, gửi lại yêu cầu của người thắng, đối chiếu UUID rồi đăng xuất cả hai. Kiểm tra đầu ra có cặp 200 và 409 theo thứ tự bất kỳ, tiếp đến 200 và dòng OK kèm UUID. Đăng nhập lại để đối chiếu bước 3–5. Script kiểm tra gửi lại sau thành công, chưa mô phỏng ngắt mạng ngay sau commit.

**Sau ca** — Giữ biên nhận để chạy các ca lớp đầy và khôi phục. Nếu script dừng giữa chừng, kiểm tra Q1 trước khi thử lại. Hai lượt bấm tay có thể đến máy chủ nối tiếp nhau, nên dùng script cho phép thử đồng thời.

## Danh mục 34 ca

### Chức năng

| ID | Ưu tiên | Tình huống | Điều kiện | Thực hiện | Kết quả mong đợi |
|---|---|---|---|---|---|
| F01 | P0 | Đăng nhập | Hồ sơ A chưa đăng nhập | Mở /login, nhập SV001 và mật khẩu mẫu, bấm Đăng nhập. | POST trả 303 tới /dashboard, trang đích trả 200 và hiện SV001 cùng lịch đúng theo Q1. |
| F02 | P1 | Thông báo lỗi | Hồ sơ mới | Nhập SV001 và giá trị sai cố định SaiDemo một lần, gửi biểu mẫu. | Trang báo “Mã sinh viên hoặc mật khẩu chưa đúng.”, HTTP 401, không mở lịch. |
| F03 | P0 | Đăng ký còn chỗ | Dữ liệu mới, A chưa có IT205 | Ghi số chỗ IT205, bấm Đăng ký rồi xác nhận, ghi UUID rồi mở lịch và danh sách lớp. | Hiện thành công, lịch có IT205 cùng UUID, số chỗ giảm từ 24 xuống 23, Q1 tăng đúng một dòng. |
| F04 | P0 | Lớp đầy | IT303 có một người học | Dùng tài khoản còn lại mở lại /sections và /timetable. | IT303 hiện Đã hết chỗ, không có nút đăng ký cho lớp này và không xuất hiện trong lịch người còn lại. |
| F05 | P1 | Lớp đã đăng ký | A có IT101 | Đối chiếu IT101 ở hai màn hình, tải lại mỗi trang hai lần. | Cùng một UUID, không có nút đăng ký IT101, Q1 không đổi. |
| F06 | P0 | Đăng xuất | A đang xem lịch | Bấm Đăng xuất, sau đó mở lại /timetable từ thanh địa chỉ. | Trở về /login, không hiển thị lịch khi tải lại. |
| F07 | P1 | Hết hạn | Ghi giờ đăng nhập mới của A | Xem lịch ở phút 29 và tải lại ở phút 31, không đăng nhập lại giữa hai lần. | Lần đầu còn lịch, lần sau về /login. Thao tác xem lịch không gia hạn mốc 30 phút. |
| F08 | P0 | Lịch cá nhân | Hai hồ sơ A và B, dữ liệu mới | Mở song song hai lịch, so từng mã lớp và UUID với Q1. | A chỉ có IT101, B chỉ có IT205. Hai UUID khớp đúng sinh viên. |

### HTTPS và kết nối dữ liệu

| ID | Ưu tiên | Tình huống | Điều kiện | Thực hiện | Kết quả mong đợi |
|---|---|---|---|---|---|
| TLS01 | P0 | Chuyển hướng | Chế độ portal | Chạy hai lệnh HTTP ở mục đối chiếu bên dưới. | GET và HEAD đều trả 308 với Location là https://localhost/login. |
| TLS02 | P0 | Chưa tin cậy | Hồ sơ lab mới chưa tin chứng chỉ | Mở https://localhost/login và xem lý do cảnh báo trước khi nhập dữ liệu. | Máy khách báo chứng chỉ tự ký chưa được tin cậy. Ghi nguyên văn lý do. |
| TLS03 | P0 | Đúng tên | Có bản công khai của chứng chỉ web | Chạy lệnh HTTPS với localhost ở mục đối chiếu. | Xác minh thành công, HTTP 200, trang đăng nhập hiển thị. |
| TLS04 | P0 | Địa chỉ IP | Giữ nguyên chứng chỉ như TLS03 | Chạy lệnh HTTPS với 127.0.0.1. | Máy khách báo tên hoặc IP không khớp. Lỗi thiếu tin cậy không đủ để kết luận đạt. |
| TLS05 | P0 | Biểu mẫu đối chứng | Chế độ demo, hồ sơ trống | Theo quy trình demo bên dưới, gửi SV-DEMO một lần trên mỗi giao thức. | Cùng nhánh A, cùng thông báo Đã nhận SV-DEMO, hai mã 200, không phát hành phiên, Q1 không đổi. |
| TLS06 | P1 | Thông số kết nối | Đã mở trang đăng nhập | Ghi thời điểm, mở nhật ký nginx và apache, chọn các dòng của lượt tải trang tương ứng với mã yêu cầu trong nhật ký Portal. | Mỗi nhánh ghi phiên bản TLS 1.2 hoặc 1.3, tên bộ mã và trạng thái. Ghi giá trị quan sát riêng từng nhánh. |
| TLS07 | P0 | Chứng chỉ chung | Kết hợp HA02 và HA03 | Khi chỉ còn một nhánh hoạt động, mở kết nối mới, xem SHA-256 của chứng chỉ trong trình duyệt. Lặp lại với nhánh kia. | Hai dấu vân tay trùng nhau và trùng bản công khai trong secrets/web/cert.pem. |
| TLS08 | P0 | mTLS dữ liệu | Hai nhánh UP | Chờ hai lượt kiểm tra trạng thái, chạy Q2, ghi một dòng cho mỗi vai trò. | Có portal_a và portal_b, ssl=t, client_dn tương ứng /CN=portal_a và /CN=portal_b. Ghi phiên bản thực tế. |

### Cân bằng tải và phục hồi

| ID | Ưu tiên | Tình huống | Điều kiện | Thực hiện | Kết quả mong đợi |
|---|---|---|---|---|---|
| HA01 | P0 | Phân phối kết nối | Hai nhánh UP, không có lượt khác | Chạy lệnh HTTPS localhost bốn lần bằng bốn tiến trình curl, ghi X-Branch. | Có cả portal_a và portal_b, cả bốn phản hồi đều 200. |
| HA02 | P0 | Dừng Nginx | A đang xem lịch | Theo quy trình dừng một dịch vụ với nginx, tải lại lịch trong hồ sơ A. | Lịch và sinh viên giữ nguyên, các kết nối mới ổn định trên portal_b. |
| HA03 | P0 | Dừng Apache | Cả hai nhánh đã phục hồi | Lặp quy trình với apache, tải lại lịch A. | Lịch và sinh viên giữ nguyên, các kết nối mới ổn định trên portal_a. |
| HA04 | P1 | Dừng ứng dụng | Cả hai nhánh UP | Lần lượt thử portal_a rồi portal_b theo quy trình, phục hồi hoàn toàn giữa hai lần. | Mất portal_a thì portal_b phục vụ và ngược lại. Ghi riêng hai kết quả. |
| HA05 | P0 | Giữ phiên | Đăng nhập mới ở A | Ghi X-Branch của POST đăng nhập. Dừng web server tương ứng, mở lịch và danh sách lớp trên cùng hồ sơ. | Không phải nhập lại mật khẩu, đúng mã SV001 và các biên nhận cũ trên nhánh còn lại. |
| HA06 | P1 | Gia nhập lại | Vừa thực hiện HA02 hoặc HA03 | Khởi động lại dịch vụ, đợi log UP, thực hiện HA01. | Cả hai nhánh lại nhận kết nối thành công, không cần khởi động lại lb. |
| HA07 | P1 | DB tạm ngừng | Lab riêng, Q1 đã ghi, A mở sẵn lớp còn chỗ | Dừng db, chờ cả hai nhánh DOWN, thử đăng ký từ trang đang mở. Khởi động lại db, đợi hai nhánh UP và chạy Q1. | Không xác nhận thành công khi DB ngừng. Có thể gặp lỗi kết nối. Sau phục hồi không phát sinh đăng ký cho lượt này. |
| HA08 | P0 | Thời gian chuyển nhánh | Cả hai nhánh UP, lab riêng | Chạy python3 infra/failover.py, ghi nhánh ban đầu, nhánh thay thế và số giây. Kiểm tra lại HA01. | Có ba lượt tải lịch đúng liên tiếp trong tối đa 10 giây tính từ khi lệnh dừng hoàn tất. Script chỉ đo nhánh vừa phục vụ đăng nhập. |

### Dữ liệu

| ID | Ưu tiên | Tình huống | Điều kiện | Thực hiện | Kết quả mong đợi |
|---|---|---|---|---|---|
| DB01 | P0 | Chỗ cuối | IT303 trống, hai hồ sơ | Thực hiện kịch bản chi tiết bên dưới. | Một 200, một 409, duy nhất một dòng IT303 trong Q1. |
| DB02 | P0 | Gửi lại sau thành công | Cùng lượt DB01 tự động | Đọc kết quả lần POST thứ ba của check.py và đối chiếu UUID cuối với Q1. | Trả 200 và đúng UUID cũ, IT303 vẫn chỉ một đăng ký. |
| DB03 | P1 | Lưu bền vững | Đã có biên nhận, lab riêng | Lưu Q1, chạy dc restart db, chờ dịch vụ phục hồi rồi đối chiếu Q1 và lịch. | Toàn bộ cặp sinh viên, học phần và UUID giữ nguyên. |
| DB04 | P0 | Đối chiếu sĩ số | Sau DB01 | Chạy Q3 và so với danh sách lớp của người chưa đăng ký. | Mọi lớp có sĩ số từ 0 đến sức chứa. IT303 là 1/1. Chỗ còn lại bằng sức chứa trừ sĩ số. |
| DB05 | P1 | Phục hồi riêng | Có ít nhất một phiên đang hoạt động, không ai ghi dữ liệu | Chạy sh database/verify-restore.sh. Ghi tên DB đích, kết quả và so sĩ số với Q3. | Script kết thúc mã 0, UUID và chủ sở hữu trùng, DB đích có 0 phiên và cùng sĩ số. DB gốc vẫn phục vụ. |

### Giao diện

| ID | Ưu tiên | Tình huống | Điều kiện | Thực hiện | Kết quả mong đợi |
|---|---|---|---|---|---|
| UI01 | P1 | Bố cục | A đăng nhập | Xem /login trước đăng nhập, sau đó hai trang chính ở 360, 768 và 1440 px. | Không cuộn ngang, UUID nằm trong thẻ, điều hướng và nút bấm không chồng chữ. |
| UI02 | P1 | Trạng thái lớp | A đã lấy chỗ cuối IT303, B chỉ có IT205 | Mở danh sách lớp bằng B nếu B chưa có IT303, đối chiếu từng thẻ. | IT101 còn chỗ và có nút, IT205 hiện biên nhận, IT303 báo hết chỗ. |
| UI03 | P1 | Thông báo | Kết hợp DB01 thủ công | Chụp màn hình hai phản hồi rồi dùng liên kết quay lại. | Người thành công thấy biên nhận và mở được lịch. Người còn lại thấy Lớp đã đầy và chọn được lớp khác. |
| UI04 | P1 | Gián đoạn kết nối | Hồ sơ thử nghiệm, đã tải lịch | Dùng chế độ Offline của trình duyệt, mở danh sách lớp, bật Online và tải lại. | Khi ngoại tuyến không hiện xác nhận đăng ký mới. Khi có mạng tải lại được dữ liệu đúng. Ghi rõ lỗi do trình duyệt hay ứng dụng hiển thị. |
| UI05 | P2 | Thứ tự lịch | A có ít nhất hai lớp | Sau F03 chuyển sang lịch, so thứ và giờ với danh sách lớp. | Mỗi lớp hiện một lần, đúng thứ và khung giờ, IT101 đứng trước IT205. |

## Lệnh đối chiếu

### Q1 · Lịch và biên nhận

```sh
dc exec -T -u postgres db psql -d campus -c "
SELECT student_code, course_code, receipt_id
FROM enrollment e JOIN student s ON s.id=e.student_id
JOIN section c ON c.id=e.section_id ORDER BY 1,2;"
```

### Q2 · Kết nối của hai Portal

```sh
dc exec -T -u postgres db psql -d campus -c "
SELECT DISTINCT usename, ssl, version, client_dn
FROM pg_stat_ssl JOIN pg_stat_activity USING(pid)
WHERE usename IN ('portal_a','portal_b') ORDER BY 1;"
```

### Q3 · Sĩ số

```sh
dc exec -T -u postgres db psql -d campus -c "
SELECT course_code, count(receipt_id) AS enrolled, capacity,
       capacity-count(receipt_id) AS available
FROM section c LEFT JOIN enrollment e ON c.id=e.section_id
GROUP BY c.id ORDER BY 1;"
```

### HTTP và HTTPS

```sh
curl -sS -D - -o /dev/null http://localhost/login
curl -sSI http://localhost/login
curl -sS -D - -o /dev/null --cacert secrets/web/cert.pem https://localhost/login
curl -sS -D - -o /dev/null --cacert secrets/web/cert.pem https://127.0.0.1/login
openssl x509 -in secrets/web/cert.pem -noout -fingerprint -sha256
```

Lệnh dùng địa chỉ IP dự kiến báo lỗi xác minh tên. Đối chiếu trang đăng nhập bằng trình duyệt cho TLS03.

### Chế độ demo

Trong lab riêng, ghi Q1, chạy `MODE=demo docker compose -f infra/compose.yaml up -d`. Dùng hồ sơ trống, mở http://localhost/login rồi https://localhost/login và gửi đúng mẫu SV-DEMO trên mỗi trang. Xác nhận URL của POST đầu vẫn là HTTP. Nếu trình duyệt tự nâng cấp lên HTTPS, ghi Bị chặn cho lượt HTTP. Sau thử nghiệm, chạy `dc up -d`, đợi cả hai nhánh UP rồi đối chiếu Q1.

### Dừng một dịch vụ

1. Chọn đúng một tên trong nginx, apache, portal_a, portal_b hoặc db. Ví dụ với Nginx, chạy `dc stop nginx`. Ghi thời điểm lệnh hoàn tất.
2. Xem `dc logs --tail 15 lb`, kiểm tra kết quả ca tương ứng. Dùng kết nối mới khi đo chuyển nhánh. Nhật ký hai tầng có thể đối chiếu bằng `dc logs --since 2m nginx apache portal_a portal_b`.
3. Dù ca đạt hay lỗi, chạy `dc start nginx` với đúng tên đã dừng. Kiểm tra `dc ps`, nhật ký lb và HA01 trước khi chuyển ca.

## Đối chiếu System Design

| Nghiệm thu | Ca liên quan |
|---|---|
| WS-01 | F01, F08, HA01, HA05 |
| WS-02 | TLS02–TLS04, TLS07 |
| WS-03 | TLS05 |
| HA-01 | HA02–HA06, HA08 |
| DATA-01 | DB01, DB04 |
| DATA-02 | DB02, mới bao phủ phần gửi lại |
| DATA-03 | DB05 |

Ba chức năng *Hủy đăng ký*, *kiểm tra trùng lịch* và *đặt lại dữ liệu IT303* đã được triển khai và kiểm thử trong bộ tự động hóa mới (`test_roles.py`, `test_rules.py`); bảng 34 ca ở `Test-Run.csv` giữ phạm vi đối chiếu ban đầu trước khi mở rộng.

