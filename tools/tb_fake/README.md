# tb_fake

GUI tool that publishes fake ESP32 action telemetry to ThingsBoard. It uses
the device access token as the MQTT username, so the payload appears on the same
device as the real node.

## Run

```powershell
cd tools\tb_fake
python -m pip install -r requirements.txt
python tb_fake_publisher.py
```

Enter the ThingsBoard MQTT host, port, TLS setting and access token. Press
**Connect** to connect and start live publishing; press **Start** / **Stop** to
control the live loop without disconnecting.

Environment defaults: `TB_HOST`, `TB_MQTT_PORT`, `TB_TLS` (`1`/`0`), `TB_TOKEN`.

## Actions

| Button | `state` | Notes |
| --- | --- | --- |
| Walk | `walk` | normal activity |
| Sit | `sit` | seated |
| Stand | `stand` | standing |
| Jump | `Jump` | matches the model class name |
| Fall | `fall` | also sends `event=fall`, `score=0.93` |
| Empty | `empty` | `presence=0`, low motion |

Each periodic payload has the firmware contract:
`rssi, pps, motion, presence, state, csi_len` (with `csi_len=128`).

## Live mode

The live loop starts on **Connect** (or with **Start**). It publishes the
currently selected action every interval; the default action is `walk`.
Pressing an action button switches the current action immediately and publishes
it once. For `Fall`, that immediate publish also sends the `event=fall`
payload; the live loop only repeats the telemetry payload.

This tool is a simulator for UI/integration demos. It does not read CSI from a
real board.

The MQTT client keeps paho's reconnect loop enabled and the live loop retries
publishing after a disconnect. If ThingsBoard keeps closing the session, check
whether the real ESP32 is connected with the same device access token at the
same time; use a separate simulator device/token or disconnect the real node.

## Continuous scenarios

| Scenario | Sequence |
| --- | --- |
| `daily` | walk -> sit -> stand -> walk -> empty |
| `activity` | walk -> sit -> stand -> walk -> Jump |
| `fall` | walk -> stand -> Jump -> fall (+ fall event) -> empty -> walk |
| `fall_recovery` | walk -> fall (+ fall event) -> empty -> walk |
| `mixed` | walk -> sit -> stand -> Jump -> fall -> walk -> empty |
| `empty` | empty |

Scenarios are available from the command line.

## Headless / dry run

```powershell
python tb_fake_publisher.py --dry-run --publish walk
python tb_fake_publisher.py --dry-run --scenario fall --interval 2 --cycles 1
python tb_fake_publisher.py --dry-run --scenario daily --interval 3 --cycles 2
```

Without `--dry-run`, `--publish` connects to ThingsBoard, sends one action, and
exits. `--scenario` streams the scenario until `--cycles` is reached (default
`0` = run until Ctrl+C). The token is never written to disk or printed.
