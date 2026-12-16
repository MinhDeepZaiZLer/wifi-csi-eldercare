# Telemetry schema

## MQTT connection

| Field | Value |
| --- | --- |
| Broker | `mqtt.eu.thingsboard.cloud` (Cloud EU; Web UI: `eu.thingsboard.cloud`) |
| Port | `1883` (plain) / `8883` (TLS) |
| Client id | `tb-bridge-<subject>` (bridge) or ESP32 MAC (firmware) |
| Username | device access token |
| Password | empty |
| Telemetry topic | `v1/devices/me/telemetry` |
| Attributes topic | `v1/devices/me/attributes` |
| QoS | 1 |

## Periodic telemetry

One message every `TB_PUBLISH_INTERVAL_S` (default 15 s), six keys:

| Key | Type | Unit | Meaning |
| --- | --- | --- | --- |
| `rssi` | float | dBm | RSSI of the last received CSI packet |
| `pps` | float | packets/s | CSI packets received during the last inference period |
| `motion` | float | 0..1 | Mean absolute amplitude change over the 100×52 window, divided by 255 |
| `presence` | int | 0/1 | `0` when `motion <= 0.02` (state `empty`); `1` when the model classifies an activity |
| `state` | string | - | See state values below |
| `csi_len` | int | bytes | CSI payload length, `128` for HT20 on ESP32-S3 |

Example:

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

## State values

| Value | Origin |
| --- | --- |
| `warmup` | window not full yet (first ~2 s) |
| `empty` | `motion <= 0.02`, no activity detected |
| `Jump`, `fall`, `sit`, `stand`, `walk` | model classes, in output order |
| `motion` | rule-based fallback when no model is loaded |

The current `model_wifall_config.h` exports the five class names exactly as
shown above (note the capital `J` in `Jump`). `empty` is not a model class; it
comes from the motion threshold and suppresses the model result. The app should
treat `state` as a case-sensitive string.

## Fall event

Published only on the rising edge of `fall` (one message per event, retained by
the firmware client):

```json
{
  "event": "fall",
  "score": 0.93,
  "state": "fall",
  "motion": 0.41
}
```

`score` is the model probability for the `fall` class, `0.0` in fallback mode.
`event` is absent from periodic telemetry.

## Device attributes

Published on every (re)connect:

```json
{
  "fw": "0.1.0",
  "room": "room-01",
  "subject": "subject-01"
}
```

The bridge uses `fw = tb_bridge-0.1.0`.

## Serial-only fields

`INFER` lines also carry `fall`, `model_ok`, `total`, `dropped`. The bridge
drops them on purpose: they are diagnostics for the UART log and would waste
quota if uploaded.

## Cadence and retention

- ThingsBoard assigns server-side timestamps; no device clock needed.
- Free tier: 1M data points/month, 30-day retention, 5 devices.
- At 6 keys / 15 s: 28,800 messages/month, ~1.04M points/month (just over the
  1M free-tier allowance). Use 20 s for a safety margin.
- `TB_PUBLISH_INTERVAL_S` has a Kconfig minimum of 5 s (~3.1M points/month,
  over quota). Do not go below 15 s for continuous use.
