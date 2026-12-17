# ElderCare WiFi-CSI: Giám sát hoạt động và phát hiện té ngã cho người cao tuổi

**Báo cáo đồ án môn học - Đồ án chuyên ngành 2 (DACN2)**

| Thông tin | Giá trị |
| --- | --- |
| Trường / Khoa | `[Tên trường]` / `[Tên khoa]` |
| Giảng viên hướng dẫn | `[Tên giảng viên]` |
| Sinh viên thực hiện | `[Họ tên]` |
| MSSV | `[MSSV]` |
| Lớp | `[Lớp]` |
| Chuyên ngành | `[Chuyên ngành]` |
| Ngày | 17/12/2026 |
| Repository | `wifi-csi-eldercare` |

> Ghi chú phạm vi: tác giả chủ yếu phụ trách **firmware** trên hai board ESP32-S3. Backend, mobile và huấn luyện model được trình bày để làm rõ bối cảnh hệ thống.
>
> Ghi chú trạng thái: báo cáo tách rõ phần **đã làm/đã đo** và phần **dự kiến**. Các mục dự kiến được đánh dấu rõ, không được trình bày như đã hoàn thành.

---

## Tóm tắt

Té ngã là một trong những rủi ro nguy hiểm nhất đối với người cao tuổi. Thiết bị đeo gây bất tiện, còn camera lại đặt ra vấn đề quyền riêng tư, đặc biệt trong phòng ngủ và phòng tắm. Vì vậy đồ án nghiên cứu phương án không xâm lấn dựa trên Channel State Information (CSI) của Wi-Fi. Hai board ESP32-S3 trao đổi khung ESP-NOW; board nhận trích xuất CSI, tạo cửa sổ `100 x 52` và chạy model CNN lượng tử hóa int8 ngay trên thiết bị. Sự kiện đã xác nhận được gửi lên ThingsBoard và tiêu thụ bởi hệ thống microservice Spring Boot. Ứng dụng Flutter giúp người chăm sóc theo dõi hoạt động, nhận cảnh báo té ngã/SOS và quản lý nhắc uống thuốc. Board ESP32 nhắc thuốc đồng thời đóng vai trò bộ phát CSI và lưu lịch thuốc nhận từ backend qua ThingsBoard RPC.

Đồ án đã xây dựng được đường đi end-to-end từ phần cứng đến cloud: link CSI chạy khoảng 50 gói/giây với `csi_len = 128` và không mất gói trong ring buffer ở phiên đo, firmware kết nối Wi-Fi/ThingsBoard, backend và app có các chức năng quản lý thiết bị/phòng, giám sát, sự kiện té ngã/SOS và nhắc thuốc. Báo cáo cũng ghi nhận trung thực các hạn chế: suy luận trên thiết bị mất vài giây mỗi cửa sổ, model int8 TFLite hiện cho xác suất gần như không đổi khi so sánh offline với model float, và chưa có đánh giá thống kê trên các lần té ngã thật. Đây là cơ sở cho các bước tiếp theo: convert lại model, tối ưu độ trễ, thích nghi theo phòng và kiểm chứng với người dùng thật.

**Từ khóa:** Wi-Fi CSI, phát hiện té ngã, ESP32-S3, TinyML, TFLite Micro, ThingsBoard, Spring Boot, Flutter.

**Từ viết tắt:** CSI (Channel State Information), RSSI (Received Signal Strength Indicator), TFLM (TensorFlow Lite Micro), MQTT (Message Queuing Telemetry Transport), RPC (Remote Procedure Call), JWT (JSON Web Token), FCM (Firebase Cloud Messaging), NVS (Non-Volatile Storage), PSRAM (Pseudo Static RAM), OTA (Over-The-Air update), SOS (tín hiệu cầu cứu khẩn cấp).

---

## Mở đầu

### Ứng dụng và lý do chọn đề tài

Người cao tuổi sống một mình có thể bị té ngã và không gọi được trợ giúp. Hệ thống camera có thể nhìn thấy sự cố nhưng đắt, phụ thuộc ánh sáng và thường bị từ chối trong không gian riêng tư. Thiết bị đeo phải sạc và phải được đeo. Cảm biến Wi-Fi hấp dẫn vì tận dụng tín hiệu không dây sẵn có, cơ thể người làm thay đổi tín hiệu, không thu hình ảnh và thiết bị có thể đặt kín đáo trong phòng.

### Mục tiêu

- Xây dựng nền tảng thu CSI trên hai board ESP32-S3.
- Chạy model nhận dạng 5 lớp hoạt động ngay trên thiết bị.
- Thêm tầng quyết định té ngã để giảm báo động giả do một khung hình sai.
- Gửi telemetry và sự kiện té ngã lên ThingsBoard.
- Tích hợp nhắc uống thuốc trên board phát CSI.
- Cung cấp backend và ứng dụng di động cho người chăm sóc.
- Ghi chép trung thực thiết kế, kết quả thử nghiệm và hạn chế.

### Phạm vi

