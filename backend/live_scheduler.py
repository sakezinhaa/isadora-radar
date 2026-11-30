"""Schedule transitions and due alerts without replaying missed events."""
from datetime import datetime, timezone
ALERTS = [(7200, "A ISA FALA: FALTA 2 HORAS PRA LIVE"),
          (3600, "A ISA FALA: FALTA 1 HORA PRA LIVE"),
          (1800, "A ISA FALA: FALTA 30 MINUTOS PRA LIVE"),
          (900, "A ISA FALA: FALTA 15 MINUTOS PRA LIVE"),
          (300, "A ISA FALA: FALTA 5 MINUTOS PRA LIVE"), (0, "A ISA TÁ AO VIVO!")]

def reconcile(lives: list[dict], previous: dict, now: datetime | None = None, max_live_gap: int = 600) -> tuple[dict, list[dict]]:
    now = now or datetime.now(timezone.utc)
    old = previous.get("lives", {})
    last_seen = parse_observed(previous.get("observedAt"))
    continuous = last_seen is not None and 0 <= (now-last_seen).total_seconds() <= max_live_gap
    state, notifications = {}, []
    live_ids = {str(x["id"]) for x in lives}
    for item in lives:
        vid = str(item["id"]); start = item.get("scheduledStartTime")
        old_item = old.get(vid, {})
        same_active_schedule = (old_item.get("status") in ("upcoming", "awaiting_live")
                                and old_item.get("scheduledStartTime") == start)
        # New schedules start with the current time boundary, so only future
        # thresholds can fire; missed ones are marked consumed immediately.
        sent = old_item.get("sent", {}) if old_item.get("scheduledStartTime") == start else {}
        if old_item.get("status") == "cancelled" and old_item.get("scheduledStartTime") == start:
            # A listing disappearance followed by a reappearance of the same
            # schedule must not replay alerts already consumed before cancellation.
            sent = dict(sent)
        row = {**item, "sent": dict(sent), "status": "live" if item.get("isLive") else "upcoming"}
        if item.get("isLive"):
            if (old_item.get("status") in ("upcoming", "awaiting_live") and continuous
                    and not row["sent"].get("start")):
                notifications.append(_notification(item, "start", "A ISA TÁ AO VIVO!")); row["sent"]["start"] = True
            row["status"] = "live"
        elif start:
            try:
                target = datetime.fromisoformat(start.replace("Z", "+00:00"))
                target = target.replace(tzinfo=timezone.utc) if target.tzinfo is None else target.astimezone(timezone.utc)
                remaining = (target-now).total_seconds()
                if remaining <= 0: row["status"] = "awaiting_live"
                for threshold, message in ALERTS[:-1]:
                    key = str(threshold)
                    if remaining > threshold: continue
                    if key not in row["sent"]: row["sent"][key] = True  # consume missed alert, never replay
                    elif row["sent"].get(key) == "pending":
                        notifications.append(_notification(item, key, message)); row["sent"][key] = True
                # Schedule thresholds known when first discovered. A due alert
                # fires only if we observed its threshold on this poll.
                for threshold, message in ALERTS[:-1]:
                    key = str(threshold)
                    previous_remaining = old_item.get("lastRemaining")
                    if (same_active_schedule and continuous and previous_remaining is not None
                            and previous_remaining > threshold >= remaining and not row["sent"].get(key + "-fired")):
                        notifications.append(_notification(item, key, message)); row["sent"][key] = True; row["sent"][key+"-fired"] = True
                row["lastRemaining"] = remaining
            except (ValueError, TypeError): pass
        state[vid] = row
    # A successful fresh listing omitting a future event means it was removed
    # from the channel's public upcoming list. Network/listing failures are
    # handled by the caller and never reach this reconciliation path.
    for vid, row in old.items():
        if vid not in live_ids and row.get("status") in ("upcoming", "awaiting_live"):
            row = dict(row); row["status"] = "cancelled"
            state[vid] = row
    return {"lives": state, "observedAt": now.isoformat()}, notifications

def parse_observed(value: str | None) -> datetime | None:
    try:
        result = datetime.fromisoformat(str(value).replace("Z", "+00:00"))
        return result.replace(tzinfo=timezone.utc) if result.tzinfo is None else result.astimezone(timezone.utc)
    except (TypeError, ValueError): return None

def _notification(item: dict, key: str, message: str) -> dict:
    return {"id": f"live:{item['id']}:{key}", "kind": "live", "title": item.get("title", "Live"),
            "message": message, "channel": "IsadoraGameOver", "url": item["url"], "createdAt": datetime.now(timezone.utc).isoformat()}
