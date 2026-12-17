import argparse
import json
import os
import queue
import sys
import threading
import time
import tkinter as tk
from tkinter import messagebox, ttk

try:
    import paho.mqtt.client as mqtt
except ImportError:
    mqtt = None

TELEMETRY_TOPIC = "v1/devices/me/telemetry"

ACTIONS = {
    "walk": {"state": "walk", "motion": 0.052, "presence": 1, "rssi": -45.0, "pps": 50.0},
    "sit": {"state": "sit", "motion": 0.031, "presence": 1, "rssi": -48.0, "pps": 49.0},
    "stand": {"state": "stand", "motion": 0.024, "presence": 1, "rssi": -47.0, "pps": 50.0},
    "jump": {"state": "Jump", "motion": 0.180, "presence": 1, "rssi": -44.0, "pps": 51.0},
    "fall": {"state": "fall", "motion": 0.420, "presence": 1, "rssi": -43.0, "pps": 52.0},
    "empty": {"state": "empty", "motion": 0.003, "presence": 0, "rssi": -55.0, "pps": 48.0},
}

SCENARIOS = {
    "daily": ["walk", "sit", "stand", "walk", "empty"],
    "activity": ["walk", "sit", "stand", "walk", "jump"],
    "fall": ["walk", "stand", "jump", "fall", "empty", "walk"],
    "fall_recovery": ["walk", "fall", "empty", "walk"],
    "mixed": ["walk", "sit", "stand", "jump", "fall", "walk", "empty"],
    "empty": ["empty"],
}


def build_payload(action):
    item = ACTIONS[action]
    return {
        "rssi": item["rssi"],
        "pps": item["pps"],
        "motion": item["motion"],
        "presence": item["presence"],
        "state": item["state"],
        "csi_len": 128,
    }


def build_fall_event(action):
    item = ACTIONS[action]
    return {
        "event": "fall",
        "score": 0.93,
        "state": item["state"],
        "motion": item["motion"],
    }


class Publisher:
    def __init__(self, host, port, tls, token, dry_run=False, log=print):
        self.host = host
        self.port = port
        self.tls = tls
        self.token = token
        self.dry_run = dry_run
        self.log = log
        self.client = None
        self.connected = False
        self.connect_error = None
        self._closing = False

    def _on_connect(self, client, userdata, flags, reason_code, properties):
        if reason_code == 0:
            self.connected = True
            self.connect_error = None
            self.log(f"MQTT connected to {self.host}:{self.port}")
        else:
            self.connected = False
            self.connect_error = f"MQTT connect failed: {reason_code}"
            self.log(self.connect_error)

    def _on_disconnect(self, client, userdata, disconnect_flags, reason_code, properties):
        self.connected = False
        if reason_code != 0:
            suffix = "" if self._closing else "; paho will retry"
            self.log(f"MQTT disconnected: {reason_code}{suffix}")

    def _wait_connected(self, timeout=10.0):
        deadline = time.monotonic() + timeout
        while not self.connected and time.monotonic() < deadline:
            if self.connect_error:
                raise RuntimeError(self.connect_error)
            time.sleep(0.05)
        if not self.connected:
            raise TimeoutError("timed out waiting for MQTT connection")

    def connect(self):
        if self.dry_run:
            self.connected = True
            return
        if mqtt is None:
            raise RuntimeError("paho-mqtt missing; run: pip install -r requirements.txt")
        if not self.token:
            raise RuntimeError("ThingsBoard access token is empty")
        if self.client is not None:
            self._wait_connected()
            return

        self._closing = False
        self.connect_error = None
        client = mqtt.Client(
            mqtt.CallbackAPIVersion.VERSION2,
            client_id=f"tb-fake-{os.getpid()}",
        )
        client.username_pw_set(self.token)
        client.on_connect = self._on_connect
        client.on_disconnect = self._on_disconnect
        client.reconnect_delay_set(min_delay=1, max_delay=15)
        if self.tls:
            client.tls_set()
        client.connect(self.host, self.port, keepalive=60)
        self.client = client
        client.loop_start()
        self._wait_connected()

    def _publish(self, payload):
        body = json.dumps(payload, ensure_ascii=False)
        if self.dry_run:
            self.log(f"DRY {body}")
            return
        if self.client is None or not self.connected:
            raise RuntimeError("MQTT is not connected")
        info = self.client.publish(TELEMETRY_TOPIC, body, qos=1)
        if info.rc != mqtt.MQTT_ERR_SUCCESS:
            raise RuntimeError(f"publish failed: {info.rc}")
        self.log(f"TX {body}")

    def publish_state(self, action, auto_connect=True):
        if not self.connected:
            if not auto_connect:
                raise RuntimeError("MQTT is not connected")
            self.connect()
        payload = build_payload(action)
        self._publish(payload)
        return payload

    def publish_action(self, action):
        payload = self.publish_state(action)
        if action == "fall":
            self._publish(build_fall_event(action))
        return payload

    def close(self):
        self._closing = True
        if self.client is not None:
            self.client.disconnect()
            self.client.loop_stop()
            self.client = None
        self.connected = False