Hệ thống đã triển khai:

- Thu CSI, tạo cửa sổ đặc trưng, suy luận và gửi telemetry trên ESP32-S3.
- Hiệu chuẩn baseline theo phòng và lưu profile trên thiết bị.
- Đồng bộ lịch thuốc, nhắc bằng LED/nút bấm vật lý.
- Tích hợp thiết bị ThingsBoard và rule chain.
- Backend microservice Spring Boot và app Flutter cho người chăm sóc.

Chưa bao gồm: độ chính xác y tế được chứng nhận, OTA production, lưu khóa an toàn, triển khai nhiều phòng quy mô lớn và đánh giá lâm sàng/thực địa hoàn chỉnh.

### Ý nghĩa

Đồ án minh họa một pipeline IoT hoàn chỉnh, bảo vệ quyền riêng tư, từ tín hiệu vô tuyến đến thông báo cho người chăm sóc. Đồng thời nó chỉ ra các bài toán khó: domain shift giữa các phòng, lượng tử hóa mạng nơ-ron cho vi điều khiển và độ trễ khi chạy CNN tương đối lớn trên thiết bị biên.

---

## Chương 1 - Tổng quan và cơ sở lý thuyết

### 1.1 Wi-Fi CSI

Trong Wi-Fi OFDM, dữ liệu được truyền trên nhiều subcarrier. Với mỗi subcarrier, bên nhận ước lượng hệ số kênh phức:

```text
H(f) = |H(f)| exp(j angle(H(f)))
```

Biên độ và pha mô tả ảnh hưởng của phòng, đồ đạc, tường và con người lên tần số đó. Đây là Channel State Information (CSI). Khác với một giá trị RSSI duy nhất, CSI chứa thông tin chi tiết theo subcarrier và thời gian. Chuyển động của người làm thay đổi kênh đa đường, nên chuỗi CSI theo thời gian mang “chữ ký” của đi bộ, ngồi, nằm hoặc té ngã.

Trên ESP32-S3 ở chế độ HT20, payload CSI là 128 byte: 64 subcarrier, mỗi subcarrier gồm phần ảo và phần thực. Firmware loại các null subcarrier `[0, 27..37]`, còn 52 subcarrier hữu ích.

### 1.2 ESP32-S3 và ESP-NOW

ESP-NOW là giao thức 2.4 GHz không cần kết nối cho trao đổi khung nhanh giữa các ESP32. Nó phù hợp với cảm biến CSI vì có thể phát ở tần số cố định (50 Hz trong đồ án), tạo trục thời gian ổn định cho cửa sổ trượt. ESP32-S3 có hai lõi, Wi-Fi, 16 MB flash và 8 MB PSRAM trên board sử dụng. PSRAM cần thiết vì tensor arena của mạng khoảng 4 MB.

### 1.3 Nhận dạng hoạt động và té ngã

Có hai cách tiếp cận:

- **Phân loại hoạt động:** ánh xạ một cửa sổ sang một trong các lớp `Jump`, `fall`, `sit`, `stand`, `walk`.
- **Phát hiện té ngã như bài toán quyết định:** té ngã là sự kiện hiếm, hậu quả cao, nên chỉ dùng output classifier là chưa đủ. Cần thêm ngưỡng tin cậy, xác nhận theo thời gian, logic hồi phục và cooldown.

Đồ án dùng classifier 5 lớp, sau đó firmware áp dụng **fall gate**: fall phải là lớp cao nhất, score vượt ngưỡng, xuất hiện ở nhiều lần suy luận liên tiếp và qua cooldown mới gửi cảnh báo.

### 1.4 Học sâu trên thiết bị biên với TFLite Micro

TensorFlow Lite for Microcontrollers (TFLM) chạy một tập con của TensorFlow Lite trên vi điều khiển. Model triển khai là CNN kiểu ResNet18 + MLP head. Lượng tử hóa toàn phần int8 chuyển trọng số và activation sang int8, giảm kích thước và tăng tốc kernel số nguyên. Tuy nhiên lượng tử hóa chỉ có ích nếu quá trình convert giữ được độ chính xác; phải so sánh output float và int8 trên cùng input.

### 1.5 Kiến trúc hệ thống IoT

```text
Tầng cảm biến      : ESP32-S3, CSI, nút bấm, LED
Tầng biên          : suy luận TFLite Micro, fall gate, hiệu chuẩn phòng
Tầng kết nối       : ESP-NOW, Wi-Fi, MQTT/TLS
Tầng nền tảng      : ThingsBoard Cloud
Tầng ứng dụng      : microservice Spring Boot, PostgreSQL, app Flutter
```

### 1.6 Công nghệ sử dụng

