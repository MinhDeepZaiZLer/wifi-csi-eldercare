import argparse
import csv
import json
import queue
import sys
import threading
import time
from collections import deque
from pathlib import Path

import numpy as np
import serial

LABELS = {
    "1": "Jump",
    "2": "fall",
    "3": "sit",
    "4": "stand",
    "5": "walk",
    "0": "none",
}
CLASSES = ["Jump", "fall", "sit", "stand", "walk"]


def parse_csi(line):
    row = next(csv.reader([line]))
    if len(row) < 24:
        return None
    data = row[-1].strip().strip('"')
    if not (data.startswith("[") and data.endswith("]")):
        return None
    vals = data[1:-1].split(",")
    if len(vals) != 128:
        return None
    try:
        return np.asarray([int(v) for v in vals], dtype=np.int16)
    except ValueError:
        return None


def reader_thread(port, baud, events, state, stop):
    ser = serial.Serial(port, baud, timeout=0.2)
    try:
        ser.dtr = False
        ser.rts = False
    except serial.SerialException:
        pass
    ser.reset_input_buffer()
    window = deque(maxlen=100)
    last_total = -1
    last_total_time = time.time()
    while not stop.is_set():
        try:
            raw = ser.readline()
        except serial.SerialException:
            break
        if not raw:
            continue
        line = raw.decode("utf-8", errors="replace").strip()
        if line.startswith("CSI_DATA,"):
            pkt = parse_csi(line)
            if pkt is not None:
                window.append(pkt)
                state["csi"] = state.get("csi", 0) + 1
        elif line.startswith("INFER,"):
            state["infer"] = state.get("infer", 0) + 1
            try:
                info = json.loads(line[6:])
            except json.JSONDecodeError:
                state["bad_json"] = state.get("bad_json", 0) + 1
                continue
            snap = None
            if len(window) == 100:
                snap = np.stack(window)
            events.put((time.time(), info, snap))
            total = int(info.get("total", 0))
            if total != last_total:
                last_total = total
                last_total_time = time.time()
            state["stale_s"] = time.time() - last_total_time
            state["latest"] = info
    ser.close()


def keyboard_thread(current, stop):
    if sys.platform == "win32":
        import msvcrt
        while not stop.is_set():
            if msvcrt.kbhit():
                key = msvcrt.getwch().lower()
                if key in LABELS:
                    current["label"] = LABELS[key]
                    current["changed"] = time.time()
                    print(f"\n[LABEL] {current['label']}")
                elif key == "q":
                    stop.set()
                    break
            time.sleep(0.02)
    else:
        import select
        while not stop.is_set():
            if select.select([sys.stdin], [], [], 0.05)[0]:
                key = sys.stdin.read(1).lower()
                if key in LABELS:
                    current["label"] = LABELS[key]
                    current["changed"] = time.time()
                    print(f"\n[LABEL] {current['label']}")
                elif key == "q":
                    stop.set()
                    break


def print_summary(rows, windows, out_dir):
    if not rows:
        print("No labeled inference rows collected.")
        return
    pairs = [(r["label"], r["pred"]) for r in rows]
    correct = sum(1 for t, p in pairs if t == p)
    print(f"\nLabeled inferences: {len(pairs)}  accuracy={correct / len(pairs):.3f}")
    print("Per-label counts:")
    for name in CLASSES:
        n = sum(1 for r in rows if r["label"] == name)
        if n:
            print(f"  {name:5s} {n}")
    print("\nConfusion (rows=true, cols=pred):")
    header = "true\\pred".ljust(10) + "".join(c.ljust(9) for c in CLASSES)
    print(header)
    for t in CLASSES:
        counts = [sum(1 for r in rows if r["label"] == t and r["pred"] == p) for p in CLASSES]
        if sum(counts) == 0:
            continue
        print(t.ljust(10) + "".join(str(v).ljust(9) for v in counts))
    pairs = [(r, w) for r, w in zip(rows, windows) if w is not None]
    if pairs:
        x = np.stack([w for _, w in pairs]).astype(np.int16)
        y = np.asarray([CLASSES.index(r["label"]) if r["label"] in CLASSES else -1 for r, _ in pairs], dtype=np.int8)
        np.savez_compressed(out_dir / "windows.npz", x=x, y=y)
        print(f"Saved raw CSI windows: {out_dir / 'windows.npz'} shape={x.shape}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default="COM11")
    ap.add_argument("--baud", type=int, default=921600)
    ap.add_argument("--out", default="field_test")
    ap.add_argument("--max-seconds", type=float, default=0)
    args = ap.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    events = queue.Queue()
    state = {"stale_s": 0.0, "latest": None}
    current = {"label": "none", "changed": time.time()}
    stop = threading.Event()

    rt = threading.Thread(target=reader_thread, args=(args.port, args.baud, events, state, stop), daemon=True)
    kt = threading.Thread(target=keyboard_thread, args=(current, stop), daemon=True)
    rt.start()
    kt.start()

    print(f"Reading {args.port}. Keys: 1=Jump 2=fall 3=sit 4=stand 5=walk 0=none q=finish")
    print("Wait for model_ok=1 and total increasing, then press a label key.")

    rows = []
    windows = []
    start = time.time()
    last_status = 0.0
    try:
        while not stop.is_set():
            try:
                ts, info, snap = events.get(timeout=0.1)
            except queue.Empty:
                info = None
            if info is not None:
                total = int(info.get("total", 0))
                model_ok = int(info.get("model_ok", 0))
                csi_len = int(info.get("csi_len", 0))
                pred = str(info.get("state", "warmup"))
                label = current["label"]
                if model_ok and csi_len == 128 and total > 0 and label != "none" and pred in CLASSES:
                    row = {
                        "timestamp": f"{ts:.3f}",
                        "label": label,
                        "pred": pred,
                        "score": info.get("score", 0.0),
                        "state": pred,
                        "motion": info.get("motion", 0.0),
                        "rssi": info.get("rssi", 0.0),
                        "pps": info.get("pps", 0.0),
                        "total": total,
                        "csi_len": csi_len,
                        "scores": "|".join(f"{v:.4f}" for v in info.get("scores", [])),
                    }
                    rows.append(row)
                    windows.append(snap)
            now = time.time()
            if now - last_status > 3.0:
                last_status = now
                latest = state.get("latest") or {}
                print(
                    f"\rlabel={current['label']:5s} pred={latest.get('state','?'):6s} "
                    f"total={latest.get('total',0)} pps={latest.get('pps',0):.1f} "
                    f"motion={latest.get('motion',0):.3f} stale={state.get('stale_s',0):.1f}s "
                    f"csi={state.get('csi',0)} infer={state.get('infer',0)} rows={len(rows)}   ",
                    end="",
                    flush=True,
                )
            if args.max_seconds and now - start >= args.max_seconds:
                stop.set()
    except KeyboardInterrupt:
        stop.set()

    stop.set()
    time.sleep(0.2)
    with (out_dir / "predictions.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(
            f,
            fieldnames=["timestamp", "label", "pred", "score", "state", "motion", "rssi", "pps", "total", "csi_len", "scores"],
        )
        writer.writeheader()
        writer.writerows(rows)
    print(f"\nSaved predictions: {out_dir / 'predictions.csv'}")
    print_summary(rows, windows, out_dir)


if __name__ == "__main__":
    main()
