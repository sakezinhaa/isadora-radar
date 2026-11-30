"""Timezone conversion helpers; all event instants are stored in UTC."""
from datetime import datetime, timezone
import json
from pathlib import Path
from zoneinfo import ZoneInfo, available_timezones

# A few named timezone reference points keep the on-globe clocks legible.
# These are city/timezone examples, never claims about a streamer's location.
REFERENCE_CITIES = [
    {"name": "Belém", "timezone": "America/Belem", "longitude": -48.49, "latitude": -1.45},
    {"name": "Los Angeles", "timezone": "America/Los_Angeles", "longitude": -118.24, "latitude": 34.05},
    {"name": "London", "timezone": "Europe/London", "longitude": -0.12, "latitude": 51.51},
    {"name": "Dubai", "timezone": "Asia/Dubai", "longitude": 55.27, "latitude": 25.20},
    {"name": "Tokyo", "timezone": "Asia/Tokyo", "longitude": 139.69, "latitude": 35.68},
]

def _reference_points() -> list[dict]:
    points_file = Path(__file__).resolve().parent.parent / "data" / "timezone-points.json"
    try:
        points = json.loads(points_file.read_text(encoding="utf-8"))
        if isinstance(points, list) and points:
            return points
    except (OSError, ValueError, TypeError):
        pass
    return REFERENCE_CITIES

def parse_utc(value: str | None) -> datetime | None:
    if not value: return None
    try:
        d = datetime.fromisoformat(value.replace("Z", "+00:00"))
        return d.replace(tzinfo=timezone.utc) if d.tzinfo is None else d.astimezone(timezone.utc)
    except (TypeError, ValueError): return None

def format_local(value: str, zone: str) -> str:
    instant = parse_utc(value)
    if instant is None: return ""
    try: return instant.astimezone(ZoneInfo(zone)).isoformat(timespec="minutes")
    except Exception: return instant.isoformat(timespec="minutes")

def zones() -> list[str]:
    return sorted(available_timezones())

def scheduled_timezone_times(value: str | None) -> list[dict]:
    """Return per-city local time strings for a UTC event instant."""
    if parse_utc(value) is None:
        return []
    result = []
    for city in _reference_points():
        local = format_local(value, city["timezone"])
        result.append({**city, "localTime": local.split("T", 1)[-1][:5] if local else "--:--"})
    return result
