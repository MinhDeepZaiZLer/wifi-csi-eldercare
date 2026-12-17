# Firmware

The COM7 reminder board now also transmits CSI frames; the COM11 node receives
them:

```
esp32-csi-reminder (COM7) --ESP-NOW 50 Hz--> esp32-csi-node (COM11)
         |                                      |
  WiFi + ThingsBoard                    UART or WiFi + MQTT
  medication reminder                   CSI inference / telemetry
```

The node can also join a 2.4 GHz AP and publish telemetry directly to
ThingsBoard (WiFi + MQTT mode). For testing the cloud path before CSI/model are
ready, choose **WiFi + ThingsBoard simulator** output mode: it skips CSI/ESP-NOW
and publishes simulated 5-class AI results to ThingsBoard Cloud. See
`esp32-csi-node/README.md`.

## Layout

| Path | Purpose |
| --- | --- |
| `common/` | Ring buffer, CSI window/features, TFLM inference, ThingsBoard MQTT client |
| `common/model_wifall.tflite` | Embedded int8 WiFall model (11 MB) |
| `esp32-csi-node/` | RX node: CSI capture, gain compensation, 2 s inference, UART/MQTT output |
| `esp32-csi-reminder/` | COM7 medication reminder with a concurrent 50 Hz ESP-NOW CSI sender |
| `esp32-csi-sender/` | Standalone TX-only sender for a separate board |

## Build and flash

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1

cd firmware\esp32-csi-reminder
idf.py build
idf.py -p COM7 flash

