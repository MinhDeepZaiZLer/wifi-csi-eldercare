# Board inventory

| Role | Port | Base MAC | USB serial | Firmware |
| --- | --- | --- | --- | --- |
| Medication reminder + TX sender | `COM7` | `84:fc:e6:6a:26:98` | `5CE5225877` | `esp32-csi-reminder` (integrated 50 Hz ESP-NOW sender) |
| RX node | `COM11` | `30:30:f9:16:ff:30` | `5CE4106896` | `esp32-csi-node` |

> **Current bench assignment (2026-12-16):** `COM7` runs the medication
> reminder and CSI sender in one firmware. Keep its original STA MAC and local
> ThingsBoard configuration. `COM11` remains the CSI RX node.

Both boards:

- ESP32-S3 (QFN56, revision v0.2), 16 MB flash, 8 MB embedded PSRAM.
- USB-serial: CH343 (`VID:PID = 1A86:55D3`), so they enumerate as
  `USB-Enhanced-SERIAL CH343`.
- 2.4 GHz WiFi only; 5 GHz APs cannot be used.
- Powered and flashed over the same USB cable.

The standalone `esp32-csi-sender` overrides its MAC to
`1a:00:00:00:00:00`. The combined COM7 firmware does not override its MAC; set
the receiver's `CSI_SENDER_MAC` to COM7's base MAC shown above. The setting is
local in the ignored receiver `sdkconfig`.

## If the COM numbers change

```powershell
. C:\esp\v5.5.6\esp-idf\export.ps1
esptool.py -p COMx read_mac
```

Match the MAC to the table, then use that port in `idf.py -p PORT flash` and in
`tools/tb_bridge/.env` (`SERIAL_PORT`) or `csi_labeler --port`.

Serial numbers are stable across replugs; the port number is not.

## Radio setup

- Both boards on channel 11 (`ElderCare CSI ... -> WiFi channel`).
- Sender broadcasts ESP-NOW frames; receiver must see only the sender MAC.
- Distance 1–3 m, both boards fixed at about 1 m height, facing each other.
- Move the boards only between sessions; keep the layout fixed during a session.

## Builds

| Firmware | Binary | Free space |
| --- | --- | --- |
| Sender | 719,776 B | 53% of 1.5 MB app slot |
| Node | 12,554,688 B | 4% of 12.5 MB factory app partition |
| Reminder + CSI sender (COM7) | 1,011,408 B | 4% of 1 MB app slot |

The reminder and node builds compile with IDF 5.5.6. On-device smoke test:
COM11 loaded the 11.36 MB model, received about 48 packets/s from COM7 with no
drops, and reported `state=empty`, `model_ok=1` in a quiet room. A TFLM
invocation took about 7.36 s; no fall trial or accuracy evaluation has been
performed. This latency must be improved before treating the detector as
real-time. The current capture contract is `csi_len = 128` and a 100x52 window.

The previous HT40 firmware was verified at `csi_len = 384`, about 73 packets/s,
and `INFER` every 1 s; that result is superseded and must not be used as
evidence for the current build. UART console is a custom UART0 at 921600.
