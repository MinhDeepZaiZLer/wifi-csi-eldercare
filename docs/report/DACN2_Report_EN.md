# ElderCare WiFi-CSI: Activity Monitoring and Fall Detection for Elderly Care

**Course project report - Major Project 2 (DACN2)**

| Item | Value |
| --- | --- |
| University / Faculty | `[University name]` / `[Faculty name]` |
| Supervisor | `[Supervisor name]` |
| Student | `[Student name]` |
| Student ID | `[Student ID]` |
| Class | `[Class]` |
| Major | `[Major]` |
| Date | 17 December 2026 |
| Repository | `wifi-csi-eldercare` |

> Scope note: the author is mainly responsible for the **firmware** running on the two ESP32-S3 boards. The backend, mobile application and AI training are included for system context.
>
> Status note: this report separates **implemented/measured** results from **planned** work. Planned items are explicitly marked as such and are not presented as completed.

---

## Abstract

Falls are one of the most dangerous daily risks for elderly people. Wearable devices are intrusive and camera-based monitoring raises serious privacy concerns, so this project investigates a non-intrusive alternative based on Wi-Fi Channel State Information (CSI). Two ESP32-S3 boards exchange ESP-NOW frames; the receiver extracts CSI, builds a `100 x 52` window and runs a lightweight int8 neural network on the device. Confirmed events are published to ThingsBoard and consumed by a Spring Boot microservice backend. A Flutter application lets caregivers monitor activity, receive fall/SOS alerts and manage medication reminders. The medication-reminder ESP32 board is also used as the CSI transmitter, and it stores schedules received from the backend through ThingsBoard RPC.

The project achieves an end-to-end hardware/cloud path: the CSI link runs at about 50 packets/s with `csi_len = 128` and no ring-buffer drops in the measured session, the firmware connects to Wi-Fi and ThingsBoard, and the backend and app implement device/room management, monitoring, fall/SOS events and medication workflows. The report also documents the main limitations found during evaluation: on-device inference takes several seconds per window, the int8 TFLite model currently produces near-constant probabilities in offline comparison with the float model, and no statistically significant fall-trial evaluation has been completed. These limitations define the next steps: re-converting the model, optimising latency, adapting to new rooms and validating with real subjects.

**Keywords:** Wi-Fi CSI, fall detection, ESP32-S3, TinyML, TFLite Micro, ThingsBoard, Spring Boot, Flutter.

**Abbreviations:** CSI (Channel State Information), RSSI (Received Signal Strength Indicator), TFLM (TensorFlow Lite Micro), MQTT (Message Queuing Telemetry Transport), RPC (Remote Procedure Call), JWT (JSON Web Token), FCM (Firebase Cloud Messaging), NVS (Non-Volatile Storage), PSRAM (Pseudo Static RAM), OTA (Over-The-Air update), SOS (emergency call).

---

## 0. Introduction

### 0.1 Motivation

An elderly person living alone may fall and be unable to call for help. Camera-based systems can see a fall, but they are expensive, need good lighting and are often rejected in bedrooms and bathrooms. Wearables must be charged and worn. Wi-Fi sensing is attractive because the existing wireless signal is disturbed by the human body, no image is captured, and the sensing device can be hidden in a normal room.

### 0.2 Objectives

- Build a two-board ESP32-S3 CSI acquisition platform.
- Run a 5-class activity model directly on the device.
- Add a fall-decision layer that reduces single-frame false alarms.
- Publish telemetry and fall events to ThingsBoard.
- Integrate a medication reminder on the transmitting board.
- Provide a backend and mobile app for caregivers.
- Document the design, test results and limitations honestly.

### 0.3 Scope

The implemented system covers:

- CSI capture, feature windowing, inference and telemetry on ESP32-S3.
- Room baseline calibration and profile storage on the device.
- Medication schedule synchronisation and physical LED/button reminder.
- ThingsBoard device integration and rule chain.
- Spring Boot microservices and a Flutter caregiver app.

Not covered in this version: certified medical accuracy, production OTA updates, secure key storage, large-scale multi-room deployment and a completed clinical/field evaluation.

