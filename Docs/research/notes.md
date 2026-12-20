# Ghi chú trình bày báo cáo SSL/TLS

Nhóm dùng [layout.md](layout.md) để xác định nội dung và số trang từng chương. Khi viết tiếng Anh, tham khảo cách người 4 dùng ví dụ trong [SSL/TLS Applications and Security](SSL-TLS-Applications-Security/SSL-TLS-Applications-Security.md) và cách chuyển ý trong [Introduction](../Report.md#1-introduction).

## Cách trình bày tài liệu Markdown

Người đọc nên biết tài liệu giải quyết vấn đề gì ngay trong đoạn mở đầu. Với [bản thiết kế hệ thống](../../implement/System-Design.md), hãy nêu tình huống sinh viên đang đăng ký học phần khi một máy chủ dừng hoạt động. Từ đó, giải thích cách hệ thống giữ phiên đăng nhập và tránh ghi nhận hai lần.

### Bố cục và phân cấp

- Với tài liệu độc lập, dùng một tiêu đề `#` cho toàn tệp, `##` cho phần chính và `###` cho mục con. Đi từng cấp và đặt một dòng trống trước, sau mỗi tiêu đề. Riêng [Report.md](../Report.md) dùng `#` cho từng chương theo đề cương.
- Đặt tiêu đề theo điều người đọc cần tìm. Chẳng hạn, “Duy trì phiên khi đổi máy chủ” cụ thể hơn “Xử lý nâng cao”.
- Mỗi đoạn trình bày một ý. Khi giải thích một quyết định thiết kế, nêu lựa chọn, lý do và giới hạn. Khi báo cáo kết quả, nêu điều kiện, quan sát và kết luận có thể rút ra.
- Với tệp dài, đặt mục lục liên kết đến các phần chính sau đoạn mở đầu. Kiểm tra lại liên kết khi đổi tên hoặc đánh số lại tiêu đề.

### Chọn cách trình bày

| Nội dung | Cách trình bày | Ví dụ trong dự án |
|---|---|---|
| Các ý ngang hàng | Danh sách dùng dấu `-` | Thành phần của hệ thống |
| Các bước có thứ tự | Danh sách đánh số | Trình tự triển khai |
| Các trường hợp có cùng tiêu chí | Bảng có tiêu đề cột và đơn vị đo | Thời gian chuyển nhánh (giây) |
| Quan hệ giữa thành phần | Sơ đồ kiến trúc | Trình duyệt, HAProxy và hai máy chủ web |
| Trao đổi theo thời gian | Sơ đồ tuần tự | Quá trình đăng nhập và tải lịch học |
| Chi tiết cần kiểm tra trước khi nộp | Danh sách dùng `- [ ]` | Liên kết, chú thích hình, số liệu |

Giữ bảng đủ hẹp để đọc trên màn hình nhỏ. Nếu một ô cần cả đoạn giải thích, chuyển phần giải thích xuống dưới bảng. Tách các khối văn bản, bảng, danh sách và sơ đồ bằng một dòng trống.

### Chữ, mã nguồn và hình minh họa

- Dùng **chữ đậm** cho ý chính cần tìm nhanh, *chữ nghiêng* cho chú thích hình. Đặt tên tệp, biến, đường dẫn và giá trị chính xác trong dấu nháy ngược, chẳng hạn `System-Design.md`, `/login` và `localhost`.
- Đặt mã nhiều dòng trong khối có nhãn ngôn ngữ như `yaml`, `json` hoặc `mermaid`. Tách kết quả thực thi sang khối `text` để người đọc biết phần nào cần sao chép.
- Dùng liên kết có tên mô tả đích đến, chẳng hạn `[Đề cương báo cáo](layout.md)`. Với tệp trong dự án, tính đường dẫn tương đối từ tệp đang viết để liên kết dùng được trên máy khác.
- Giới thiệu mục đích của hình trước khi chèn. Với ảnh, viết văn bản thay thế mô tả thông tin chính. Dưới hình, đánh số và nêu điều đáng chú ý. Với Mermaid, áp dụng [quy tắc sơ đồ](#quy-tắc-sơ-đồ-mermaid) bên dưới.

### Mẫu cho một mục thiết kế

Đoạn Markdown dưới đây minh họa cách tách quyết định thiết kế, mục tiêu và kết quả đo. Có thể sao chép vào một tài liệu độc lập rồi thay nội dung theo chủ đề.

````markdown
## Duy trì phiên khi đổi máy chủ

Sinh viên cần tiếp tục xem thời khóa biểu khi một máy chủ web dừng bảo trì.
Hai bản ứng dụng cùng đọc phiên đăng nhập từ PostgreSQL. Nếu PostgreSQL
ngừng phục vụ, cả hai bản đều mất khả năng xác minh phiên.

### Luồng xử lý

```mermaid
flowchart LR
    session{Valid Session?} -->|Yes| load[Load Timetable]
    session -->|No| login[Show Login Form]
```

*Hình 1. Ứng dụng xác minh phiên trước khi tải thời khóa biểu.*

### Tiêu chí nghiệm thu

| Tiêu chí | Mục tiêu | Kết quả thực tế |
|---|---|---|
| Thời gian chuyển nhánh | Tối đa 10 giây | Chưa đo |
| Phiên còn hạn | Sinh viên tiếp tục xem lịch | Chưa kiểm tra |
````

### Kiểm tra trước khi chia sẻ

- [ ] Đọc riêng các tiêu đề vẫn hiểu được mạch nội dung.
- [ ] Mở bản xem trước để kiểm tra bảng, khối mã, dấu tiếng Việt và đường nối trên sơ đồ.
- [ ] Mở thử liên kết nội bộ, kiểm tra đường dẫn ảnh và đối chiếu số hình với phần mô tả.
- [ ] Phân biệt số liệu đã đo với mục tiêu thiết kế. Đặt nguồn gần nhận định cần dẫn chứng.

## Văn phong tiếng Anh

- Viết tự nhiên, dễ hiểu, phù hợp với báo cáo học thuật. Ưu tiên câu ngắn, mỗi câu diễn đạt một ý chính.
- Mỗi đoạn tập trung vào một chủ đề. Có thể bắt đầu bằng tình huống quen thuộc, sau đó giải thích cơ chế và liên hệ với vấn đề đang xét.
- Nối câu bằng cách nhắc lại ý chính của câu trước. Dùng *however* khi có sự tương phản, *then* khi mô tả trình tự và *as a result* khi nêu hệ quả. Tránh ghép nhiều mệnh đề chỉ để thêm từ nối.
- Hạn chế *I*, *we* và *our*. Ưu tiên chủ ngữ cụ thể như *the browser*, *the server* hoặc *the first test*. Giữ câu chủ động khi có thể.
- Viết đầy đủ thuật ngữ ở lần xuất hiện đầu tiên, chẳng hạn *Transport Layer Security (TLS)*. Dùng nhất quán tên gọi và chữ viết tắt trong các phần sau.

Dưới đây là ví dụ chuyển ý khi mô tả quá trình bắt tay TLS.

> During the handshake, the browser and server establish shared keys. The record layer then uses these keys to protect each message.

Cụm *these keys* nối hai câu bằng chính đối tượng đang được giải thích. Từ *then* cho biết bước nào diễn ra tiếp theo.

## Bố cục và trích dẫn

- Dùng Cambria 11 pt cho nội dung và bảng khi dàn trang. Ưu tiên sơ đồ gốc của nhóm nếu phù hợp với nội dung. Kiểm tra độ rõ của chữ trong hình ở kích thước in thực tế.
- Viết các chương trong một tệp [Report.md](../Report.md). Dùng `#` cho tên chương và `##` cho mục con. Giữ tên và số thứ tự theo đề cương. Lưu hình trong `Docs/research/images/`.
- Không mở đầu đoạn văn hoặc mục danh sách bằng nhãn in đậm như “Exchanging public keys.” Viết thẳng vào nội dung. Khi cần tách một chủ đề riêng, dùng tiêu đề cấp ba (`###`) trên một dòng riêng.
- Mỗi mục ở bất kỳ cấp nào đều phải có ít nhất hai mục con trực tiếp hoặc không có mục con nào. Nếu chỉ có một ý, viết thành đoạn văn trong mục cha. Khi chia mục, đánh số theo cấp, chẳng hạn `3.3.1` và `3.3.2` trong mục `3.3`.
- Phần nội dung chính dài 30 trang, tính cả hình, bảng, cấu hình và ảnh minh họa. Bìa, mục lục và tài liệu tham khảo nằm ngoài 30 trang.
- Dùng bảng khi cần so sánh và sơ đồ khi cần diễn tả trình tự. Chú thích nên chỉ rõ điều người đọc cần quan sát.
- Đối chiếu thông tin kỹ thuật với tài liệu nghiên cứu trong `Docs/research/`, RFC và tài liệu chính thức của công cụ. Phân biệt kết quả dự kiến với những gì đã quan sát được trong thử nghiệm.
- Đặt trích dẫn dạng `[1]`, `[2]` gần nhận định cần dẫn nguồn. Khi ghép báo cáo, đánh số theo thứ tự xuất hiện và dùng lại số cũ nếu nguồn đã được trích dẫn.
- Mỗi nguồn xuất hiện một lần trong danh mục chung, kèm tác giả hoặc tổ chức, tên tài liệu, năm xuất bản, mã tiêu chuẩn nếu có và URL trực tiếp.

## Quy tắc sơ đồ Mermaid

- Viết nhãn bằng tiếng Anh kỹ thuật ngắn gọn. Ưu tiên từ 2 đến 5 từ cho mỗi nút.
- Dùng động từ và danh từ cho bước xử lý, cụm danh từ cho dữ liệu, tính từ hoặc cụm tính từ cho trạng thái.
- Viết điều kiện dưới dạng câu hỏi ngắn hoặc biểu thức logic rõ ràng. Ghi nhãn các nhánh bằng Yes/No, True/False hoặc giá trị cụ thể, và bảo đảm mỗi nhánh đều có điểm đến hợp lệ.
- Đặt tên subgraph bằng cụm danh từ mô tả nội dung. Mỗi nút xử lý chỉ thể hiện một hành động chính.
- Tổ chức luồng điều khiển theo trình tự, điều kiện, lựa chọn hoặc vòng lặp. Với luồng dữ liệu, phân biệt rõ đầu vào, xử lý, đầu ra và lưu trữ.
- Dùng thuật ngữ, chữ hoa và ký hiệu nhất quán. Hạn chế đường giao nhau, nút không cần thiết, nhãn mơ hồ và diễn đạt dài dòng.

## Yêu cầu riêng cho Introduction

Trang 1 có đúng 300 từ tiếng Anh trong phần thân bài. Không tính tiêu đề, ký hiệu trích dẫn và dòng khai báo liên kết Markdown. Khi kiểm tra, đếm các từ cách nhau bằng khoảng trắng. Các cụm như `SSL/TLS` và `self-signed` lần lượt được tính là một từ.

| Mục | Nội dung cần có |
|---|---|
| 1.1 Background and Motivation | Minh họa rủi ro khi gửi dữ liệu qua HTTP. Giới thiệu SSL, giải thích TLS kế thừa SSL và làm rõ vai trò của TLS trong HTTPS. |
| 1.2 Project Objectives | Nêu mục tiêu nghiên cứu kiến trúc, hoạt động và ứng dụng của SSL/TLS. Giới thiệu website HTTPS mẫu, chứng chỉ tự ký tạo bằng OpenSSL và mục tiêu đánh giá. |
| 1.3 Scope and Methodology | Xác định phạm vi TLS 1.2 và TLS 1.3. Mô tả môi trường cục bộ và cách so sánh cùng một yêu cầu qua HTTP và HTTPS. Tách kiểm tra độ tin cậy của chứng chỉ khỏi kiểm tra tên máy chủ. |

## Kiểm tra trước khi ghép bài

- [ ] Đúng tên mục, đúng phạm vi và số trang theo đề cương.
- [ ] Không có mục nào chỉ có một mục con trực tiếp.
- [ ] Các đoạn nối ý tự nhiên, không lặp cách mở câu bằng *We* hoặc *The study*.
- [ ] Thuật ngữ, số trích dẫn và liên kết nhất quán giữa các chương.
- [ ] Hình, bảng và trích dẫn hiển thị đúng sau khi kết xuất Markdown.
- [ ] Riêng Introduction vẫn đủ 300 từ sau lần sửa cuối.
