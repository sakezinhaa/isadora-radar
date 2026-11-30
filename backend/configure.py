#!/usr/bin/env python3
"""Validated settings writer called from the panel."""
import sys
from zoneinfo import available_timezones
from . import state_manager

ALLOWED = {"monitorLives": lambda x: x.lower() in ("true", "false"),
           "monitorVideos": lambda x: x.lower() in ("true", "false"),
           "autoRotate": lambda x: x.lower() in ("true", "false"),
           "animationsEnabled": lambda x: x.lower() in ("true", "false"),
           "glassOpacity": lambda x: _valid_opacity(x),
           "intervalSeconds": lambda x: x.isdigit() and 90 <= int(x) <= 3600,
           "rotationSpeed": lambda x: x.isdigit() and 1 <= int(x) <= 20,
           "initialZoom": lambda x: _valid_zoom(x),
           "referenceTimezone": lambda x: x in available_timezones()}

def _valid_zoom(value: str) -> bool:
    try:
        return 0.8 <= float(value) <= 1.6
    except ValueError:
        return False

def _valid_opacity(value: str) -> bool:
    try:
        return 0.45 <= float(value) <= 0.95
    except ValueError:
        return False

def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ALLOWED or not ALLOWED[sys.argv[1]](sys.argv[2]): return 2
    cfg = state_manager.load("settings.json", {})
    value = sys.argv[2]
    if value.lower() in ("true", "false"):
        parsed = value.lower() == "true"
    elif sys.argv[1] == "initialZoom":
        parsed = float(value)
    elif sys.argv[1] == "glassOpacity":
        parsed = float(value)
    elif value.isdigit():
        parsed = int(value)
    else:
        parsed = value
    cfg[sys.argv[1]] = parsed
    state_manager.save("settings.json", cfg)
    return 0
if __name__ == "__main__": raise SystemExit(main())
