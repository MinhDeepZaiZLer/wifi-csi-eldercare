# Kịch bản thuyết trình - ElderCare WiFi-CSI

> Thời lượng gợi ý: 10-12 phút, nói miệng, không cần slide.
> Người trình bày: `[Họ tên]` - phụ trách firmware.
> Có thể điều chỉnh số liệu và phần demo tùy thời gian của hội đồng.

---

## 1. Mở đầu (khoảng 1 phút)

Kính thưa quý thầy cô trong hội đồng,

Em tên là `[Họ tên]`, sinh viên lớp `[Lớp]`. Hôm nay em xin trình bày đồ án
**“ElderCare WiFi-CSI: hệ thống giám sát hoạt động và phát hiện té ngã cho
người cao tuổi”**.

Đồ án này xuất phát từ một bài toán rất thực tế: người cao tuổi sống một mình
có thể bị té ngã và không thể tự gọi trợ giúp. Camera thì vướng vấn đề riêng
tư, còn thiết bị đeo thì phải sạc và có thể quên đeo. Nhóm em chọn hướng khác:
dùng chính tín hiệu Wi-Fi trong phòng để nhận biết chuyển động, không thu hình
ảnh và không bắt người dùng đeo thêm thiết bị.

Trong phần trình bày, em sẽ nói ngắn gọn về kiến trúc tổng thể, sau đó đi sâu
vào phần em phụ trách là **firmware trên hai board ESP32-S3**, cùng phần AI
nhúng, kết quả đã chạy được và những hạn chế còn lại.

## 2. Đặt vấn đề và mục tiêu (khoảng 1 phút)

Té ngã ở người cao tuổi có thể dẫn đến chấn thương nặng, và yếu tố quyết định
thường là thời gian phát hiện. Hệ thống hiện tại thường dùng một trong hai
cách: camera hoặc thiết bị đeo. Camera chính xác nhưng xâm phạm riêng tư, còn
thiết bị đeo phụ thuộc vào ý thức của người dùng.

Mục tiêu của đồ án là:

- Thu tín hiệu CSI từ Wi-Fi bằng hai board ESP32-S3.
- Chạy model nhận dạng hoạt động ngay trên thiết bị biên.
- Thêm một tầng xác nhận té ngã để giảm báo động giả.
- Gửi dữ liệu lên ThingsBoard và hiển thị cho người chăm sóc qua app.
- Tích hợp thêm nhắc uống thuốc trên board phát CSI.

Phạm vi hiện tại là hệ thống prototype phục vụ nghiên cứu và trình diễn, chưa
phải thiết bị y tế đã được chứng nhận.

## 3. Kiến trúc tổng thể (khoảng 1,5 phút)

Hệ thống gồm bốn phần chính.

**Thứ nhất, tầng cảm biến:** hai board ESP32-S3. Board COM7 vừa nhắc thuốc vừa
phát khung ESP-NOW ở tần số 50 Hz. Board COM11 nhận khung, trích xuất CSI.

**Thứ hai, tầng biên:** trên COM11, firmware tạo cửa sổ 100 gói x 52
subcarrier, chạy model TensorFlow Lite Micro và áp dụng logic xác nhận té ngã.

**Thứ ba, tầng nền tảng:** ThingsBoard Cloud nhận telemetry qua MQTT, sau đó
chuyển tiếp sự kiện bằng rule chain tới backend.

**Thứ tư, tầng ứng dụng:** backend Spring Boot gồm nhiều microservice như
identity, care, device, monitoring, event và notification. App Flutter cho
người chăm sóc xem trạng thái, lịch sử hoạt động, cảnh báo té ngã/SOS và quản
lý thuốc.

Có thể hình dung luồng dữ liệu ngắn gọn như sau: board phát gửi sóng, board nhận
tính CSI và dự đoán, sự kiện đi lên ThingsBoard, rồi vào backend, cuối cùng hiện
trên điện thoại của người chăm sóc.

## 4. Phần firmware em phụ trách (khoảng 3 phút)

Đây là phần trọng tâm của em.

### 4.1 Thu nhận CSI

Trên ESP32-S3 ở chế độ HT20, mỗi gói CSI có 128 byte, tương ứng 64 subcarrier,
mỗi subcarrier gồm phần thực và phần ảo.

Firmware làm các bước:

1. Bật chế độ promiscuous và CSI callback.
2. Chỉ nhận gói từ MAC của board phát đã cấu hình.
3. Tính biên độ từ cặp `(imag, real)`.
4. Loại các null subcarrier `[0, 27..37]`, còn lại 52 subcarrier.
5. Đưa vào cửa sổ trượt 100 gói, tương đương khoảng 2 giây ở 50 Hz.

