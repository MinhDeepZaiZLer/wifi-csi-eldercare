# esp32-csi-node

RX node for the WiFi-CSI eldercare system. It receives ESP-NOW frames from the
standalone `esp32-csi-sender` or the CSI sender integrated into
`esp32-csi-reminder`, extracts CSI, and either:

- **UART mode (default):** prints `CSI_DATA` CSV + `INFER` JSON on UART0 at
  921600 baud for `tools/tb_bridge` and `tools/csi_labeler`.
- **WiFi + MQTT mode:** joins a 2.4 GHz AP and publishes features to
  ThingsBoard Cloud directly.
- **ThingsBoard simulator mode:** no CSI/ESP-NOW; publishes simulated 5-class AI
  results to ThingsBoard Cloud so the device/backend path can be tested first.

## Build

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1
idf.py set-target esp32s3
idf.py menuconfig
idf.py build
idf.py -p COM11 flash monitor
```

In `menuconfig` set `ElderCare CSI Node -> Output mode`, the WiFi channel, CSI
sender MAC, ThingsBoard host/port/token, and the 2.4 GHz SSID/password. The
standalone sender uses `1a:00:00:00:00:00`; the combined COM7 reminder sender
uses the board's base STA MAC.

The sender must use the same channel. In WiFi mode the channel must also match
the AP channel.

## ThingsBoard simulator mode (ESP -> ThingsBoard Cloud EU)

Use this mode to verify the cloud path before the AI model or CSI link works.

1. `idf.py menuconfig` -> **ElderCare CSI Node**:
   - `Output mode` -> **WiFi + ThingsBoard simulator (no CSI)**
   - `ThingsBoard host` = `mqtt.eu.thingsboard.cloud` (Cloud EU MQTT broker;
     Web UI is `eu.thingsboard.cloud`)
   - `ThingsBoard access token` = the access token of your TB Cloud device
   - `WiFi SSID (2.4 GHz)` / `WiFi password` = a 2.4 GHz AP (ESP32 does not
     support 5 GHz)
   - `Use TLS (mqtts)` = **on**, `ThingsBoard MQTT port` = **8883**
     (port 1883 also works but sends the token in cleartext)
   - `Telemetry publish interval (s)` = 15 (quota-safe; do not go below 10)
2. `idf.py set-target esp32s3 && idf.py build && idf.py -p COM11 flash monitor`
3. Expected log:

   ```
   tb_client: connecting to mqtts://mqtt.eu.thingsboard.cloud:8883
   tb_client: MQTT connected
   tb_sim: sim 1/8: state=walk fall=0
   ```

   The simulated sequence is `walk -> sit -> lie -> get_up -> walk -> fall ->
   walk -> empty`, repeating. On the rising edge of `fall` a retained event is
   published with `event`, `score`, `state`, `motion`.

Published telemetry (`v1/devices/me/telemetry`, QoS 1) uses the documented keys
`rssi`, `pps`, `motion`, `presence`, `state`, `csi_len`. On connect the device
also publishes retained attributes `fw`, `room`, `subject`. No backend code is
involved: configure the TB Cloud device/dashboard to consume these keys.

## Notes

- Flash size is 16 MB, partition table is `partitions.csv`.
- Raw CSI is not uploaded. Only 6 telemetry keys every 15 s by default.
- The TFLite model is integrated in `firmware/common/infer.cpp` and embedded
  from `firmware/common/model_wifall.tflite`. If model load fails, the firmware
  falls back to the motion-threshold path. Simulator mode sets `model_ok=1` in
  the UART `INFER` line only; it does not run a model.
