# ABC Trips 1.1.0 · Cập nhật qua GitHub và Codemagic

Bản cập nhật cho ứng dụng ABC Trips đã phát hành của PROFAST. Website mở trong app là [abc.vn/taxi.html](https://abc.vn/taxi.html). Mục 01–03 giải thích cách đưa mã lên kho, mục 04–07 cấu hình nhận và gửi thông báo, mục 08–10 hướng dẫn ký bản iOS và đưa lên App Store Connect.

## 01 · Xác nhận bản cập nhật

| Hạng mục | Giá trị cần dùng |
|---|---|
| Kho mã trong ảnh | [thestarcry/thuongmai](https://github.com/thestarcry/thuongmai) · nhánh `master` · kho công khai |
| Codemagic | **Applications → thuongmai → Finish build setup** |
| Ứng dụng hiện có | [ABC Trips](https://apps.apple.com/vn/app/abc-trips/id6802664188) · Apple ID `6802664188` · bản 1.0 |
| Bundle ID iOS | `com.abc.trips` theo tra cứu Apple. Dùng đúng App ID cũ và cùng Apple Team khi ký |
| Android | `vn.abc.trips` theo dự án trước. Nếu từng phát hành Android, xác minh mã gói và khóa ký cũ trước khi cập nhật |
| Phiên bản mới | `1.1.0`. Codemagic đọc số build hiện tại từ Apple và cộng 1 |
| Công cụ | Flutter 3.38.9, Dart 3.10.8, Android API 24 trở lên và iOS 15 trở lên. Dựng bản iOS trên máy Mac của Codemagic |

Mở [App Store Connect](https://appstoreconnect.apple.com/apps) → **ABC Trips → General → App Information**, kiểm tra mục Bundle ID và Apple ID. Đối chiếu với [bản ghi công khai của Apple](https://itunes.apple.com/lookup?id=6802664188&country=vn). Nếu thông tin trên tài khoản của anh khác bảng, tạm dừng bước ký và kiểm tra lại Team. Không tạo ứng dụng iOS mới để cập nhật bản 1.0.

**Thứ tự làm nhanh**

1. Giải nén mã, đưa **nội dung bên trong** thư mục `abc_trips` vào gốc GitHub. Chạy workflow **01** trước để kiểm tra mã, chưa cần khóa.
2. Đăng ký hai ứng dụng trong cùng một dự án Firebase. Nạp khóa APNs vào Firebase. Chuẩn bị hai biến cấu hình ứng dụng cho Codemagic.
3. Đặt tệp PHP ở abc.vn và khóa máy chủ bên ngoài public_html. Thử chức năng **Kiểm tra cấu hình**.
4. Cấu hình ký bản Android nội bộ hoặc iOS. Cài bản Android từ workflow **02** hay bản iPhone qua TestFlight từ workflow **03**.
5. Bật nhận thông báo và công tắc **Nhận tin thử từ quản trị viên** trên một máy. Chỉ sau khi kiểm tra xong mới gửi chung.
6. Khi TestFlight ổn định, vào App Store Connect gửi phiên bản 1.1.0 cho Apple xét duyệt. Không có bước tự động công khai ứng dụng.

> Người đang cài bản cũ 1.0 cần cập nhật lên bản có chức năng nhận tin và đăng ký thành công. Việc đưa PHP lên website không tự thay đổi mã ứng dụng đã phát hành.

## 02 · Quyền định vị và thông báo

**Bản nội bộ** kiểm tra riêng dịch vụ định vị của điện thoại, quyền vị trí của ứng dụng và quyền nhận thông báo. Nếu thiếu một mục, màn hình đặt xe được giữ lại sau màn hình quyền. Người dùng có thể mở Cài đặt, cho phép rồi bấm **Kiểm tra lại**. Trên Android 8 trở lên, kênh **Chuyến xe** cũng cần được bật. App kiểm tra khi khởi động, quay lại từ nền, mở liên kết và vào trang đăng nhập taxi. Quyền khi sử dụng là đủ. Không cần định vị nền.

**Bản App Store** kiểm tra quyền, nêu lý do và có nút **Tiếp tục đặt xe**. Khách từ chối vẫn được nhập địa chỉ. Chỉ tính năng lấy điểm đón hiện tại cần vị trí và chỉ chức năng nhận tin cần thông báo. Quy tắc [Apple 4.5.4 và 5.1.1](https://developer.apple.com/app-store/review/guidelines/) cấm yêu cầu khách bật thông báo hoặc dịch vụ vị trí mới dùng được app. Với chế độ cửa hàng, mã nguồn luôn ưu tiên lựa chọn của khách kể cả khi vô tình truyền cờ bắt buộc. Không thay đổi cách xử lý này sau khi được duyệt.

| Bản dựng | Hai quyền | Thông báo |
|---|---|---|
| GitHub Actions và `flutter run` Android mặc định | Bắt buộc | Thử cục bộ, chưa nhận tin PHP |
| Codemagic 01 | Cho phép bỏ qua | Kiểm tra iOS Simulator, không dùng khóa |
| Codemagic 02 | Bắt buộc trên Android nội bộ | Firebase thật khi đã cấu hình |
| Codemagic 03 | Cho phép bỏ qua trên iOS | Firebase thật qua APNs |
| iPhone thử nội bộ do anh ký phát triển | Có thể bật bắt buộc bằng cờ riêng | Cần đúng cấu hình Firebase và APNs Development |

Nếu cần thử trên iPhone nội bộ, dùng trên Mac với thiết bị đã đăng ký trong Apple Developer, đúng nhóm ký phát triển và plist từ mục 04. Lệnh dưới đây chỉ dành cho phát triển nội bộ.

```bash
flutter pub get
python3 tool/firebase_config.py ios
(cd ios && pod install --repo-update)
flutter run --dart-define=ABC_REQUIRE_BOTH=true --dart-define=ABC_PUSH=true
```

Đặt biến `ABC_FIREBASE_PROJECT` trước khi chạy lệnh Python. Tệp plist có thể đặt trực tiếp trong `ios/Runner` hoặc khai báo biến Base64. Công cụ tự thêm tham chiếu plist vào Copy Bundle Resources. Dùng bản sao làm việc riêng khi thử để tránh commit thay đổi tạm của Xcode vào nhánh gốc. Nếu cần bản Android cho cửa hàng công khai, dùng `--dart-define=ABC_STORE=true` để cho khách nhập địa chỉ thủ công.

Cấp quyền hệ điều hành và đăng ký kênh Firebase là hai bước khác nhau. Nếu đã cấp quyền qua Cài đặt hoặc đã từng tắt đăng ký, vào **Thông báo → Bật thông báo** hoặc **Đồng bộ lại** và xem trạng thái. Khi Firebase lỗi, app vẫn cho khách dùng website sau khi thỏa điều kiện quyền của bản đang cài.

## 03 · Đưa mã lên GitHub

Trong ảnh, kho đang có README và nhánh master. Giải nén ZIP trước. **Ngay tại trang đầu kho** cần thấy `pubspec.yaml`, `codemagic.yaml`, `lib`, `android`, `ios`, `website`, `tool` và `.github/workflows/flutter.yml`. Nếu chỉ có tệp ZIP hoặc một thư mục abc_trips ở ngoài, Codemagic sẽ không tìm thấy cấu hình gốc.

### Cách dễ trên Windows bằng GitHub Desktop

1. Đăng nhập [GitHub Desktop](https://desktop.github.com/). Chọn **File → Clone repository → URL**, dán `https://github.com/thestarcry/thuongmai.git`. Chọn thư mục trống. Kiểm tra đúng nhánh `master` và bấm **Fetch origin**.
2. Tạo nhánh mới `abc-trips-1-1` từ master để giữ bản hiện tại. Mở thư mục kho qua **Repository → Show in Explorer**. Bật **View → Show → Hidden items**.
3. Sao chép toàn bộ tệp bên trong thư mục abc_trips đã giải nén sang kho. Giữ nguyên thư mục **.git** của kho. Đối chiếu README trước khi thay. Đừng sao chép các khóa Firebase hay khóa ký vào kho.
4. Kiểm tra **Changes**. Phải có `.github/workflows/flutter.yml`, `.gitignore`, `.metadata`, `website/.well-known`, hai thư mục native và `android/gradle/wrapper/gradle-wrapper.jar`. Hãy giữ tệp wrapper vì đó là thành phần dựng Android.
5. Gõ mô tả **Cập nhật ABC Trips 1.1.0**, chọn **Commit to abc-trips-1-1 → Publish branch → Create Pull Request**. Chọn nhánh đích master. Kiểm tra kết quả Actions rồi hợp nhất. Có thể lưu ZIP dự phòng trước khi hợp nhất.

### Cách dùng Git Bash trên Windows hoặc Terminal

Ví dụ đứng ở thư mục chứa bản giải nén abc_trips và chưa clone kho này. Nếu kho đã có trên máy, chuyển đến kho và kiểm tra thay đổi cục bộ trước. Không chạy lệnh ép ghi đè lịch sử.

```bash
git clone https://github.com/thestarcry/thuongmai.git
cd thuongmai
git switch master
git pull --ff-only
git switch -c abc-trips-1-1
cp -R ../abc_trips/. .
git add .
git update-index --chmod=+x android/gradlew
git diff --cached --stat
git status --short
```

Chỉ thực hiện phần sau khi đã kiểm tra danh sách tệp. Nếu thấy `.p8`, `.p12`, `.jks`, `admin.hash`, `firebase-admin.json` hay plist của Firebase thì dừng và gỡ các tệp đó khỏi vùng chuẩn bị commit. Kho trong ảnh công khai. Nếu khóa từng bị đẩy lên mạng, thu hồi khóa đó và cấp mới.

```bash
git commit -m "ABC Trips 1.1.0 - Flutter, notifications and CI"
git push -u origin abc-trips-1-1
```

Trên GitHub, mở pull request vào master. Trong **Actions → ABC Trips CI**, kiểm tra tác vụ Flutter và PHP. Tệp workflow chạy khi có pull request, push vào master hoặc main, hoặc khi bấm **Run workflow** sau khi đã đưa workflow vào nhánh mặc định. Khi chạy đạt, vào mục **Artifacts** tải APK Android ARM64 thử cục bộ. GitHub không giữ khóa của dịch vụ gửi tin. Không dùng APK debug này để kiểm tra nhận tin PHP.

## 04 · Đăng ký Firebase và thiết lập APNs

### Anh cần những tài khoản và khóa nào?

| Thành phần | Dùng để làm gì | Nơi cất |
|---|---|---|
| Tài khoản Google và dự án Firebase | Chuyển tin Android và iOS qua FCM | [Firebase Console](https://console.firebase.google.com/) |
| `GoogleService-Info.plist` | Cấu hình client iOS, Bundle ID `com.abc.trips` | Biến bảo mật Codemagic `ABC_IOS_PLIST_B64` |
| `google-services.json` | Cấu hình client Android, gói `vn.abc.trips` | Biến bảo mật `ABC_ANDROID_JSON_B64` |
| Khóa Apple Push Notifications `.p8` | Firebase chuyển tin sang iPhone | Apple Developer → Firebase Cloud Messaging |
| JSON tài khoản dịch vụ | PHP tạo OAuth 2.0 để gọi FCM HTTP v1 | Bên ngoài public_html trên hosting |
| Khóa App Store Connect API `.p8` | Codemagic xác thực với App Store Connect | Tích hợp Codemagic `ABC_TRIPS_ASC` |
| Chứng thư Apple Distribution và provisioning profile | Ký ứng dụng iPhone | Code signing identities của Codemagic |

**Hai tệp .p8 có nhiệm vụ khác nhau**. Khóa APNs đi vào Firebase. Khóa App Store Connect API đi vào Codemagic. Giữ bản sao an toàn ngay khi Apple cho tải. Không cần mua SMS, đăng ký OneSignal, lấy khóa Web Push hay dán khóa bí mật vào Dart.

### Tạo dự án Google

1. Mở Firebase Console. Nếu ứng dụng cũ đã có dự án Firebase thuộc anh, ưu tiên kiểm tra và dùng lại. Nếu chưa có, tạo một dự án cho ABC Trips. Analytics có thể bỏ qua nếu chưa dùng. Mở bánh răng **Project settings → General**. Ghi lại **Project ID**, phân biệt với Project number và tên hiển thị.
2. Chọn **Add app → Apple**, nhập đúng `com.abc.trips`, thêm Apple ID `6802664188` nếu biểu mẫu yêu cầu. Tải `GoogleService-Info.plist`. Nếu đã có cùng Bundle ID, tải lại tệp của bản ghi đang có.
3. Trong cùng dự án đăng ký Android với `vn.abc.trips`. Tải `google-services.json`. Kiểm tra giá trị `project_id` khớp `PROJECT_ID` của iOS. Không đưa hai tệp cấu hình client lên thư mục website.
4. Mở [Google Cloud → Firebase Cloud Messaging API](https://console.cloud.google.com/apis/library/fcm.googleapis.com), chọn đúng dự án và bấm **Enable** nếu chưa bật. Kiểm tra tại Firebase → Project settings → Cloud Messaging, mục **Firebase Cloud Messaging API (V1)**.
5. Mở [Apple Developer → Identifiers](https://developer.apple.com/account/resources/identifiers/list), tìm đúng App ID hiện hữu **com.abc.trips**. Bật **Push Notifications** và **Associated Domains**. Lưu thay đổi. Sau khi thêm quyền, tạo lại hồ sơ provisioning cho ứng dụng.
6. Trong Apple Developer → **Keys**, dùng khóa APNs đúng phạm vi hoặc tạo khóa mới có quyền **Apple Push Notifications service**. Ghi Key ID, Team ID của nhóm và tải .p8. Cần cấu hình **Production** cho TestFlight và App Store. Bản phát triển trực tiếp cần Development. Nếu khóa tách môi trường, tải đúng từng khóa lên từng mục của Firebase.
7. Firebase → **Project settings → Cloud Messaging → Apple app configuration**. Chọn đúng app iOS, mục **APNs Authentication Key → Upload**, nhập Key ID và Team ID rồi lưu. iOS đã có quyền nền Remote notifications, Background fetch và cấu hình APNs trong mã nguồn.

### Tạo khóa gửi cho PHP

1. Mở [Google Cloud IAM → Service Accounts](https://console.cloud.google.com/iam-admin/serviceaccounts), chọn cùng dự án. Tạo tài khoản riêng, chẳng hạn `abc-trips-sender`.
2. Cấp quyền gửi trong dự án đích. Vai trò **Firebase Cloud Messaging API Admin** có mã `roles/firebasecloudmessaging.admin` và quyền `cloudmessaging.messages.create`. Không cấp Owner.
3. Vào tài khoản vừa tạo → **Keys → Add key → Create new key → JSON**. Tải về, đổi tên thành `firebase-admin.json`. Tệp máy chủ phải có `type=service_account`, `client_email`, `project_id` và `private_key`.
4. Đưa JSON này tới mục 05 bằng kênh an toàn. Nếu tổ chức cấm tạo khóa dịch vụ, cần người quản trị cung cấp cơ chế gửi bằng danh tính dịch vụ được phép. Không tắt chính sách của tổ chức để thử.

## 05 · Cài một tệp PHP lên abc.vn

**Gửi thông báo chung chỉ cần một tệp chương trình** là `abc-thong-bao.php` đã có trong thư mục `website`. Khóa JSON và mã băm mật khẩu là dữ liệu bí mật riêng. PHP tự tạo mã OAuth ngắn hạn mỗi lần gửi. Không cần triển khai thư mục push-api, Composer hoặc cơ sở dữ liệu cho chức năng gửi chung.

> PHP 5.6 đã hết hỗ trợ bảo mật. Tệp giữ cú pháp PHP 5.6 theo yêu cầu. Nên cho riêng đường dẫn quản trị chạy PHP 8 đang được hỗ trợ nếu hosting cho phép. Nếu vẫn dùng 5.6, ưu tiên chạy dòng lệnh. Bảo vệ trang quản trị thêm bằng giới hạn IP hoặc xác thực của máy chủ và giới hạn số lần thử. Tuyệt đối không để JSON tài khoản dịch vụ trong thư mục công khai.

### Đặt đúng vị trí

Ví dụ trên hosting cPanel với tài khoản là USER. Thay USER bằng tên thực tế của anh. Nếu public_html là gốc của abc.vn, sau khi cài xong cần có ba tệp sau.

| Đường dẫn | Đặc điểm |
|---|---|
| `/home/USER/public_html/abc-thong-bao.php` | Tệp duy nhất được gọi từ web. Mở `https://abc.vn/abc-thong-bao.php` |
| `/home/USER/abc-trips-private/firebase-admin.json` | Tệp máy chủ ở mục 04. Chỉ PHP của anh được đọc |
| `/home/USER/abc-trips-private/admin.hash` | Chỉ lưu mã băm của mật khẩu trang quản trị. Tạo ở bước kế tiếp |

1. Trong File Manager, tạo thư mục `abc-trips-private` **bên cạnh** public_html. Nếu hosting dùng cấu trúc khác, đặt biến môi trường `ABC_PRIVATE_DIR` trỏ tuyệt đối tới thư mục bí mật nằm ngoài tất cả các website. PHP mặc định tìm thư mục này ở cấp trên của thư mục chứa tệp PHP.
2. Tải JSON lên thư mục bí mật. Dùng quyền 0700 cho thư mục, 0600 cho hai tệp riêng nếu PHP chạy cùng tài khoản. Nếu chạy bằng user khác, chỉ cấp quyền đọc cho đúng nhóm dịch vụ. Không dùng 0777. Kiểm tra giới hạn open_basedir với nhà cung cấp hosting.
3. Tải `website/abc-thong-bao.php` lên gốc abc.vn. Nếu tải tệp PHP rời trong tin nhắn, đó là cùng mã nguồn. Không cần tải cả hai lần.
4. Bật các phần mở rộng PHP `curl`, `openssl`, `json`, `hash`, `session`. Kiểm tra PHP có quyền ghi phiên, máy chủ có giờ chính xác, IPv4 hoặc IPv6 đi được qua HTTPS tới `oauth2.googleapis.com` và `fcm.googleapis.com`. Cần TLS hiện hành và CA hợp lệ, không tắt xác minh SSL.

### Tạo mật khẩu một lần

Mở Terminal trong hosting hoặc SSH. Chạy từ thư mục chứa PHP.

```bash
cd /home/USER/public_html
php -v
php -m
php -l abc-thong-bao.php
php abc-thong-bao.php init
```

Chương trình tạo mật khẩu ngẫu nhiên, ghi mã băm vào `admin.hash` và chỉ hiển thị mật khẩu một lần. Lưu ngay vào trình quản lý mật khẩu. Tệp không tự ghi đè mật khẩu đang có. Khi cần đổi, chuyển mã băm cũ tới vị trí riêng an toàn, chạy lại init rồi kiểm tra đăng nhập. Nếu CLI và PHP-FPM dùng hai tài khoản khác nhau, bảo đảm PHP-FPM đọc được tệp mới.

**Nếu hosting không có Terminal**, dùng máy cá nhân có PHP và OpenSSL. Tạo một thư mục làm việc, bên trong có hai thư mục cạnh nhau là `public_html` và `abc-trips-private`. Chép PHP vào public_html. Mở terminal ở đó rồi chạy `php abc-thong-bao.php init`, lưu mật khẩu, tải **chỉ admin.hash** vừa tạo lên thư mục riêng trên hosting. Không cần chép khóa Google xuống máy để làm bước này.

### Xác nhận cài đặt

Truy cập [trang quản trị dự kiến](https://abc.vn/abc-thong-bao.php) sau khi tải lên. Nếu thấy mã PHP dạng văn bản hoặc trình duyệt tải mã về, gỡ tệp khỏi web và sửa bộ xử lý PHP. Loại đường dẫn này ra khỏi cache CMS, proxy và CDN. Nếu website có proxy HTTPS, cấu hình máy chủ gốc nhận đúng trạng thái HTTPS từ proxy đáng tin cậy. Không tắt kiểm tra HTTPS trong PHP.

Nhập mật khẩu, bấm **Kiểm tra cấu hình · Không gửi**. Kết quả cần thấy là **FCM đã xác thực yêu cầu thử. Chưa gửi thông báo.** Lệnh tương đương qua Terminal là `php abc-thong-bao.php check`. Bước này kiểm tra quyền gọi Google. Để kiểm tra đường truyền tới iPhone cần cài đúng ứng dụng và làm mục 06 sau khi hoàn tất mục 07–09.

## 06 · Gửi tin và chạm để mở ứng dụng

### Gửi cho một nhóm máy thử trước

1. Cài bản Android workflow 02 hoặc iPhone TestFlight workflow 03. Kết nối Internet, mở ứng dụng ít nhất một lần. Bấm **Bật thông báo** và đồng ý với hệ điều hành.
2. Bấm chuông **Thông báo**. Nếu trạng thái chưa đồng bộ, bấm **Bật thông báo** hoặc **Đồng bộ lại**. Đợi dòng **Đã đăng ký nhận thông báo chung từ ABC Trips**. Bật **Nhận tin thử từ quản trị viên** trên các máy kiểm tra. Công tắc hiện sau khi đăng ký nhóm thành công.
3. Trên trang quản trị, điền tiêu đề, nội dung, chọn **Trang taxi** hoặc **Đặt xe**, nhập mật khẩu và bấm **Gửi đến nhóm máy thử**. Nếu mới bật công tắc, đợi đăng ký được Firebase xử lý trước khi thử lại.
4. Thử khi app ở tiền cảnh, khi về màn hình chính và khi app không còn mở bình thường. Chạm tin để mở ứng dụng và chuyển tới đường dẫn đã chọn. Bản nội bộ còn thiếu quyền sẽ hiện màn hình kiểm tra trước khi cho sử dụng. Tránh dùng lệnh Buộc dừng trên Android khi kiểm tra nhận nền.
5. Sau khi thử xong, tắt công tắc nhóm thử. Công tắc chỉ điều khiển tin thử. Nút **Tắt và hủy đăng ký** rời nhóm thông báo máy chủ. Nút **Thử thông báo trên máy** chỉ thử quyền cục bộ, không kiểm tra Firebase.

### Mỗi lần anh cần thông báo chung

Vào `https://abc.vn/abc-thong-bao.php` → nhập nội dung và mật khẩu → mở mục **Gửi chung đến các máy đã đăng ký** → gõ chính xác **GUI CHUNG** → bấm **Gửi thông báo chung** một lần. Chỉ mở URL bằng GET không phát thông báo, nhờ vậy bot, trình xem trước liên kết và người lạ không thể kích hoạt gửi hàng loạt.

Nếu có Terminal, anh có thể chỉ chạy một lệnh. Lệnh `send` bên dưới **gửi thật**. Khi bỏ tiêu đề và nội dung, PHP dùng `ABC_TITLE` và `ABC_BODY` trong chính tệp. Có thể sửa hai hằng này bằng trình soạn thảo UTF-8.

```bash
php abc-thong-bao.php test "ABC Trips" "Máy thử đã nhận được tin."
```

```bash
php abc-thong-bao.php send "ABC Trips" "Thông tin dịch vụ vừa được cập nhật. Chạm để xem."
```

Để gọi từ mã PHP quản trị hiện có, chỉ chạy đoạn sau trong xử lý POST đã kiểm tra quyền nhân viên và chống gửi lặp. Hàm ném Exception khi gặp lỗi. Hãy dùng nhánh test trước.

```php
define('ABC_PUSH_INCLUDE_ONLY', true);
require_once '/home/USER/public_html/abc-thong-bao.php';
try {
    $reply = abcDeliver('test', 'ABC Trips', 'Thông báo thử.', ABC_HOME);
} catch (Exception $e) {
    error_log('ABC Trips: ' . $e->getMessage());
}
```

| Lựa chọn | Đối tượng |
|---|---|
| `check` | Firebase xác thực yêu cầu, không chuyển tin |
| `test` | Các thiết bị bật nhóm thử `abc_trips_test_v1`. Có thể có nhiều máy |
| `send` | Mọi thiết bị đăng ký `abc_trips_public_v1`, kể cả máy thử chưa rời nhóm chung |
| `data.url` | App cho phép mở `https://abc.vn/taxi.html` hoặc `https://abc.vn/dat-xe-taxi.html` từ tệp PHP |

Không đưa số điện thoại, mã xác thực, địa chỉ, tên khách hoặc thông tin chuyến riêng lên hai nhóm này. Topic Firebase không có chức năng phân quyền xem nội dung riêng tư. Mã phản hồi từ Firebase chỉ xác nhận yêu cầu được tiếp nhận. Từng máy còn phụ thuộc mạng, quyền và APNs. Khi báo timeout, kiểm tra trước khi gửi lại để tránh tin trùng. Chỉ sử dụng cho tin dịch vụ đã được đồng ý, không tự dùng làm kênh quảng cáo.

## 07 · Kết nối Codemagic

Trong ảnh của anh, ứng dụng **thuongmai** đã liên kết kho. Truy cập [Codemagic Applications](https://codemagic.io/apps), bấm **Finish build setup** ở hàng đó. Chọn kiểu cấu hình **codemagic.yaml**, lấy cấu hình từ nhánh master. Sau khi mã đã vào master, tải lại danh sách workflow. Nếu chưa thấy, kiểm tra chữ thường của tên tệp và vị trí cùng cấp pubspec.yaml. Không cần tạo thêm một ứng dụng trùng.

### Chạy kiểm tra đầu tiên

Chọn **Start new build**, nhánh **master**, workflow **01 · Kiểm tra Flutter và iOS Simulator**. Tác vụ lấy thư viện theo lockfile, phân tích, chạy bài thử, cài Pods và dựng ứng dụng cho máy ảo. Nếu bước này lỗi, sửa log lỗi đầu tiên trước khi gửi qua Apple. Đây là bước kiểm tra không cần cấp tài khoản phát hành.

### Tạo biến cấu hình

Trong cài đặt ứng dụng Codemagic, mở **Environment variables**. Có thể dùng biến cấp nhóm nếu đã cấp quyền cho ứng dụng thuongmai. Tạo nhóm và tên biến đúng như bảng. Chọn **Secure** cho hai giá trị Base64. Base64 chỉ là cách biểu diễn dữ liệu, vẫn phải giữ kín.

| Group | Key | Value |
|---|---|---|
| `abc_ios` | `ABC_FIREBASE_PROJECT` | Project ID chính xác của Firebase |
| `abc_ios` | `ABC_IOS_PLIST_B64` | Base64 một dòng của GoogleService-Info.plist |
| `abc_android` | `ABC_FIREBASE_PROJECT` | Cùng Project ID |
| `abc_android` | `ABC_ANDROID_JSON_B64` | Base64 một dòng của google-services.json |

**Windows PowerShell**. Đặt tệp tải từ Firebase trong Downloads. Chạy từng lệnh một và dán ngay vào ô tương ứng trong Codemagic trước khi chạy lệnh tiếp theo. Không đưa dữ liệu vào hội thoại, GitHub hoặc website mã hóa trực tuyến.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\GoogleService-Info.plist")) | Set-Clipboard
```

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\google-services.json")) | Set-Clipboard
```

Trên Mac dùng `base64 < ~/Downloads/GoogleService-Info.plist | tr -d '\n' | pbcopy`, rồi làm tương tự với tệp JSON. Không dán khóa JSON của máy chủ vào ô Android. Công cụ `tool/firebase_config.py` kiểm tra đúng Project ID, Bundle ID hoặc package name trước khi ghi tệp tạm và tự đưa plist vào tài nguyên Runner. Tệp nhạy cảm không được đặt trong danh sách artifacts.

### Android nội bộ

Trong Codemagic → **Code signing identities → Android keystores**, tải khóa ký của anh lên với tên tham chiếu **abc_upload**. Điền keystore password, key alias và key password. Nếu chưa có khóa và chưa từng phát hành bản Android, có thể tạo bằng JDK trên máy tin cậy.

```bash
keytool -genkeypair -v -keystore abc-trips-upload.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Sao lưu khóa và mật khẩu, không commit. Chọn workflow **02 · Android nội bộ · bắt buộc hai quyền**, nhánh master. Khi thành công, vào **Artifacts** lấy APK release đã ký. Bản này dùng nhóm thông báo thật. Nếu trước đó cài bản debug cùng mã gói với chữ ký khác, cần sao lưu thông tin trước khi gỡ bản thử hoặc sử dụng máy thử riêng.

## 08 · Ký iOS trên Codemagic

1. Trong [App Store Connect](https://appstoreconnect.apple.com/), mở **Users and Access → Integrations → App Store Connect API**. Dùng Team Key đã có hoặc tạo khóa cho Codemagic với quyền cần thiết để xem build và tải lên, thường là App Manager. Chủ tài khoản cần cấp quyền API nếu chưa kích hoạt. Ghi **Issuer ID**, **Key ID** và lưu khóa **AuthKey_…p8**. Đây là khóa App Store Connect, tách biệt với khóa APNs ở mục 04.
2. Trong Codemagic, mở phần **Integrations** của tài khoản hoặc Team sở hữu ứng dụng. Chọn **App Store Connect / Developer Portal**, thêm integration đúng tên **ABC_TRIPS_ASC**. Dán Issuer ID, Key ID, tải đúng tệp của bước 1. Kiểm tra kết nối và cấp quyền cho ứng dụng thuongmai.
3. Vào **Code signing identities → iOS certificates**, tạo hoặc tải lên chứng thư **Apple Distribution** kèm private key dưới dạng .p12 và mật khẩu. Nếu dùng chứng thư sẵn có, bảo đảm private key đi kèm và cùng Apple Team với ABC Trips. Không thu hồi chứng thư của các app khác.
4. Vào Apple Developer → **Profiles**, tạo profile phân phối **App Store Connect** cho App ID chính xác `com.abc.trips` sau khi bật Push Notifications và Associated Domains. Chọn đúng Apple Distribution certificate của bước 3. Trong Codemagic → **iOS provisioning profiles**, tải lên .mobileprovision hoặc lấy profile bằng Fetch từ Apple. Nếu chọn Fetch, xác nhận trạng thái Valid và chứng thư khớp.
5. Kiểm tra workflow **03** có `app_store_connect: ABC_TRIPS_ASC`, `distribution_type: app_store` và `bundle_identifier: com.abc.trips`. Không nhập mã Team vào ô Apple ID. Workflow dùng máy Mac, Xcode mới nhất và CocoaPods. Kiểm tra trong log đang dùng Xcode 26 trở lên với SDK phù hợp yêu cầu Apple.
6. Hồ sơ ký cần có `aps-environment=production` và `applinks:abc.vn`. Tập lệnh `tool/check_ipa.py` kiểm tra chữ ký, quyền APNs, Associated Domains, Bundle ID và Firebase ngay trong IPA trước bước tải lên. Nếu thiếu quyền, tạo lại profile sau khi sửa App ID rồi cập nhật profile trong Codemagic.

Chỉ khởi chạy workflow có khóa trên nhánh đã rà soát. Không cấp khóa ký cho pull request lạ từ kho công khai. Cấu hình YAML không tự động chạy tác vụ phát hành khi có người đẩy mã.

## 09 · Gửi bản cập nhật lên Apple

### Từ Codemagic đến TestFlight

1. Mở Codemagic → thuongmai → **Start new build**. Chọn nhánh `master` và workflow **03 · ABC Trips 1.1.0 · App Store Connect**. Đây là thao tác sẽ tải IPA đã ký lên tài khoản Apple kết nối. Kiểm tra đúng kho và bản commit trước khi chạy.
2. Bước **Dựng IPA với số build mới** lấy số hiện tại của Apple ID 6802664188 và cộng một. Không chạy hai lượt song song cho cùng ứng dụng. Nếu bản trước dùng số dạng nhiều phần, thay phép tăng số bằng một giá trị nguyên hợp lệ cao hơn theo quy tắc Apple rồi kiểm tra lại.
3. Sau khi build xong, mở phần Publishing. Cấu hình `auth: integration` dùng khóa đã liên kết. Hai tùy chọn `submit_to_testflight: false` và `submit_to_app_store: false` để anh tự chọn nhóm thử và tự gửi xét duyệt. Việc tải bản dựng lên App Store Connect diễn ra trong bước publishing.
4. Trong App Store Connect, chọn **ABC Trips → TestFlight → iOS**. Đợi trạng thái Processing hoàn tất. Trả lời phần khai báo tuân thủ mã hóa theo thực tế. Nếu hiện Missing Compliance, mở bản dựng để xử lý trước khi phân phối thử.
5. Vào **Internal Testing**, tạo hoặc chọn nhóm có tài khoản của anh, thêm bản 1.1.0. Trên iPhone mở TestFlight và cập nhật ABC Trips. Mở app, bật quyền, đăng ký tin và thử mục 06. Kiểm tra thêm trường hợp từ chối cả hai quyền vẫn đặt xe bằng tay được.
6. Nếu không thấy bản dựng, kiểm tra đúng Team, số Apple ID, nhật ký Publishing và email Apple gửi về lỗi xử lý. Bản dựng thất bại có thể đã dùng số build. Không tải lại cùng một số đã được Apple nhận.

### Từ TestFlight đến App Review

- Trong **Apps → ABC Trips → App Store**, bấm dấu cộng tạo **phiên bản iOS 1.1.0** trong bản ghi hiện có. Gắn build 1.1.0 đã kiểm tra ở trên. Giữ bản đang phân phối cho đến khi bản mới được duyệt.
- Cập nhật ảnh màn hình thật, thông tin hỗ trợ và chính sách quyền riêng tư. Rà soát **App Privacy** theo dữ liệu thực tế của biểu mẫu, vị trí, mã đăng ký, Firebase và mã theo dõi bên trong website. Không dùng lại khai báo cũ nếu luồng dữ liệu thay đổi.
- Điền App Review Information và hướng dẫn vào trang đặt xe. Nếu có phần bắt buộc đăng nhập, cung cấp tài khoản thử an toàn trong App Store Connect. Nếu cho tạo tài khoản, kiểm tra quy trình xóa tài khoản. Chọn phát hành thủ công để tự kiểm tra sau duyệt.
- Bấm **Add for Review**, kiểm tra bản tóm tắt, rồi **Submit for Review**. Tài khoản Apple của anh là nơi xác nhận gửi xét duyệt. Apple quyết định kết quả. Cần kiểm tra giá trị sử dụng ngoài phần WebView theo quy định 4.2.

**Gợi ý nội dung “Có gì mới”**

> ABC Trips hỗ trợ điền điểm đón bằng vị trí hiện tại sau khi bạn xác nhận. Bạn có thể nhập địa chỉ thủ công, chọn nhận thông báo dịch vụ và chạm thông báo để mở nhanh trang taxi.

**Gợi ý ghi chú cho người duyệt**

> Mở ABC Trips và chọn Tiếp tục đặt xe để dùng dịch vụ mà không cần cấp quyền. Chọn Điểm đón nếu muốn điền tọa độ sau khi xác nhận. Trong Thông báo, người dùng có thể đăng ký nhận tin, tự thử thông báo cục bộ hoặc hủy đăng ký. Không cần gửi đơn đặt xe thật để kiểm tra các thao tác này.

## 10 · Mở ứng dụng từ liên kết abc.vn

Chạm thông báo được xử lý bằng mã Flutter. Để chạm vào đường dẫn HTTPS trong email hoặc tin nhắn cũng mở được app, cần xác minh quyền sở hữu tên miền. Bước này độc lập với việc gửi bằng PHP.

Người dùng đã cài và cho phép mở các liên kết được hỗ trợ có thể chạm vào [https://abc.vn/taxi.html](https://abc.vn/taxi.html) trong tin nhắn, email hoặc ghi chú. Máy chưa cài app vẫn vào website. Hệ điều hành của điện thoại quyết định mở app hay trình duyệt. Không cần thêm JavaScript tự chuyển hướng khi tải trang.

### Android · Lấy đúng SHA-256

- **Bản debug tự dựng** dùng chứng thư debug của máy tính đang dựng. Chạy lệnh bên dưới sau khi dựng lần đầu và tìm dòng SHA-256 ở đúng biến thể.
- **Bản APK tự ký phát hành** dùng chứng thư ký tệp APK thực tế. Có thể dùng `apksigner verify --print-certs ten.apk` trong Android SDK Build Tools.
- **Bản cài từ Google Play** lấy trong Play Console → App integrity → App signing → **App signing key certificate → SHA-256**. Chứng thư dùng để tải AAB lên có thể khác chữ ký cuối do Play cấp cho người dùng. Khi đổi chứng thư còn nhiều bản đang hoạt động, dùng nhiều giá trị `--sha256` hợp lệ.
- Chỉ xác minh chứng thư do anh quản lý trên tên miền thật. Nên tách bản debug ra tên miền thử và ứng dụng thử. Không thêm chữ ký test công khai vào liên kết phát hành.

```bash
cd android
./gradlew :app:signingReport
cd ..
```

Trên Windows dùng `gradlew.bat :app:signingReport` ở thư mục android. SHA-256 hợp lệ có 32 cặp hex. Có thể giữ hoặc bỏ dấu hai chấm.

### iOS · Kiểm tra App ID Prefix

Lấy giá trị trước dấu chấm trong `application-identifier` của app đã ký, thường là Team ID gồm 10 ký tự. Trường đầy đủ có dạng `ABCDEFGHIJ.com.abc.trips`. Trên Mac, sau khi dựng bản đã ký có thể kiểm tra bằng lệnh sau, thay đường dẫn nếu dùng Archive.

```bash
codesign -d --entitlements :- build/ios/iphoneos/Runner.app
```

### Tạo và đưa hai tệp lên website

Dùng Python 3 tại gốc dự án, thay các giá trị trong dấu nháy bằng thông tin thực. Công cụ tự kiểm tra độ dài và tạo thư mục mới `deploy/.well-known`. Nếu chưa có thông tin của một nền tảng, có thể chỉ sửa và triển khai riêng tệp mẫu của nền tảng đã có. Không đưa tệp còn chữ REPLACE lên website.

```bash
python3 tool/associate.py --team 'APP_ID_PREFIX' --sha256 'SHA256_THUC_TE'
```

1. Bật hiển thị tệp ẩn trong trình quản lý file. Nếu abc.vn đã có hai tệp này cho app khác, sao lưu rồi ghép thêm phần tử trong mảng JSON tương ứng để giữ các app cũ. Không ghi đè cấu hình đang dùng của app khác.
2. Chép đúng `deploy/.well-known/assetlinks.json` và `deploy/.well-known/apple-app-site-association` vào `.well-known` ngay bên dưới gốc website. Tệp Apple **không có đuôi .json**. Không tải cả thư mục dự án lên web.
3. Mở ẩn danh hoặc dùng cURL. Cả hai phải trả **HTTP 200** với nội dung JSON đúng kiểu `application/json` qua HTTPS. Không chuyển hướng www, không yêu cầu đăng nhập, không trả captcha hoặc HTML. Nếu dùng Apache, cho phép hai tệp này đi qua trước quy tắc rewrite CMS và đặt ForceType application/json cho tệp Apple.
4. Kiểm tra Android và iPhone sau khi máy chủ đã công bố thành công. Hệ thống có thể lưu cấu hình cũ trong bộ nhớ đệm.

```bash
curl -i https://abc.vn/.well-known/assetlinks.json
curl -i https://abc.vn/.well-known/apple-app-site-association

# Android 12 trở lên, kết nối ADB
adb shell pm verify-app-links --re-verify vn.abc.trips
# Chờ quá trình xác minh, sau đó kiểm tra abc.vn có trạng thái verified
adb shell pm get-app-links vn.abc.trips
adb shell am start -W -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d 'https://abc.vn/taxi.html?source=link_test'
```

Trên iPhone thật, cài lại bản ký phù hợp nếu cần, gửi liên kết vào Ghi chú hoặc Tin nhắn rồi chạm từ đó. Nhấn giữ để xem có mục mở bằng ABC Trips. Gõ địa chỉ trực tiếp hoặc chạm liên kết cùng tên miền khi đang xem Safari có thể tiếp tục ở Safari. Một số trình duyệt nhúng trong ứng dụng mạng xã hội cũng giữ người dùng trong trình duyệt của họ.

**Phạm vi.** Các liên kết vào app có tên miền chính xác `abc.vn` qua HTTPS. Danh sách gồm 16 trang taxi và hai nhóm bài viết `/tin-tuc-taxi/*.html`, `/dich-vu-taxi/*.html`. Đường dẫn và tham số hợp lệ được giữ lại. Khi muốn thêm một đường dẫn, sửa đồng bộ `lib/links.dart`, `android/app/src/main/AndroidManifest.xml` và mẫu Apple. Tạo lại tệp trên tên miền và chạy `flutter test`. Đường dẫn nhận từ API thông báo được giới hạn hẹp hơn trong `push-api/api.mjs`.

## 11 · Kiểm tra trước khi giao cho khách

| Thử nghiệm | Kết quả cần thấy |
|---|---|
| Android nội bộ thiếu một quyền hoặc tắt định vị toàn máy | Màn hình kiểm tra xuất hiện, chưa thao tác được trang taxi |
| Android đã cấp cả hai, sau đó tắt một quyền trong Cài đặt | Quay lại app sẽ kiểm tra lại. Bật lại và kiểm tra tiếp |
| iPhone bản cửa hàng từ chối cả hai | Có thể bấm Tiếp tục đặt xe, tự nhập địa chỉ |
| Bấm Điểm đón | Hiện tọa độ và sai số, cần xác nhận mới điền `diemdon_taxi`. Không gửi đơn tự động |
| Thử thông báo cục bộ | Hiện thông báo từ chính điện thoại. Chạm mở trang taxi |
| Hai máy, chỉ máy A tham gia nhóm thử | Gửi test chỉ A nhận. Gửi chung chỉ thực hiện khi có nội dung hợp lệ cho mọi máy |
| App ở tiền cảnh, nền, đã đóng bình thường | Mỗi lượt thử nhận một thông báo, chạm mở đúng trang. Không dùng chức năng Buộc dừng để mô phỏng |
| Mở link taxi qua Tin nhắn | Sau khi xác minh tên miền, app mở và giữ tham số hợp lệ. Máy chưa cài vào web |
| Tắt và hủy đăng ký | Sau khi hủy được xác nhận, điện thoại rời các nhóm nhận tin máy chủ |
| Tải lại, mất mạng, quay lại, nhập form | Kiểm tra lại form, ngày giờ, liên kết, mã JS chính và tổng đài trước khi lên cửa hàng |

### Khi có lỗi

| Hiện tượng | Cách kiểm tra |
|---|---|
| Codemagic không thấy workflow | `codemagic.yaml` nằm ngay gốc master, chữ thường, cùng cấp pubspec.yaml. Tải lại cấu hình sau khi merge |
| Thiếu biến hoặc sai Project ID | Đúng nhóm abc_ios hay abc_android, biến có giá trị Base64 một dòng, đúng tệp client, Project ID là chuỗi của dự án |
| IPA báo thiếu quyền | Kiểm tra đúng com.abc.trips, App ID của Team, profile vừa tạo sau khi thêm quyền. Profile cần chữ ký Apple Distribution khớp |
| Lỗi 401 hoặc 403 khi tải Apple | Kiểm tra đúng integration, Issuer ID, Key ID và quyền API trong App Store Connect. Kiểm tra thỏa thuận đang chờ |
| Không hiện nút Bật thông báo từ máy chủ | Đang dùng bản thử không có ABC_PUSH. Dùng workflow 02 hoặc 03. Nếu đã đăng ký thì nút đổi thành Đồng bộ lại |
| iPhone chưa nhận mã APNs | Thử iPhone thật. Kiểm tra APNs Production, provisioning profile, quyền, mạng rồi bấm Đồng bộ lại |
| Bấm Mở cài đặt mà GPS vẫn tắt | Kiểm tra Dịch vụ định vị toàn máy và quyền khi sử dụng cho ABC Trips. Android kiểm tra cả kênh thông báo Chuyến xe |
| HTTP 403 hoặc 503 khi mở PHP | Kiểm tra HTTPS qua proxy, session.save_path ghi được, module OpenSSL và session. Không tắt kiểm tra HTTPS |
| PHP báo không đọc được tệp | Kiểm tra đường dẫn thực, owner, open_basedir và quyền đọc của PHP web. Tệp JSON không được là liên kết tượng trưng |
| cURL 6, 7, 28 hoặc 60 | Kiểm tra DNS, cổng 443 đi ra, thời gian chờ, chứng thư CA và phiên bản TLS. Không tắt SSL_VERIFY |
| OAuth 400/401 | Kiểm tra JSON service_account, private_key nguyên bản, tài khoản còn hiệu lực và đồng hồ máy chủ |
| FCM 403 hoặc 404 | Kiểm tra API V1, quyền cloudmessaging.messages.create, Project ID trong JSON và hai ứng dụng. Gửi đúng dự án |
| FCM tiếp nhận nhưng không hiện | Đúng nhóm thử hay chung, Firebase cùng dự án, bản 1.1.0 đã đăng ký, ứng dụng không bị buộc dừng, Focus, tiết kiệm pin, APNs và dịch vụ Google Play |
| Đã có tin nhưng chưa mở đúng trang | So sánh đích được chọn với `data.url`, quyền bản nội bộ, phiên đăng nhập, quy tắc redirect trên abc.vn |
| Gặp trang đăng nhập, thanh toán hoặc popup không tải | Thử chính trang trên thiết bị thật, kiểm tra WebView, cookie và chính sách nhà cung cấp. Không bỏ xác minh HTTPS |

### Ranh giới đã kiểm tra

Bộ mã có kiểm tra điều kiện cấp quyền, giao diện màn hình nhỏ, URL nhận tin, chèn đúng dữ liệu vào form và cấu trúc gói gửi PHP. Những bài thử này chạy cục bộ. Vẫn cần thực hiện đầy đủ các thử nghiệm thiết bị với chứng thư Apple, khóa Firebase, máy chủ và tài khoản của anh. Không có khóa thật hoặc tài khoản người dùng nào được đóng gói.

## 12 · Tệp cần biết và tài liệu

| Tệp | Nội dung |
|---|---|
| `lib/access.dart` và `lib/main.dart` | Kiểm tra quyền, điều hướng, vị trí, giao diện và WebView |
| `lib/push.dart`, `lib/links.dart` | Đăng ký nhóm, xử lý token, tin foreground, chạm khi đang chạy hoặc khởi động và danh sách URL |
| `website/abc-thong-bao.php` | Trang quản trị và lệnh gửi, dùng được với PHP 5.6 khi có đủ extension |
| `tool/test_php.php` | Kiểm tra payload, mật khẩu và chữ ký thử nếu có OpenSSL, không gửi tin thật |
| `codemagic.yaml` và `.github/workflows/flutter.yml` | Cấu hình chạy tự động |
| `tool/firebase_config.py`, `tool/signing_android.py`, `tool/check_ipa.py` | Nạp cấu hình, chuẩn bị khóa ký Android, kiểm tra IPA |
| `website/.well-known`, `tool/associate.py` | Tạo liên kết Android và Apple |
| `push-api/`, `website/private/` | Lựa chọn nâng cao gửi theo từng chuyến. Không cần triển khai để dùng PHP gửi chung |

### Tự kiểm tra tại máy phát triển

```bash
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
php -l website/abc-thong-bao.php
php tool/test_php.php
flutter run
```

Nếu muốn gửi riêng xác nhận, thay đổi lịch hoặc thông báo tài xế đến cho đúng một khách, đọc `push-api/GUI-RIENG.md`. Hệ thống đó có Node.js 24, SQLite, khóa thiết bị, vé dùng một lần và ví dụ tích hợp backend PHP 8. Hai workflow phát hành hiện tại chỉ bật Firebase gửi chung. Không sửa topic để gửi dữ liệu của khách.

### Tài liệu nhà cung cấp

[Quy định App Store](https://developer.apple.com/app-store/review/guidelines/) · [Apple SDK tối thiểu](https://developer.apple.com/news/upcoming-requirements/) · [Firebase trên Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/client) · [FCM gửi theo nhóm](https://firebase.google.com/docs/cloud-messaging/send-topic-messages) · [OAuth 2.0 cho FCM](https://firebase.google.com/docs/cloud-messaging/auth-server) · [Codemagic Flutter](https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/) · [Ký Android](https://docs.codemagic.io/yaml-code-signing/signing-android/) · [App Store Connect](https://docs.codemagic.io/yaml-publishing/app-store-connect/) · [GitHub Actions](https://docs.github.com/en/actions/get-started/quickstart) · [Các phiên bản PHP hết hỗ trợ](https://www.php.net/eol.php)
