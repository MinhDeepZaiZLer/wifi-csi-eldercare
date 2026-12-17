#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Live CSI viewer and WiFall prediction on a laptop."""

import argparse
import csv
import json
import threading
import time
from collections import deque
from pathlib import Path

import numpy as np
import serial
from serial.tools import list_ports

import tkinter as tk
from tkinter import ttk

import matplotlib

matplotlib.use("TkAgg")
from matplotlib.backends.backend_tkagg import FigureCanvasTkAgg
from matplotlib.figure import Figure

import torch
import torch.nn as nn

CLASSES = ["Jump", "fall", "sit", "stand", "walk"]
CLASS_COLORS = ["#1e88e5", "#e53935", "#43a047", "#fb8c00", "#8e24aa"]
NULL_SUBCARRIERS = np.array([0, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37])
WINDOW = 100
N_SUB = 52
CSI_LEN = 128
INFER_INTERVAL = 0.5
ESP_UNCERTAIN_THRESHOLD = 0.40
DEFAULT_MODEL_DIR = (
    Path(__file__).resolve().parents[1] / "ai" / "notebook_output" / "results"
)


class BasicBlock(nn.Module):
    expansion = 1

    def __init__(self, inplanes, planes, stride=1, downsample=None):
        super().__init__()
        self.conv1 = nn.Conv2d(
            inplanes, planes, 3, stride=stride, padding=1, bias=False
        )
        self.bn1 = nn.BatchNorm2d(planes)
        self.relu = nn.ReLU(inplace=True)
        self.conv2 = nn.Conv2d(planes, planes, 3, padding=1, bias=False)
        self.bn2 = nn.BatchNorm2d(planes)
        self.downsample = downsample

    def forward(self, x):
        identity = x
        out = self.relu(self.bn1(self.conv1(x)))
        out = self.bn2(self.conv2(out))
        if self.downsample is not None:
            identity = self.downsample(x)
        return self.relu(out + identity)


class ResNet18(nn.Module):
    def __init__(self, output_dims=64):
        super().__init__()
        self.inplanes = 64
        self.conv1 = nn.Conv2d(1, 64, 7, stride=2, padding=3, bias=False)
        self.bn1 = nn.BatchNorm2d(64)
        self.relu = nn.ReLU(inplace=True)
        self.maxpool = nn.MaxPool2d(3, stride=2, padding=1)
        self.layer1 = self._make_layer(64, 2, 1)
        self.layer2 = self._make_layer(128, 2, 2)
        self.layer3 = self._make_layer(256, 2, 2)
        self.layer4 = self._make_layer(512, 2, 2)
        self.avgpool = nn.AdaptiveAvgPool2d((1, 1))
        self.fc = nn.Linear(512, output_dims)

    def _make_layer(self, planes, blocks, stride):
        downsample = None
        if stride != 1 or self.inplanes != planes:
            downsample = nn.Sequential(
                nn.Conv2d(
                    self.inplanes, planes, 1, stride=stride, bias=False
                ),
                nn.BatchNorm2d(planes),
            )
        layers = [BasicBlock(self.inplanes, planes, stride, downsample)]
        self.inplanes = planes
        for _ in range(1, blocks):
            layers.append(BasicBlock(self.inplanes, planes))
        return nn.Sequential(*layers)

    def forward(self, x):
        x = self.maxpool(self.relu(self.bn1(self.conv1(x))))
        x = self.layer1(x)
        x = self.layer2(x)
        x = self.layer3(x)
        x = self.layer4(x)
        x = self.avgpool(x)
        return self.fc(torch.flatten(x, 1))


class Backbone(nn.Module):
    def __init__(self, output_dims=64):
        super().__init__()
        self.model = ResNet18(output_dims)
        self.batch_norm = nn.BatchNorm2d(1)

    def forward(self, x):
        mean = torch.mean(x, dim=-2, keepdim=True)
        std = torch.std(x, dim=-2, keepdim=True)
        y = (x - mean) / (std + 1e-8)
        return self.model(self.batch_norm(y))