def run_scenario(publisher, scenario, interval, cycles, stop_event=None):
    steps = SCENARIOS[scenario]
    cycle = 0
    while cycles <= 0 or cycle < cycles:
        for action in steps:
            if stop_event is not None and stop_event.is_set():
                return
            publisher.publish_action(action)
            if stop_event is not None:
                if stop_event.wait(interval):
                    return
            else:
                time.sleep(interval)
        cycle += 1


class App(tk.Tk):
    def __init__(self, args):
        super().__init__()
        self.title("ThingsBoard CSI / Telemetry Simulator")
        self.geometry("820x650")
        self.minsize(680, 520)
        self.args = args
        self.publisher = None
        self.stop_event = None
        self.live_thread = None
        self.current_action = "walk"
        self.action_lock = threading.Lock()
        self.ui_queue = queue.Queue()
        self._closing = False
        self._build()
        self.after(50, self._poll_ui_queue)

    def _build(self):
        top = ttk.Frame(self, padding=8)
        top.pack(fill="x")

        ttk.Label(top, text="Host").grid(row=0, column=0, sticky="w")
        self.host_var = tk.StringVar(value=self.args.host)
        ttk.Entry(top, textvariable=self.host_var, width=28).grid(row=0, column=1, padx=4)

        ttk.Label(top, text="Port").grid(row=0, column=2, sticky="w")
        self.port_var = tk.StringVar(value=str(self.args.port))
        ttk.Entry(top, textvariable=self.port_var, width=7).grid(row=0, column=3, padx=4)

        self.tls_var = tk.BooleanVar(value=self.args.tls)
        ttk.Checkbutton(top, text="TLS", variable=self.tls_var).grid(row=0, column=4, padx=4)

        ttk.Label(top, text="Token").grid(row=1, column=0, sticky="w", pady=(6, 0))
        self.token_var = tk.StringVar(value=self.args.token)
        ttk.Entry(top, textvariable=self.token_var, show="*", width=48).grid(
            row=1, column=1, columnspan=3, padx=4, pady=(6, 0), sticky="we"
        )

        self.connect_btn = ttk.Button(top, text="Connect", command=self.connect)
        self.connect_btn.grid(row=1, column=4, padx=4, pady=(6, 0))
        self.disconnect_btn = ttk.Button(top, text="Disconnect", command=self.disconnect)
        self.disconnect_btn.grid(row=1, column=5, padx=4, pady=(6, 0))

        actions = ttk.LabelFrame(self, text="Fake user action", padding=8)
        actions.pack(fill="x", padx=8, pady=8)
        for i, action in enumerate(ACTIONS):
            ttk.Button(
                actions,
                text=action.title(),
                width=14,
                command=lambda a=action: self.set_action(a),
            ).grid(row=i // 3, column=i % 3, padx=4, pady=4, sticky="we")
        for col in range(3):
            actions.columnconfigure(col, weight=1)

        live = ttk.LabelFrame(self, text="Live simulator", padding=8)
        live.pack(fill="x", padx=8, pady=(0, 8))

        ttk.Label(live, text="Publish interval (s)").grid(row=0, column=0, sticky="w")
        self.interval_var = tk.StringVar(value=str(self.args.interval))
        ttk.Entry(live, textvariable=self.interval_var, width=6).grid(
            row=0, column=1, padx=(4, 12)
        )

        self.live_btn = ttk.Button(live, text="Start", command=self.toggle_live)
        self.live_btn.grid(row=0, column=2, padx=(0, 12))

        self.current_label = ttk.Label(
            live, text="Current: WALK", font=("Segoe UI", 10, "bold")
        )
        self.current_label.grid(row=0, column=3, sticky="w")
        live.columnconfigure(3, weight=1)

        self.log_text = tk.Text(self, height=16, wrap="word", state="disabled")
        scroll = ttk.Scrollbar(self, command=self.log_text.yview)
        self.log_text.configure(yscrollcommand=scroll.set)
        self.log_text.pack(side="left", fill="both", expand=True, padx=(8, 0), pady=(0, 8))
        scroll.pack(side="right", fill="y", padx=(0, 8), pady=(0, 8))

    def log(self, message):
        stamp = time.strftime("%H:%M:%S")
        self.log_text.configure(state="normal")
        self.log_text.insert("end", f"[{stamp}] {message}\n")
        self.log_text.see("end")
        self.log_text.configure(state="disabled")

    def _post_ui(self, fn, *args):
        self.ui_queue.put((fn, args))

    def _poll_ui_queue(self):
        while True:
            try:
                fn, args = self.ui_queue.get_nowait()
            except queue.Empty:
                break
            fn(*args)
        if not self._closing:
            self.after(50, self._poll_ui_queue)

    def _log_threadsafe(self, message):
        self._post_ui(self.log, message)

    def _ensure_publisher(self):
        if self.publisher is not None:
            return self.publisher
        try:
            port = int(self.port_var.get())
        except ValueError:
            messagebox.showerror("Invalid port", "Port must be a number")
            return None
        publisher = Publisher(
            host=self.host_var.get().strip(),
            port=port,
            tls=self.tls_var.get(),
            token=self.token_var.get().strip(),
            log=self._log_threadsafe,
        )
        try:
            publisher.connect()
        except Exception as exc:
            publisher.close()
            messagebox.showerror("Connect failed", str(exc))
            return None
        self.publisher = publisher
        return publisher

    def connect(self):
        publisher = self._ensure_publisher()
        if publisher is not None and (
            self.live_thread is None or not self.live_thread.is_alive()
        ):
            self.toggle_live()

    def disconnect(self):
        if self.stop_event is not None:
            self.stop_event.set()
        if self.live_thread is not None and self.live_thread.is_alive():
            self.live_thread.join(timeout=2.0)
        if self.publisher is not None:
            self.publisher.close()
            self.publisher = None
            self.log("disconnected")

    def _current_action(self):
        with self.action_lock:
            return self.current_action

    def set_action(self, action):
        if action not in ACTIONS:
            return
        with self.action_lock:
            self.current_action = action
        self.current_label.config(text=f"Current: {action.upper()}")

        publisher = self._ensure_publisher()
        if publisher is None:
            return
        try:
            publisher.publish_action(action)
        except Exception as exc:
            messagebox.showerror("Publish failed", str(exc))

    def toggle_live(self):
        if self.live_thread is not None and self.live_thread.is_alive():
            if self.stop_event is not None:
                self.stop_event.set()
            self.live_btn.config(text="Stopping...")
            return

        publisher = self._ensure_publisher()
        if publisher is None:
            return
        try:
            interval = float(self.interval_var.get())
        except ValueError:
            messagebox.showerror("Invalid interval", "Publish interval must be a number")
            return
        if interval <= 0:
            messagebox.showerror("Invalid interval", "Publish interval must be > 0")
            return

        self.stop_event = threading.Event()
        self.live_btn.config(text="Stop")
        self._log_threadsafe(
            f"live start: interval={interval}s action={self._current_action()}"
        )
        self.live_thread = threading.Thread(
            target=self._live_worker,
            args=(publisher, interval, self.stop_event),
            daemon=True,
        )
        self.live_thread.start()

    def _live_worker(self, publisher, interval, stop_event):
        errors = 0
        try:
            while not stop_event.is_set():
                try:
                    publisher.publish_state(self._current_action(), auto_connect=False)
                    errors = 0
                except Exception as exc:
                    errors += 1
                    self._post_ui(self.log, f"publish error ({errors}): {exc}")
                    if errors >= 10:
                        self._post_ui(
                            messagebox.showerror, "Live publish failed", str(exc)
                        )
                        break
                if stop_event.wait(interval):
                    break
        finally:
            self._post_ui(self._live_finished)

    def _live_finished(self):
        self.live_btn.config(text="Start")
        self.log("live stopped")

    def destroy(self):
        self._closing = True
        if self.stop_event is not None:
            self.stop_event.set()
        if self.live_thread is not None:
            self.live_thread.join(timeout=2.0)
        self.disconnect()
        super().destroy()


def build_parser():
    parser = argparse.ArgumentParser(description="Publish fake ESP32 action data to ThingsBoard")
    parser.add_argument("--host", default=os.getenv("TB_HOST", "mqtt.eu.thingsboard.cloud"))
    parser.add_argument("--port", type=int, default=int(os.getenv("TB_MQTT_PORT", "8883")))
    parser.add_argument("--token", default=os.getenv("TB_TOKEN", ""))
    parser.add_argument("--tls", dest="tls", action="store_true", default=os.getenv("TB_TLS", "1") == "1")
    parser.add_argument("--no-tls", dest="tls", action="store_false")
    parser.add_argument("--dry-run", action="store_true")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--publish", choices=sorted(ACTIONS), help="publish one action and exit")
    mode.add_argument("--scenario", choices=sorted(SCENARIOS), help="run a continuous scenario")
    parser.add_argument("--interval", type=float, default=2.0, help="seconds between scenario steps")
    parser.add_argument("--cycles", type=int, default=0, help="scenario cycles; 0 = run forever")
    return parser


def main():
    args = build_parser().parse_args()
    if args.interval <= 0:
        print("error: --interval must be > 0", file=sys.stderr)
        return 2
    if args.publish or args.scenario:
        publisher = Publisher(args.host, args.port, args.tls, args.token, args.dry_run)
        try:
            publisher.connect()
            if args.publish:
                publisher.publish_action(args.publish)
            else:
                run_scenario(publisher, args.scenario, args.interval, args.cycles)
        except KeyboardInterrupt:
            print("stopped", file=sys.stderr)
        except Exception as exc:
            print(f"error: {exc}", file=sys.stderr)
            return 1
        finally:
            publisher.close()
        return 0

    App(args).mainloop()
    return 0


if __name__ == "__main__":
    sys.exit(main())
