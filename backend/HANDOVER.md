# TÀI LIỆU BÀN GIAO — BACKEND MICROSERVICES (WiFi CSI Eldercare)

Tài liệu này mô tả trạng thái bàn giao đầy đủ của phần Backend theo
`Bao_cao_de_xuat_kien_truc_backend_microservices.docx`, bao gồm toàn bộ 8 service
(Discovery, API Gateway, Identity, Care, Device, Monitoring, Event, Notification) và
Swagger UI tập trung.

---

## 1. Tổng quan & danh sách Service

Hệ thống giám sát & chăm sóc người cao tuổi tại nhà: ESP32 thu WiFi CSI → ThingsBoard → Backend
Spring Boot Microservices → App Flutter.

| Service | Vai trò | Build | Java | Port | Eureka name | Database |
|---|---|---|---|---|---|---|
| `discovery_server` | Eureka Server (service registry) | Maven | 21 | 8761 | - | - |
| `api_gateway` | Điểm vào API, định tuyến, CORS, JWT, Swagger UI | Maven | 21 | 8080 | `gateway-service` | - |
| `identity_service` | Tài khoản, JWT, refresh token | Maven | 17 | 8081 | `identity-service` | `identity_db` |
| `care_service` | Hồ sơ người già, quan hệ theo dõi, nhà/phòng, lịch & nhắc thuốc | Maven | 21 | 8082 | `care-service` | `care_db` |
| `device_service` | Đăng ký thiết bị, ánh xạ ThingsBoard, gán phòng | Maven | 21 | 8083 | `device-service` | `device_db` |
| `monitoring_service` | Trạng thái hiện tại, lịch sử activity, heartbeat, online/offline | Maven | 21 | 8084 | `monitoring-service` | `monitoring_db` |
| `event_service` | Fall Event (chống trùng + state machine), SOS, phân công xử lý | Maven | 21 | 8085 | `event-service` | `event_db` |
| `notification_service` | Quản lý FCM token, gửi thông báo đẩy và lưu lịch sử gửi | Maven | 21 | 8086 | `notification-service` | `notification_db` |

---

## 2. Kiến trúc & luồng

```
Device ──telemetry/status──> ThingsBoard ──Rule Engine webhook──> Monitoring Service
                                                                    │ (FALL)
Flutter ──REST + SSE──> API Gateway ──lb──> Identity / Care / Device / Monitoring / Event / Notification
                                                                    │
Care Service (Medication Scheduler) ──────────────────────────> Notification Service ──> FCM
Event Service ──lb(REST nội bộ)──> Device / Care Service ─────> Notification Service ──> FCM
Care Service ──MedicationHardwareChannel (toggle)──> ThingsBoard ──> ESP32 (khi bật phần cứng)
```

- Backend **không** host MQTT Broker, **không** kết nối MQTT trực tiếp ESP32.
- Mỗi service sở hữu database riêng, không FK vật lý xuyên service (chỉ tham chiếu UUID logic).
- Flyway quản lý schema; `spring.jpa.hibernate.ddl-auto=validate`.

---

## 3. Cấu hình môi trường

Tất cả biến môi trường nằm trong `backend/.env.example` (copy thành `backend/.env` trước khi chạy):

- **ThingsBoard:** `THINGSBOARD_BASE_URL`, `THINGSBOARD_JWT_TOKEN`, `API_KEY`, `DEVICES_ACCESS_TOKEN`,
  `THINGSBOARD_WEBHOOK_SECRET` (gửi qua header `X-Webhook-Secret`).
- **Monitoring realtime:** `MONITORING_OFFLINE_AFTER_SECONDS` (mặc định 60 giây),
  `MONITORING_OFFLINE_CHECK_INTERVAL_MS` (15 giây), `MONITORING_SSE_HEARTBEAT_INTERVAL_MS` (20 giây).
- **JWT (dùng chung Gateway + Identity):** `JWT_SECRET`, `JWT_ISSUER`, `JWT_ACCESS_TTL`, `JWT_REFRESH_TTL`.
  > `JWT_SECRET` **bắt buộc giống nhau** ở `identity_service` và `api_gateway`.
