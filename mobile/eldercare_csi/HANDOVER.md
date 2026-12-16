# TÀI LIỆU BÀN GIAO — ỨNG DỤNG FLUTTER (WiFi CSI Eldercare)

Tài liệu này hướng dẫn chi tiết kiến trúc, cách cài đặt/chạy ứng dụng Flutter (`eldercare_csi`) và luồng hoạt động khi kết nối với hệ thống Backend Microservices tại `D:\DACN2\wifi-csi-eldercare\backend`.

---

## 1. Kiến trúc tổng thể (Clean Architecture)

Ứng dụng được xây dựng theo **Clean Architecture** kết hợp **Feature-first** và quản lý trạng thái bằng **Riverpod** (`flutter_riverpod`):

```text
lib/
├── core/
│   ├── config/          # AppConfig (Base URL mặc định theo nền tảng, timeout, polling interval)
│   ├── error/           # Failure (Network/Auth/Server/Validation) & Result<T> (Success/Err)
│   ├── network/         # ApiEndpoints, DioClient, AuthInterceptor (auto-refresh JWT), PageData<T>
│   ├── providers/       # Riverpod core providers (SharedPreferences, TokenStorage, DioClient)
│   ├── storage/         # TokenStorage (FlutterSecureStorage) & AppPreferences (SharedPreferences)
│   └── theme/           # AppTheme & AppColors (Foku-inspired pastel-blue / clean-white / navy CTA)
├── features/
│   ├── auth/            # Đăng nhập, đăng ký, khôi phục phiên, đăng xuất
│   ├── care/            # Hồ sơ người cao tuổi, Nhà & Phòng
│   ├── device/          # Đăng ký CSI/reminder device & gán thiết bị vào phòng
│   ├── monitoring/      # Trạng thái thiết bị realtime & lịch sử hoạt động WiFi CSI
│   ├── event/           # Cảnh báo té ngã (state machine) & nút SOS khẩn cấp
│   ├── medication/      # Lịch uống thuốc, khung giờ nhắc, nhật ký Confirm/Skip/Trigger
│   ├── notification/    # Danh sách thông báo & đánh dấu đã đọc
│   └── home/            # MainShellPage (BottomNav + SSE + polling dự phòng 15s) & HomeDashboardPage
└── shared/
    └── widgets/         # CareMascot (CustomPainter), MascotSpeechBubble, FokuCard, FokuStatTile, NavyCtaButton, FokuChip
```

### Nguyên tắc phụ thuộc giữa các tầng
- **Domain (`entities/`, `repositories/`, `usecases/`)**: Thuần Dart, không phụ thuộc Flutter UI hay Dio. Định nghĩa entity nghiệp vụ và interface repository.
- **Data (`models/`, `datasources/`, `repositories/`)**: Giao tiếp REST API qua `Dio` tới **API Gateway (`:8080`)**, chuyển đổi JSON ↔ Model/Entity và map lỗi HTTP sang `Failure`.
- **Presentation (`providers/`, `pages/`)**: Chứa `StateNotifier` (Riverpod) gọi Repository/UseCase và các màn hình UI theo phong cách Foku (bo tròn `24–28px`, thẻ pastel xanh dương dịu, mascot `CareBot`, nút CTA xanh navy đậm).

---

## 2. Hướng dẫn cài đặt & chạy ứng dụng

### 2.1. Yêu cầu môi trường
- **Flutter SDK**: `>= 3.44.x` (Dart `^3.12.2`)
- **Backend đang chạy**: PostgreSQL Docker (`localhost:55432`) + đủ 8 service Spring Boot (đặc biệt `discovery_server:8761` và `api_gateway:8080`). Xem chi tiết ở `backend/HANDOVER.md`.

### 2.2. Cài đặt dependencies & chạy app
```powershell
cd D:\DACN2\wifi-csi-eldercare\mobile\eldercare_csi
flutter pub get
flutter run
```

### 2.3. Cấu hình API Gateway URL theo thiết bị chạy
Ứng dụng cho phép đổi **Gateway Base URL** trực tiếp trên màn hình Đăng nhập (nút **Gateway URL** ở góc trên phải) hoặc trong tab **Cài đặt → API Gateway URL**:

| Môi trường chạy Flutter | Gateway Base URL |
|---|---|
| **Android Emulator** | `http://10.0.2.2:8080` *(mặc định trên Android)* |
| **Windows / Web / iOS Simulator** | `http://localhost:8080` *(mặc định trên Desktop/Web/iOS)* |
| **Điện thoại Android/iOS thật (cùng WiFi)** | `http://<IP_LAN_MAY_TINH>:8080` (VD: `http://192.168.1.15:8080`) |