class Head(nn.Module):
    def __init__(self, input_dims=64, output_dims=5):
        super().__init__()
        self.model = nn.Sequential(
            nn.Linear(input_dims, 64),
            nn.ReLU(),
            nn.Linear(64, 64),
            nn.ReLU(),
            nn.Linear(64, output_dims),
        )

    def forward(self, x):
        return self.model(x)


class CSIModel:
    def __init__(self, model_dir):
        self.model_dir = Path(model_dir)
        self.backbone = Backbone(64)
        self.head = Head(64, len(CLASSES))
        self.backbone.load_state_dict(
            torch.load(self.model_dir / "action.pth", map_location="cpu")
        )
        self.head.load_state_dict(
            torch.load(self.model_dir / "action_cls.pth", map_location="cpu")
        )
        self.backbone.eval()
        self.head.eval()
        try:
            torch.set_num_threads(2)
        except Exception:
            pass
        self.description = "ResNet18 5 lớp"
        summary = self.model_dir / "wifall_convert_summary.json"
        if summary.exists():
            try:
                info = json.loads(summary.read_text(encoding="utf-8"))
                acc = float(info.get("best_test_acc", 0.0))
                if acc > 0:
                    self.description = f"ResNet18 5 lớp | test acc {acc:.3f}"
            except Exception:
                pass

    def predict(self, window):
        arr = np.array(window, dtype=np.float32, copy=True)
        x = torch.from_numpy(arr[None, None, :, :])
        start = time.perf_counter()
        with torch.no_grad():
            logits = self.head(self.backbone(x))
            probs = torch.softmax(logits, dim=-1)[0].numpy()
        elapsed_ms = (time.perf_counter() - start) * 1000.0
        return probs.astype(np.float32), elapsed_ms


def parse_csi_line(line):
    idx = line.find("CSI_DATA")
    if idx < 0:
        return None
    text = line[idx:].strip()
    try:
        row = next(csv.reader([text]))
    except Exception:
        return None
    if len(row) < 24:
        return None
    payload = row[-1].strip()
    if len(payload) >= 2 and payload[0] == '"' and payload[-1] == '"':
        payload = payload[1:-1]
    if not (payload.startswith("[") and payload.endswith("]")):
        return None
    values = payload[1:-1].split(",")
    if len(values) != CSI_LEN:
        return None
    try:
        pkt = np.asarray([int(v) for v in values], dtype=np.int16)
    except ValueError:
        return None
    try:
        rssi = int(row[3])
    except (ValueError, IndexError):
        rssi = None
    try:
        channel = int(row[16])
    except (ValueError, IndexError):
        channel = None
    return {"pkt": pkt, "rssi": rssi, "channel": channel}


def _as_float(value, default=0.0):
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def parse_infer_line(line):
    idx = line.find("INFER,")
    if idx < 0:
        return None
    try:
        info = json.loads(line[idx + len("INFER,"):].strip())
    except (json.JSONDecodeError, TypeError):
        return None
    if not isinstance(info, dict):
        return None

    scores = info.get("scores")
    if isinstance(scores, list) and scores:
        try:
            scores = np.asarray([float(v) for v in scores], dtype=np.float32)
        except (TypeError, ValueError):
            scores = None
    else:
        scores = None

    fall_score = _as_float(info.get("score"))
    confidence = (
        float(np.max(scores)) if scores is not None and scores.size else fall_score
    )
    return {
        "state": str(info.get("state", "unknown")),
        "confidence": confidence,
        "fall_score": fall_score,
        "scores": scores,
        "model_ok": bool(info.get("model_ok", 0)),
        "fall": bool(info.get("fall", 0)),
        "fall_alert": bool(info.get("fall_alert", 0)),
        "fall_gate": str(info.get("fall_gate", "")),
        "infer_ms": _as_float(info.get("infer_ms")),
        "motion": _as_float(info.get("motion")),
    }


def csi_to_amp(pkt):
    arr = np.asarray(pkt, dtype=np.float32)
    if arr.size != CSI_LEN:
        return None
    imag = arr[0::2]
    real = arr[1::2]
    amp = np.sqrt(imag * imag + real * real)
    amp = np.delete(amp, NULL_SUBCARRIERS)
    if amp.size != N_SUB:
        return None
    return amp.astype(np.float32)