cd ..\esp32-csi-node
idf.py build
idf.py -p COM11 flash
```

Both boards are `esp32s3`, 16 MB flash, IDF 5.5.6. Use `idf.py flash` so the
tool selects the correct app offset for each project's partition table.
The node image is about 12 MB and fits the 12.5 MB factory partition with ~4%
free space.

## Configuration

`idf.py menuconfig` → **ElderCare CSI Node**:

| Option | Default | Notes |
| --- | --- | --- |
| Output mode | UART (PC bridge) | switch to WiFi + MQTT or the ThingsBoard simulator only with a 2.4 GHz AP |
| Emit CSI_DATA CSV | on | needed by `csi_labeler`; can be off for bridge-only demos |
| WiFi channel | 11 | must match sender and, in WiFi mode, the AP |
| CSI sender MAC | `1a:00:00:00:00:00` | set to the transmitting board's STA MAC; COM7 uses its base MAC |
| Motion gate | 0.0200 | `WIFALL_MOTION_THRESHOLD_X10000`; COM11's ignored local `sdkconfig` uses experimental 0.0035 |
| Fall score gate | 0.80 | `WIFALL_FALL_SCORE_THRESHOLD_X100` |
| Fall confirm | 2 samples | `FALL_CONFIRM_SAMPLES` |
| Fall re-arm | 2 samples | `FALL_REARM_SAMPLES` |
| Fall cooldown | 60 s | `FALL_COOLDOWN_SECONDS` |
| Inference period | 2000 ms | matches the 100-frame / 2 s stride contract |
| ThingsBoard host/port | `mqtt.eu.thingsboard.cloud:8883` | Cloud EU MQTT broker (UI: `eu.thingsboard.cloud`); token required |
| Telemetry interval | 15 s | quota-safe (6 keys) |
| WiFi SSID/password | empty | 2.4 GHz only |

`ElderCare Medication Reminder`: `CSI / ESP-NOW channel` (11) and sender rate
(default 50 Hz). The AP, sender, and receiver must share the same 2.4 GHz
channel. The medication reminder blinks the onboard WS2812 white at full
brightness for 10 s (`REMINDER_LED_DURATION_MS`), driving GPIO38 (DevKitC-1
v1.1) and GPIO48 (v1.0). The standalone `esp32-csi-sender` remains available for
a separate TX board; do not flash it to COM7 when the medication reminder must
remain active.

## Room calibration

The CSI node can store one baseline per room and apply it before inference.
An empty-room capture records the per-subcarrier mean/std for
`ROOM_CALIBRATION_DEFAULT_MS` (30 s by default), saves the profile in NVS
namespace `room_prof`, and makes it active immediately. `ROOM_CALIBRATION_MODE`
selects baseline subtraction or robust z-score. The calibrated amplitude is
clamped by `ROOM_CALIBRATION_MAX_AMP_X10` (45.0 by default) because the deployed
model was trained on amplitudes up to about 45. Motion is always computed from
the raw CSI so the motion gate keeps its previous meaning.

In WiFi + MQTT mode, the node subscribes to ThingsBoard RPC:

| RPC method | Params | Purpose |
| --- | --- | --- |
| `roomCalibrationStart` | `{"name":"room1","duration_s":30}` | Capture an empty room |
| `roomCalibrationStop` | - | Finish early and save |
| `roomProfileStatus` | - | Active profile and capture progress |
| `roomProfileList` | - | List saved profiles (`*` = active) |
| `roomProfileSelect` | `{"name":"room1"}` | Select manually |
| `roomProfileDelete` | `{"name":"room1"}` | Delete a profile |
| `roomProfileAuto` | - | Pick the nearest profile by CSI fingerprint |

For UART-only testing, set `ROOM_CALIBRATION_BOOT_MS=30000`; the capture starts
on the first CSI packet after boot. Profile names are limited to 11 characters
(`A-Z`, `a-z`, `0-9`, `_`, `-`).

The node console is configured as **custom UART0 at 921600** in
`sdkconfig.defaults`. A plain `CONFIG_ESP_CONSOLE_UART_BAUDRATE` alone is
ignored because the baud prompt only exists in custom mode.

## Behaviour

- RX accepts only CSI from the configured `CSI_SENDER_MAC`. The combined COM7
  firmware keeps its base STA MAC, so set the receiver option to that MAC.
- CSI length must be exactly 128 bytes (HT20, 64 raw subcarriers).
- Null subcarriers `[0, 27..37]` are removed, leaving 52 model subcarriers.
- Amplitudes are stored as `uint8` in a 100x52 window. The public training
 dataset uses raw amplitudes, so preprocessing parity and gain effects still
 need replay validation before model accuracy is trusted (see
 `docs/architecture/ai-model-integration.md`).
- `INFER` line example:

  ```json
  INFER,{"rssi":-42.0,"pps":50.0,"motion":0.0312,"presence":1,"state":"walk",
         "fall":0,"fall_alert":0,"fall_gate":"armed","score":0.0,"model_ok":0,
         "csi_len":128,"total":1390,"dropped":0}
  ```

- The current model has 5 activity classes: `Jump`, `fall`, `sit`, `stand`,
  `walk`. `empty` is a firmware rule (`motion <= 0.02`), not a model class.
- If model load fails, the rule-based fallback still reports `warmup`, `empty`,
  or `motion` with `model_ok=0`. `fall` is never raised by the fallback.
- A fall alert is published only after `FALL_CONFIRM_SAMPLES` consecutive raw
  fall results. The detector re-arms after `FALL_REARM_SAMPLES` non-fall
  results, and `FALL_COOLDOWN_SECONDS` prevents back-to-back alerts. The UART
  `INFER` line exposes `fall_alert` and `fall_gate` for tuning.

## Partitions

`esp32-csi-node/partitions.csv`: 16 MB, `nvs` 0x9000/0x6000, `otadata`
0xf000/0x2000, `phy_init` 0x11000/0x1000, two 3 MB OTA slots, 1 MB `storage`.
The sender uses `CONFIG_PARTITION_TABLE_SINGLE_APP_LARGE`.

## Documentation

- `docs/architecture/end-to-end-runbook.md`
- `docs/architecture/ai-model-integration.md`
- `docs/architecture/telemetry-schema.md`
- `docs/architecture/thingsboard-setup.md`
- `docs/data/collection-protocol.md`