- **Database:** `IDENTITY_DB_*`, `CARE_DB_*`, `DEVICE_DB_*`, `MONITORING_DB_*`, `EVENT_DB_*`, `NOTIFICATION_DB_*`.
- **Medication (Software-first & Hardware toggle):**
  - `MEDICATION_HARDWARE_SYNC_ENABLED=true` trong `.env.example` và `care_service`; phần mềm vẫn tạo notification/log như trước.
  - RPC phần cứng chỉ gửi tới thiết bị có `device_category=REMINDER` đang `ACTIVE`, không fallback sang CSI.
  - `MEDICATION_MISSED_GRACE_MINUTES=60` (thời gian ân hạn trước khi chuyển `PENDING` → `MISSED`).
- **Eureka:** `EUREKA_SERVER_URL` (mặc định `http://localhost:8761/eureka`).
- **FCM (Notification Service):** `FCM_ENABLED=false` (dev mặc định log-only), `FCM_ENDPOINT`, `FCM_SERVICE_ACCOUNT_FILE`. Endpoint phải dùng đúng Firebase Project ID. Backend dùng Google Application Default Credentials (ADC) để tự làm mới OAuth access token; local có thể chạy `gcloud auth application-default login`, còn production nên gắn service account cho workload. Có thể nạp JSON từ `classpath:` cho demo, nhưng khóa sẽ được đóng gói vào JAR; production phải lưu file ngoài artifact/repository hoặc dùng ADC.
- **Seed (dev):** `APP_SEED_ENABLED`, `APP_SEED_ADMIN_EMAIL`, `APP_SEED_ADMIN_PASSWORD`.

Các biến DB của `database/docker-compose.yml` nằm ở `database/.env` (xem `database/.env.example`).

---

## 4. Hướng dẫn chạy

### 4.1. Khởi động PostgreSQL (Docker)

```powershell
cd d:\DACN2\wifi-csi-eldercare\database
docker compose up -d
```

Script `database/init/01-create-databases.sh` tạo 6 database + role:
`identity_db`, `care_db`, `device_db`, `monitoring_db`, `event_db`, `notification_db` (PostgreSQL ở `localhost:55432`).

### 4.2. Chạy toàn bộ 8 service (khuyến nghị dùng JAR để tiết kiệm RAM trên Windows)

Đóng gói JAR (chỉ cần chạy lại khi sửa code):
```powershell
.\mvnw.cmd package -DskipTests
```

Chạy theo thứ tự **Discovery → các service con → API Gateway** (nên kèm `-Xms32m -Xmx192m -XX:+UseSerialGC` nếu chạy cả 8 service trên cùng máy Windows):

```powershell
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar discovery_server\target\discovery_server-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar identity_service\target\identity_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar care_service\target\care_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar device_service\target\device_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar monitoring_service\target\monitoring_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar event_service\target\event_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar notification_service\target\notification_service-0.0.1-SNAPSHOT.jar
java -Xms32m -Xmx192m -XX:+UseSerialGC -jar api_gateway\target\api_gateway-0.0.1-SNAPSHOT.jar
```

Hoặc chạy chế độ dev từng service bằng Maven: `.\mvnw.cmd spring-boot:run`.
- **Swagger UI tập trung:** `http://localhost:8080/swagger-ui.html`
- **Eureka Dashboard:** `http://localhost:8761`
- **Health check:** `http://localhost:{port}/actuator/health`

---

## 5. Bảo mật & luồng xác thực JWT

1. Flutter gọi `POST /api/v1/auth/login` → nhận `accessToken` + `refreshToken`.
2. Các API khác gọi qua Gateway với header `Authorization: Bearer <accessToken>`.
3. **Gateway** (`JwtAuthenticationFilter`) xác thực chữ ký + issuer, inject header `X-User-Id`, `X-User-Email`, `X-User-Roles`.
4. Endpoint công khai qua Gateway: `/api/v1/auth/**`, `/actuator/**`, `/swagger-ui/**`, `/v3/api-docs/**`, `/webjars/**`.
5. API nội bộ dùng prefix `/internal/...`, **không** đi qua Gateway.

---

## 6. Thiết kế nhắc thuốc: Software-first & Mở rộng phần cứng tối giản

### 6.1. Luồng nhắc thuốc qua phần mềm (đang bật mặc định)
- `MedicationSchedulerService` (`care_service`) chạy định kỳ (`app.medication.reminder-check-ms=60000`ms):
  1. Quét các `medication_schedules` đang `ACTIVE` trong khoảng `start_date`..`end_date` theo `timezone`.
  2. Với mỗi `medication_reminders` đang `enabled=true` đến giờ nhắc, tạo bản ghi `medication_logs` trạng thái `PENDING` (idempotent theo `UNIQUE(schedule_id, scheduled_at)`).
  3. Gọi `notification_service` (`/internal/notifications/send`) để gửi thông báo `MEDICATION_REMINDER` tới toàn bộ người thân (`care_relationships` `ACTIVE`).
  4. Sau `app.medication.missed-grace-minutes` (mặc định 60 phút) nếu log vẫn `PENDING`, tự động chuyển `MISSED` và gửi thông báo `MEDICATION_MISSED`.
