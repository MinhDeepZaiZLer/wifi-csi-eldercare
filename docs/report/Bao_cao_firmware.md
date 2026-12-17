# Báo cáo phần Firmware - Hệ thống ElderCare WiFi-CSI

> Ghi chú: đây là bản nháp tập trung firmware. Hai bản báo cáo đầy đủ hiện hành
> là `DACN2_Report_VI.md` và `DACN2_Report_EN.md`.
>
> Bản nháp hỗ trợ viết báo cáo. Sinh viên phụ trách firmware có thể copy các mục
> phù hợp vào báo cáo chính, bổ sung hình ảnh/sơ đồ và cập nhật các chỗ đánh dấu
> `[...]`.

| Thông tin | Giá trị |
| --- | --- |
| Đề tài | Hệ thống chăm sóc người cao tuổi dùng WiFi-CSI |
| Phần phụ trách | Firmware trên ESP32-S3 |
| Sinh viên | `[Họ tên]` |
| MSSV | `[MSSV]` |
| Lớp | `[Lớp]` |
| Giảng viên hướng dẫn | `[Giảng viên]` |
| Cập nhật | 2026-12-17 |

---

## 1. Mục tiêu và phạm vi

Phần firmware có nhiệm vụ:

- Thu nhận dữ liệu CSI (Channel State Information) từ các gói ESP-NOW.
- Tiền xử lý CSI thành cửa sổ dữ liệu phù hợp với model AI.
- Chạy model nhận dạng hoạt động và phát hiện té ngã trên ESP32-S3.
- Lọc và xác nhận sự kiện té ngã trước khi gửi cảnh báo.
- Gửi telemetry và sự kiện lên ThingsBoard qua MQTT.
- Hỗ trợ nhắc uống thuốc trên board COM7: nhận lịch từ backend qua RPC,
  lưu NVS, chạy scheduler, nháy đèn và gửi xác nhận.
- Cung cấp chế độ UART để debug và công cụ xem dữ liệu trên máy tính.

Phạm vi báo cáo này chỉ trình bày firmware. Phần backend, mobile và huấn luyện
model được trình bày ở các phần báo cáo khác.

---

## 2. Phần cứng và môi trường phát triển

### 2.1 Phần cứng

Hệ thống sử dụng 2 board ESP32-S3:

| Board | Cổng | Vai trò | MAC |
| --- | --- | --- | --- |
| Board nhắc thuốc + phát CSI | `COM7` | Chạy firmware `esp32-csi-reminder`, nhắc uống thuốc và phát ESP-NOW 50 Hz | `84:fc:e6:6a:26:98` |
| Board nhận CSI | `COM11` | Chạy firmware `esp32-csi-node`, thu CSI, suy luận AI và gửi ThingsBoard | `30:30:f9:16:ff:30` |

Thông số chung:

- MCU: ESP32-S3, 16 MB flash, 8 MB PSRAM.
- USB-serial: CH343 (`VID:PID = 1A86:55D3`).
- WiFi 2.4 GHz, kênh CSI/ESP-NOW: `11`.
- Console UART0: `921600` baud.

> Ghi chú: số cổng COM có thể thay đổi theo máy tính. Cần kiểm tra lại bằng
> `Device Manager` hoặc `serial.tools.list_ports`.

### 2.2 Môi trường phát triển

| Thành phần | Phiên bản / ghi chú |
| --- | --- |
| Framework | ESP-IDF 5.5.6 |
| Target | `esp32s3` |
| Hệ điều hành phát triển | Windows |
| Shell | PowerShell |
| ThingsBoard | ThingsBoard Cloud EU, MQTT TLS `8883` |
| Công cụ xem CSI | `tools/csi_live_view.py` |

Lệnh build mẫu:

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1

cd D:\dacn2\source_code\firmware\esp32-csi-reminder
idf.py build
idf.py -p COM7 flash monitor