| Lĩnh vực | Công nghệ |
| --- | --- |
| Thiết bị biên | ESP32-S3, ESP-IDF 5.5.6, FreeRTOS |
| Runtime AI | TensorFlow Lite Micro, int8 ResNet18 + MLP |
| Vô tuyến | Wi-Fi 2.4 GHz, ESP-NOW, HT20 |
| Nền tảng IoT | ThingsBoard Cloud EU, MQTT |
| Backend | Spring Boot, Spring Cloud Gateway, Eureka, PostgreSQL, Flyway, JWT |
| Mobile | Flutter / Dart |
| Công cụ | Python, NumPy, PyTorch, TensorFlow, `csi_live_view.py` |

---

## Chương 2 - Khảo sát, phân tích và thiết kế hệ thống

### 2.1 Các bên liên quan và yêu cầu

| Tác nhân | Nhu cầu chính |
| --- | --- |
| Người cao tuổi | Không đeo thiết bị, không camera, được nhắc thuốc, có hỗ trợ khẩn cấp |
| Người chăm sóc / gia đình | Xem hoạt động, nhận cảnh báo té ngã/SOS, quản lý thuốc |
| Quản trị viên | Quản lý người dùng, nhà, phòng, thiết bị |
| Thiết bị ESP32 | Thu CSI, suy luận, báo trạng thái, nhận nhắc thuốc |

**Yêu cầu chức năng**

1. Thu CSI từ bộ phát đã cấu hình.
2. Phân loại hoạt động và phát hiện ứng viên té ngã.
3. Xác nhận té ngã trước khi gửi cảnh báo.
4. Gửi telemetry và sự kiện té ngã lên ThingsBoard.
5. Quản lý hồ sơ người cao tuổi, nhà, phòng và thiết bị.
6. Hiển thị lịch sử giám sát và cập nhật realtime trên app.
7. Quản lý lịch thuốc và gửi xuống ESP32 nhắc thuốc.
8. Cho phép người cao tuổi xác nhận uống thuốc bằng nút bấm.
9. Lưu và hiển thị sự kiện té ngã/SOS, lịch sử thông báo.
10. Hỗ trợ nhiều phòng và nhiều profile hiệu chuẩn.

**Yêu cầu phi chức năng**

- Quyền riêng tư: không upload CSI thô hay hình ảnh.
- Độ trễ: cảnh báo té ngã càng sớm càng tốt.
- Độ tin cậy: phát hiện tràn ring buffer; tự kết nối lại MQTT sau khi mất Wi-Fi.
- Khả dụng: giao diện người chăm sóc rõ ràng trên điện thoại.
- Bảo trì: firmware tách module thu nhận, suy luận, gate, profile, MQTT, nhắc thuốc.
- Bảo mật: JWT cho app/API, device token cho MQTT, webhook secret nội bộ.

### 2.2 Kiến trúc tổng thể

```text
┌─────────────────────────────┐        ESP-NOW 50 Hz        ┌─────────────────────────────┐
│ COM7: ESP32-S3 nhắc thuốc/TX│ ──────────────────────────> │ COM11: ESP32-S3 CSI node    │
│ - scheduler thuốc           │                             │ - thu CSI                   │
│ - LED WS2812                │                             │ - cửa sổ 100 x 52           │
│ - nút xác nhận              │                             │ - suy luận TFLite Micro     │
│ - phát ESP-NOW              │                             │ - fall gate                 │
│ - MQTT ThingsBoard          │                             │ - hiệu chuẩn profile phòng  │
└──────────────┬──────────────┘                             │ - MQTT / UART telemetry     │
               │                                            └──────────────┬──────────────┘
               │ MQTT                                                      │ MQTT / UART
               v                                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ ThingsBoard Cloud EU: thiết bị, telemetry, attributes, RPC, rule chain  │
        └──────────────────────────────────┬───────────────────────────────────────┘
                                           │ REST webhook
                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ API Gateway :8080 -> identity, care, device, monitoring, event,         │
        │ notification (Spring Boot + Eureka)                                     │
        └──────────────────────────────────┬───────────────────────────────────────┘
                                           │ REST / realtime
                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ App Flutter: Trang chủ, Giám sát, Thuốc, Hồ sơ/Cài đặt                  │
        └──────────────────────────────────────────────────────────────────────────┘
```

Ba luồng dữ liệu chính:

1. **Luồng CSI:** board phát -> ESP-NOW -> board nhận -> cửa sổ CSI -> model -> fall gate.
2. **Luồng té ngã:** board nhận -> ThingsBoard -> rule chain/webhook -> monitoring -> event -> notification -> app.
3. **Luồng thuốc:** app -> backend -> ThingsBoard RPC -> board nhắc thuốc -> LED/nút -> telemetry xác nhận -> ThingsBoard -> backend.

### 2.3 Thiết kế dữ liệu

Mỗi microservice sở hữu schema PostgreSQL riêng, quản lý migration bằng Flyway.