### 0.4 Significance

The project demonstrates a complete, privacy-preserving IoT pipeline from radio signal to caregiver notification. It also shows where the hard problems are: domain shift between rooms, quantisation of a neural network for a microcontroller, and the latency of running a relatively large CNN on a small edge device.

---

## 1. Theoretical Background

### 1.1 Wi-Fi CSI

In OFDM Wi-Fi, data is carried on many subcarriers. For each subcarrier the receiver estimates a complex channel coefficient

```text
H(f) = |H(f)| exp(j angle(H(f)))
```

where the amplitude and phase describe how the room, furniture, walls and people affected that frequency. This is the Channel State Information (CSI). Unlike a single RSSI value, CSI contains fine-grained information across subcarriers and time. Human movement changes the multipath channel, so the CSI time series contains a signature of walking, sitting, lying or falling.

On ESP32-S3 in HT20 mode the CSI payload is 128 bytes: 64 subcarriers, each with an imaginary and a real value. The firmware removes null subcarriers `[0, 27..37]`, leaving 52 useful subcarriers.

### 1.2 ESP32-S3 and ESP-NOW

ESP-NOW is a connectionless 2.4 GHz protocol for fast frame exchange between ESP32 devices. It is suitable for CSI sensing because frames can be sent at a fixed rate (50 Hz in this project), which gives a stable time axis for the sliding window. The ESP32-S3 provides dual-core processing, Wi-Fi, 16 MB flash and 8 MB PSRAM on the boards used here. PSRAM is required because the neural network tensor arena is about 4 MB.

### 1.3 Activity and fall recognition

Two formulations are possible:

- **Activity classification:** map a window to one of `Jump`, `fall`, `sit`, `stand`, `walk`.
- **Fall detection as a decision problem:** a fall is a rare, high-cost event, so a classifier output alone is not enough. A practical detector adds confidence thresholds, temporal confirmation, recovery logic and a cooldown.

This project uses a 5-class classifier followed by a firmware **fall gate**: a fall must be the top class with a score above a threshold, appear in consecutive inference results, and pass a cooldown before an alert is published.

### 1.4 Edge AI with TFLite Micro

TensorFlow Lite for Microcontrollers (TFLM) runs a subset of TensorFlow Lite on MCUs. The deployed model is a ResNet18-style CNN with an MLP head. Full integer quantisation converts weights and activations to int8, reducing size and enabling faster integer kernels. Quantisation is only useful if the conversion preserves accuracy; this must be verified by comparing the float and int8 outputs on the same inputs.

### 1.5 IoT system stack

The system follows a layered IoT architecture:

```text
Sensing layer      : ESP32-S3 boards, CSI, button, LED
Edge layer         : TFLite Micro inference, fall gate, room calibration
Connectivity layer : ESP-NOW, Wi-Fi, MQTT/TLS
Platform layer     : ThingsBoard Cloud
Application layer  : Spring Boot microservices, PostgreSQL, Flutter app
```

### 1.6 Technology summary

| Area | Technology |
| --- | --- |
| Edge device | ESP32-S3, ESP-IDF 5.5.6, FreeRTOS |
| AI runtime | TensorFlow Lite Micro, int8 ResNet18 + MLP |
| Radio | Wi-Fi 2.4 GHz, ESP-NOW, HT20 |
| IoT platform | ThingsBoard Cloud EU, MQTT |
| Backend | Spring Boot, Spring Cloud Gateway, Eureka, PostgreSQL, Flyway, JWT |
| Mobile | Flutter / Dart |
| Tools | Python, NumPy, PyTorch, TensorFlow, `csi_live_view.py` |

---

## 2. Survey, Analysis and System Design

### 2.1 Stakeholders and requirements

| Actor | Main needs |
| --- | --- |
| Elderly person | No wearable, no camera, simple reminder, emergency support |
| Caregiver / family | See activity, receive fall/SOS alerts, manage medication |
| Admin | Manage users, homes, rooms and devices |
| ESP32 device | Capture CSI, infer, report status, receive reminders |

**Functional requirements**