cd ..\esp32-csi-node
idf.py build
idf.py -p COM11 flash monitor
```

---

## 3. Kiến trúc firmware

### 3.1 Sơ đồ tổng quan

```text
Board COM7 (nhắc thuốc + phát CSI)
  ┌─────────────────────────────┐
  │ med_scheduler / med_store   │
  │ ThingsBoard MQTT client     │
  │ csi_sender (ESP-NOW 50 Hz)  │──── gói ESP-NOW ────┐
  │ WS2812 reminder LED         │                      │
  └─────────────────────────────┘                      │
                                                       v
Board COM11 (nhận CSI)
  ┌─────────────────────────────────────────────────────────┐
  │ csi_capture -> csi_ring -> csi_window (100 x 52)        │
  │        -> infer.cpp (TFLite Micro, 5 lớp)                │
  │        -> fall_gate (confirm / re-arm / cooldown)        │
  │        -> UART INFER + ThingsBoard MQTT telemetry        │
  └─────────────────────────────────────────────────────────┘
```

### 3.2 Các module chính

| Thư mục / file | Chức năng |
| --- | --- |
| `firmware/common/` | Thành phần dùng chung: ring buffer, CSI window/features, suy luận TFLM, MQTT client |
| `firmware/common/model_wifall.tflite` | Model WiFall int8 nhúng trong firmware |
| `firmware/common/infer.cpp` | Nạp model, kiểm tra tensor, chạy suy luận, tính `fall_score` |
| `firmware/common/tb_client.c` | Kết nối ThingsBoard MQTT, publish telemetry/fall/attributes, nhận RPC |
| `firmware/esp32-csi-node/` | Firmware board nhận CSI |
| `.../main/csi_capture.c` | Cấu hình promiscuous mode, CSI callback, lọc MAC sender |
| `.../main/wifi_setup.c` | Khởi tạo WiFi STA, kết nối AP, chờ IP |
| `.../main/infer_task.c` | Vòng lặp lấy CSI, chạy model, fall gate, xuất UART/MQTT |
| `.../main/fall_gate.c` | State machine xác nhận té ngã, chống lặp cảnh báo |
| `firmware/esp32-csi-reminder/` | Firmware board nhắc thuốc + phát CSI |
| `.../main/med_store.c` | Lưu/đọc lịch thuốc trong NVS |
| `.../main/med_scheduler.c` | Kiểm tra giờ hẹn, timezone, ngày hiệu lực, xác nhận uống thuốc |
| `.../main/reminder_led.c` | Điều khiển đèn nhắc thuốc |
| `.../main/ws2812_led.c` | Driver WS2812 qua RMT |
| `.../main/csi_sender.c` | Phát gói ESP-NOW 50 Hz |

---

## 4. Thiết kế và triển khai

### 4.1 Thu nhận và tiền xử lý CSI

Luồng xử lý trên board nhận:

1. WiFi được cấu hình promiscuous, bật CSI callback.
2. Callback chỉ nhận gói từ MAC của board phát (`CSI_SENDER_MAC`).
3. Mỗi gói CSI HT20 có `csi_len = 128` byte, tương ứng 64 cặp
   `(imag, real)`.
4. Biên độ được tính:

   ```text
   amplitude = sqrt(imag^2 + real^2)
   ```

5. Loại bỏ các null subcarrier `[0, 27..37]`, còn lại **52 subcarrier**.
6. Ghi vào cửa sổ trượt **100 gói** (`100 x 52`), tương đương khoảng 2 giây
   ở tần số 50 Hz.
7. Khi cửa sổ đầy, dữ liệu được đưa vào model.

Dữ liệu CSI thô không gửi lên cloud; chỉ các đặc trưng và trạng thái suy luận
được gửi lên ThingsBoard.

### 4.2 Suy luận AI trên thiết bị

| Thông số | Giá trị |
| --- | --- |
| Runtime | TensorFlow Lite Micro |
| Model | WiFall, int8 |
| Kích thước model | 11.358.144 byte |
| Tensor arena | 4096 KB trong PSRAM |
| Input | `[1, 100, 52, 1]`, int8 |
| Input scale / zero-point | `0.1702611297` / `-128` |
| Output | `[1, 5]`, int8 |
| Output scale / zero-point | `0.00390625` / `-128` |
| Lớp | `Jump`, `fall`, `sit`, `stand`, `walk` |

Quy trình trong `infer.cpp`:

1. Kiểm tra model và shape/type của tensor đầu vào/đầu ra.
2. Xác định index của lớp `fall`.
3. Lượng tử hóa cửa sổ CSI theo scale/zero-point của input.
4. Gọi `Invoke()`.
5. Giải lượng tử output thành xác suất từng lớp.
6. Tính `fall_score = score[lớp fall]`.
7. Chỉ đặt `fall = true` khi:
   - lớp `fall` là lớp có xác suất cao nhất, và
   - `fall_score >= ngưỡng` (mặc định `0.80`).
8. Nếu motion thấp hơn ngưỡng, ghi đè trạng thái thành `empty`.

### 4.3 Fall gate - xác nhận và chống lặp cảnh báo

Để tránh báo động do một lần suy luận sai, firmware dùng `fall_gate`:

```text
raw fall ──> đếm mẫu liên tiếp ──> đủ FALL_CONFIRM_SAMPLES ──> confirmed
                                                                  │
                                                                  v
                                                        publish fall event
                                                                  │
