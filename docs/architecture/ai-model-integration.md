# AI model integration

## Pipeline

```
D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets
        |  Activity/{FA,GU,LD,SD,WA}/<subject>/*.txt
        v
ai/notebooks/train_esp32s3_5class.ipynb  (Kaggle, TensorFlow)
        |
        v
model_int8.tflite + model_data.h + csi_config.h
+ deployment_config.json + class_names.json
        |
        v
firmware/common/infer.cpp  (TFLite Micro)
```

The primary training source is the public dataset path above. `D:\dacn2\work\data`
and `D:\dacn2\train` are not used for training. The user runs the notebook on
Kaggle and returns `esp32s3_export.zip`; the agent does not train the model.

## Current status

- `firmware/common/model_wifall.tflite` is embedded and loads on COM11 with a
  4096 KB PSRAM arena. The runtime validates input/output shapes and tensor
  types before inference.
- COM7 runs the medication reminder and 50 Hz ESP-NOW sender together. COM11
  received about 48 packets/s (`csi_len=128`, `dropped=0`) and reported
  `model_ok=1`, `state=empty` in a quiet-room smoke test.
- `infer.cpp` raises a fall only when `fall` is the top class and its score is
  at least `0.80`; a lower-confidence fall prediction is reported as `motion`.
- The node's local experimental motion gate is `0.0035` (Kconfig value `35`);
  the source default remains `0.0200`. The measured empty-room baseline
  (`~0.00345`) overlaps the activity windows, so this setting can produce false
  activity labels and is for observation only.
- After flashing that local setting, COM11 emitted `motion=0.0039`,
  `state=walk`, and `model_ok=1`; class scores remained close together
  (`0.172`–`0.219`) and `fall_score=0.1719`. This confirms the `empty` gate was
  suppressing the state, but it does not validate activity recognition or fall
  detection.
- On-device `infer_ms` was about 7.36 s. The local bench inference period is
  10 s; no fall trial, precision/recall, or end-to-end fall-alert validation
  has been completed. Do not treat this as a real-time or safety-certified
  detector.

## Deployed WiFall model contract

| Item | Value |
| --- | --- |
| Input | `[1, 100, 52, 1]` int8 (100 frames, about 2 s at 50 Hz) |
| Input quantization | scale `0.1702611297`, zero point `-128` |
| Output | `[1, 5]` int8, dequantized in firmware |
| Classes | `Jump`, `fall`, `sit`, `stand`, `walk` |
| Model file | 11,358,144 bytes |
| TFLM arena | 4096 KB in PSRAM |
| Fall gate | top class is `fall` and score `>= 0.80` |

Firmware converts the 100x52 CSI amplitude window using the quantization
values above. Replay parity between this preprocessing and the model's training
pipeline has not yet been verified.

## Alternative dataset-based 5-class contract

This is the separate `FA/GU/LD/SD/WA` training path, not the current deployed
WiFall model contract above.

Source: `D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets`.

Dataset facts:

- 1.647 file `.txt`, 22 subject, 5 activity: `FA`, `GU`, `LD`, `SD`, `WA`.
- Mỗi file 129 cột: 1 timestamp + 128 CSI value = 64 cặp `(imag, real)`.
- 4 giá trị đầu sau timestamp là CSI của subcarrier 0 và 1, không phải metadata.
- Tần số ~50 Hz; mỗi file ~17-20 giây.
- Null subcarrier bị loại: `[0, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37]`.
- Còn lại 52 subcarrier.

| Item | Value |
| --- | --- |
| Input | `400 x 52` int8 (8 s at 50 Hz) |
| Raw frame | 128 int8 = 64 `(imag, real)` pairs; drop timestamp |
| Null subcarriers | `[0, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37]` |
| Normalization | per-window/per-subcarrier min-max to `[0, 1]` |
| Labels | `FA`, `GU`, `LD`, `SD`, `WA` |
| Output | 5-class softmax, float32 |
| Empty state | firmware rule: `motion` below threshold -> `empty` |
| Model size | ~75k parameters, ~75-80 KB int8 |
| TFLM arena | start at 96-128 KB |

Label mapping:

| Code | Product state |
| --- | --- |
| `FA` | `fall` |
| `GU` | `get_up` |
| `LD` | `lie` |
| `SD` | `sit` |
| `WA` | `walk` |

`GU` means get up (transition), not steady standing. `empty` is not a model
class; do not add a sixth output to this model. If a 6-class report is required,
collect `empty`/`stand` data and train a separate model instead of mapping `GU`
to `stand`.

## Export artifacts

`ai/notebooks/train_esp32s3_5class.ipynb` writes:

- `model_int8.tflite`: full INT8 model, int8 input, float32 output.
- `model_data.h`: C array `model_data[]` with 16-byte alignment and
  `model_data_len`.
- `csi_config.h`: model contract:
  - `MODEL_INPUT_WINDOW`
  - `MODEL_INPUT_STRIDE`
  - `MODEL_INPUT_SUBCARRIERS`
  - `MODEL_OUTPUT_CLASSES`
  - `MODEL_INPUT_FS`
  - `MODEL_INPUT_SCALE`
  - `MODEL_INPUT_ZERO_POINT`
  - `MODEL_INPUT_IS_INT8`
  - `MODEL_NULL_SUBCARRIERS[]`
  - `MODEL_CLASS_NAMES[]`