1. Capture CSI from the configured transmitter.
2. Classify activity and detect a fall candidate.
3. Confirm a fall before sending an alert.
4. Publish telemetry and fall events to ThingsBoard.
5. Manage elderly profiles, homes, rooms and devices.
6. Show monitoring history and realtime updates in the app.
7. Manage medication schedules and send them to the ESP32 reminder.
8. Let the elderly person confirm medication with a button.
9. Store and display fall/SOS events and notification history.
10. Support multiple rooms and multiple room profiles.

**Non-functional requirements**

- Privacy: no raw CSI or images are uploaded.
- Latency: a fall should be reported as soon as possible.
- Reliability: ring-buffer overflow must be detected; reconnect MQTT after Wi-Fi loss.
- Usability: caregiver UI must be clear on a phone.
- Maintainability: firmware split into capture, inference, gate, profile, MQTT and reminder modules.
- Security: JWT for the app/API, device token for MQTT, internal webhook secret.

### 2.2 Overall architecture

```text
┌─────────────────────────────┐        ESP-NOW 50 Hz        ┌─────────────────────────────┐
│ COM7: ESP32-S3 reminder/TX  │ ──────────────────────────> │ COM11: ESP32-S3 CSI node    │
│ - medication scheduler      │                             │ - CSI capture               │
│ - WS2812 reminder LED       │                             │ - 100 x 52 window           │
│ - confirm button            │                             │ - TFLite Micro inference    │
│ - ESP-NOW sender            │                             │ - fall gate                 │
│ - MQTT to ThingsBoard       │                             │ - room profile calibration  │
└──────────────┬──────────────┘                             │ - MQTT / UART telemetry     │
               │                                            └──────────────┬──────────────┘
               │ MQTT                                                      │ MQTT / UART
               v                                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ ThingsBoard Cloud EU: devices, telemetry, attributes, RPC, rule chain   │
        └──────────────────────────────────┬───────────────────────────────────────┘
                                           │ REST webhook
                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ API Gateway :8080 -> identity, care, device, monitoring, event,         │
        │ notification services (Spring Boot + Eureka)                            │
        └──────────────────────────────────┬───────────────────────────────────────┘
                                           │ REST / realtime
                                           v
        ┌──────────────────────────────────────────────────────────────────────────┐
        │ Flutter caregiver app: home, monitoring, medication, profile/settings  │
        └──────────────────────────────────────────────────────────────────────────┘
```

There are three important data paths:

1. **CSI path:** TX board -> ESP-NOW -> RX board -> CSI window -> model -> fall gate.
2. **Fall path:** RX board -> ThingsBoard -> rule chain/webhook -> monitoring service -> event service -> notification service -> app.
3. **Medication path:** app -> backend -> ThingsBoard RPC -> reminder board -> LED/button -> confirmation telemetry -> ThingsBoard -> backend.

### 2.3 Data design

Each microservice owns its own PostgreSQL schema (database-per-service style). Migrations are managed with Flyway.

| Service | Main tables | Purpose |
| --- | --- | --- |
| identity | `users`, `user_roles`, `refresh_tokens` | Authentication, roles, refresh token |
| care | `elderly_profiles`, `care_relationships`, `homes`, `rooms`, `medication_schedules`, `medication_reminders`, `medication_logs`, `medication_device_syncs` | Elderly/room/medication domain |
| device | `devices`, `device_room_assignments` | ESP32 devices and room assignment history |
| monitoring | `device_latest_states`, `activity_events`, `device_status_history`, `integration_messages` | CSI telemetry, activity, online status, webhook idempotency |
| event | `fall_events`, `fall_event_transitions`, `sos_events`, `event_assignments` | Fall/SOS lifecycle and caregiver assignment |
| notification | `user_devices`, `notifications`, `notification_deliveries` | FCM tokens, notifications and delivery attempts |

Key design choices:

- `device_room_assignments` keeps history and enforces at most one active assignment with a partial unique index.
- `integration_messages.message_id` is unique, which makes ThingsBoard webhook ingestion idempotent.
- `medication_logs` has a unique `(schedule_id, scheduled_at)` constraint to prevent duplicate confirmations.
- Devices are split into `CSI` and `REMINDER` categories.