non-fall ──> đủ FALL_REARM_SAMPLES ──> re-arm <── cooldown 60 s ──┘
```

Tham số mặc định:

| Tham số | Giá trị | Ý nghĩa |
| --- | --- | --- |
| `FALL_CONFIRM_SAMPLES` | 2 | Cần 2 lần suy luận fall liên tiếp |
| `FALL_REARM_SAMPLES` | 2 | Cần 2 lần không fall để re-arm |
| `FALL_COOLDOWN_SECONDS` | 60 | Không báo lặp trong 60 giây |
| `WIFALL_FALL_SCORE_THRESHOLD_X100` | 80 | Ngưỡng score fall `0.80` |

Dòng UART `INFER` xuất thêm `fall_alert` và `fall_gate` (`armed`, `candidate`,
`active`, `waiting_rearm`) để phục vụ debug.

### 4.4 Truyền thông ThingsBoard

Firmware kết nối MQTT tới `mqtt.eu.thingsboard.cloud:8883` (TLS) và dùng device
access token làm username.

Telemetry định kỳ (mặc định 15 giây) gồm 6 khóa:

```json
{
  "rssi": -42.0,
  "pps": 50.0,
  "motion": 0.0312,
  "presence": 1,
  "state": "walk",
  "csi_len": 128
}
```

Sự kiện té ngã được gửi riêng khi `fall_alert` được xác nhận:

```json
{
  "event": "fall",
  "score": 0.93,
  "state": "fall",
  "motion": 0.41
}
```

Ngoài ra firmware publish retained attributes khi kết nối:

```json
{"fw": "0.1.0", "room": "room-01", "subject": "subject-01"}
```

### 4.5 Phát và nhận ESP-NOW

- Board COM7 phát broadcast ESP-NOW với tần số 50 Hz.
- Board COM11 nhận gói, lấy CSI và lọc theo MAC sender.
- Hai board phải cùng kênh WiFi (kênh 11) và board nhận phải cấu hình đúng
  `CSI_SENDER_MAC` của board phát.
- Trên ESP32-S3 DevKitC-1, đèn RGB onboard là WS2812; firmware reminder điều
  khiển cả GPIO38 (v1.1) và GPIO48 (v1.0) để tương thích hai revision.

### 4.6 Nhắc uống thuốc trên board COM7

Chức năng nhắc thuốc được tích hợp cùng firmware phát CSI:

1. Backend gửi RPC `setMedicationSchedule` qua ThingsBoard.
2. Firmware parse lịch thuốc và lưu vào NVS.
3. Scheduler kiểm tra:
   - trạng thái `ACTIVE` / `PAUSED` / `DELETED`,
   - ngày bắt đầu / kết thúc,
   - timezone (ví dụ `Asia/Ho_Chi_Minh`),
   - giờ nhắc và repeat rule.
4. Khi tới giờ, firmware bật nháy đèn trắng WS2812 trong **10 giây** và ghi log.
5. Người dùng có thể nhấn nút BOOT (GPIO0) để xác nhận đã uống thuốc.
6. Firmware gửi telemetry xác nhận `TAKEN` lên ThingsBoard/backend.

Ví dụ log nhận lịch:

```text
I (49477) reminder: RPC method=setMedicationSchedule params={...}
I (49487) med_store: stored schedule=812a2e45-... version=0 status=ACTIVE
        medicine=Thuốc Huyết áp reminders=3 total=1