Em giữ riêng một cửa sổ biên độ gốc để tính `motion`, và một cửa sổ đã hiệu
chuẩn để đưa vào model. Việc tách này quan trọng vì hiệu chuẩn phòng không được
làm thay đổi ý nghĩa của ngưỡng chuyển động.

### 4.2 Suy luận AI

Model có 5 lớp: `Jump`, `fall`, `sit`, `stand`, `walk`. Input là
`[1, 100, 52, 1]` int8, output là `[1, 5]`.

Firmware kiểm tra shape và kiểu tensor trước khi chạy, lượng tử hóa input theo
scale và zero-point của model, gọi TFLM, rồi giải lượng tử output. Dòng log
UART `INFER` xuất ra `state`, `fall_score`, toàn bộ `scores`, `model_ok` và
`infer_ms` để phục vụ debug.

### 4.3 Fall gate

Chỉ dùng argmax của model là chưa đủ, vì một khung hình sai có thể gây báo
động. Em thêm một state machine:

- Fall phải là lớp cao nhất và score vượt ngưỡng, mặc định 0.80.
- Phải xuất hiện ít nhất 2 lần suy luận liên tiếp.
- Sau khi báo, cần 2 lần không fall để re-arm.
- Có cooldown 60 giây để tránh báo lặp.

Log UART có thêm `fall_alert` và trạng thái `fall_gate` như `armed`,
`candidate`, `active`, `waiting_rearm`.

### 4.4 Hiệu chuẩn theo phòng

Một vấn đề lớn của CSI là mỗi phòng có đặc trưng đa đường khác nhau. Nếu cứ sang
phòng mới lại train lại thì không hợp lý.

Giải pháp bước đầu của em là thu baseline phòng trống trong 30 giây, lưu
`mean` và `std` theo từng subcarrier vào NVS. Khi chạy, firmware có thể trừ
baseline hoặc áp dụng robust z-score, sau đó kẹp về dải input của model. Mỗi
phòng có một profile riêng, chọn thủ công qua RPC hoặc tự động theo
fingerprint gần nhất.

Trong lần chạy thử vừa rồi, hệ thống thu được 1424 mẫu, lưu profile `room1`
với `base_mean` khoảng 11.2. Điều này xác nhận đường thu - lưu NVS - áp dụng
hoạt động; còn việc calibration có cải thiện độ chính xác té ngã hay không thì
phải đánh giá thêm.

### 4.5 Nhắc uống thuốc và ESP-NOW

Board COM7 nhận lịch thuốc từ backend qua ThingsBoard RPC, lưu vào NVS, kiểm
tra ngày, timezone và trạng thái, rồi nháy LED RGB onboard màu trắng trong 10
giây. Người dùng có thể nhấn nút BOOT để xác nhận. Board này cũng phát ESP-NOW
50 Hz để board COM11 có nguồn CSI ổn định.

## 5. Kết quả và đánh giá (khoảng 1,5 phút)

### Những gì đã chạy được

- Cả hai firmware build thành công với ESP-IDF 5.5.6.
- Board nhận bắt đúng CSI từ board phát: khoảng 49-50 gói/giây,
  `csi_len = 128`, không mất gói trong ring buffer.
- Kết nối Wi-Fi và MQTT ThingsBoard thành công trên cả hai board.
- Luồng nhắc thuốc qua RPC đã lưu lịch và kích hoạt đúng giờ.
- App có các màn hình đăng nhập, trang chủ, giám sát, cảnh báo/SOS, thuốc và
  cài đặt.

### Những hạn chế em muốn nói rõ

Thứ nhất, **độ trễ suy luận còn lớn**, khoảng 5,7 đến 7,4 giây cho một cửa sổ.
Với cảnh báo té ngã thời gian thực thì đây là điểm phải tối ưu.

Thứ hai, **model int8 hiện chưa ổn**. Khi em chạy so sánh trên PC, bản int8 cho
xác suất gần như không đổi với các input khác nhau, trong khi bản float32
TFLite khớp với PyTorch. Đây là lỗi ở bước lượng tử hóa, không phải do dữ liệu.
Em đã xác định đây là ưu tiên số một trong kế hoạch tiếp theo.

Thứ ba, **chưa có đánh giá thống kê trên các lần té ngã thật**. Hiện mới có
pipeline, logic xác nhận và các lần chạy thử kết nối; chưa có precision,
recall hay tỷ lệ báo động giả trên người dùng thật.

## 6. Kế hoạch hoàn thiện (khoảng 1 phút)

Kế hoạch của em chia thành các mốc:

- **P0:** convert lại model int8, yêu cầu bản int8 đồng thuận với bản float ít
  nhất 98% và độ chính xác giảm không quá 2%.