- Người dùng xem và tương tác qua app Flutter:
  - `GET /api/v1/elderly/{id}/medication-logs` (lọc theo `?status=PENDING|TAKEN|SKIPPED|MISSED`)
  - `GET /api/v1/medication-schedules/{id}/logs`
  - `POST /api/v1/medication-logs/{id}/confirm` (chuyển `TAKEN`)
  - `POST /api/v1/medication-logs/{id}/skip` (chuyển `SKIPPED`)
  - `POST /api/v1/elderly/{id}/medication-reminders/trigger-check` (kích hoạt kiểm tra ngay để test/demo)

### 6.2. Cách bật nhắc thuốc qua phần cứng (ESP32 / ThingsBoard) đơn giản nhất
- Toàn bộ giao tiếp đẩy lịch xuống phần cứng được trừu tượng hóa qua interface `MedicationHardwareChannel`:
  - Với `MEDICATION_HARDWARE_SYNC_ENABLED=false`, dùng `SoftwareOnlyHardwareChannel` (no-op, không gọi ThingsBoard).
  - Với cấu hình hiện tại `true`, `ThingsBoardHardwareChannel` gửi RPC `setMedicationSchedule` chỉ đến reminder device đang hoạt động, được gán vào phòng thuộc nhà của người cao tuổi.
  - Khi thêm/gán/provision reminder device, app gọi `POST /api/v1/elderly/{id}/medication-schedules/sync` để gửi lại các lịch hiện có. Tạo/sửa/xóa lịch tiếp tục đồng bộ qua luồng hiện hữu.
  - Thiết bị gửi `MEDICATION_CONFIRMATION` telemetry khi người dùng bấm nút xác nhận. Rule Chain chỉ cần chuyển telemetry này tới webhook sẵn có `POST /internal/integrations/thingsboard/medication-confirmations`; RPC lịch thuốc không cần Rule Chain riêng.
  - Device category được lưu trong `devices.device_category` (`CSI` mặc định, `REMINDER` cho thiết bị thuốc) và đồng bộ thành SERVER_SCOPE attributes `deviceCategory` / `deviceRole` trên ThingsBoard.

---

## 7. Chi tiết từng service

### 7.1. Identity Service (`identity_service`, 8081, `identity_db`)
- **Bảng:** `users`, `user_roles`, `refresh_tokens` (`V1`…`V3`).
- `POST /api/v1/auth/register|login|refresh|logout`, `GET /api/v1/auth/me`, `GET /api/v1/users`, `GET /api/v1/users/{id}`, `GET /internal/users/{id}`.
- Seeder dev: `admin@example.com` / `Admin@123`.

### 7.2. Care Service (`care_service`, 8082, `care_db`)
- **Bảng:** `elderly_profiles`, `care_relationships`, `homes`, `rooms`, `medication_schedules`, `medication_reminders`, `medication_logs`, `medication_device_syncs` (`V1`…`V8`).
- API: `/api/v1/elderly/**`, `/api/v1/me/elderly`, `/api/v1/homes/**`, `/api/v1/rooms/**`, `/api/v1/medication-schedules/**`, `/api/v1/medication-logs/**`.
- Internal: `/internal/elderly/{id}`, `/internal/rooms/{roomId}/context`, `/internal/elderly/{id}/caregivers`, `/internal/integrations/thingsboard/medication-confirmations`.

### 7.3. Device Service (`device_service`, 8083, `device_db`)
- **Bảng:** `devices`, `device_room_assignments` (`V1`…`V2`).
- API: `/api/v1/devices/**`, `/api/v1/rooms/{roomId}/devices`.
- Internal: `/internal/devices/by-thingsboard/{tbId}`, `/internal/rooms/{roomId}/devices`, `/internal/devices/{deviceId}/current-room`.