I (174026) med_scheduler: REMINDER schedule=812a2e45-... time=23:58
        tz=Asia/Ho_Chi_Minh
```

### 4.7 Công cụ hỗ trợ trên máy tính

- `tools/csi_live_view.py`: đọc UART, hiển thị CSI realtime, chạy model
  PyTorch local và hiển thị song song dự đoán:
  - `ESP`: lấy từ dòng `INFER` của firmware.
  - `LOCAL`: model PyTorch chạy trên laptop.
- `tools/tb_fake`: publish telemetry giả lên ThingsBoard để test backend/mobile.
- `tools/csi_labeler.py`: thu và gán nhãn dữ liệu CSI phục vụ huấn luyện.

---

## 5. Cấu hình chính

| Cấu hình | Giá trị mặc định | Ghi chú |
| --- | --- | --- |
| `CSI_CHANNEL` | 11 | Phải khớp AP, sender, receiver |
| `CSI_SENDER_MAC` | `1a:00:00:00:00:00` | Đặt theo MAC board phát thực tế |
| `INFER_PERIOD_MS` | 2000 | Chu kỳ suy luận |
| `WIFALL_MOTION_THRESHOLD_X10000` | 200 (`0.0200`) | Ngưỡng motion |
| `WIFALL_FALL_SCORE_THRESHOLD_X100` | 80 (`0.80`) | Ngưỡng score fall |
| `FALL_CONFIRM_SAMPLES` | 2 | Số mẫu fall liên tiếp |
| `FALL_REARM_SAMPLES` | 2 | Số mẫu non-fall để re-arm |
| `FALL_COOLDOWN_SECONDS` | 60 | Cooldown cảnh báo |
| `TB_PUBLISH_INTERVAL_S` | 15 | Chu kỳ telemetry |
| `REMINDER_LED_DURATION_MS` | 10000 | Thời gian nháy đèn nhắc thuốc |
| `REMINDER_BLINK_MS` | 250 | Chu kỳ nháy |
| `REMINDER_LED_GPIO` | 38 | WS2812 trên DevKitC-1 v1.1 |
| `REMINDER_LED_GPIO_ALT` | 48 | WS2812 trên DevKitC-1 v1.0 |

---

## 6. Kết quả đạt được

### 6.1 Build

| Firmware | Kích thước binary | Partition | Còn trống |
| --- | --- | --- | --- |
| `esp32-csi-node` | `12.556.336` byte (`0xBF9830`) | 12.5 MB factory | ~4% |
| `esp32-csi-reminder` | `1.029.744` byte (`0xFB670`) | 1 MB | ~2% |

Cả hai firmware build thành công với ESP-IDF 5.5.6, target `esp32s3`.

### 6.2 Kiểm thử đã thực hiện

| Hạng mục | Kết quả |
| --- | --- |
| COM11 nhận CSI từ COM7 | ~48 packet/s, `csi_len=128`, `dropped=0` |
| Model load trên COM11 | `model_ok=1`, arena 4096 KB PSRAM |
| Suy luận trong phòng yên tĩnh | `state=empty` |
| Thời gian suy luận | ~7.36 giây/lần (theo log đo trên COM11) |
| RPC `setMedicationSchedule` | COM7 lưu NVS đúng schedule, version, status, 3 reminders |
| Scheduler nhắc thuốc | Kích hoạt đúng giờ `23:58` theo `Asia/Ho_Chi_Minh` |
| LED nhắc thuốc | Đã chuyển sang WS2812 trắng, nháy 10 giây (build OK, chưa test lại trên board) |
| Fall gate | Có test host cho confirm / re-arm / cooldown |
| Công cụ xem CSI | Hiển thị song song ESP và LOCAL |

### 6.3 Những gì chưa kiểm chứng

- Chưa có thử nghiệm té ngã thật.
- Chưa đo precision / recall / false alarm rate.
- Chưa xác nhận model int8 trên ESP cho kết quả khớp với model float trên laptop.
- Chưa test nháy đèn WS2812 trên phần cứng sau khi đổi driver.

---

## 7. Đánh giá

### 7.1 Ưu điểm

- Firmware chạy được end-to-end trên hai board: thu CSI, suy luận, gửi
  ThingsBoard, nhận RPC và nhắc thuốc.
- Model được nhúng trực tiếp, không cần server AI trung gian.
- Có fall gate nhiều tầng để giảm báo động giả do một mẫu sai.
- Có telemetry và log UART chi tiết cho debug.
- Hai board dùng chung kênh ESP-NOW đơn giản, không cần router trung gian cho
  đường CSI.
- Có công cụ so sánh dự đoán ESP và local.

### 7.2 Hạn chế

1. **Độ trễ suy luận lớn**: ~7.36 giây cho một lần inference là quá chậm cho
   cảnh báo té ngã real-time. Với chu kỳ hiện tại, cảnh báo có thể trễ hơn 10
   giây.
2. **Chưa đánh giá độ chính xác**: chưa có fall trial, chưa có confusion matrix
   trên dữ liệu thực địa, chưa đo false positive/negative.
3. **Phân bố score chưa tách biệt**: trong một số log, score các lớp xấp xỉ
   `0.17 - 0.22`, cho thấy model chưa chắc chắn với dữ liệu live.
4. **Motion gate chưa calibrate**: giá trị local `0.0035` gần mức nhiễu phòng
   trống `~0.00345`, dễ gây nhãn hoạt động sai. Giá trị mặc định trong source
   là `0.0200`.
5. **Khác biệt int8 và float**: model ESP là int8 TFLite, model local là
   float32 PyTorch; chưa đo mức khớp (`agreement = null`).
6. **Partition gần đầy**: node còn ~4%, reminder còn ~2% dung lượng.
7. **Chưa có OTA, bảo mật, quản lý token, và test tự động đầy đủ**.
8. **Chưa có cơ chế phát hiện board bị di chuyển** (không có IMU).

### 7.3 Nguyên nhân chính

- Model ResNet18 int8 chạy trên ESP32-S3 với PSRAM có chi phí suy luận lớn.
- Dữ liệu huấn luyện và dữ liệu live khác miền (domain shift): vị trí board,
  gain, môi trường phòng, người di chuyển.
- Chưa có bộ dữ liệu fall thực địa đủ lớn để đánh giá.
- Cấu hình motion/score mới chỉ dựa trên quan sát ban đầu.

---

## 8. Hướng phát triển

### 8.1 Ngắn hạn

- Tối ưu tốc độ suy luận:
  - giảm kích thước model hoặc dùng kiến trúc nhẹ hơn,
  - thử ESP-DL / quantization tối ưu hơn,
  - đo lại `infer_ms` sau tối ưu.
- Calibrate `motion threshold` và `fall score threshold` với phòng thực tế.
- Thêm test replay: cùng một file CSI chạy qua ESP và LOCAL, so sánh nhãn.
- Test lại nháy đèn WS2812 trên board thật.
- Bổ sung log lý do fall bị chặn (candidate / cooldown / re-arm).

### 8.2 Trung hạn

- Thu thập dữ liệu té ngã có kiểm soát và dữ liệu hoạt động bình thường.
- Đánh giá per-subject, báo cáo precision/recall/F1/confusion matrix.
- Bổ sung temporal smoothing hoặc state machine nhiều trạng thái
  (`normal -> fall_candidate -> fall_confirmed -> recovery`).
- Thêm heartbeat và phát hiện mất kết nối.

### 8.3 Dài hạn

- OTA update.
- Mã hóa/lưu token an toàn.
- Quản lý nhiều thiết bị, nhiều phòng.
- Tự động hóa test firmware trên CI.
- Nghiên cứu phát hiện board bị di chuyển hoặc hiệu chuẩn tự động.

---

## 9. Kết luận

Firmware đã hoàn thành được luồng cơ bản: hai board ESP32-S3 giao tiếp ESP-NOW,
board nhận thu CSI, chạy model 5 lớp, lọc sự kiện té ngã và gửi ThingsBoard;
board phát vừa phát CSI vừa nhắc uống thuốc. Hệ thống đã build thành công, có
log và công cụ debug.

Tuy nhiên, đây chưa phải hệ thống cảnh báo té ngã real-time đáng tin cậy. Độ trễ
suy luận, độ chính xác model và việc hiệu chuẩn ngưỡng vẫn là các hạn chế chính
cần giải quyết trước khi triển khai thực tế.

---

## 10. Tài liệu tham khảo trong repo

- `firmware/README.md`
- `firmware/esp32-csi-node/README.md`
- `docs/architecture/ai-model-integration.md`
- `docs/architecture/telemetry-schema.md`
- `docs/architecture/end-to-end-runbook.md`
- `docs/hardware/board-inventory.md`
- `docs/data/collection-protocol.md`

---

## Phụ lục A - Checklist thử nghiệm té ngã

Điền khi có board và kịch bản test:

| STT | Kịch bản | Số lần | Kết quả ESP | Score | Latency | Ghi chú |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Té ngã thật (có đệm) |  |  |  |  |  |
| 2 | Ngồi xuống nhanh |  |  |  |  |  |
| 3 | Đứng lên nhanh |  |  |  |  |  |
| 4 | Đi bộ |  |  |  |  |  |
| 5 | Nằm xuống |  |  |  |  |  |
| 6 | Vẫy tay trước board |  |  |  |  |  |
| 7 | Phòng trống |  |  |  |  |  |

Các chỉ số cần tính:

```text
Precision = TP / (TP + FP)
Recall    = TP / (TP + FN)
F1        = 2 * Precision * Recall / (Precision + Recall)
False alarm rate = số báo động giả / giờ
```

---

## Phụ lục B - Lệnh build, flash và xem log

```powershell
# Nạp môi trường ESP-IDF
. C:\esp\v5.5.6\esp-idf\export.ps1

# Board nhắc thuốc + phát CSI
cd D:\dacn2\source_code\firmware\esp32-csi-reminder
idf.py build
idf.py -p COM7 flash monitor

# Board nhận CSI
cd D:\dacn2\source_code\firmware\esp32-csi-node
idf.py build
idf.py -p COM11 flash monitor

# Xem log không reset board
idf.py -p COM7 monitor --no-reset
idf.py -p COM11 monitor --no-reset
```

Thoát monitor: `Ctrl+]`.

---

## Phụ lục C - Các số liệu cần cập nhật trước khi nộp

- [ ] Họ tên, MSSV, lớp, giảng viên.
- [ ] Ngày đo và điều kiện đo của `infer_ms`.
- [ ] Kết quả test đèn WS2812 trên board thật.
- [ ] Kết quả thử nghiệm té ngã và bảng precision/recall.
- [ ] Ảnh/sơ đồ firmware, ảnh board, ảnh log UART.
- [ ] Link video demo (nếu có).