### 2.4 API design

The mobile app talks only to the API Gateway on port `8080`. The gateway routes by path:

| Prefix | Target service |
| --- | --- |
| `/api/v1/auth/**`, `/api/v1/users/**` | identity |
| `/api/v1/elderly/**`, `/api/v1/homes/**`, `/api/v1/rooms/**`, `/api/v1/medication-schedules/**` | care |
| `/api/v1/devices/**`, `/api/v1/rooms/*/devices` | device |
| `/api/v1/devices/*/state`, `/api/v1/elderly/*/activities`, `/api/v1/elderly/*/monitoring/stream` | monitoring |
| `/api/v1/elderly/*/events`, `/api/v1/events/**`, `/api/v1/sos/**` | event |
| `/api/v1/notifications/**` | notification |
| `/internal/integrations/thingsboard/**` | monitoring (telemetry/status webhooks) |
| `/internal/integrations/thingsboard/medication-confirmations` | care (medication webhook) |

The gateway validates JWT with the same secret as the identity service and forwards the request to the right service through Eureka service discovery.

### 2.5 Mobile UI design

The following screenshots were provided in `D:\dacn2\appimg`.

![Figure 2.1 - Login and gateway configuration](appimg/1797453136455_406112524501691148_406112524501691148_d6cb087e5512a37103b423dd55455c47.jpg)

**Figure 2.1 - Login screen.** The caregiver enters the API gateway URL, email and password. The screen also links to account registration.

![Figure 2.2 - Home dashboard](appimg/1797453374623_406112524501691148_406112524501691148_55ce076a71892d828a30f1826fb8d31d.jpg)

**Figure 2.2 - Home dashboard.** Shows the elderly person, safety status, CSI sensor state, an SOS button, today's medication summary and a shortcut to CSI monitoring.

![Figure 2.3 - Monitoring: activity history](appimg/1797453385557_406112524501691148_406112524501691148_d09b4cbad0e998f15dceff7e462c6a4a.jpg)

**Figure 2.3 - Monitoring: activity history.** Displays room devices, a timeline of activity states and realtime caregiver updates.

![Figure 2.4 - Monitoring: alert and SOS history](appimg/1797453394611_406112524501691148_406112524501691148_30ec7512f3bfd549da6a9ad537781959.jpg)

**Figure 2.4 - Monitoring: alerts and SOS.** Shows fall events (including false alarms) and resolved SOS events.

![Figure 2.5 - Medication management](appimg/1797453404690_406112524501691148_406112524501691148_294865fd7ed2e7c7573d3fde116550a8.jpg)

**Figure 2.5 - Medication management.** Calendar, reminder device, today's doses and the list of schedules.

![Figure 2.6 - Profile and settings](appimg/1797453431318_406112524501691148_406112524501691148_5d1cd9b3f6cd2ea005504aacbfc0e6c9.jpg)

**Figure 2.6 - Profile and settings.** Elderly profile, home/room management, device list, WiFi setup entry point, gateway URL and logout.

![Figure 2.7 - Create medication schedule](appimg/1797453492846_406112524501691148_406112524501691148_7502a163a6ec9f733b5f624e63dca651.jpg)

**Figure 2.7 - Create medication schedule.** Medicine group, dose, optional instructions, usage period, reminder times and the save action.

### 2.6 Firmware design

**Board roles**

- `COM7`: `esp32-csi-reminder` - medication reminder, WS2812 LED, confirm button, ESP-NOW transmitter.
- `COM11`: `esp32-csi-node` - CSI receiver, AI inference, fall gate, room calibration, MQTT/UART telemetry.

**Firmware modules**

