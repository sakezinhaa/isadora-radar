"""Atomic, private state persistence and notification de-duplication."""
from __future__ import annotations
import json
import os
import tempfile
from pathlib import Path
from typing import Any

APP = "isadora-radar"

def state_dir() -> Path:
    base = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
    path = base / APP
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    try: path.chmod(0o700)
    except OSError: pass
    return path

def load(name: str, fallback: Any) -> Any:
    try:
        with (state_dir() / name).open(encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError, TypeError):
        return fallback

def save(name: str, value: Any) -> None:
    path = state_dir() / name
    fd, tmp = tempfile.mkstemp(prefix="." + name, dir=path.parent)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(value, f, ensure_ascii=False, separators=(",", ":"))
            f.write("\n")
            f.flush(); os.fsync(f.fileno())
        os.replace(tmp, path)
        path.chmod(0o600)
    finally:
        try: os.unlink(tmp)
        except FileNotFoundError: pass

def pending_notifications(existing: list[dict], added: list[dict], dismissed_ids: set[str]) -> list[dict]:
    """Merge pending cards without age/count eviction or duplicate IDs."""
    by_id = {}
    for notice in list(existing) + list(added):
        if not isinstance(notice, dict):
            continue
        notice_id = notice.get("id")
        if notice_id and notice_id not in dismissed_ids:
            by_id[str(notice_id)] = notice
    return sorted(by_id.values(), key=lambda n: str(n.get("createdAt", "")), reverse=True)