| Service | Bảng chính | Mục đích |
| --- | --- | --- |
| identity | `users`, `user_roles`, `refresh_tokens` | Xác thực, phân quyền, refresh token |
| care | `elderly_profiles`, `care_relationships`, `homes`, `rooms`, `medication_schedules`, `medication_reminders`, `medication_logs`, `medication_device_syncs` | Người cao tuổi, phòng, thuốc |
| device | `devices`, `device_room_assignments` | Thiết bị ESP32 và lịch sử gán phòng |
| monitoring | `device_latest_states`, `activity_events`, `device_status_history`, `integration_messages` | Telemetry CSI, hoạt động, online status, idempotency webhook |
| event | `fall_events`, `fall_event_transitions`, `sos_events`, `event_assignments` | Vòng đời té ngã/SOS và phân công người chăm sóc |
| notification | `user_devices`, `notifications`, `notification_deliveries` | FCM token, thông báo, lần gửi |

Các quyết định thiết kế quan trọng:

- `device_room_assignments` giữ lịch sử và ràng buộc tối đa một assignment đang hiệu lực bằng partial unique index.
- `integration_messages.message_id` là unique, giúp ingest webhook ThingsBoard có tính idempotent.
- `medication_logs` có unique `(schedule_id, scheduled_at)` để tránh xác nhận trùng.
- Thiết bị phân loại `CSI` và `REMINDER`.

### 2.4 Thiết kế API

App chỉ giao tiếp với API Gateway cổng `8080`. Gateway định tuyến theo path:

| Prefix | Service đích |
| --- | --- |
| `/api/v1/auth/**`, `/api/v1/users/**` | identity |
| `/api/v1/elderly/**`, `/api/v1/homes/**`, `/api/v1/rooms/**`, `/api/v1/medication-schedules/**` | care |
| `/api/v1/devices/**`, `/api/v1/rooms/*/devices` | device |
| `/api/v1/devices/*/state`, `/api/v1/elderly/*/activities`, `/api/v1/elderly/*/monitoring/stream` | monitoring |
| `/api/v1/elderly/*/events`, `/api/v1/events/**`, `/api/v1/sos/**` | event |
| `/api/v1/notifications/**` | notification |
| `/internal/integrations/thingsboard/**` | monitoring |
| `/internal/integrations/thingsboard/medication-confirmations` | care |

Gateway xác thực JWT với cùng secret như identity service và chuyển request đến service phù hợp qua Eureka.

### 2.5 Thiết kế giao diện mobile

Các ảnh dưới đây nằm trong `D:\dacn2\appimg`.

![Hình 2.1 - Đăng nhập và cấu hình gateway](appimg/1797453136455_406112524501691148_406112524501691148_d6cb087e5512a37103b423dd55455c47.jpg)

**Hình 2.1 - Màn hình đăng nhập.** Người chăm sóc nhập URL API Gateway, email, mật khẩu; có liên kết đăng ký tài khoản.

![Hình 2.2 - Trang chủ](appimg/1797453374623_406112524501691148_406112524501691148_55ce076a71892d828a30f1826fb8d31d.jpg)

**Hình 2.2 - Trang chủ.** Hiển thị người cao tuổi, trạng thái an toàn, cảm biến CSI, nút SOS, tóm tắt thuốc hôm nay và lối tắt giám sát CSI.

![Hình 2.3 - Giám sát: lịch sử hoạt động](appimg/1797453385557_406112524501691148_406112524501691148_d09b4cbad0e998f15dceff7e462c6a4a.jpg)

**Hình 2.3 - Giám sát: lịch sử hoạt động.** Hiển thị thiết bị trong phòng, timeline trạng thái hoạt động và cập nhật realtime.

![Hình 2.4 - Giám sát: cảnh báo và SOS](appimg/1797453394611_406112524501691148_406112524501691148_30ec7512f3bfd549da6a9ad537781959.jpg)

**Hình 2.4 - Giám sát: cảnh báo/SOS.** Hiển thị sự kiện té ngã (kể cả báo động giả) và các sự kiện SOS đã xử lý.

![Hình 2.5 - Quản lý thuốc](appimg/1797453404690_406112524501691148_406112524501691148_294865fd7ed2e7c7573d3fde116550a8.jpg)

**Hình 2.5 - Quản lý thuốc.** Lịch, thiết bị nhắc thuốc, liều hôm nay và danh sách lịch thuốc.

![Hình 2.6 - Hồ sơ và cài đặt](appimg/1797453431318_406112524501691148_406112524501691148_5d1cd9b3f6cd2ea005504aacbfc0e6c9.jpg)

**Hình 2.6 - Hồ sơ và cài đặt.** Thông tin người cao tuổi, nhà/phòng, danh sách thiết bị, mục cấu hình Wi-Fi, gateway URL và đăng xuất.

![Hình 2.7 - Tạo lịch uống thuốc](appimg/1797453492846_406112524501691148_406112524501691148_7502a163a6ec9f733b5f624e63dca651.jpg)

**Hình 2.7 - Tạo lịch uống thuốc.** Nhóm thuốc, liều, hướng dẫn (tùy chọn), thời gian dùng, các khung giờ nhắc và nút lưu.

### 2.6 Thiết kế firmware

**Vai trò board**

