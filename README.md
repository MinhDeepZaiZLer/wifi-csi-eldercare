# wifi-csi-eldercare

WiFi-CSI fall and activity monitoring for elderly care, built on two ESP32-S3
boards, an on-device TFLite model, and ThingsBoard Cloud.

```
ESP32-S3 TX (COM7) --ESP-NOW--> ESP32-S3 RX (COM11)
                                      |
                     UART 921600: CSI_DATA + INFER
                                      |
                 +--------------------+--------------------+
                 |                                         |
        tools/csi_labeler                      tools/tb_bridge
        (training data)                        (ThingsBoard MQTT)
                 |                                         |
         Kaggle notebook --> model_data.h          mqtt.eu.thingsboard.cloud
                 |
        on-device inference (pending)
```

## Repository layout

| Path | Contents |
| --- | --- |
| `firmware/common` | CSI ring buffer, features, TFLM inference, MQTT client |
| `firmware/esp32-csi-node` | RX firmware: CSI capture, 2 s inference, UART/MQTT |
| `firmware/esp32-csi-sender` | TX firmware: ESP-NOW frame source |
| `tools/csi_labeler` | GUI recorder for labelled CSI trials |
| `tools/tb_bridge` | Serial-to-ThingsBoard bridge (interim path) |
| `ai/notebooks` | Kaggle training notebooks: 5-class dataset pipeline + legacy 6-class |
| `docs` | Setup, telemetry, runbook, AI integration, collection protocol |

## Quick start

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1

cd firmware\esp32-csi-sender
idf.py -p COM7 flash

cd ..\esp32-csi-node
idf.py -p COM11 flash

cd ..\..\tools\tb_bridge
Copy-Item .env.example .env
# put TB_TOKEN in .env
.\.venv\Scripts\python tb_bridge.py --dry-run
.\.venv\Scripts\python tb_bridge.py
```

Full sequence: `docs/architecture/end-to-end-runbook.md`.
Data collection: `docs/data/collection-protocol.md`.

## Status

- TX/RX firmware retargeted to HT20 at 50 Hz, `csi_len=128`, 100x52 window,
  5 model classes. Both targets build and flash successfully.
- Bridge parses real serial output and prints quota-safe telemetry in
  `--dry-run`; cloud publish needs `TB_TOKEN`.
- Direct ESP32 MQTT mode is implemented and verified against ThingsBoard Cloud
  (`tb_client: MQTT connected`) with a 2.4 GHz AP.
- TFLite model is integrated in `common/infer.cpp` using
  `common/model_wifall.tflite`; if model load fails, the motion-threshold
  fallback still runs.
- A viable public ESP32-S3 dataset is available at
  `D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets`
  (5 activities, 22 subjects). The adapted notebook is
  `ai/notebooks/train_esp32s3_5class.ipynb`.

## Models and data

### Dataset-based 5-class pipeline (current direction)

- Classes: `Jump`, `fall`, `sit`, `stand`, `walk`.
- Input: 100 packets x 52 subcarriers, per-window/per-subcarrier min-max,
  50 Hz, int8 TFLite.
- `empty` is **not** a model class; the firmware motion threshold handles it.
- Notebook: `ai/notebooks/train_esp32s3_5class.ipynb`.
- Firmware capture now uses this contract: `CSI_MAX_LEN=128`,
  `CSI_MODEL_SUBCARRIERS=52`, `CSI_WINDOW_PACKETS=100`, `SEND_FREQUENCY=50`.
- TFLM runtime is integrated; `model_wifall.tflite` is embedded by
  `firmware/common/CMakeLists.txt`.

### Legacy 6-class contract

- Classes: `empty, walk, sit, stand, lie, fall`.
- Input: 250 packets x 192 subcarriers, per-window z-score, int8 TFLite.
- Notebook: `ai/notebooks/train_esp32s3_6class.ipynb` (deprecated).
- Old local dataset `D:\dacn2\work\data` is not used for training.

### Acceptance gate

- Fall recall >= 0.90, precision >= 0.85, <= 1 false alarm/hour,
  macro F1 >= 0.85, int8 drop <= 2%.
- Raw CSI and datasets are never uploaded to ThingsBoard (quota: 5 keys/15 s).

## Notes

- Never commit `.env`, `sdkconfig`, tokens, datasets, or training outputs.
  The deployment model `firmware/common/model_wifall.tflite` is embedded by the build.
- Fall trials are simulated only on a soft mat with an assistant present.
- ThingsBoard free tier: 5 devices, 1M data points/month, 30-day retention.