| Module | Responsibility |
| --- | --- |
| `csi_capture.c` | Configure promiscuous mode, CSI callback, MAC filter, gain logging |
| `csi_ring.c` | Lock-free/ring buffer between CSI callback and inference task |
| `csi_features.c` | Amplitude extraction, null-subcarrier removal, 100-packet window, motion |
| `infer.cpp` | Load TFLM model, validate tensor contract, quantise input, invoke, dequantise output |
| `fall_gate.c` | Confirm/re-arm/cooldown state machine |
| `room_profile.c` | Empty-room baseline capture, NVS profiles, calibration application, fingerprint selection |
| `tb_client.c` | MQTT connect/reconnect, telemetry, fall event, attributes, RPC |
| `infer_task.c` | Main edge loop and UART `INFER` line |
| `csi_sender.c` | 50 Hz ESP-NOW broadcast from the reminder board |
| `med_store.c` / `med_scheduler.c` | Medication schedules, timezone, active reminders, confirmation |
| `reminder_led.c` / `ws2812_led.c` | White LED blink through RMT |

**Fall gate state machine**

```text
raw fall ----(N consecutive)----> confirmed ----+
     ^                                          |
     |                                          v
     +---- re-arm (M non-fall) <---- cooldown ---+
```

Defaults: `N = 2`, `M = 2`, cooldown `60 s`, fall score threshold `0.80`.

**Room calibration**

A profile stores per-subcarrier mean and standard deviation from an empty-room capture (default 30 s). At runtime the firmware can subtract the baseline or apply a robust z-score, then clamp the result to the model input range. Profiles are stored in the `room_prof` NVS namespace and selected manually (RPC) or by nearest fingerprint. Motion is always computed from the raw CSI so calibration does not change the meaning of the motion threshold.

### 2.7 Communication design

| Link | Payload | Notes |
| --- | --- | --- |
| ESP-NOW | 4-byte sequence number | 50 Hz, broadcast, same Wi-Fi channel |
| UART | `CSI_DATA` CSV + `INFER` JSON | 921600 baud for debug/PC tools |
| MQTT | 6 telemetry keys / fall event | ThingsBoard device token, TLS 8883 |
| MQTT RPC | `setMedicationSchedule`, room-profile methods | ThingsBoard server-side RPC |
| REST | JSON over HTTPS | Flutter -> API Gateway -> services |
| Webhook | JSON over HTTPS | ThingsBoard rule chain -> backend |

---

## 3. Implementation, Deployment and Evaluation

### 3.1 Development environment

| Tool | Version / note |
| --- | --- |
| ESP-IDF | 5.5.6 |
| Target | `esp32s3` |
| Java / Spring Boot | Java 21; Spring Boot 4.1.2 (gateway, identity, discovery) and 4.2.0 (business services) |
| Spring Cloud | 2026.0.0 |
| PostgreSQL | 18.7 (Docker) |
| Flutter / Dart | Dart SDK `^3.12.2`; Flutter, Riverpod, Dio |
| ThingsBoard | Cloud EU |
| Python | 3.13 used for AI/analysis tools |

### 3.2 Backend implementation

The backend is a set of Spring Boot services behind a Spring Cloud Gateway. Eureka provides service discovery. The identity service issues JWT access/refresh tokens. The care service manages elderly profiles, homes, rooms and medication schedules. The device service maps ESP32 hardware IDs to ThingsBoard device IDs and rooms. The monitoring service ingests ThingsBoard telemetry, keeps the latest state, activity events and integration idempotency records. The event service manages fall and SOS lifecycles and assigns caregivers. The notification service stores FCM tokens and sends push notifications.

ThingsBoard webhooks are protected by an internal webhook secret. The gateway routes `/internal/integrations/thingsboard/**` to monitoring and the medication-confirmation endpoint to care.

### 3.3 Mobile implementation

The Flutter app follows a feature-oriented structure:

```text
lib/
  core/       network, theme, configuration
  features/   auth, device, event, medication, monitoring
  shared/     reusable widgets and models
```

The app uses the API Gateway as the only backend entry point. Monitoring updates are rendered as activity timelines and alert cards; the medication feature has a calendar, reminder-device section and a schedule creation dialog.

### 3.4 Firmware implementation

**CSI capture and windowing**

1. The CSI callback receives frames in promiscuous mode.
2. Frames from the configured `CSI_SENDER_MAC` are accepted.
3. Amplitude is computed from `(imag, real)` pairs.
4. Null subcarriers are removed -> 52 values.
5. The value is stored in a `100 x 52` sliding window.
6. The raw amplitude is also kept for motion calculation and room-baseline capture.