- `COM7`: `esp32-csi-reminder` - nhắc thuốc, LED WS2812, nút xác nhận, phát ESP-NOW.
- `COM11`: `esp32-csi-node` - nhận CSI, suy luận AI, fall gate, hiệu chuẩn phòng, telemetry MQTT/UART.

**Module firmware**

| Module | Trách nhiệm |
| --- | --- |
| `csi_capture.c` | Cấu hình promiscuous, CSI callback, lọc MAC, log gain |
| `csi_ring.c` | Ring buffer giữa CSI callback và task suy luận |
| `csi_features.c` | Tính biên độ, bỏ null subcarrier, cửa sổ 100 gói, motion |
| `infer.cpp` | Nạp TFLM, kiểm tra contract, lượng tử input, invoke, giải lượng tử output |
| `fall_gate.c` | State machine xác nhận/re-arm/cooldown |
| `room_profile.c` | Thu baseline phòng trống, lưu NVS nhiều profile, áp calibration, chọn theo fingerprint |
| `tb_client.c` | Kết nối MQTT, telemetry, fall event, attributes, RPC |
| `infer_task.c` | Vòng lặp biên và dòng `INFER` UART |
| `csi_sender.c` | Phát ESP-NOW 50 Hz từ board nhắc thuốc |
| `med_store.c` / `med_scheduler.c` | Lịch thuốc, timezone, nhắc, xác nhận |
| `reminder_led.c` / `ws2812_led.c` | Nháy LED trắng qua RMT |

**State machine fall gate**

```text
raw fall ----(N lần liên tiếp)----> confirmed ----+
     ^                                            |
     |                                            v
     +---- re-arm (M lần non-fall) <---- cooldown -+
```

Mặc định: `N = 2`, `M = 2`, cooldown `60 s`, ngưỡng score fall `0.80`.

**Hiệu chuẩn phòng**

Profile lưu mean/std theo từng subcarrier từ lần thu phòng trống (mặc định 30 s). Khi chạy, firmware có thể trừ baseline hoặc áp dụng robust z-score, sau đó kẹp về dải input của model. Profile lưu trong NVS namespace `room_prof`, chọn thủ công qua RPC hoặc tự động theo fingerprint gần nhất. Motion luôn tính từ CSI gốc để ngưỡng motion không bị đổi nghĩa.

### 2.7 Thiết kế truyền thông

| Link | Payload | Ghi chú |
| --- | --- | --- |
| ESP-NOW | 4 byte sequence | 50 Hz, broadcast, cùng kênh Wi-Fi |
| UART | `CSI_DATA` CSV + `INFER` JSON | 921600 baud cho debug/công cụ PC |
| MQTT | 6 khóa telemetry / fall event | Device token ThingsBoard, TLS 8883 |
| MQTT RPC | `setMedicationSchedule`, method profile phòng | Server-side RPC ThingsBoard |
| REST | JSON qua HTTPS | Flutter -> API Gateway -> services |
| Webhook | JSON qua HTTPS | ThingsBoard rule chain -> backend |

---

## Chương 3 - Xây dựng, triển khai và đánh giá

### 3.1 Môi trường phát triển

| Công cụ | Phiên bản / ghi chú |
| --- | --- |
| ESP-IDF | 5.5.6 |
| Target | `esp32s3` |
| Java / Spring Boot | Java 21; Spring Boot 4.1.2 (gateway, identity, discovery) và 4.2.0 (các service nghiệp vụ) |
| Spring Cloud | 2026.0.0 |
| PostgreSQL | 18.7 (Docker) |
| Flutter / Dart | Dart SDK `^3.12.2`; Flutter, Riverpod, Dio |
| ThingsBoard | Cloud EU |
| Python | 3.13 cho AI/công cụ phân tích |

### 3.2 Hiện thực backend

Backend gồm các Spring Boot service sau API Gateway và Eureka. Identity service cấp JWT access/refresh token. Care service quản lý hồ sơ người cao tuổi, nhà, phòng, lịch thuốc. Device service ánh xạ hardware ID ESP32 sang ThingsBoard device ID và phòng. Monitoring service ingest telemetry ThingsBoard, lưu trạng thái mới nhất, activity event và bản ghi idempotency. Event service quản lý vòng đời té ngã/SOS và phân công người chăm sóc. Notification service lưu FCM token và gửi push notification.

Webhook ThingsBoard được bảo vệ bằng webhook secret nội bộ. Gateway định tuyến `/internal/integrations/thingsboard/**` tới monitoring và endpoint xác nhận thuốc tới care.

### 3.3 Hiện thực mobile

App Flutter tổ chức theo feature:

```text
lib/
  core/       network, theme, cấu hình
  features/   auth, device, event, medication, monitoring
  shared/     widget và model dùng chung
```

App chỉ gọi API Gateway. Cập nhật giám sát được hiển thị dưới dạng timeline hoạt động và thẻ cảnh báo; chức năng thuốc có lịch, mục thiết bị nhắc thuốc và hộp thoại tạo lịch.

### 3.4 Hiện thực firmware

**Thu CSI và tạo cửa sổ**