- `deployment_config.json`: full metadata and test metrics.
- `class_names.json`: class order.
- `README_ESP32S3.md`: deployment notes.
- `esp32s3_export.zip`: all of the above.

The notebook's `deployable` flag is set only when the int8 model passes the
acceptance gate. Do not treat a model with `deployable: false` as production.

## Integration steps

1. Copy the notebook's `model_data.h` over
   `firmware/common/include/model_data.h`.
2. Copy `csi_config.h` into `firmware/common/include/` or merge its values into
   `csi_types.h`. Do not define the same macro in both headers.
3. Add TFLite Micro to the node dependency:
   - `firmware/esp32-csi-node/main/idf_component.yml`: add `esp-tflite-micro`.
   - `firmware/common/CMakeLists.txt`: add `esp-tflite-micro` to `REQUIRES`.
4. Implement `infer_init()` in `firmware/common/infer.cpp`:
   - create the interpreter once;
   - allocate tensor arena (start at 96 KB, increase in 8 KB steps);
   - verify input `1 x 400 x 52` and int8;
   - verify output `1 x 5`.
5. Implement `infer_run()`:
   - require `csi_window_ready()`;
   - copy the window with `csi_window_copy()`;
   - min-max each subcarrier over 400 frames;
   - quantize with `MODEL_INPUT_SCALE` and `MODEL_INPUT_ZERO_POINT`;
   - invoke;
   - dequantize output if needed; current notebook output is float32;
   - map argmax to the five product states;
   - `fall_score` is output index 0 (`FA`);
   - `fall = state == "fall" && fall_score >= 0.80`;
   - if `motion` is below the calibrated empty threshold, override to
     `state="empty"`, `presence=0`, `fall=false`;
   - set `model_ok = true`.
6. Keep the rule-based path when `infer_init()` fails so the node still emits
   `warmup`, `empty`, or `motion`.
7. Rebuild and flash. Check `model_ok:1` in the `INFER` line and verify the
   state mapping.

## Constant alignment

The firmware currently defines capture constants in
`firmware/common/include/csi_types.h`:

```c
#define CSI_MAX_LEN 128
#define CSI_MODEL_SUBCARRIERS 52
#define CSI_WINDOW_PACKETS 400
#define CSI_MODEL_CLASSES 5
```

The exported `csi_config.h` uses `MODEL_*` names to avoid macro collisions. When
both headers are included, map explicitly, for example:

```c
#define CSI_WINDOW_PACKETS MODEL_INPUT_WINDOW
#define CSI_MODEL_SUBCARRIERS MODEL_INPUT_SUBCARRIERS
#define CSI_MODEL_CLASSES MODEL_OUTPUT_CLASSES
```

Do not redefine these macros with different values. If the model shape changes,
retrain and re-export instead of editing one header by hand.

## Accuracy risks to validate

- **Gain compensation mismatch.** The firmware multiplies amplitudes by
  `pkt.gain`; the public dataset uses raw amplitudes. The safest path is to
  disable gain compensation for this model or prove equivalence by replaying a
  held-out dataset file through both preprocessing paths.
- **Raw frame layout.** The dataset row is timestamp + 128 CSI values, with no
  separate 4-value metadata prefix. The first I/Q pair is subcarrier 0 and is
  removed by the null list. Firmware must send exactly 128 CSI bytes in the
  same subcarrier order.
- **Quantization/preprocessing drift.** The notebook uses float amplitudes and
  min-max; firmware stores `uint8` amplitudes. Compare predictions on a replay
  set before trusting on-device accuracy.
- **Inference cadence.** Training uses stride 100 (2 s); the node runs every
  `INFER_PERIOD_MS=2000`. Do not change only one side without retraining.
- **Empty data.** The public dataset has no `empty` class. Calibrate the motion
  threshold with the boards in the actual room, or collect a small `empty` set
  with `tools/csi_labeler`.
- **Fall latency.** The alternative 400-frame contract is 8 s. The currently
  deployed 100-frame model was measured at about 7.36 s per inference on COM11;
  optimize and re-measure before adding debounce or claiming timely alerts.
- **No stand class.** `GU` is a transition. If the product needs steady
  standing, implement a separate rule or collect a `stand` class.

## Acceptance gate

- Fall recall >= 0.90.
- Fall precision >= 0.85.
- False alarms <= 1/hour on `empty`.
- Macro F1 >= 0.85.
- Int8 accuracy drop <= 2% vs Keras float.
- Held-out subject split; report per-subject metrics.
- `deployable: true` in `deployment_config.json`.

## Verification checklist

- [ ] `model_ok:1` in `INFER`.
- [ ] `csi_len=128`, `pps` around 50.
- [ ] `state` values match the five class mapping.
- [ ] Empty room reports `state=empty`, `presence=0`.
- [ ] Fall trial raises one fall event; recovery does not duplicate it.
- [ ] No ring drops over 20 s.
- [ ] Latency and arena fit on ESP32-S3.
- [ ] Replay one dataset file through notebook and firmware; predictions agree.

## Legacy 6-class contract

`ai/notebooks/train_esp32s3_6class.ipynb` is deprecated for the current dataset.
It used `250 x 192`, z-score, and 6 outputs. Do not use it for the 5-class
pipeline unless the project explicitly switches back to a 6-class dataset.