class LiveState:
    def __init__(self):
        self.lock = threading.Lock()
        self.window = deque(maxlen=WINDOW)
        self.latest = None
        self.pkt_times = deque()
        self.packets = 0
        self.pps = 0.0
        self.rssi = None
        self.channel = None
        self.motion = 0.0
        self.probs = None
        self.pred = None
        self.score = 0.0
        self.infer_ms = 0.0
        self.esp_state = None
        self.esp_confidence = 0.0
        self.esp_fall_score = 0.0
        self.esp_scores = None
        self.esp_model_ok = False
        self.esp_fall = False
        self.esp_fall_alert = False
        self.esp_fall_gate = ""
        self.esp_infer_ms = 0.0
        self.esp_motion = 0.0
        self.connected = False
        self.error = ""

    def reset(self):
        with self.lock:
            self.window.clear()
            self.pkt_times.clear()
            self.latest = None
            self.packets = 0
            self.pps = 0.0
            self.rssi = None
            self.channel = None
            self.motion = 0.0
            self.probs = None
            self.pred = None
            self.score = 0.0
            self.infer_ms = 0.0
            self.esp_state = None
            self.esp_confidence = 0.0
            self.esp_fall_score = 0.0
            self.esp_scores = None
            self.esp_model_ok = False
            self.esp_fall = False
            self.esp_fall_alert = False
            self.esp_fall_gate = ""
            self.esp_infer_ms = 0.0
            self.esp_motion = 0.0
            self.error = ""

    def snapshot(self):
        with self.lock:
            window = np.asarray(self.window, dtype=np.float32)
            return {
                "window": window.copy(),
                "latest": None if self.latest is None else self.latest.copy(),
                "packets": self.packets,
                "pps": self.pps,
                "rssi": self.rssi,
                "channel": self.channel,
                "motion": self.motion,
                "probs": None if self.probs is None else self.probs.copy(),
                "pred": self.pred,
                "score": self.score,
                "infer_ms": self.infer_ms,
                "esp_state": self.esp_state,
                "esp_confidence": self.esp_confidence,
                "esp_fall_score": self.esp_fall_score,
                "esp_scores": (
                    None if self.esp_scores is None else self.esp_scores.copy()
                ),
                "esp_model_ok": self.esp_model_ok,
                "esp_fall": self.esp_fall,
                "esp_fall_alert": self.esp_fall_alert,
                "esp_fall_gate": self.esp_fall_gate,
                "esp_infer_ms": self.esp_infer_ms,
                "esp_motion": self.esp_motion,
                "connected": self.connected,
                "error": self.error,
            }


