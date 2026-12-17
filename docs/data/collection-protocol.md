# CSI data collection protocol

## Purpose

Training uses the public 5-class dataset:

```
D:\dacn2\dataset\AlbanyArmenta0711 Embedded_WiFi_Sensing main Datasets
```

Use `tools/csi_labeler` only for supplementary capture:

- calibrate the `empty` motion threshold;
- validate the trained model in the actual room;
- record a short demo/fall trial;
- collect extra data only if the model fails on a specific condition.

Do not use `D:\dacn2\work\data` or `D:\dacn2\train` for training.

## Safety

- Simulate falls **only** on a soft mat, with an assistant present.
- No fall trial on stairs, wet floors, or near furniture edges.
- Stop immediately if the subject feels pain or dizziness.

## Hardware setup

| Item | Value |
| --- | --- |
| TX board | `COM7`, sender firmware, channel 11 |
| RX board | `COM11`, node firmware, channel 11 |
| Link distance | 1-3 m, both boards fixed at ~1 m height |
| Orientation | boards facing each other, line of sight for baseline trials |
| Capture | `tools/csi_labeler`, 921600 baud |
| Expected rate | ~50 packets/s (`pps`), `csi_len = 128` |
| CSI window | 400 frames x 52 subcarriers (8 s at 50 Hz) |
| RSSI target | -30 to -60 dBm (move boards apart if closer than -25) |

Keep the boards and furniture in the same position for a whole session. Record
the layout in the trial `notes` when it changes.

## Classes

Model classes (5):

| Code | Product state | Definition |
| --- | --- | --- |
| `FA` | `fall` | controlled fall onto the mat |
| `GU` | `get_up` | transition from lying/sitting to standing |
| `LD` | `lie` | lying calmly, no fall transition |
| `SD` | `sit` | sitting down / sitting with small movements |
| `WA` | `walk` | walking across or inside the link |

Supplementary label:

| Label | Definition | Use |
| --- | --- | --- |
| `empty` | no person in the link, room quiet | calibrate motion threshold |

`empty` is **not** a model output. `GU` is a transition, not steady standing.
If the project later needs a 6-class model, collect `empty` and `stand` and train
a separate model; do not map `GU` to `stand`.

## Trial plan

For supplementary capture, minimum:

- 1-2 subjects for `empty` calibration, 30-60 s each.
- 1 held-out subject for a sanity check of the trained model.
- 5 fall trials on the mat, with an assistant.
- 5 trials each for `walk`, `sit`, `get_up`, `lie`.
- Keep the same room/layout for a whole session.

For the primary public dataset, no collection is needed; it already has 22
subjects and 1,647 files.

## Procedure

1. Power both boards; verify `pps` around 50, `csi_len = 128`, low `motion` in
   `empty`.
2. Start `tools\csi_labeler\run.ps1`, connect `COM11`.
3. Fill subject/room/device, select label, press `Space`.
4. Perform the activity for 30-60 s (fall: one transition, then stop).
5. Press `Space` to stop; the trial is written and `rep` increments.
6. Check `packets` and `avg_pps` in the log; discard trials with `packets < 500`
   or long gaps.
7. Repeat for all required labels before moving the boards.

Per session, cycle: `empty -> walk -> sit -> get_up -> lie -> fall`.

## Quality gates per trial

- `packets >= 500` (30 s at ~50 pps gives ~1,500).
- `csi_lens = [128]`, `fmt = esp32s3`.
- `avg_pps` between 40 and 60.
- `rssi_mean` between -65 and -25 dBm.
- `empty` trials: `motion` mostly below the chosen threshold.
- No missing `csi_json`, no `None`/empty rows.

## Output layout

```text
ai/data/
  index.csv
  raw/<subject>/<room>/<label>/<trial_id>.csv
  raw/<subject>/<room>/<label>/<trial_id>.json
```

Split supplementary data **by trial**, never by window: all windows of a trial
go to one split. The public dataset already provides subject-level groups.

## Training handoff

1. Upload the public dataset folder as a Kaggle Dataset, or let the notebook use
   `LOCAL_DATA_ROOT` when running locally.
2. Run `ai/notebooks/train_esp32s3_5class.ipynb`.
3. Return `esp32s3_export.zip` with:
   - `model_data.h`
   - `csi_config.h`
   - `deployment_config.json`
   - metrics, classification report, confusion matrix, curves.
4. Check `deployable` before integrating the model.

Do not commit `ai/data` or model binaries; both are gitignored.