> **Tài khoản dev mặc định (Seeder từ `identity_service`):**
> - Email: `admin@example.com`
> - Mật khẩu: `Admin@123`

---

## 3. Luồng hoạt động chính

### 3.1. Luồng xác thực & tự động làm mới JWT (`AuthInterceptor`)
1. Khi mở app (`EldercareApp`), `authProvider.checkSession()` kiểm tra `accessToken` trong `FlutterSecureStorage`.
2. Nếu có token → gọi `GET /api/v1/auth/me` để lấy thông tin người dùng và vào `MainShellPage`.
3. Khi đăng nhập (`POST /api/v1/auth/login`) hoặc đăng ký (`POST /api/v1/auth/register`), app lưu cặp `accessToken` và `refreshToken` vào `FlutterSecureStorage`.
4. Mọi request qua `DioClient` đều tự động đính kèm header `Authorization: Bearer <accessToken>`.
5. Nếu Backend trả về `401 Unauthorized`, `AuthInterceptor` tự động gọi `POST /api/v1/auth/refresh` (chỉ 1 lần đồng thời nhờ `Completer`), lưu token mới và gửi lại request vừa lỗi. Nếu refresh thất bại → xoá token và đưa người dùng về màn hình Đăng nhập.

### 3.2. Luồng Trang chủ & Đồng bộ dữ liệu WiFi CSI (`MainShellPage` + `HomeDashboardPage`)
1. Sau khi vào `MainShellPage`, app gọi `GET /api/v1/me/elderly` để lấy danh sách hồ sơ người cao tuổi và tự động chọn hồ sơ đã lưu (hoặc hồ sơ đầu tiên).
2. App mở SSE `GET /api/v1/elderly/{id}/monitoring/stream` theo hồ sơ đang chọn; snapshot ban đầu và heartbeat/activity/status được đẩy ngay từ Monitoring Service. SSE fall alert làm app tải lại event/thông báo và hiện cảnh báo ngay khi app đang mở. Nếu SSE gián đoạn, app tự kết nối lại và `Timer.periodic` mỗi **15 giây** vẫn đồng bộ dự phòng:
   - `GET /api/v1/elderly/{id}/devices/states` (`monitoring_service`) → trạng thái `ONLINE/OFFLINE` và hoạt động hiện tại (`WALKING`, `SITTING`, `STANDING`, `LYING`, `FALL`).
   - `GET /api/v1/elderly/{id}/events` & `GET /api/v1/elderly/{id}/sos` (`event_service`) → danh sách cảnh báo té ngã và SOS.
   - `GET /api/v1/elderly/{id}/medication-logs` (`care_service`) → nhật ký uống thuốc.
   - `GET /api/v1/notifications` (`notification_service`) → số thông báo chưa đọc trên badge góc trên phải.
3. Trên **Trang chủ**, `CareMascot` (CareBot) thay đổi biểu cảm và bong bóng thoại theo trạng thái thực tế:
   - Có Fall Event đang chờ hoặc `activity == FALL` → Mascot chuyển màu đỏ cảnh báo, nút CTA chính đổi thành **"Kiểm tra cảnh báo té ngã ngay"**.
   - `activity == LYING` → Mascot trạng thái nghỉ ngơi thư giãn.
   - Bình thường → Mascot xanh dương tươi vui, nút CTA chính là **"Gửi tín hiệu SOS khẩn cấp"**.

### 3.3. Luồng xử lý Cảnh báo Té ngã & SOS (`MonitorPage` & `FallEventDetailPage`)
1. Tab **Giám sát** hiển thị các sự kiện SOS, danh sách Fall Event và lịch sử hoạt động WiFi CSI có bộ lọc chip (`Tất cả`, `Đi bộ`, `Ngồi`, `Đứng`, `Nằm`, `Té ngã`).
2. Nhấn vào một Fall Event để mở `FallEventDetailPage` (`GET /api/v1/events/{id}`), xem timeline chuyển trạng thái và thực hiện state machine của `event_service`:
   - `PENDING_CONFIRMATION` → **Xác nhận đúng là té ngã** (`POST /api/v1/events/{id}/confirm` → `CONFIRMED`) hoặc **Báo động giả** (`POST /api/v1/events/{id}/false-alarm` → `FALSE_ALARM`).
   - `CONFIRMED` → **Đánh dấu đã xử lý** (`POST /api/v1/events/{id}/resolve` → `RESOLVED`).
3. Nút SOS gửi `POST /api/v1/elderly/{id}/sos` và có thể xác nhận xử lý bằng `POST /api/v1/sos/{id}/resolve`.

