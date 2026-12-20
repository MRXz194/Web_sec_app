# Hướng dẫn kiểm tra thủ công cổng sinh viên

Dùng Chrome hoặc Edge trên Windows để thao tác, Ubuntu WSL để chạy lệnh. Không cần cài pytest. Mở song song [danh sách 34 ca](Test-Cases.md) và một bản sao [phiếu kết quả](Test-Run.csv).

**Nếu SV001 đã đăng ký cả ba môn**, bạn vẫn có thể kiểm tra ngay mà không đổi dữ liệu. Mở [thời khóa biểu](https://localhost/timetable), chọn Danh sách và ghi biên nhận IT303, rồi mở **Đăng ký học phần** và so lại biên nhận. Dùng hồ sơ trình duyệt khác đăng nhập SV002. Nếu IT303 thuộc SV001, SV002 phải thấy **Đã hết chỗ** và không có IT303 trong lịch. Ghi kết quả F05 và F04. Để thử tranh chỗ cuối, dùng lab mới ở mục 2.

## 1. Chuẩn bị trình duyệt và phiếu kết quả

1. Tạo hai hồ sơ trình duyệt riêng A và B. Có thể dùng một cửa sổ thường và một cửa sổ ẩn danh. Hai cửa sổ ẩn danh cùng trình duyệt có thể dùng chung phiên.
2. A dùng `SV001`, B dùng `SV002`. Dùng mật khẩu riêng của mỗi tài khoản theo [hướng dẫn lab](../README.md). Chỉ đăng nhập qua [https://localhost/login](https://localhost/login) trong lab.
3. Nhấn **F12 → Network**, bật **Preserve log**, chọn **All**. Bấm vào một dòng để xem **Headers → General → Status Code** và **Response Headers → X-Branch**. Đọc riêng từng dòng khi trang chuyển hướng.
4. Lưu bản sao CSV theo ngày chạy. Nếu Excel hiển thị sai dấu, chọn **Data → From Text/CSV**, chọn UTF-8 và dấu phẩy. Giữ file gốc làm mẫu.

| Cột | Cách ghi |
|---|---|
| Trạng thái | Đạt, Không đạt, Bị chặn hoặc Chưa chạy |
| Kết quả thực tế | Ghi điều đã thấy, gồm mã HTTP, tên nhánh, số chỗ hoặc thời gian nếu có |
| Bằng chứng | Tên ảnh hoặc đoạn nhật ký, ví dụ `F01-login.png` |
| Mã lỗi | Điền mã theo dõi khi phát hiện sai lệch |
| Người chạy, Ngày giờ, Môi trường | Ghi người thực hiện, giờ địa phương, trình duyệt và tên dự án Compose |

Ví dụ minh họa cho F01 — “POST /login trả 303, GET /dashboard trả 200, hiển thị SV001 và IT101 trên portal_b”. Chỉ ghi Đạt sau khi đối chiếu với dữ liệu thực tế. Cắt ảnh để không lộ mật khẩu, cookie, mã phiên hoặc khóa riêng.

## 2. Chọn môi trường

Từ thư mục repo trong Ubuntu WSL, chạy các lệnh dưới đây. Nếu chưa dựng hệ thống, xem [hướng dẫn cài đặt](../README.md) trước.

```bash
cd ~/projects/Web_sec_app/implement   # chạy trong WSL 2 ext4 (tránh /mnt/c/... chứa dấu cách và NTFS 0777)
dc() { docker compose -f infra/compose.yaml "$@"; }
dc ps
dc logs --tail 12 lb
```

**Chỉ xem dữ liệu hiện tại** — Nếu sáu dịch vụ đang chạy, db healthy và cả hai nhánh đã UP, chuyển tới mục 3. Bỏ qua các bước ghi đăng ký, dừng dịch vụ và đổi chế độ nếu có người khác đang dùng hệ thống.

**Chạy đủ trên dữ liệu mới** — Lab thủ công dùng cổng 80 và 443. Chỉ thực hiện khi có thể tạm dừng dự án campus. Giữ nguyên terminal này đến hết buổi. Các lệnh sau áp dụng khi campus đang chạy như trên máy hiện tại.

```bash
docker compose -p campus -f infra/compose.yaml stop
export COMPOSE_PROJECT_NAME="campusmanual$(date +%s)"
echo "$COMPOSE_PROJECT_NAME"
dc up -d --build
dc ps
dc logs --tail 12 lb
```

Ghi tên dự án vừa in ra. Kiểm tra tên container bắt đầu bằng `campusmanual`, db healthy và HAProxy đã báo cả hai nhánh UP. Mở hồ sơ trình duyệt mới cho lab này vì địa chỉ localhost trùng với lab trước. Nếu dựng lab lỗi, quay tới mục 9 để mở lại campus.

Trong [Test-Cases.md](Test-Cases.md), tìm **Q1** để xem biên nhận, **Q2** để xem kết nối của hai Portal và **Q3** để xem sĩ số. Chạy các câu lệnh này trong chính terminal trên.

| Lớp | Người đã đăng ký khi khởi tạo | Sĩ số |
|---|---|---|
| IT101 | SV001 | 1/30 |
| IT205 | SV002 | 1/25 |
| IT303 | Chưa có | 0/1 |

## 3. Kiểm tra địa chỉ và chứng chỉ trước khi đăng nhập

**TLS01–TLS04**

1. Mở HTTPS trong hồ sơ chưa tin cậy chứng chỉ lab. Ghi lý do cảnh báo rồi đóng trang. Nếu máy đã tin cậy chứng chỉ, ghi TLS02 là Bị chặn trên máy này, không thay đổi kho tin cậy chung chỉ để tạo cảnh báo.
2. Chạy từng dòng bên dưới. Hai dòng đầu phải trả 308 và chuyển tới `https://localhost/login`. Nếu trình duyệt tự nâng cấp HTTP, dùng kết quả curl để ghi nhận phản hồi của máy chủ.
3. Với cùng chứng chỉ công khai, dòng thứ ba phải trả 200. Dòng cuối phải báo tên không khớp địa chỉ IP. Lỗi thiếu tin cậy ở dòng cuối chưa chứng minh được trường hợp sai tên.

```bash
curl -sS -D - -o /dev/null http://localhost/login
curl -sSI http://localhost/login
curl -sSI --cacert secrets/web/cert.pem https://localhost/login
curl -sSI --cacert secrets/web/cert.pem https://127.0.0.1/login
```

Để tiếp tục trên trình duyệt, dùng hồ sơ lab đã tin cậy bản chứng chỉ công khai theo [hướng dẫn cài đặt](../README.md). Không tính thao tác bỏ qua cảnh báo là xác minh thành công.

## 4. Đăng nhập, xem lịch và đăng xuất

| Mã | Thao tác | Dấu hiệu đạt |
|---|---|---|
| F02 | Ở A, nhập SV001 với mật khẩu mẫu sai `SaiDemo` một lần. | 401, hiện thông báo lỗi chung và vẫn ở trang đăng nhập. |
| F01, F08 | Đăng nhập đúng ở A và B. Đối chiếu mã sinh viên ở góc phải và lịch với Q1. | POST trả 303, trang lịch trả 200. Trên dữ liệu mới A chỉ có IT101, B chỉ có IT205. |
| F05 | A mở danh sách lớp, tải lại hai lần rồi quay về lịch. | IT101 không có nút đăng ký, biên nhận giữ nguyên. |
| F06 | B bấm Đăng xuất rồi gõ lại địa chỉ /timetable. Sau đó đăng nhập lại. | Khi chưa đăng nhập lại, trình duyệt chuyển về /login. |
| F07 | Chạy riêng với lần đăng nhập mới. Đặt hẹn giờ, tải lịch ở phút 29 rồi phút 31. | Phút 29 vẫn có lịch, phút 31 về /login. Không chuyển chế độ hoặc đăng nhập lại giữa hai lần. |

## 5. Đăng ký học phần trên lab mới

**F03, UI05** — A vào **Đăng ký học phần**, kiểm tra IT205 còn 24 chỗ rồi bấm **Đăng ký** và **Xác nhận đăng ký**. Ghi UUID trên trang thành công. Bấm **Xem thời khóa biểu**, kiểm tra IT101 thứ 2 đứng trước IT205 thứ 4. Đối chiếu UUID với Q1 và sĩ số IT205 là 2/25 với Q3.

**DB01, DB02, DB04, F04, UI02, UI03** — Giữ IT303 cho tình huống dưới đây.

1. Cả A và B mở /sections khi IT303 còn 1 chỗ. Chụp hai cửa sổ trước khi bấm.
2. Mở hộp thoại Đăng ký IT303 ở cả hai hồ sơ. Nhờ hai người bấm **Xác nhận đăng ký** gần như cùng lúc. Nếu chỉ có một người, giữ nguyên trang B, bấm A rồi bấm B mà không tải lại. Cách thứ hai kiểm tra trang hiển thị dữ liệu cũ, chưa chứng minh hai giao dịch chạy đồng thời.
3. Xem hai dòng POST /enrollments. Một lượt phải trả 200 kèm biên nhận, lượt còn lại trả 409 và hiện **Lớp đã đầy**. Không giả định trước người thắng.
4. Ngay trên trang thành công, ghi UUID rồi tải lại. Nếu trình duyệt hỏi gửi lại biểu mẫu, xác nhận một lần trên lab thử. Kiểm tra có POST mới, mã 200 và cùng UUID. Nếu không có POST mới, ghi DB02 chưa kiểm chứng. Bước này không mô phỏng mất mạng đúng lúc ghi dữ liệu.
5. Người thắng bấm **Xem thời khóa biểu**, người còn lại bấm **Chọn lớp khác**. Kiểm tra IT303 chỉ xuất hiện trong lịch người thắng. Người còn lại thấy lớp đầy và không thể bấm đăng ký.
6. Chạy Q1 và Q3. IT303 phải có đúng một UUID, sĩ số 1/1. Chụp kết quả cùng hai thông báo. Để kiểm tra đủ ba trạng thái UI02 trên một màn hình, dùng B khi A thắng và B chưa đăng ký IT101. Nếu B thắng, dùng dữ liệu hiện tại đã mô tả ở đầu tài liệu hoặc một lượt lab mới.

## 6. Bố cục và mất kết nối

- **UI01** — Nhấn Ctrl+Shift+M trong DevTools, chọn Responsive. Thử lần lượt 360, 768 và 1440 px trên trang đăng nhập, lịch và danh sách lớp. Kiểm tra chữ có dấu, UUID, nút đăng xuất và thanh điều hướng. Ghi riêng kích thước có lỗi tràn ngang hoặc chồng chữ.
- **UI04** — Khi đang xem lịch, vào Network, đổi **No throttling** thành **Offline**, rồi mở danh sách lớp. Ghi lại thông báo thực tế. Chuyển về **No throttling**, tải lại và đối chiếu lịch. Không được có xác nhận đăng ký mới.

## 7. Chuyển nhánh và duy trì phiên

**HA01, TLS06, TLS08** — Chạy lệnh dưới bốn lần để tạo bốn kết nối mới. Cần thấy cả portal_a và portal_b. Tải lại trình duyệt có thể dùng lại kết nối cũ. Xem nhật ký hai web server để ghi phiên bản TLS, bộ mã và trạng thái. Chạy Q2 để đối chiếu hai danh tính portal_a và portal_b với hai kết nối đã mã hóa.

```bash
curl -sSI --cacert secrets/web/cert.pem https://localhost/login
dc logs --since 2m nginx apache portal_a portal_b
```

**HA02–HA06, HA08, TLS07** — Chỉ thực hiện trên lab riêng. Mỗi lần thử một dịch vụ. Đăng nhập mới, ghi nhánh của POST /login và UUID trong lịch. Để kiểm tra HA05, dừng đúng nhánh vừa phục vụ đăng nhập.

| Dịch vụ dừng | Nhánh còn lại |
|---|---|
| nginx hoặc portal_a | portal_b |
| apache hoặc portal_b | portal_a |

1. Chọn tên dịch vụ, ví dụ `svc=nginx`. Chạy `dc stop "$svc"`. Bắt đầu bấm giờ ngay khi lệnh kết thúc.
2. Tải lại /timetable tới khi có ba lượt liên tiếp trả 200 qua nhánh còn lại, đúng mã sinh viên và UUID cũ. Dừng đồng hồ. Ghi số giây và đối chiếu ngưỡng 10 giây. Nếu sát ngưỡng, ghi rõ sai số do thao tác tay.
3. Khi chỉ còn một máy chủ web phục vụ, mở kết nối mới và xem chứng chỉ trong trình duyệt. Ghi SHA-256. Đối chiếu hai lượt dừng nginx và apache với `openssl x509 -in secrets/web/cert.pem -noout -fingerprint -sha256`.
4. Dù ca đạt hay lỗi, chạy `dc start "$svc"`. Đợi nhật ký lb báo UP, lặp HA01 trước khi đổi tên dịch vụ.

**HA07** — Khi còn một lớp có nút đăng ký, mở sẵn lớp đó và ghi Q1. Chạy `dc stop db`, chờ `dc logs --tail 12 lb` báo cả hai nhánh DOWN. Bấm đăng ký từ trang đang mở. Không được có xác nhận thành công. Chạy ngay `dc start db`, chờ hai nhánh UP và đối chiếu Q1 trước khi thao tác tiếp. Không gửi lại biểu mẫu sau phục hồi.

## 8. Dữ liệu và biểu mẫu đối chứng

- **DB03** — Lưu Q1, chạy `dc restart db`, chờ hai nhánh UP rồi so lại Q1 và lịch. Mỗi mã sinh viên, mã môn và UUID phải giữ nguyên.
- **DB05** — Khi có phiên đang hoạt động và không có người ghi dữ liệu, chạy `sh database/verify-restore.sh`. Đây là bước dùng tiện ích phục hồi có sẵn. Ghi tên DB đích từ dòng Verified và đối chiếu sĩ số với Q3. Script so biên nhận và xác nhận DB đích có 0 phiên. File sao lưu nằm trong secrets.
- **TLS05** — Làm cuối cùng. Ghi Q1, chạy `MODE=demo docker compose -f infra/compose.yaml up -d`. Dùng hồ sơ trống, mở lần lượt http://localhost/login và https://localhost/login. Chỉ gửi mẫu SV-DEMO. Trong Network, kiểm tra hai URL thực tế, cùng nhánh portal_a, hai mã 200, cùng thông báo và không có Set-Cookie. Nếu trình duyệt tự chuyển cả hai sang HTTPS, ghi Bị chặn. Chạy `dc up -d` để về chế độ portal rồi so lại Q1.

## 9. Kết thúc

Nếu đã tạo lab riêng ở mục 2, chạy đoạn dưới trong cùng terminal. Lệnh giữ volume thử và chỉ dừng dự án có tên bắt đầu bằng campusmanual. Nếu biến tên dự án bị mất, đối chiếu `docker compose ls` với tên đã ghi ở mục 2 trước khi tiếp tục.

```bash
case "$COMPOSE_PROJECT_NAME" in
  campusmanual[0-9]*)
    dc down && unset COMPOSE_PROJECT_NAME &&
      docker compose -p campus -f infra/compose.yaml start
    ;;
  *) echo "Không nhận diện được lab thủ công. Kiểm tra lại tên dự án." ;;
esac
docker compose -p campus -f infra/compose.yaml ps
```

Kiểm tra sáu dịch vụ chính đã chạy, mở lại trang đăng nhập trên hồ sơ ban đầu, lưu phiếu CSV và ảnh theo mã ca. Với ca chưa đủ điều kiện, ghi rõ bước bị chặn để người sau có thể chạy tiếp.
