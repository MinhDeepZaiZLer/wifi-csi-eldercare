"""Simulate the app sending a medication reminder to an ESP through ThingsBoard.

Publishes an MQTT RPC request to the reminder ESP device:

    v1/devices/me/rpc/request/<request_id>
    {"method":"led_blink","params":{"times":6,"interval_ms":250}}

The ESP is expected to subscribe to `v1/devices/me/rpc/request/+`, blink its
reminder LED, and publish a response to
`v1/devices/me/rpc/response/<request_id>`.

Requires `paho-mqtt`.
"""

import argparse
import json
import os
import sys
import time
import uuid

import paho.mqtt.client as mqtt

REQUEST_TOPIC = "v1/devices/me/rpc/request/{}"
RESPONSE_TOPIC = "v1/devices/me/rpc/response/{}"


def send(host, port, tls, token, request_id, method, params, wait=5.0):
    received = {}
    lock = __import__("threading").Lock()

    def on_connect(client, userdata, flags, reason_code, properties):
        if reason_code == 0:
            print(f"connected to {host}:{port}")
            client.subscribe(RESPONSE_TOPIC.format("#"), qos=1)
        else:
            print(f"connect failed rc={reason_code}")

    def on_message(client, userdata, msg):
        with lock:
            received[msg.topic] = msg.payload.decode("utf-8", "replace")
        print(f"response {msg.topic}: {msg.payload.decode('utf-8', 'replace')}")

    def on_publish(client, userdata, mid, reason_code, properties):
        print(f"published mid={mid}")

    client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id=f"tb-app-{uuid.uuid4().hex[:8]}")
    client.username_pw_set(token)
    if tls:
        client.tls_set()
    client.on_connect = on_connect
    client.on_message = on_message
    client.on_publish = on_publish

    client.connect(host, port, keepalive=60)
    client.loop_start()

    deadline = time.monotonic() + 10.0
    while not client.is_connected() and time.monotonic() < deadline:
        time.sleep(0.02)

    payload = json.dumps({"method": method, "params": params}, ensure_ascii=False)
    topic = REQUEST_TOPIC.format(request_id)
    info = client.publish(topic, payload, qos=1)
    print(f"TX {topic} {payload}")
    if info.rc != mqtt.MQTT_ERR_SUCCESS:
        print(f"publish failed rc={info.rc}")
        client.loop_stop()
        client.disconnect()
        return 1

    deadline = time.monotonic() + wait
    while time.monotonic() < deadline and not received:
        time.sleep(0.05)

    client.loop_stop()
    client.disconnect()

    if received:
        print("got response")
        return 0
    print("no response received within timeout")
    return 2


def build_parser():
    parser = argparse.ArgumentParser(description="Send a medication reminder RPC to an ESP via ThingsBoard")
    parser.add_argument("--host", default=os.getenv("TB_HOST", "mqtt.eu.thingsboard.cloud"))
    parser.add_argument("--port", type=int, default=int(os.getenv("TB_MQTT_PORT", "8883")))
    parser.add_argument("--token", default=os.getenv("TB_TOKEN", ""), required=True)
    parser.add_argument("--tls", dest="tls", action="store_true", default=os.getenv("TB_TLS", "1") == "1")
    parser.add_argument("--no-tls", dest="tls", action="store_false")
    parser.add_argument("--method", default="led_blink")
    parser.add_argument("--times", type=int, default=6)
    parser.add_argument("--interval-ms", type=int, default=250, dest="interval_ms")
    parser.add_argument("--request-id", default=str(uuid.uuid4().hex[:8]))
    parser.add_argument("--wait", type=float, default=5.0)
    return parser


def main():
    args = build_parser().parse_args()
    if not args.token:
        print("error: TB_TOKEN is required", file=sys.stderr)
        return 2
    return send(args.host, args.port, args.tls, args.token, args.request_id,
                args.method, {"times": args.times, "interval_ms": args.interval_ms},
                args.wait)


if __name__ == "__main__":
    sys.exit(main())
