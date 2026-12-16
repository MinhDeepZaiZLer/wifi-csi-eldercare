# tb_reminder

PC tool that simulates the app sending a medication reminder to a reminder ESP
through ThingsBoard Cloud MQTT RPC.

## Run

```powershell
cd tools\tb_reminder
python -m pip install -r requirements.txt
python tb_reminder_sender.py --token <device_access_token> --method led_blink --times 6 --interval-ms 250
```

Defaults come from `TB_HOST`, `TB_MQTT_PORT`, `TB_TLS`, `TB_TOKEN`.

## ESP side

The reminder ESP subscribes to `v1/devices/me/rpc/request/+`, blinks its LED
according to `times`/`interval_ms`, and replies on
`v1/devices/me/rpc/response/<request_id>`.

Example RPC payload:

```json
{
  "method": "led_blink",
  "params": {
    "times": 6,
    "interval_ms": 250
  }
}
```
