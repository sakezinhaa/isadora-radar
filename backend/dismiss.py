#!/usr/bin/env python3
"""Persist a manual notification dismissal."""
import sys
from datetime import datetime, timezone
try:
    from . import state_manager as state
except ImportError:  # also support invocation by absolute script path from QML
    import state_manager as state
def main():
    if len(sys.argv) != 2 or not sys.argv[1].startswith(("live:", "video:")): return 2
    dismissed = state.load("dismissed.json", [])
    if sys.argv[1] not in dismissed: dismissed.append(sys.argv[1])
    state.save("dismissed.json", dismissed[-500:])
    notes = state.load("notifications.json", [])
    dismissed_notice = next((n for n in notes if n.get("id") == sys.argv[1]), None)
    state.save("notifications.json", [n for n in notes if n.get("id") != sys.argv[1]])
    if dismissed_notice:
        dismissed_notice = dict(dismissed_notice)
        dismissed_notice["dismissedAt"] = datetime.now(timezone.utc).isoformat()
        history = state.load("history.json", [])
        history = [n for n in history if n.get("id") != sys.argv[1]]
        history.append(dismissed_notice)
        state.save("history.json", history[-500:])
    return 0
if __name__ == "__main__": raise SystemExit(main())
