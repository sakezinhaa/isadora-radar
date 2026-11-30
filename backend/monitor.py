#!/usr/bin/env python3
"""Single background monitor. State is atomically published for the shell UI."""
from __future__ import annotations
import argparse, fcntl, json, logging, os, signal, time
from datetime import datetime, timezone
from pathlib import Path
from . import state_manager as store
from .live_scheduler import reconcile
from .video_monitor import update_videos
from .youtube import recent_videos, resolve_video_channel_id, scheduled_lives
from .timezone_manager import format_local, scheduled_timezone_times

RUNNING = True
def stop(*_):
    global RUNNING
    RUNNING = False

def acquire_monitor_lock() -> int | None:
    path = store.state_dir() / "monitor.lock"
    fd = os.open(path, os.O_CREAT | os.O_RDWR, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return fd
    except BlockingIOError:
        os.close(fd)
        return None

def load_settings() -> dict:
    return store.load("settings.json", {"monitorLives": True, "monitorVideos": True, "intervalSeconds": 300, "referenceTimezone": ""})

def cycle() -> None:
    settings = load_settings(); status = store.load("state.json", {})
    notes = store.load("notifications.json", [])
    errors = []
    if settings.get("monitorLives", True):
        try:
            rows = scheduled_lives()
            zone = settings.get("referenceTimezone") or os.environ.get("TZ") or "UTC"
            for row in rows:
                if row.get("scheduledStartTime"):
                    row["scheduledLocal"] = format_local(row["scheduledStartTime"], zone)
                    row["timezoneTimes"] = scheduled_timezone_times(row["scheduledStartTime"])
            live_state, new_notes = reconcile(
                rows, status.get("live", {}), max_live_gap=max(180, int(settings.get("intervalSeconds", 300)) * 2))
            status["live"] = live_state; notes.extend(new_notes); status["liveError"] = ""
        except Exception as e:
            errors.append(f"lives: {e}"); status["liveError"] = str(e)[:500]
    if settings.get("monitorVideos", True):
        try:
            channel_id = status.get("videoChannelId") or resolve_video_channel_id()
            rows = recent_videos(channel_id)
            status["videoChannelId"] = channel_id
            known, new_notes, initialized = update_videos(rows, status.get("videoIds", []), status.get("videosInitialized", False))
            status.update(videos=rows[:20], videoIds=known, videosInitialized=initialized, videoError="")
            notes.extend(new_notes)
        except Exception as e:
            errors.append(f"videos: {e}"); status["videoError"] = str(e)[:500]
    # Keep dismissed notifications out of the pending queue; nothing pending is
    # removed by age, so every card remains until the user closes it.
    dismissed = set(store.load("dismissed.json", []))
    queued = store.pending_notifications(notes, [], dismissed)
    status.update(lastUpdated=datetime.now(timezone.utc).isoformat(), online=not errors, errors=errors)
    # Pending notices are never pruned by age or queue length. The UI renders
    # a viewport and reveals the rest as the user dismisses cards.
    store.save("notifications.json", queued); store.save("state.json", status)
    logging.info("monitor cycle complete: %d live(s), %d recent video(s), %d pending notification(s)",
                 len(status.get("live", {}).get("lives", {})), len(status.get("videos", [])), len(queued))
    for error in errors: logging.warning("source unavailable: %s", error)

def main() -> int:
    parser = argparse.ArgumentParser(); parser.add_argument("--once", action="store_true"); args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s", handlers=[logging.StreamHandler()])
    if args.once: cycle(); return 0
    lock_fd = acquire_monitor_lock()
    if lock_fd is None:
        logging.info("another Isadora Radar monitor already owns the state lock; exiting")
        return 0
    signal.signal(signal.SIGTERM, stop); signal.signal(signal.SIGINT, stop)
    while RUNNING:
        started = time.monotonic()
        try: cycle()
        except Exception: logging.exception("monitor cycle failed")
        interval = int(load_settings().get("intervalSeconds", 300)); interval = max(90, min(3600, interval))
        wait = max(1, interval - (time.monotonic() - started))
        while RUNNING and wait > 0:
            part = min(wait, 1); time.sleep(part); wait -= part
    return 0
if __name__ == "__main__": raise SystemExit(main())