- **P1:** tối ưu độ trễ suy luận, mục tiêu trước mắt dưới 2 giây cho demo và
  hướng tới dưới 500 ms.
- **P2:** hoàn thiện thích nghi theo phòng bằng calibration và few-shot.
- **P3:** thu dữ liệu hoạt động bình thường và các fall trial an toàn để đo
  precision, recall, F1 và báo động giả mỗi giờ.
- **P4:** hoàn thiện OTA, bảo mật và CI.
- **P5:** cập nhật báo cáo bằng số liệu đo thật.

## 7. Kết luận (khoảng 30 giây)

Tóm lại, đồ án đã xây dựng được một pipeline đầy đủ từ tín hiệu Wi-Fi CSI trên
ESP32-S3 đến ThingsBoard, backend và ứng dụng cho người chăm sóc. Phần em phụ
trách gồm thu CSI, cửa sổ đặc trưng, suy luận TFLM, xác nhận té ngã, hiệu chuẩn
phòng, MQTT, phát ESP-NOW và tích hợp nhắc thuốc.

Hệ thống đã chạy end-to-end ở mức prototype, nhưng em cũng xác định rõ ba việc
phải làm tiếp: sửa lượng tử hóa model, giảm độ trễ và đánh giá thực tế với các
lần té ngã an toàn.

Em xin cảm ơn quý thầy cô đã lắng nghe. Em sẵn sàng trả lời các câu hỏi của hội
đồng.

---

# Phụ lục - Chuẩn bị trả lời hội đồng

## Câu hỏi thường gặp

### 1. Vì sao chọn Wi-Fi CSI thay vì camera hoặc thiết bị đeo?

Vì CSI không thu hình ảnh, không cần đeo thiết bị và tận dụng sóng Wi-Fi sẵn có.
Đổi lại, CSI nhạy với môi trường và cần hiệu chuẩn nhiều hơn.

### 2. Vì sao dùng 2 board?

Một board phát tín hiệu với tần số cố định, một board nhận và xử lý. Cách này
cho mình kiểm soát tốc độ gói tốt hơn so với dùng CSI từ AP thông thường.

### 3. Fall gate khác gì so với việc chỉ dùng model?

Model cho một dự đoán tại một thời điểm; fall gate thêm ngưỡng tin cậy, xác nhận
nhiều lần, re-arm và cooldown. Nhờ đó giảm báo động do một khung hình sai.

### 4. Tại sao inference chậm?

Model ResNet18 chạy trên MCU 160 MHz với arena 4 MB PSRAM, thêm chi phí bộ nhớ
và kernel. Hướng tối ưu là backbone nhỏ hơn, pruning hoặc kernel tối ưu.

### 5. Độ chính xác phát hiện té ngã hiện tại là bao nhiêu?

Hiện chưa có con số precision/recall đáng tin cậy vì chưa có fall trial. Em mới
có kết quả kết nối, calibration và chạy model; phần đánh giá là mốc P3.

### 6. Làm sao xử lý sang phòng mới?

Mỗi phòng lưu một profile baseline trong NVS. Hướng tiếp theo là few-shot
fine-tune phần head và test-time normalization thay vì train lại toàn bộ.

### 7. Bảo mật hiện được xử lý thế nào?

App/API dùng JWT; thiết bị dùng ThingsBoard access token; webhook nội bộ dùng
secret. Các token không được commit vào repo. Hướng production cần lưu trữ an
toàn và OTA.

### 8. Phần nào là đóng góp của em?

Firmware trên hai board: pipeline CSI, cửa sổ và đặc trưng, tích hợp TFLM, fall
gate, hiệu chuẩn phòng, MQTT Telemetry, phát ESP-NOW và tích hợp nhắc thuốc.

### 9. Nếu có thêm thời gian em làm gì trước?

Sửa model int8 trước, vì mọi đánh giá khác đều phụ thuộc vào việc model trên ESP
phải cho kết quả đúng. Sau đó tối ưu độ trễ và làm fall trial.

### 10. Hệ thống có scale được nhiều phòng/nhiều người dùng không?

Về backend, mỗi service độc lập và dữ liệu theo `elderly_id`, `room_id`,
`device_id`; về firmware, mỗi phòng có profile riêng. Scale nhiều phòng cần
thêm quản lý profile và đánh giá domain shift kỹ hơn.

---

## Ghi chú khi trình bày

- Nói chậm, mỗi ý dừng 1-2 giây.
- Khi nói số liệu, chỉ nêu số đã đo; tránh nói “chính xác cao” khi chưa có đánh giá.
- Nếu hội đồng hỏi phần chưa làm, trả lời thẳng: “hiện chưa có kết quả, em đã đưa vào mốc P...”.
- Có thể cầm hai board để minh họa vai trò TX/RX nếu hội đồng cho phép.