### 3.4. Luồng Nhắc uống thuốc (`MedicationPage` & `CreateMedicationPage`)
1. Tab **Thuốc** hiển thị thiết bị `deviceCategory=REMINDER` cùng trạng thái Online/Offline đọc từ thuộc tính kết nối `active` của ThingsBoard; có thể làm mới trạng thái. Màn **Giám sát** và lịch sử hoạt động chỉ lấy CSI. Tab Thuốc cho phép đăng ký, provision ThingsBoard và gán phòng. Khi thêm/provision/gán thiết bị, app yêu cầu backend gửi lại các lịch thuốc hiện có.
2. Tab **Thuốc** có lịch tuần để chọn ngày, timeline các lần nhắc theo giờ và danh sách lịch thuốc; trạng thái log (`PENDING`, `TAKEN`, `SKIPPED`, `MISSED`) được hiển thị ngay trên từng lần nhắc.
3. Với các lượt `PENDING`, người dùng bấm **"Đã uống"** (`POST /api/v1/medication-logs/{id}/confirm`) hoặc **"Bỏ qua"** (`POST /api/v1/medication-logs/{id}/skip`).
4. Nút chuông trên góc phải gọi `POST /api/v1/elderly/{id}/medication-reminders/trigger-check` để kích hoạt scheduler kiểm tra nhắc thuốc ngay khi demo.
5. Nút **Thêm lịch** mở `CreateMedicationPage` để tạo lịch. Từ thẻ lịch, nút sửa mở cùng form ở chế độ chỉnh sửa; người dùng có thể cập nhật tên thuốc, liều dùng, hướng dẫn, thời hạn, trạng thái bật/tạm dừng và giờ nhắc qua `PUT /api/v1/medication-schedules/{id}`.

### 3.5. Luồng Quản lý Hồ sơ, Nhà/Phòng & Thiết bị (`CareHubPage` & `DevicesPage`)
- Tab **Cài đặt** cho phép:
  - Tạo mới (`POST /api/v1/elderly`) hoặc chuyển đổi người thân đang theo dõi.
  - Tạo Nhà (`POST /api/v1/elderly/{id}/home`) và Phòng (`POST /api/v1/homes/{homeId}/rooms`).
  - Vào `DevicesPage` để đăng ký thiết bị (`POST /api/v1/devices`) và gán vào phòng. `deviceCategory=CSI` là mặc định; danh sách này và tab Giám sát chỉ hiển thị CSI. Thiết bị `REMINDER` chỉ hiển thị trong tab **Thuốc**.
  - Chỉnh sửa/xoá hồ sơ người thân, chỉnh sửa/xoá phòng và chỉnh sửa/xoá thiết bị. Phòng đang có thiết bị gán cần gỡ thiết bị trước khi xoá.
- Tài khoản caregiver tạo ở màn hình Đăng ký (`identity_service`) là riêng với hồ sơ người cao tuổi (`care_service`). Cần tạo hồ sơ người cao tuổi từ Trang chủ hoặc tab **Cài đặt** thì các tab Giám sát và Thuốc mới có đối tượng để hiển thị dữ liệu.

---

## 4. Bảng ánh xạ Endpoint (Flutter → API Gateway `:8080`)

| Tính năng | Endpoint qua Gateway | Service xử lý |
|---|---|---|
| Đăng nhập / Đăng ký / Refresh / Me | `/api/v1/auth/{login,register,refresh,logout,me}` | `identity_service` |
| Hồ sơ người cao tuổi, Nhà, Phòng | `/api/v1/me/elderly`, `/api/v1/elderly/**`, `/api/v1/homes/**` | `care_service` |
| Lịch & Nhật ký uống thuốc | `/api/v1/elderly/{id}/medication-schedules`, `/api/v1/medication-logs/**` | `care_service` |
| Đồng bộ lại lịch hiện có tới reminder devices | `POST /api/v1/elderly/{id}/medication-schedules/sync` | `care_service` |
| Thiết bị & Gán phòng | `/api/v1/devices/**` | `device_service` |
| Trạng thái & Hoạt động CSI | `/api/v1/elderly/{id}/devices/states`, `/api/v1/elderly/{id}/activities`, `/api/v1/elderly/{id}/monitoring/stream` (SSE) | `monitoring_service` |
| Sự kiện té ngã & SOS | `/api/v1/elderly/{id}/events`, `/api/v1/events/**`, `/api/v1/elderly/{id}/sos` | `event_service` |
| Thông báo | `/api/v1/notifications/**` | `notification_service` |

> **Giới hạn push:** SSE nhận real-time khi ứng dụng đang chạy foreground. Để nhận thông báo khi app ở background/đã đóng, cần thêm Firebase Messaging vào mobile, đăng ký FCM token tại `/api/v1/notifications/tokens` và cấu hình Firebase/FCM trên backend.