**Inference**

The firmware validates the model contract (`[1,100,52,1]` int8 input, `[1,5]` int8 output), quantises with scale `0.1702611297` and zero point `-128`, invokes TFLM, dequantises with scale `0.00390625` and zero point `-128`, and exposes `state`, `fall_score`, `scores`, `model_ok` and `infer_ms` on the UART `INFER` line.

**Telemetry**

```json
{"rssi":-37.0,"pps":49.5,"motion":0.0041,"presence":1,
 "state":"walk","csi_len":128}
```

Fall event:

```json
{"event":"fall","score":0.93,"state":"fall","motion":0.41}
```

**Medication reminder**

The reminder board receives `setMedicationSchedule` over ThingsBoard MQTT RPC, stores schedules in NVS, checks date/timezone/status, blinks the onboard WS2812 white for 10 seconds and reports a confirmation when the BOOT button is pressed. The standalone ESP-NOW sender was merged into this board so that one board can both remind and transmit CSI.

### 3.5 AI model

| Item | Value |
| --- | --- |
| Classes | `Jump`, `fall`, `sit`, `stand`, `walk` |
| Input | 100 frames x 52 subcarriers |
| Model | ResNet18-style backbone + MLP head |
| Deployed file | `firmware/common/model_wifall.tflite` (11,358,144 bytes) |
| Arena | 4096 KB PSRAM |
| Dataset (alternative public path) | `D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets` |
| Notebooks | `ai/notebooks/train_esp32s3_5class.ipynb`, legacy 6-class notebook |

Preprocessing removes null subcarriers and normalises per subcarrier over the window. Training uses the public FA/GU/LD/SD/WA activity set and maps it to the product classes (with `GU` as a transition, not steady standing).

### 3.6 ThingsBoard integration

1. Create a device for the CSI node and one for the reminder.
2. Copy the device access token to the firmware configuration (never commit it).
3. The device publishes telemetry to `v1/devices/me/telemetry`.
4. A rule chain filters telemetry and forwards fall/activity/status messages to the backend webhook.
5. The reminder subscribes to RPC requests and the backend sends medication schedules.
6. The reminder publishes confirmation telemetry; the rule chain forwards it to the medication-confirmation endpoint.

### 3.7 Testing and evaluation

#### 3.7.1 Build results

| Firmware | Binary size | Partition | Free |
| --- | --- | --- | --- |
| `esp32-csi-node` | 12,556,336 B (`0xBF9830`) | 12.5 MB factory | ~4% |
| `esp32-csi-reminder` | 1,029,744 B (`0xFB670`) | 1 MB | ~2% |

Both targets build successfully with ESP-IDF 5.5.6.

#### 3.7.2 CSI link smoke test

| Metric | Result |
| --- | --- |
| Received packets from COM7 | ~48-50 packets/s |
| `csi_len` | 128 |
| Ring drops | 0 |
| RSSI | about -37 dBm |
| `model_ok` | 1 |
| Inference time | ~5.7-7.4 s depending on build/run |

#### 3.7.3 Room calibration test

An empty-room capture (with a sleeping person outside the direct link) produced:

```text
calibrated profile='room1' samples=1424 base_mean=11.214 base_std=1.000
```

The profile was stored and became active. This confirms the capture/NVS/apply path. It does not yet prove that calibration improves fall accuracy.

#### 3.7.4 Model consistency check

A PC-side evaluation on 300 saved dataset windows found:

| Runtime | Accuracy on sampled windows | Agreement with PyTorch |
| --- | --- | --- |
| PyTorch float32 | high on the sampled set | 1.00 (reference) |
| TFLite float32 | same as PyTorch | 1.00 |
| TFLite int8 (deployed) | ~0.14 | ~0.14 |

The int8 model output was nearly constant (`[0.215, 0.172, 0.207, 0.188, 0.219]`) for very different inputs. This is a conversion/quantisation defect, not a data-domain problem: the float32 TFLite model matches PyTorch, while the int8 version collapses. This is the highest-priority AI issue in the project.