1. CSI callback nhận frame ở promiscuous mode.
2. Chỉ nhận frame từ `CSI_SENDER_MAC` đã cấu hình.
3. Tính biên độ từ cặp `(imag, real)`.
4. Bỏ null subcarrier -> 52 giá trị.
5. Ghi vào cửa sổ trượt `100 x 52`.
6. Biên độ gốc cũng được giữ để tính motion và thu baseline phòng.

**Suy luận**

Firmware kiểm tra contract (`[1,100,52,1]` int8 input, `[1,5]` int8 output), lượng tử với scale `0.1702611297`, zero point `-128`, gọi TFLM, giải lượng tử với scale `0.00390625`, zero point `-128`, và xuất `state`, `fall_score`, `scores`, `model_ok`, `infer_ms` trên dòng `INFER`.

**Telemetry**

```json
{"rssi":-37.0,"pps":49.5,"motion":0.0041,"presence":1,
 "state":"walk","csi_len":128}
```

Fall event:

```json
{"event":"fall","score":0.93,"state":"fall","motion":0.41}
```

**Nhắc thuốc**

Board nhắc thuốc nhận `setMedicationSchedule` qua RPC ThingsBoard, lưu lịch vào NVS, kiểm tra ngày/timezone/trạng thái, nháy LED WS2812 trắng 10 giây và gửi xác nhận khi nhấn nút BOOT. Bộ phát ESP-NOW độc lập đã được gộp vào board này để một board vừa nhắc thuốc vừa phát CSI.

### 3.5 Model AI

| Thông số | Giá trị |
| --- | --- |
| Lớp | `Jump`, `fall`, `sit`, `stand`, `walk` |
| Input | 100 frame x 52 subcarrier |
| Model | Backbone kiểu ResNet18 + MLP head |
| File triển khai | `firmware/common/model_wifall.tflite` (11.358.144 byte) |
| Arena | 4096 KB PSRAM |
| Dataset (đường dẫn công khai thay thế) | `D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets` |
| Notebook | `ai/notebooks/train_esp32s3_5class.ipynb`, notebook 6 lớp legacy |

Tiền xử lý bỏ null subcarrier và chuẩn hóa theo từng subcarrier trên cửa sổ. Dữ liệu huấn luyện dùng bộ hoạt động FA/GU/LD/SD/WA và ánh xạ sang lớp sản phẩm (`GU` là chuyển tiếp, không phải đứng yên).

### 3.6 Tích hợp ThingsBoard

1. Tạo device cho CSI node và reminder.
2. Copy device access token vào cấu hình firmware (không commit).
3. Thiết bị publish telemetry lên `v1/devices/me/telemetry`.
4. Rule chain lọc telemetry và chuyển fall/activity/status tới webhook backend.
5. Reminder subscribe RPC và backend gửi lịch thuốc.
6. Reminder publish telemetry xác nhận; rule chain chuyển tới endpoint xác nhận thuốc.

### 3.7 Kiểm thử và đánh giá

#### 3.7.1 Kết quả build

| Firmware | Kích thước binary | Partition | Còn trống |
| --- | --- | --- | --- |
| `esp32-csi-node` | 12.556.336 B (`0xBF9830`) | 12.5 MB factory | ~4% |
| `esp32-csi-reminder` | 1.029.744 B (`0xFB670`) | 1 MB | ~2% |

Cả hai build thành công với ESP-IDF 5.5.6.

#### 3.7.2 Smoke test link CSI

| Chỉ số | Kết quả |
| --- | --- |
| Gói nhận từ COM7 | ~48-50 gói/s |
| `csi_len` | 128 |
| Mất gói ring buffer | 0 |
| RSSI | khoảng -37 dBm |
| `model_ok` | 1 |
| Thời gian suy luận | ~5.7-7.4 s tùy lần build/chạy |

#### 3.7.3 Test hiệu chuẩn phòng

Thu phòng trống (có người đang ngủ ngoài đường truyền trực tiếp) cho kết quả:

```text
calibrated profile='room1' samples=1424 base_mean=11.214 base_std=1.000
```

Profile được lưu và kích hoạt. Điều này xác nhận đường thu/NVS/áp dụng. Chưa chứng minh calibration cải thiện độ chính xác té ngã.

#### 3.7.4 Kiểm tra tính nhất quán model

Đánh giá trên PC với 300 cửa sổ dataset đã lưu:

| Runtime | Accuracy trên mẫu | Đồng thuận với PyTorch |
| --- | --- | --- |
| PyTorch float32 | cao trên mẫu thử | 1.00 (tham chiếu) |
| TFLite float32 | giống PyTorch | 1.00 |
| TFLite int8 (đang triển khai) | ~0.14 | ~0.14 |

Output int8 gần như không đổi (`[0.215, 0.172, 0.207, 0.188, 0.219]`) với các input rất khác nhau. Đây là lỗi convert/lượng tử hóa, không phải domain dữ liệu: bản float32 TFLite khớp PyTorch, còn int8 bị “sập”. Đây là vấn đề AI ưu tiên cao nhất.