class SerialWorker(threading.Thread):
    def __init__(self, port, baud, state, model, stop_event):
        super().__init__(daemon=True)
        self.port = port
        self.baud = baud
        self.state = state
        self.model = model
        self.stop_event = stop_event

    def run(self):
        ser = None
        try:
            ser = serial.Serial(self.port, self.baud, timeout=0.1)
            try:
                ser.dtr = False
                ser.rts = False
            except Exception:
                pass
            ser.reset_input_buffer()
            with self.state.lock:
                self.state.connected = True
                self.state.error = ""
        except Exception as exc:
            with self.state.lock:
                self.state.connected = False
                self.state.error = f"Không mở được {self.port}: {exc}"
            return

        last_infer = 0.0
        last_amp = None
        motion = 0.0
        try:
            while not self.stop_event.is_set():
                raw = ser.readline()
                if not raw:
                    continue
                line = raw.decode("utf-8", errors="replace").strip()
                if "INFER," in line:
                    esp = parse_infer_line(line)
                    if esp is not None:
                        with self.state.lock:
                            self.state.esp_state = esp["state"]
                            self.state.esp_confidence = esp["confidence"]
                            self.state.esp_fall_score = esp["fall_score"]
                            self.state.esp_scores = esp["scores"]
                            self.state.esp_model_ok = esp["model_ok"]
                            self.state.esp_fall = esp["fall"]
                            self.state.esp_fall_alert = esp["fall_alert"]
                            self.state.esp_fall_gate = esp["fall_gate"]
                            self.state.esp_infer_ms = esp["infer_ms"]
                            self.state.esp_motion = esp["motion"]
                    continue
                if "CSI_DATA" not in line:
                    continue
                parsed = parse_csi_line(line)
                if parsed is None:
                    continue
                amp = csi_to_amp(parsed["pkt"])
                if amp is None:
                    continue

                if last_amp is not None and len(last_amp) == len(amp):
                    diff = float(np.mean(np.abs(amp - last_amp))) / 255.0
                    motion = 0.8 * motion + 0.2 * diff
                last_amp = amp

                now = time.monotonic()
                with self.state.lock:
                    self.state.latest = amp
                    self.state.window.append(amp)
                    self.state.packets += 1
                    self.state.motion = motion
                    self.state.pkt_times.append(now)
                    while (
                        self.state.pkt_times
                        and now - self.state.pkt_times[0] > 2.0
                    ):
                        self.state.pkt_times.popleft()
                    span = max(
                        0.5,
                        now - self.state.pkt_times[0]
                        if len(self.state.pkt_times) > 1
                        else 0.5,
                    )
                    self.state.pps = len(self.state.pkt_times) / span
                    self.state.rssi = parsed["rssi"]
                    self.state.channel = parsed["channel"]
                    ready = len(self.state.window) == WINDOW
                    if (
                        ready
                        and self.model is not None
                        and now - last_infer >= INFER_INTERVAL
                    ):
                        window = np.stack(self.state.window)
                        probs, elapsed_ms = self.model.predict(window)
                        self.state.probs = probs
                        self.state.pred = CLASSES[int(np.argmax(probs))]
                        self.state.score = float(np.max(probs))
                        self.state.infer_ms = elapsed_ms
                        last_infer = now
        except Exception as exc:
            if not self.stop_event.is_set():
                with self.state.lock:
                    self.state.error = f"Lỗi đọc serial: {exc}"
        finally:
            try:
                ser.close()
            except Exception:
                pass
            with self.state.lock:
                self.state.connected = False