#### 3.7.5 Medication reminder test

The log shows the RPC schedule being stored and fired:

```text
RPC method=setMedicationSchedule params={... "medicineName":"Thuốc Huyết áp" ...}
med_store: stored schedule=... version=0 status=ACTIVE reminders=3 total=1
med_scheduler: REMINDER ... time=23:58 ... tz=Asia/Ho_Chi_Minh
```

The WS2812 driver was changed to the onboard RGB LED and builds successfully; hardware verification is still pending.

#### 3.7.6 Mobile and backend screens

Figures 2.1-2.7 show login, dashboard, monitoring, medication and settings. They demonstrate the intended caregiver flow. The backend integration tests include medication synchronisation and ThingsBoard client tests.

### 3.8 Limitations

1. **Int8 model collapse:** the deployed TFLite int8 model is not usable yet; it needs re-conversion or a different quantisation strategy.
2. **Inference latency:** several seconds per window is too slow for real-time fall alerts.
3. **No fall-trial evaluation:** precision, recall and false alarms have not been measured on real subjects.
4. **Domain shift:** a model trained in one room does not automatically work in another; calibration is a first mitigation, not a complete solution.
5. **Confidence calibration:** live scores are often close together, so `uncertain` is frequent.
6. **Partition pressure:** both firmware images are close to their partition limits.
7. **No OTA/security hardening** in the current version.
8. **Calibration action concurrency:** the room-profile state is accessed by the MQTT and inference tasks and should be protected by a mutex in a production version.

### 3.9 Deployment

Deployment consists of flashing the two boards, configuring Wi-Fi/ThingsBoard credentials locally, running the backend stack and installing the Flutter app. Commands are listed in Appendix B. Secrets (`sdkconfig`, `.env`, ThingsBoard tokens) must never be committed.

---

## 4. Conclusion and Future Work

### 4.1 Achievements

- A complete two-board CSI sensing pipeline was built and runs on real ESP32-S3 hardware.
- The firmware supports CSI capture, windowing, TFLM inference, fall gating, room profiles, MQTT/UART output and a medication reminder with an onboard LED.
- The backend and mobile app implement the main caregiver workflows: monitoring, fall/SOS events, medication, devices and rooms.
- The system is documented and reproducible with scripts, configuration guides and a runbook.

### 4.2 Future work

1. **Fix the int8 model**: re-run conversion with a verified representative dataset, compare float/int8 outputs, and add an acceptance gate (`agreement >= 0.98`, accuracy drop <= 2%).
2. **Optimise latency**: use a smaller backbone, pruning, ESP-DL kernels or a lower input rate; measure on the device.
3. **Room adaptation**: empty-room baseline, few-shot head fine-tuning, test-time normalisation and leave-one-room-out evaluation.
4. **Field evaluation**: collect labelled normal activities and safe fall trials; report precision/recall/F1 and false alarms per hour.
5. **Better temporal logic**: fall candidate -> confirmed -> recovery, with missed-reminder and escalation rules.
6. **Production hardening**: OTA, secure storage, device provisioning, rate limiting and automated CI tests.
7. **Clinical validation**: work with caregivers and follow safety rules for any fall trial.

### 4.3 Completion roadmap and acceptance criteria

The table below turns the remaining work into measurable milestones. It is a
target plan, not a claim that these results already exist.

| Phase | Goal | Deliverable | Acceptance criterion | Status |
| --- | --- | --- | --- | --- |
| P0 | Int8 model parity | Re-converted `model_wifall.tflite` + config | PC agreement with float model >= 0.98; accuracy drop <= 2% | Planned |
| P1 | Inference latency | Smaller/optimised model or kernels | `infer_ms` <= 2000 ms for demo; <= 500 ms target | Planned |
| P2 | Room adaptation | Calibration profiles + few-shot head | Fall recall >= 0.90, precision >= 0.85, <= 1 false alarm/hour in 3 rooms | Planned |
| P3 | Field validation | Labelled normal activities + safe fall trials | >= 10 subjects, >= 20 fall trials, per-subject F1 reported | Planned |
| P4 | Production hardening | OTA, secure storage, CI | Signed OTA, no secret in repo, automated tests pass | Planned |
| P5 | Final report | Measured results | All performance figures replaced by real measurements | Planned |