#### 3.7.5 Test nhắc thuốc

Log cho thấy RPC được lưu và kích hoạt:

```text
RPC method=setMedicationSchedule params={... "medicineName":"Thuốc Huyết áp" ...}
med_store: stored schedule=... version=0 status=ACTIVE reminders=3 total=1
med_scheduler: REMINDER ... time=23:58 ... tz=Asia/Ho_Chi_Minh
```

Driver WS2812 đã chuyển sang LED RGB onboard và build thành công; chưa xác minh trực quan trên phần cứng.

#### 3.7.6 Giao diện mobile và backend

Hình 2.1-2.7 thể hiện luồng đăng nhập, trang chủ, giám sát, thuốc và cài đặt. Backend có integration test cho đồng bộ thuốc và ThingsBoard client.

### 3.8 Hạn chế

1. **Model int8 bị sập:** model TFLite int8 đang triển khai chưa dùng được; cần convert lại hoặc dùng chiến lược lượng tử khác.
2. **Độ trễ suy luận:** vài giây mỗi cửa sổ là quá chậm cho cảnh báo té ngã real-time.
3. **Chưa đánh giá bằng fall trial:** chưa đo precision, recall, false alarm trên người thật.
4. **Domain shift:** model train ở một phòng không tự động đúng ở phòng khác; calibration chỉ là bước giảm thiểu đầu tiên.
5. **Confidence calibration:** score live thường sát nhau nên trạng thái `uncertain` xuất hiện nhiều.
6. **Áp lực partition:** cả hai firmware đều gần đầy partition.
7. **Chưa có OTA/bảo mật production.**
8. **Đồng bộ trạng thái room-profile:** `room_profile` được truy cập từ task MQTT và task suy luận; bản production nên có mutex.

### 3.9 Triển khai

Triển khai gồm flash hai board, cấu hình Wi-Fi/ThingsBoard cục bộ, chạy backend và cài app Flutter. Lệnh ở Phụ lục B. Không commit secret (`sdkconfig`, `.env`, token ThingsBoard).

---

## Kết luận và hướng phát triển

### Kết quả đạt được

- Xây dựng được pipeline cảm biến CSI hai board chạy trên phần cứng ESP32-S3 thật.
- Firmware hỗ trợ thu CSI, tạo cửa sổ, suy luận TFLM, fall gate, profile phòng, MQTT/UART và nhắc thuốc với LED onboard.
- Backend và app mobile hiện thực các luồng chính: giám sát, sự kiện té ngã/SOS, thuốc, thiết bị và phòng.
- Hệ thống có tài liệu, script, hướng dẫn cấu hình và runbook để tái lập.

### Hướng phát triển

1. **Sửa model int8:** convert lại với representative dataset đã kiểm chứng, so sánh float/int8 và đặt acceptance gate (`agreement >= 0.98`, accuracy drop <= 2%).
2. **Tối ưu độ trễ:** backbone nhỏ hơn, pruning, kernel ESP-DL hoặc giảm tần số input; đo lại trên thiết bị.
3. **Thích nghi phòng:** baseline phòng trống, few-shot fine-tune head, test-time normalization và đánh giá leave-one-room-out.
4. **Đánh giá thực địa:** thu dữ liệu hoạt động bình thường và fall trial an toàn; báo cáo precision/recall/F1 và số báo động giả mỗi giờ.
5. **Logic thời gian tốt hơn:** fall candidate -> confirmed -> recovery, kèm quy tắc nhắc lại/quá hạn.
6. **Hoàn thiện production:** OTA, lưu trữ an toàn, provisioning thiết bị, rate limiting và CI test.
7. **Kiểm chứng lâm sàng:** làm việc với người chăm sóc và tuân thủ quy tắc an toàn khi thử té ngã.

### Lộ trình hoàn thiện và tiêu chí nghiệm thu

Bảng dưới đây chuyển các phần còn lại thành mốc đo được. Đây là kế hoạch mục tiêu, không phải khẳng định các kết quả đó đã có.

| Giai đoạn | Mục tiêu | Sản phẩm | Tiêu chí nghiệm thu | Trạng thái |
| --- | --- | --- | --- | --- |
| P0 | Model int8 khớp float | `model_wifall.tflite` + config convert lại | Đồng thuận với model float >= 0.98; giảm accuracy <= 2% | Dự kiến |
| P1 | Độ trễ suy luận | Model/kernel tối ưu hoặc backbone nhỏ hơn | `infer_ms` <= 2000 ms cho demo; mục tiêu <= 500 ms | Dự kiến |
| P2 | Thích nghi phòng | Profile calibration + few-shot head | Fall recall >= 0.90, precision >= 0.85, <= 1 báo động giả/giờ ở 3 phòng | Dự kiến |
| P3 | Kiểm chứng thực địa | Dữ liệu hoạt động có nhãn + fall trial an toàn | >= 10 người, >= 20 lần té ngã, báo cáo F1 theo từng người | Dự kiến |
| P4 | Hoàn thiện production | OTA, lưu trữ an toàn, CI | OTA có ký, không lộ secret, test tự động pass | Dự kiến |
| P5 | Báo cáo cuối | Kết quả đo thật | Thay toàn bộ số liệu hiệu năng bằng đo lường thực tế | Dự kiến |