### 7.4. Monitoring Service (`monitoring_service`, 8084, `monitoring_db`)
- **Bảng:** `device_latest_states`, `activity_events`, `device_status_history`, `integration_messages` (`V1`…`V4`).
- **Integration webhook (idempotent theo `messageId`):**
  - `POST /internal/integrations/thingsboard/telemetry` (`ACTIVITY_UPDATE`, `HEARTBEAT`; nếu `activity=FALL` sẽ đẩy sang `event_service`).
  - `POST /internal/integrations/thingsboard/device-status` (`DEVICE_STATUS`: `ONLINE`/`OFFLINE`, chỉ ghi history khi trạng thái đổi).
  - Payload phải gửi `deviceId` là ThingsBoard Device UUID đã lưu trong Device Service; `hardwareId` hiện không dùng để tra cứu.
  - Ví dụ telemetry: `{"messageId":"<unique-id>","deviceId":"<thingsboard-device-uuid>","eventType":"ACTIVITY_UPDATE","activity":"WALKING","occurredAt":"2026-12-15T12:00:00Z"}`. Heartbeat dùng `eventType:"HEARTBEAT"`; status webhook dùng `{"messageId":"<unique-id>","deviceId":"<thingsboard-device-uuid>","eventType":"DEVICE_STATUS","status":"OFFLINE","occurredAt":"..."}`.
  - Cả hai webhook yêu cầu header `X-Webhook-Secret`; backend từ chối nếu secret chưa được cấu hình hoặc không khớp.
- **Realtime:** `GET /api/v1/elderly/{id}/monitoring/stream` (SSE, yêu cầu JWT caregiver) gửi snapshot ban đầu, các thay đổi trạng thái/hoạt động, và sự kiện FALL tới app đang mở. `HEARTBEAT`/`ACTIVITY_UPDATE` đưa thiết bị ONLINE; khi không có heartbeat sau ngưỡng cấu hình, scheduler chuyển trạng thái sang OFFLINE.
- **Public API:**
  - `GET /api/v1/devices?deviceCategory=REMINDER` includes `onlineStatus`, read from the ThingsBoard device `active` SERVER_SCOPE attribute (`ONLINE`, `OFFLINE`, or `UNKNOWN`).
  - `GET /api/v1/devices/{id}/state`
  - `GET /api/v1/devices/{id}/status-history`
  - `GET /api/v1/elderly/{id}/activities` (lọc `activity`, `from`, `to`, phân trang)
  - `GET /api/v1/elderly/{id}/devices/states` (mặc định chỉ CSI; `?deviceCategory=REMINDER` trả trạng thái reminder theo heartbeat)

### 7.5. Event Service (`event_service`, 8085, `event_db`)
- **Bảng:** `fall_events`, `fall_event_transitions`, `sos_events`, `event_assignments` (`V1`…`V4`).
- **State machine Fall Event:** `PENDING_CONFIRMATION` → `CONFIRMED` / `FALSE_ALARM`; `CONFIRMED` → `RESOLVED`.
- **Chống trùng:** gom tín hiệu `FALL` theo `elderly_id` trong cửa sổ `EVENT_FALL_DEDUP_SECONDS` (mặc định 120s).
- **Public API:**
  - `GET /api/v1/elderly/{id}/events`, `GET /api/v1/events/{id}`
  - `POST /api/v1/events/{id}/confirm`, `POST /api/v1/events/{id}/false-alarm`, `POST /api/v1/events/{id}/resolve`
  - `POST /api/v1/elderly/{id}/sos`, `GET /api/v1/elderly/{id}/sos`, `POST /api/v1/sos/{id}/resolve`
- **Internal:** `POST /internal/events/fall-signals`.

### 7.6. Notification Service (`notification_service`, 8086, `notification_db`)
- **Bảng:** `user_devices`, `notifications`, `notification_deliveries` (`V1`…`V3`).
- **Public API:**
  - `POST /api/v1/notifications/tokens`, `DELETE /api/v1/notifications/tokens`
  - `GET /api/v1/notifications`
  - `PATCH /api/v1/notifications/{id}/read` (và `POST /api/v1/notifications/{id}/read`)
- **Internal:** `POST /internal/notifications/send` (tạo bản ghi `notifications` và gửi FCM hoặc `SKIPPED_FCM_DISABLED`/`SKIPPED_NO_TOKEN` trong dev).

### 7.7. API Gateway (`api_gateway`, 8080)
- Định tuyến đầy đủ cho 6 service nghiệp vụ (các route cụ thể của `monitoring-service` và `event-service` đặt trước route tổng quát của `device-service` và `care-service`).
- Swagger UI tổng hợp toàn hệ thống tại `http://localhost:8080/swagger-ui.html` (gom `/v3/api-docs/{identity,care,device,monitoring,event,notification}`).