class App:
    def __init__(self, root, state, model, model_error, args):
        self.root = root
        self.state = state
        self.model = model
        self.model_error = model_error
        self.args = args
        self.worker = None
        self.stop_event = None

        self.root.title("CSI Live View + WiFall")
        self.root.geometry("1380x900")
        self.root.minsize(1050, 700)
        self.root.protocol("WM_DELETE_WINDOW", self.on_close)

        self._build_controls()
        self._build_plots()
        self.refresh_ports()
        self.root.after(100, self.on_tick)
        if args.auto_connect:
            self.root.after(350, self.connect)

    def _build_controls(self):
        top = ttk.Frame(self.root, padding=(12, 10, 12, 4))
        top.pack(side=tk.TOP, fill=tk.X)

        ttk.Label(top, text="Cổng COM").grid(row=0, column=0, padx=(0, 6))
        self.port_combo = ttk.Combobox(top, width=18, state="readonly")
        self.port_combo.grid(row=0, column=1, padx=(0, 4))
        self.refresh_btn = ttk.Button(
            top, text="Refresh", command=self.refresh_ports
        )
        self.refresh_btn.grid(row=0, column=2, padx=(0, 10))

        ttk.Label(top, text="Baud").grid(row=0, column=3, padx=(0, 6))
        self.baud_combo = ttk.Combobox(
            top, width=10, values=("921600", "460800", "115200")
        )
        self.baud_combo.set(str(self.args.baud))
        self.baud_combo.grid(row=0, column=4, padx=(0, 10))

        self.connect_btn = ttk.Button(
            top, text="Kết nối", command=self.toggle_connection
        )
        self.connect_btn.grid(row=0, column=5, padx=(0, 14))

        self.esp_label = tk.Label(
            top,
            text="ESP: --",
            font=("Segoe UI", 16, "bold"),
            fg="#555555",
            anchor="w",
        )
        self.esp_label.grid(row=0, column=6, sticky="w", padx=(0, 18))

        self.pred_label = tk.Label(
            top,
            text="LOCAL: --",
            font=("Segoe UI", 16, "bold"),
            fg="#555555",
            anchor="w",
        )
        self.pred_label.grid(row=0, column=7, sticky="w")

        self.stats_label = ttk.Label(
            self.root,
            text="Chưa kết nối",
            font=("Consolas", 10),
            padding=(12, 2, 12, 6),
        )
        self.stats_label.pack(side=tk.TOP, fill=tk.X)

        self.esp_stats_label = ttk.Label(
            self.root,
            text="ESP: chờ dữ liệu...",
            font=("Consolas", 10),
            padding=(12, 0, 12, 6),
        )
        self.esp_stats_label.pack(side=tk.TOP, fill=tk.X)

    def _build_plots(self):
        frame = ttk.Frame(self.root, padding=(8, 0, 8, 8))
        frame.pack(side=tk.TOP, fill=tk.BOTH, expand=True)

        self.fig = Figure(figsize=(12, 7), dpi=100, facecolor="#f5f5f5")
        self.fig.subplots_adjust(
            left=0.07, right=0.98, top=0.94, bottom=0.08, hspace=0.38
        )
        gs = self.fig.add_gridspec(2, 2, height_ratios=[1.05, 1.0])

        self.ax_line = self.fig.add_subplot(gs[0, :])
        self.ax_line.set_title("Biên độ CSI - gói gần nhất")
        self.ax_line.set_xlabel("Subcarrier")
        self.ax_line.set_ylabel("|H|")
        self.ax_line.grid(True, alpha=0.25)
        self.line, = self.ax_line.plot(
            np.zeros(N_SUB), color="#1e88e5", linewidth=2
        )
        self.ax_line.set_xlim(0, N_SUB - 1)
        self.ax_line.set_ylim(0, 100)

        self.ax_heat = self.fig.add_subplot(gs[1, 0])
        self.ax_heat.set_title("CSI theo thời gian (100 gói gần nhất)")
        self.ax_heat.set_xlabel("Subcarrier")
        self.ax_heat.set_ylabel("Gói")
        self.heat = self.ax_heat.imshow(
            np.zeros((WINDOW, N_SUB)),
            aspect="auto",
            origin="lower",
            cmap="viridis",
            vmin=0,
            vmax=100,
            interpolation="nearest",
        )
        self.fig.colorbar(
            self.heat, ax=self.ax_heat, pad=0.015, fraction=0.046
        )

        self.ax_prob = self.fig.add_subplot(gs[1, 1])
        self.ax_prob.set_title("Xác suất model")
        self.ax_prob.set_ylim(0, 1.05)
        self.ax_prob.set_ylabel("Probability")
        self.ax_prob.grid(True, axis="y", alpha=0.25)
        x = np.arange(len(CLASSES))
        width = 0.38
        self.esp_bars = self.ax_prob.bar(
            x - width / 2,
            np.zeros(len(CLASSES)),
            width,
            color=CLASS_COLORS,
            alpha=0.45,
            label="ESP",
        )
        self.bars = self.ax_prob.bar(
            x + width / 2,
            np.zeros(len(CLASSES)),
            width,
            color=CLASS_COLORS,
            alpha=0.9,
            label="LOCAL",
        )
        self.ax_prob.set_xticks(x)
        self.ax_prob.set_xticklabels(CLASSES)
        self.ax_prob.legend(loc="upper right", fontsize=8)
        self.prob_texts = []
        self.esp_prob_texts = []
        for i in range(len(CLASSES)):
            self.esp_prob_texts.append(
                self.ax_prob.text(
                    i - width / 2,
                    0.02,
                    "",
                    ha="center",
                    va="bottom",
                    fontsize=7,
                    color="#555555",
                )
            )
            self.prob_texts.append(
                self.ax_prob.text(
                    i + width / 2,
                    0.02,
                    "",
                    ha="center",
                    va="bottom",
                    fontsize=7,
                )
            )

        self.canvas = FigureCanvasTkAgg(self.fig, master=frame)
        self.canvas.get_tk_widget().pack(fill=tk.BOTH, expand=True)
        self.canvas.draw_idle()

    def refresh_ports(self):
        ports = sorted(list_ports.comports(), key=lambda p: p.device)
        values = [f"{p.device} - {p.description}" for p in ports]
        current = self.port_combo.get()
        self.port_combo["values"] = values
        target = self.args.port
        for i, text in enumerate(values):
            if text.startswith(target + " "):
                self.port_combo.current(i)
                return
        if values:
            self.port_combo.current(0)
        else:
            self.port_combo.set("")

    def selected_port(self):
        text = self.port_combo.get().strip()
        return text.split(" ", 1)[0] if text else ""

    def toggle_connection(self):
        if self.worker is not None and self.worker.is_alive():
            self.disconnect()
        else:
            self.connect()

    def connect(self):
        port = self.selected_port()
        if not port:
            self.stats_label.config(text="Không thấy cổng COM. Bấm Refresh.")
            return
        try:
            baud = int(self.baud_combo.get())
        except ValueError:
            baud = self.args.baud
            self.baud_combo.set(str(baud))

        self.state.reset()
        self.stop_event = threading.Event()
        self.worker = SerialWorker(
            port, baud, self.state, self.model, self.stop_event
        )
        self.worker.start()
        self.connect_btn.config(text="Ngắt")
        self.stats_label.config(text=f"Đang mở {port} @ {baud}...")

    def disconnect(self):
        if self.stop_event is not None:
            self.stop_event.set()
        if self.worker is not None:
            self.worker.join(timeout=2.0)
        self.worker = None
        self.stop_event = None
        self.connect_btn.config(text="Kết nối")
        with self.state.lock:
            self.state.connected = False

    def on_tick(self):
        snap = self.state.snapshot()
        self._update_plot(snap)
        self._update_stats(snap)
        if self.worker is not None and not self.worker.is_alive():
            self.worker = None
            self.connect_btn.config(text="Kết nối")
        self.root.after(100, self.on_tick)

    def _update_plot(self, snap):
        latest = snap["latest"]
        window = snap["window"]
        probs = snap["probs"]
        esp_scores = snap["esp_scores"]

        if latest is not None:
            self.line.set_ydata(latest)
            top = max(20.0, float(np.percentile(latest, 99)) * 1.25)
            self.ax_line.set_ylim(0, top)
            self.ax_line.set_title(
                f"Biên độ CSI - gói gần nhất | RSSI={snap['rssi']} dBm"
            )
        else:
            self.ax_line.set_title("Biên độ CSI - đang chờ dữ liệu")

        if len(window) > 0:
            if len(window) < WINDOW:
                pad = np.zeros((WINDOW - len(window), N_SUB), dtype=np.float32)
                view = np.vstack([pad, window])
            else:
                view = window
            self.heat.set_data(view)
            vmax = max(20.0, float(np.percentile(view, 99.5)))
            self.heat.set_clim(0, vmax)
        else:
            self.heat.set_data(np.zeros((WINDOW, N_SUB), dtype=np.float32))

        if probs is not None:
            for bar, value in zip(self.bars, probs):
                bar.set_height(float(value))
            for text, value in zip(self.prob_texts, probs):
                text.set_text(f"{value:.2f}")
                text.set_y(float(value) + 0.02)
            pred = snap["pred"]
            self.ax_prob.set_title(
                f"Dự đoán: {pred}  ({snap['score'] * 100:.1f}%)"
            )
            if pred in CLASSES:
                color = CLASS_COLORS[CLASSES.index(pred)]
                self.pred_label.config(
                    text=f"LOCAL: {pred.upper()}  {snap['score'] * 100:.1f}%",
                    fg=color,
                )
        else:
            for bar in self.bars:
                bar.set_height(0.0)
            for text in self.prob_texts:
                text.set_text("")
            self.ax_prob.set_title("Xác suất model")
            if len(window) < WINDOW:
                self.pred_label.config(
                    text=f"LOCAL: đang thu CSI {len(window)}/{WINDOW}...",
                    fg="#555555",
                )
            elif self.model is None:
                self.pred_label.config(
                    text="Không có model", fg="#e53935"
                )
            else:
                self.pred_label.config(text="Chờ suy luận...", fg="#555555")

        if esp_scores is not None and len(esp_scores) == len(CLASSES):
            for bar, value in zip(self.esp_bars, esp_scores):
                bar.set_height(float(value))
            for text, value in zip(self.esp_prob_texts, esp_scores):
                text.set_text(f"{value:.2f}")
                text.set_y(float(value) + 0.02)
        else:
            for bar in self.esp_bars:
                bar.set_height(0.0)
            for text in self.esp_prob_texts:
                text.set_text("")

        esp_state = snap["esp_state"]
        esp_conf = snap["esp_confidence"]
        esp_uncertain = (
            esp_state in CLASSES and esp_conf < ESP_UNCERTAIN_THRESHOLD
        )
        if esp_state:
            color = (
                CLASS_COLORS[CLASSES.index(esp_state)]
                if esp_state in CLASSES and not esp_uncertain
                else "#777777"
            )
            if esp_uncertain:
                text = (
                    f"ESP: UNCERTAIN  "
                    f"({esp_state.upper()} {esp_conf * 100:.1f}%)"
                )
            else:
                text = f"ESP: {esp_state.upper()}  {esp_conf * 100:.1f}%"
            self.esp_label.config(text=text, fg=color)
        else:
            self.esp_label.config(text="ESP: chờ INFER...", fg="#555555")

        local_state = snap["pred"] or "--"
        esp_title = (
            f"uncertain({esp_state})" if esp_uncertain else (esp_state or "--")
        )
        self.ax_prob.set_title(f"ESP: {esp_title} | LOCAL: {local_state}")
        self.canvas.draw_idle()

    def _update_stats(self, snap):
        if snap["connected"]:
            conn = "đã kết nối"
        elif snap["error"]:
            conn = snap["error"]
        else:
            conn = "chưa kết nối"
        model_text = (
            self.model.description
            if self.model is not None
            else f"lỗi model: {self.model_error or 'không tải được'}"
        )
        self.stats_label.config(
            text=(
                f"CSI={snap['packets']} | {snap['pps']:.1f} gói/s | "
                f"RSSI={snap['rssi']} dBm | ch={snap['channel']} | "
                f"motion={snap['motion']:.4f} | "
                f"cửa sổ={len(snap['window'])}/{WINDOW} | "
                f"infer={snap['infer_ms']:.1f} ms | {model_text} | {conn}"
            )
        )

        esp_state = snap["esp_state"] or "?"
        esp_uncertain = (
            snap["esp_state"] in CLASSES
            and snap["esp_confidence"] < ESP_UNCERTAIN_THRESHOLD
        )
        self.esp_stats_label.config(
            text=(
                f"ESP={esp_state} conf={snap['esp_confidence']:.3f} "
                f"uncertain={int(esp_uncertain)} "
                f"fall={snap['esp_fall_score']:.3f} "
                f"alert={int(snap['esp_fall_alert'])} "
                f"gate={snap['esp_fall_gate'] or '-'} "
                f"ok={int(snap['esp_model_ok'])} "
                f"motion={snap['esp_motion']:.4f} "
                f"infer={snap['esp_infer_ms']:.1f} ms"
            )
        )

    def on_close(self):
        if self.stop_event is not None:
            self.stop_event.set()
        if self.worker is not None:
            self.worker.join(timeout=2.0)
        self.root.destroy()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", default="COM11")
    parser.add_argument("--baud", type=int, default=921600)
    parser.add_argument("--model-dir", default=str(DEFAULT_MODEL_DIR))
    parser.add_argument("--no-auto-connect", action="store_true")
    args = parser.parse_args()

    model = None
    model_error = ""
    try:
        model = CSIModel(args.model_dir)
    except Exception as exc:
        model_error = str(exc)

    state = LiveState()
    root = tk.Tk()
    App(
        root,
        state,
        model,
        model_error,
        argparse.Namespace(
            port=args.port,
            baud=args.baud,
            auto_connect=not args.no_auto_connect,
        ),
    )
    root.mainloop()


if __name__ == "__main__":
    main()