---

## Tài liệu tham khảo

1. Espressif Systems, *ESP-IDF Programming Guide*, ESP-IDF 5.5.
2. TensorFlow, *TensorFlow Lite Micro* documentation.
3. ThingsBoard, *ThingsBoard documentation* (MQTT, RPC, rule engine).
4. Spring Boot và Spring Cloud Gateway documentation.
5. Flutter documentation.
6. Tài liệu trong repository: `docs/architecture/ai-model-integration.md`, `docs/architecture/telemetry-schema.md`, `docs/architecture/end-to-end-runbook.md`, `docs/hardware/board-inventory.md`.
7. `[Bổ sung tài liệu tham khảo học thuật về Wi-Fi sensing / CSI fall detection]`.

---

## Phụ lục A - Cấu hình chính

| Tham số | Mặc định | Ý nghĩa |
| --- | --- | --- |
| `CSI_CHANNEL` | 11 | Kênh Wi-Fi/ESP-NOW |
| `CSI_SENDER_MAC` | theo board | Lọc MAC ở board nhận |
| `INFER_PERIOD_MS` | 2000 (build local có thể 10000) | Chu kỳ suy luận |
| `WIFALL_MOTION_THRESHOLD_X10000` | 200 (test local: 35) | Ngưỡng motion |
| `WIFALL_FALL_SCORE_THRESHOLD_X100` | 80 | Ngưỡng score fall |
| `FALL_CONFIRM_SAMPLES` | 2 | Số lần fall liên tiếp |
| `FALL_REARM_SAMPLES` | 2 | Số lần non-fall để re-arm |
| `FALL_COOLDOWN_SECONDS` | 60 | Cooldown cảnh báo |
| `ROOM_CALIBRATION_MODE` | subtract | Hoặc robust z-score |
| `ROOM_CALIBRATION_DEFAULT_MS` | 30000 | Thời gian thu phòng trống |
| `ROOM_CALIBRATION_MAX_AMP_X10` | 450 | Kẹp biên độ sau calibration |
| `TB_PUBLISH_INTERVAL_S` | 15 | Chu kỳ telemetry |
| `REMINDER_LED_DURATION_MS` | 10000 | Thời gian nháy LED trắng |

## Phụ lục B - Lệnh hữu ích

```powershell
# ESP-IDF
. C:\esp\v5.5.6\esp-idf\export.ps1

# Board nhắc thuốc / TX
cd firmware\esp32-csi-reminder
idf.py build
idf.py -p COM7 flash monitor

# Board CSI / RX
cd ..\esp32-csi-node
idf.py build
idf.py -p COM11 flash monitor

# Xem CSI trực tiếp
python tools\csi_live_view.py --port COM11 --baud 921600

# Backend
cd backend
[lenh build/run]

# Mobile
cd mobile\eldercare_csi
flutter run
```

## Phụ lục C - Checklist kiểm thử

| Test | Trạng thái |
| --- | --- |
| Build firmware reminder | Đã làm |
| Build firmware CSI node | Đã làm |
| Kết nối Wi-Fi + MQTT trên 2 board | Đã làm |
| Link ESP-NOW CSI ở 2 m | Đã làm (~49 gói/s, không mất gói) |
| Thu baseline phòng | Đã làm (`room1`, 1424 mẫu) |
| So khớp model int8 với float | **Thất bại** (cần sửa) |
| Độ trễ suy luận | **Kém** (~5.7-7.4 s) |
| RPC thuốc lưu/kích hoạt | Đã làm |
| Kiểm tra trực quan WS2812 | Chờ test phần cứng |
| Fall trial trên đệm | Chưa làm |
| Precision / recall / báo động giả | Chưa làm |
| Ảnh giao diện app | Đã có |
| Unit/integration test backend | `[điền kết quả chính xác]` |

## Phụ lục D - Hình ảnh cần bổ sung

Báo cáo đã dùng 7 ảnh giao diện app trong `D:\dacn2\appimg` (đã copy vào `docs/report/appimg`). Nên bổ sung:

1. Ảnh hai board ESP32-S3 đặt cách nhau 2 m, cao khoảng 1 m.
2. Ảnh UART monitor có `CSI_DATA` và `INFER`.
3. Trang “Latest telemetry” của device ThingsBoard.
4. Rule chain ThingsBoard có node webhook.
5. Log backend khi nhận webhook xác nhận thuốc.
6. Log hiệu chuẩn phòng (`calibrated profile='room1' ...`).
7. Bố trí fall trial an toàn trên đệm, có người hỗ trợ.
8. Bảng/ERD cơ sở dữ liệu nếu báo cáo cần hình thiết kế dữ liệu.