---

## 8. Kiểm chứng đã thực hiện

- Biên dịch & đóng gói JAR (`.\mvnw.cmd package -DskipTests`) **thành công** cho cả 8 service.
- Khởi chạy đồng thời cả 8 service kết nối PostgreSQL Docker (`localhost:55432`):
  - Flyway migration chạy tự động cho cả 6 database (`identity_db`, `care_db`, `device_db`, `monitoring_db`, `event_db`, `notification_db`).
  - Tất cả 8 service trả `/actuator/health` = `UP` và đăng ký đầy đủ trên Eureka (`http://localhost:8761`).
  - Toàn bộ 6 endpoint `/v3/api-docs/{identity,care,device,monitoring,event,notification}` qua Gateway `8080` đều trả `200 OK`.

## 9. Bước tiếp theo khi triển khai thực tế

1. **ThingsBoard telemetry routing đã được cấu hình.** Root `Message Type Switch` nhánh `Post telemetry` gọi child chain `Eldercare CSI Backend Integration`; nhánh `Save Timeseries` hiện tại vẫn được giữ. Child transform đọc `activity`, `activity_state`, `event` hoặc `state`, ánh xạ `empty` → `NORMAL`, `walk` → `WALKING`, `sit` → `SITTING`, `stand` → `STANDING`, `lie` → `LYING`, `fall` → `FALL`; trạng thái không thuộc tập này chỉ gửi heartbeat. ThingsBoard metadata không cung cấp UUID trong telemetry hiện tại, nên transform gửi `metadata.deviceName` làm `hardwareId`; Monitoring ưu tiên resolve bằng ThingsBoard UUID nếu có, và chỉ fallback sang hardware ID khi UUID bị thiếu. Với thiết bị hiện tại, tên ThingsBoard `csi-node-room-01` trùng hardware ID đã đăng ký trong Device Service.
2. **FCM đã tích hợp cho mobile.** Flutter xin quyền thông báo, đăng ký/làm mới FCM token với Notification Service và mở hộp thư khi người dùng chạm push. FALL/SOS gửi Android channel `fall_sos_alerts` với âm thanh riêng; notification foreground phát cùng file âm thanh trong app. Medication giữ âm mặc định. Backend cần `FCM_ENABLED=true` và ADC có quyền Firebase Cloud Messaging API Admin; OAuth access token được làm mới tự động.
3. **Webhook reachability và xác nhận end-to-end (2026-12-16):** Theo xác nhận của người dùng, Tailscale Funnel đã được bật cho Gateway 8080 tại `https://jusskynn.tail5c0944.ts.net`; health local, Gateway và URL public đều trả `UP`, còn webhook với secret sai bị từ chối `401`. ThingsBoard Rule Chain child đã cập nhật lên version 11 để gửi tới URL này, chuẩn hóa Activity State và đính kèm Hardware ID dự phòng. Sau cập nhật, telemetry thật từ `csi-node-room-01` được ghi `PROCESSED`; `device_latest_states` và Monitoring API trả thiết bị internal `762ff503-6c62-4aab-8fb5-8ccd1346c9e2` là `NORMAL`/`ONLINE` với `lastSeenAt` có giá trị. `NORMAL` tương ứng với telemetry ThingsBoard `state=empty` tại lần kiểm tra; activity khác sẽ phản ánh theo mẫu thiết bị tiếp theo. Điện thoại vật lý cần đặt Gateway Base URL thành `https://jusskynn.tail5c0944.ts.net` trong trang đăng nhập hoặc cấu hình API Gateway; Android emulator hiện vẫn mặc định `http://10.0.2.2:8080`. Funnel public expose toàn bộ Gateway; các API nghiệp vụ cần JWT, webhook được bảo vệ bằng `X-Webhook-Secret`. Secret hiện có trong backend dài 16 ký tự; nên thay bằng giá trị ngẫu nhiên tối thiểu 32 ký tự đồng nhất ở backend và ThingsBoard trước khi triển khai dài hạn, không ghi secret vào repo. ONLINE/OFFLINE được suy ra từ heartbeat/timeout.
4. **Bảo mật nội bộ:** bổ sung `X-Internal-Token` cho các endpoint `/internal/**` và dockerize các service Spring Boot khi deploy server.