---

## References

1. Espressif Systems, *ESP-IDF Programming Guide*, ESP-IDF 5.5.
2. TensorFlow, *TensorFlow Lite Micro* documentation.
3. ThingsBoard, *ThingsBoard documentation* (MQTT, RPC, rule engine).
4. Spring Boot and Spring Cloud Gateway documentation.
5. Flutter documentation.
6. Project repository documentation: `docs/architecture/ai-model-integration.md`, `docs/architecture/telemetry-schema.md`, `docs/architecture/end-to-end-runbook.md`, `docs/hardware/board-inventory.md`.
7. `[Add academic references on Wi-Fi sensing / CSI fall detection here]`.

---

## Appendix A - Key configuration

| Parameter | Default | Meaning |
| --- | --- | --- |
| `CSI_CHANNEL` | 11 | Wi-Fi/ESP-NOW channel |
| `CSI_SENDER_MAC` | board-specific | MAC filter on receiver |
| `INFER_PERIOD_MS` | 2000 (local build may use 10000) | Inference cadence |
| `WIFALL_MOTION_THRESHOLD_X10000` | 200 (local test: 35) | Motion gate |
| `WIFALL_FALL_SCORE_THRESHOLD_X100` | 80 | Fall score gate |
| `FALL_CONFIRM_SAMPLES` | 2 | Consecutive falls |
| `FALL_REARM_SAMPLES` | 2 | Non-fall samples to re-arm |
| `FALL_COOLDOWN_SECONDS` | 60 | Alert cooldown |
| `ROOM_CALIBRATION_MODE` | subtract | Or robust z-score |
| `ROOM_CALIBRATION_DEFAULT_MS` | 30000 | Empty-room capture |
| `ROOM_CALIBRATION_MAX_AMP_X10` | 450 | Clamp after calibration |
| `TB_PUBLISH_INTERVAL_S` | 15 | Telemetry interval |
| `REMINDER_LED_DURATION_MS` | 10000 | White LED blink duration |

## Appendix B - Useful commands

```powershell
# ESP-IDF
. C:\esp\v5.5.6\esp-idf\export.ps1

# Reminder / TX
cd firmware\esp32-csi-reminder
idf.py build
idf.py -p COM7 flash monitor

# CSI node / RX
cd ..\esp32-csi-node
idf.py build
idf.py -p COM11 flash monitor

# Live CSI viewer
python tools\csi_live_view.py --port COM11 --baud 921600

# Backend
cd backend
[build/run command]

# Mobile
cd mobile\eldercare_csi
flutter run
```

## Appendix C - Test checklist

| Test | Status |
| --- | --- |
| Build reminder firmware | Done |
| Build CSI node firmware | Done |
| Wi-Fi + MQTT connection on both boards | Done |
| ESP-NOW CSI link at 2 m | Done (~49 pps, no drops) |
| Room baseline capture | Done (`room1`, 1424 samples) |
| Int8 model parity with float | **Failed** (needs fix) |
| Inference latency | **Poor** (~5.7-7.4 s) |
| Medication RPC store/fire | Done |
| WS2812 visual check | Pending on hardware |
| Fall trial on mattress | Not done |
| Precision / recall / false alarms | Not done |
| App screenshots | Done |
| Backend unit/integration tests | `[report exact result]` |

## Appendix D - Figures to add

The report already uses the seven app screenshots from `D:\dacn2\appimg` (copied to `docs/report/appimg`). Additional photos recommended:

1. Photo of the two ESP32-S3 boards placed 2 m apart at ~1 m height.
2. UART monitor showing `CSI_DATA` and `INFER`.
3. ThingsBoard device "Latest telemetry" page.
4. ThingsBoard rule chain with the webhook node.
5. Backend logs for the medication-confirmation webhook.
6. Room-calibration log (`calibrated profile='room1' ...`).
7. Safe fall-trial setup with a mattress and an assistant.
8. Database tables/ERD if the report needs a data-design figure.
