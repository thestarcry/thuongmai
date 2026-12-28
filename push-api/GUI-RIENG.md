# Tùy chọn gửi riêng theo chuyến

Dành cho backend PHP 8 và Node 24. Bắt đầu sau khi xong mục 04 trong README gốc. Cấu hình này độc lập với abc-thong-bao.php. Muốn bật trên app, thêm cờ --dart-define=ABC_TRIP_API=true cùng --dart-define=ABC_PUSH=true ở dòng build workflow tương ứng sau khi hoàn tất máy chủ. Phần dưới giữ số thứ tự của quy trình API riêng.

## 05 · Cài API thông báo trên máy chủ

Mẫu triển khai dùng một VPS Linux có Nginx và PHP của abc.vn trên cùng máy với Node. API lắng nghe ở `127.0.0.1:8787`. Điện thoại chỉ kết nối phần đăng ký thiết bị qua HTTPS. Hai đường dẫn gửi và ghép chuyến chỉ dành cho phần mềm nội bộ trên máy chủ.

### Bước A · Tạo quyền gửi Firebase

1. Vào [Google Cloud IAM → Service Accounts](https://console.cloud.google.com/iam-admin/serviceaccounts), chọn dự án đã tạo khi tạo Firebase. Tạo tài khoản dịch vụ riêng, ví dụ `abc-trips-sender`. Chỉ cấp quyền cần để gửi, chẳng hạn vai trò **Firebase Cloud Messaging API Admin** (`roles/firebasecloudmessaging.admin`) có quyền `cloudmessaging.messages.create` ở dự án đích. Không cấp Owner.
2. Nếu máy chủ đã gắn danh tính dịch vụ của Google Cloud, cho phép dùng Application Default Credentials và bỏ hẳn dòng `GOOGLE_APPLICATION_CREDENTIALS` trong tệp môi trường. Với VPS riêng cho phép dùng khóa JSON, trong **Keys → Add key → Create new key → JSON**, tải khóa về đúng một lần và chuyển qua kênh an toàn. Nếu tổ chức cấm tạo khóa, nhờ quản trị viên cấu hình danh tính dịch vụ thay vì tắt chính sách.
3. Kiểm tra `project_id` của tệp máy chủ khớp Project ID khi tạo Firebase, trừ khi đã thiết lập phân quyền liên dự án. Đây là tệp có `private_key` và `client_email`. Không dùng `google-services.json` của Android trong biến này.

### Bước B · Đưa mã và cấu hình lên VPS

Cài [Node.js 24](https://nodejs.org/en/download), npm, OpenSSL. Chạy `node -v` và `command -v node`. Ví dụ sau bắt đầu tại thư mục đã giải nén, bằng tài khoản có quyền sudo. Thay đường dẫn tệp khóa trong lệnh `install`. Nếu máy đã có user `abctrips`, bỏ qua lệnh tạo user. Không chép bất kỳ tệp nào trong `push-api` vào webroot.

```bash
node -v
command -v node
sudo useradd --system --user-group --home-dir /srv/abc-trips --shell /usr/sbin/nologin abctrips
sudo install -d -m 0755 /srv/abc-trips/push-api
sudo cp -R push-api/. /srv/abc-trips/push-api/
sudo chown -R abctrips:abctrips /srv/abc-trips/push-api
cd /srv/abc-trips/push-api
sudo -u abctrips npm ci --omit=dev
sudo -u abctrips npm test
sudo install -d -m 0750 -o root -g abctrips /etc/abc-trips
sudo install -m 0640 -o root -g abctrips /DUONG_DAN_AN_TOAN/khoa-firebase.json /etc/abc-trips/firebase-admin.json
sudo install -m 0640 -o root -g abctrips config.env.example /etc/abc-trips/config.env
openssl rand -hex 32
sudoedit /etc/abc-trips/config.env
```

Lệnh OpenSSL tạo 64 ký tự hệ hex viết thường. Lưu giá trị trong kho bí mật và điền vào `ADMIN_KEY`. Chỉ tạo lại khi chủ động đổi khóa, đồng thời cập nhật PHP. Nội dung tệp cấu hình sau khi thay các chỗ viết hoa sẽ có dạng sau.

```ini
FIREBASE_PROJECT_ID=PROJECT_ID_THUC_TE
GOOGLE_APPLICATION_CREDENTIALS=/etc/abc-trips/firebase-admin.json
ADMIN_KEY=KHOA_64_KY_TU_HEX
PORT=8787
DB_FILE=/var/lib/abc-trips/trips.sqlite
```

Nếu lệnh `command -v node` khác `/usr/bin/node`, sửa `ExecStart` trong bản sao `abc-trips.service` để trỏ đúng Node 24 cài toàn hệ thống. Dịch vụ có `ProtectHome=true`, nên Node cài riêng trong thư mục home thường không chạy được. Systemd tự tạo thư mục lưu SQLite qua `StateDirectory`.

```bash
cd /srv/abc-trips/push-api
sudo install -m 0644 abc-trips.service /etc/systemd/system/abc-trips.service
sudo systemctl daemon-reload
sudo systemctl enable --now abc-trips
sudo systemctl status abc-trips --no-pager
curl -fsS http://127.0.0.1:8787/v1/health
```

Kết quả mong đợi là `{"ok":true}`. Bước này xác nhận tiến trình HTTP đang chạy. Khóa gửi Firebase được kiểm tra khi thực hiện `dryRun` tại mục 07. Nếu thay tệp môi trường, dùng `sudo systemctl restart abc-trips`. Xem lỗi bằng `sudo journalctl -u abc-trips -n 60 --no-pager`.

### Bước C · Công khai đúng nhóm API cho điện thoại

Trong `website/nginx.example.conf` có sẵn mẫu cho tên miền. Sao lưu cấu hình Nginx hiện có, lấy riêng dòng `limit_req_zone` bỏ ký hiệu chú thích và đặt trong khối `http`. Đặt các khối `location` vào `server` HTTPS của abc.vn. Đổi `root` theo thư mục web thực tế. Không thay toàn bộ cấu hình website bằng tệp mẫu.

- URL ngoài `https://abc.vn/abc-trips-api/v1/devices/<id>` được chuyển thành `http://127.0.0.1:8787/v1/devices/<id>`. Cho phép thêm đuôi `/ticket`. Giữ header Authorization, cho phép PUT, DELETE và POST qua CDN hoặc tường lửa. Bỏ cache cho nhóm đường dẫn này.
- Giữ cổng 8787 chỉ trên loopback. Chặn từ Internet mọi yêu cầu tới `/v1/send`, `/v1/bookings/bind` và các đường dẫn nội bộ. Nếu dùng CDN, cấu hình IP nguồn đáng tin cậy trước khi áp giới hạn theo IP.
- Nếu website dùng Apache hoặc hosting chia sẻ, cần cấu hình tương đương ở máy chủ có thể chạy Node liên tục. Có thể đặt dịch vụ trên VPS khác với tên miền HTTPS riêng và đổi `API_ROOT`. Khi đó kết nối PHP và Node qua mạng riêng hoặc đường hầm bảo mật có xác thực, cập nhật đích loopback trong PHP và giới hạn quyền tại máy chủ. Hai tệp xác minh ứng dụng vẫn phải ở **abc.vn**.

```bash
sudo nginx -t && sudo systemctl reload nginx
curl -i -X PUT 'https://abc.vn/abc-trips-api/v1/devices/00000000000000000000000000000000'
curl -i -X POST 'https://abc.vn/abc-trips-api/v1/send'
```

Lệnh đầu tới devices thiếu khóa nên cần thấy HTTP **401** kèm `device_auth`. Lệnh sau cần nhận **404** hoặc chặn ở cổng ngoài. Nếu trả HTML trang chủ, 301 hoặc 302, sửa quy tắc CMS, CDN và proxy. App không tự đi theo chuyển hướng khi mang khóa thiết bị.

## 06 · Kết nối app với máy chủ

Sau khi hoàn tất tệp Firebase và nội dung mục 05, quay lại **thư mục gốc của dự án Flutter**. Nếu thay tệp Firebase lúc app đang chạy, dừng hẳn và dựng lại. Chọn thiết bị thật.

```bash
flutter clean
flutter pub get
flutter run --dart-define=ABC_PUSH=true --dart-define=ABC_TRIP_API=true --dart-define=API_ROOT=https://abc.vn/abc-trips-api/v1
```

Trên macOS nếu vừa đổi plugin, chạy lại `pod install --repo-update` trong thư mục ios sau `flutter pub get`. Địa chỉ API mặc định đã là đường dẫn trên. Có thể bỏ cờ API_ROOT nếu dùng đúng mặc định. Không thêm dấu gạch chéo sau `v1`. Cờ `ABC_PUSH=true` phải được truyền cho từng lệnh run, build apk, appbundle hoặc ipa dùng thông báo máy chủ.

1. Bấm **Thông báo → Bật thông báo**. Cho phép hệ điều hành hiển thị tin.
2. Chờ trạng thái **Đã đăng ký tin chung và tin từng chuyến**. Khi thấy chấm đỏ ở chuông, máy đã đồng bộ với API. Nếu báo lỗi HTTP, kiểm tra bảng lỗi trong hướng dẫn chính rồi bấm **Đồng bộ lại**.
3. Sao chép **Mã thiết bị để thử API** bằng nút sao chép. Chỉ dùng trên máy quản trị tin cậy. Mã này gồm 32 ký tự, khác mã FCM dài.
4. Khi cần dừng, chọn **Tắt và hủy đăng ký** lúc có mạng. API xóa đăng ký và liên kết chuyến của máy đó. Sau khi bật lại cần liên kết các chuyến mới. Có thể tắt ngay quyền hệ thống trong Cài đặt nếu mất mạng.

### Bảng API

Các đường dẫn bên dưới đã bỏ phần host. Với ứng dụng dùng tiền tố công khai `/abc-trips-api`. Với quản trị dùng trực tiếp `http://127.0.0.1:8787`. Dữ liệu là JSON UTF-8. Gửi `Content-Type: application/json` và `Authorization: Bearer <khóa>` đúng loại.

| Phương thức và đường dẫn | Khóa | Dữ liệu và kết quả |
|---|---|---|
| GET `/v1/health` | Nội bộ | 200 nếu dịch vụ hoạt động |
| PUT `/v1/devices/{id}` | Khóa thiết bị | `token`, `platform` là android hoặc ios. 200 đăng ký hoặc cập nhật |
| POST `/v1/devices/{id}/ticket` | Khóa thiết bị | `{}`. Trả 201, `ticket` và `expiresIn=3600` |
| DELETE `/v1/devices/{id}` | Khóa thiết bị | Hủy đăng ký và liên kết, trả 200 |
| POST `/v1/bookings/bind` | ADMIN_KEY | `bookingId`, `ticket`. Trả 201, chỉ liên kết một lần |
| POST `/v1/send` | ADMIN_KEY | Một trong `deviceId` hoặc `bookingId` cùng `title`, `body`, tùy chọn `url` và `dryRun` |

Gói JSON gửi đến dịch vụ tối đa 8 KiB. Tiêu đề tối đa 80, nội dung tối đa 240 đơn vị ký tự theo JavaScript. URL tối đa 1.024, thuộc `https://abc.vn/taxi.html` hoặc `https://abc.vn/dat-xe-taxi.html`, có thể có tham số. Mã chuyến dài 1–64 ký tự chữ cái Latin không dấu, số, gạch dưới hoặc gạch ngang. Hạn chuyển tin là 15 phút để giảm nguy cơ tin đón khách đến quá muộn.

## 07 · Gửi thông báo thử từ API

### Dùng cURL trên máy chủ

Đăng nhập máy chủ qua SSH. Chạy trong cùng một phiên Bash. Dán khóa bí mật vào lời nhắc ẩn, sau đó dán mã thiết bị 32 ký tự đã sao chép. Dùng khóa quản trị **trên máy chủ**. Các biến trong khối lệnh này chỉ phục vụ thử nội bộ.

```bash
API=http://127.0.0.1:8787/v1
read -rsp 'ADMIN_KEY: ' ADMIN_KEY
echo
read -rp 'Mã thiết bị: ' DEVICE
send_test() {
  curl -sS -i -X POST "$API/send" \
    -H "Authorization: Bearer $ADMIN_KEY" \
    -H 'Content-Type: application/json' \
    --data-binary @- <<JSON
{
  "deviceId": "$DEVICE",
  "title": "ABC Trips",
  "body": "Tin thử nhận trên điện thoại. Chạm để mở trang đặt xe.",
  "url": "https://abc.vn/taxi.html?source=push_test",
  "dryRun": $1
}
JSON
}
send_test true
```

**Lượt kiểm tra cấu hình** dùng `true`. HTTP 200 với `ok=true` và `dryRun=true` cho biết yêu cầu đã qua bước xác thực thử. Điện thoại chưa hiển thị tin. Bây giờ dùng `false` để gửi một tin thật tới máy thử rồi xóa biến khóa trong phiên làm việc.

```bash
send_test false
unset ADMIN_KEY DEVICE API
unset -f send_test
```

**Kết quả cần đối chiếu** là HTTP 200 có `messageId` và `dryRun=false`, sau đó tin xuất hiện trên máy. Mã phản hồi này cho biết Firebase đã tiếp nhận yêu cầu. Nếu không thấy tin, kiểm tra quyền, kết nối, chế độ Tập trung và thông tin APNs. Thử 3 lượt riêng khi app mở, đang ở nền và sau khi đóng bình thường. Không dùng Force stop để mô phỏng trạng thái nền.

### Dùng Postman nếu không quen cURL

Nhập `push-api/ABC-Trips.postman_collection.json` bằng **Import**. Trên máy cá nhân có quyền SSH, tạo đường hầm `ssh -N -L 18787:127.0.0.1:8787 user@may-chu` rồi để cửa sổ chạy. Trong Postman Desktop dùng địa chỉ mặc định `http://127.0.0.1:18787/v1`. Tạo biến môi trường cục bộ `ADMIN_KEY` kiểu secret và `DEVICE_ID`. Giữ khóa ở máy cá nhân, không chia sẻ giá trị lên workspace, lịch sử hoặc bản export. Chạy từng yêu cầu **Sức khỏe → Kiểm tra thử → Gửi thật**. Chỉ chạy yêu cầu cuối theo mã chuyến khi đã liên kết thành công. Dừng SSH bằng Ctrl+C sau khi xong.

## 08 · Nối PHP với đơn đặt xe thật

**Đây là điểm cần sửa trên website.** Ứng dụng đã biết trường `diemdon_taxi` và form POST sang `lienhe_taxi.php`. Mã nguồn xử lý đơn trên máy chủ của anh không có trong dự án này. Dùng tệp mẫu để gắn vào luồng lưu chuyến hiện có. Không ghi đè `lienhe_taxi.php` bằng tệp mẫu.

### Bước A · Đặt hai tệp PHP bên ngoài webroot

Chép `website/private/abc-push.php` và `website/private/integration.example.php` vào `/srv/abc-trips/private/`. Cho PHP-FPM của riêng trang taxi quyền đọc. Tệp đầu gọi API nội bộ, tệp sau có hai hàm mẫu. Dùng `php -m | grep curl` để kiểm tra cURL và kiểm tra lại extension của PHP-FPM vì cấu hình CLI có thể khác.

Gán biến `ABC_PUSH_ADMIN_KEY` bằng đúng `ADMIN_KEY` đã tạo. Ví dụ với pool PHP-FPM riêng của abc.vn, đặt dòng sau vào tệp cấu hình pool được bảo vệ, thay phần trong ngoặc kép. Nạp lại dịch vụ PHP-FPM theo phiên bản trên VPS. Không cho PHP quyền đọc JSON gửi Firebase. Không dùng phpinfo công khai để kiểm tra biến này.

```ini
env[ABC_PUSH_ADMIN_KEY] = "KHOA_64_KY_TU_HEX_CUNG_GIA_TRI_VOI_ADMIN_KEY"
```

### Bước B · Sau khi giao dịch lưu đơn đã thành công

Giả sử `$savedTripId` là ID duy nhất do cơ sở dữ liệu vừa cấp. Thay biến này bằng biến thực tế trong PHP của anh. Với ID `8126`, mẫu dùng mã liên kết `TX_8126` xuyên suốt. Mỗi chuyến chỉ gọi một lần sau khi commit. Mã PHP đã chứa `<?php` thì chỉ chép phần bên trong.

```php
require_once '/srv/abc-trips/private/integration.example.php';
onNewTaxiBooking((string) $savedTripId, $_POST);
```

Hàm đọc `$_POST['abc_push_ticket']`, gọi bind rồi gửi xác nhận khi bind thành công. Nếu thiếu ticket hoặc dịch vụ thông báo tạm lỗi, đơn vẫn cần được lưu bình thường. Nếu trang gửi bằng AJAX với danh sách trường cố định, thêm trường `abc_push_ticket` từ chính form vào dữ liệu POST. Cách gửi bằng `new FormData(form)` thường lấy được trường ẩn. Đừng thêm nhiều bản sao của cùng trường.

### Bước C · Khi tài xế báo đã tới

Trong phần xử lý trạng thái đã xác thực tài xế hoặc điều phối viên, sau khi lưu trạng thái mới, gọi hàm sau bằng ID từ bản ghi đã kiểm tra. Chỉ gọi khi có **chuyển trạng thái** để tránh gửi lặp khi tải lại trang.

```php
require_once '/srv/abc-trips/private/integration.example.php';
onTaxiArrived((string) $savedTripId);
```

Để tự đặt nội dung khác, dùng `abcNotifyBooking('TX_' . $savedTripId, 'ABC Trips', 'Lịch đón của bạn vừa được cập nhật.');`. Nếu điều phối viết bằng ngôn ngữ khác, dùng lần lượt hai JSON sau qua POST cùng header quản trị tại loopback.

```json
{
  "bookingId": "TX_8126",
  "ticket": "THAY_BANG_TICKET_64_KY_TU_TU_POST"
}
```

```json
{
  "bookingId": "TX_8126",
  "title": "Xe đã tới",
  "body": "Cảm ơn bạn đã sử dụng ABC Trips.",
  "url": "https://abc.vn/taxi.html?trip=TX_8126",
  "dryRun": false
}
```

URL trên đưa khách về trang taxi kèm tham số. Để hiển thị chi tiết riêng của chuyến, backend phải kiểm tra phiên đăng nhập và quyền xem chuyến trước khi trả dữ liệu. Chỉ biết mã chuyến hoặc ticket không cấp quyền xem đơn. Không cho trình duyệt chọn người nhận, nội dung quản trị hoặc mã chuyến đã lưu của người khác.

**Khi đưa vào vận hành**, nên ghi sự kiện thông báo cùng giao dịch đơn và xử lý qua hàng đợi, chống gửi lặp theo cặp mã chuyến và trạng thái. Mẫu PHP gọi trực tiếp có giới hạn thời gian từng yêu cầu, tối đa 4,5 giây mỗi lần. Nếu dùng hàng đợi, xử lý bind trước khi ticket hết hạn và giữ trường này ngoài nhật ký. Chỉ thử lại lỗi tạm thời với khoảng nghỉ tăng dần. Không tự gửi lại tin đón khách đã cũ.

