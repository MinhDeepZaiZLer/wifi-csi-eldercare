# Firmware

Two ESP32-S3 projects share one component:

```
esp32-csi-sender (COM7)  --ESP-NOW-->  esp32-csi-node (COM11)
                                            |
                          UART 921600: CSI_DATA CSV + INFER JSON
                                            |
                        tools/csi_labeler  or  tools/tb_bridge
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
| `esp32-csi-sender/` | TX node: sets MAC `1a:00:00:00:00:00`, broadcasts ESP-NOW frames |

## Build and flash

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1

cd firmware\esp32-csi-sender
idf.py build
idf.py -p COM7 flash

cd ..\esp32-csi-node
idf.py build
idf.py -p COM11 flash
```

Both targets are `esp32s3`, 16 MB flash, IDF 5.5.6. The node image is about
12 MB and fits the 12.5 MB factory partition with ~4% free space.

## Configuration

`idf.py menuconfig` → **ElderCare CSI Node**:

| Option | Default | Notes |
| --- | --- | --- |
| Output mode | UART (PC bridge) | switch to WiFi + MQTT or the ThingsBoard simulator only with a 2.4 GHz AP |
| Emit CSI_DATA CSV | on | needed by `csi_labeler`; can be off for bridge-only demos |
| WiFi channel | 11 | must match sender and, in WiFi mode, the AP |
| Inference period | 2000 ms | matches the 100-frame / 2 s stride contract |
| ThingsBoard host/port | `mqtt.eu.thingsboard.cloud:8883` | Cloud EU MQTT broker (UI: `eu.thingsboard.cloud`); token required |
| Telemetry interval | 15 s | quota-safe (6 keys) |
| WiFi SSID/password | empty | 2.4 GHz only |

`ElderCare CSI Sender`: `WiFi channel` (11) and `ESP-NOW send rate`
(default 50 Hz; does not saturate the 921600 UART).

The node console is configured as **custom UART0 at 921600** in
`sdkconfig.defaults`. A plain `CONFIG_ESP_CONSOLE_UART_BAUDRATE` alone is
ignored because the baud prompt only exists in custom mode.

## Behaviour

- RX accepts only CSI from MAC `1a:00:00:00:00:00`.
- CSI length must be exactly 128 bytes (HT20, 64 raw subcarriers).
- Null subcarriers `[0, 27..37]` are removed, leaving 52 model subcarriers.
- Amplitudes are gain-compensated, then stored as `uint8` in a 100x52 window.
  The public training dataset uses raw amplitudes, so validate or disable gain
  compensation before model integration (see `docs/architecture/ai-model-integration.md`).
- `INFER` line example:

  ```json
  INFER,{"rssi":-42.0,"pps":50.0,"motion":0.0312,"presence":1,"state":"walk",
         "fall":0,"score":0.0,"model_ok":0,"csi_len":128,"total":1390,"dropped":0}
  ```

- The current model has 5 activity classes: `Jump`, `fall`, `sit`, `stand`,
  `walk`. `empty` is a firmware rule (`motion <= 0.02`), not a model class.
- If model load fails, the rule-based fallback still reports `warmup`, `empty`,
  or `motion` with `model_ok=0`. `fall` is never raised by the fallback.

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
