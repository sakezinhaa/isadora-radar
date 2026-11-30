"""Atom feed baseline and new-video notifications."""
from datetime import datetime, timezone

def update_videos(items: list[dict], known: list[str], initialized: bool) -> tuple[list[str], list[dict], bool]:
    ids = [str(x["id"]) for x in items]
    if not initialized: return ids, [], True
    unseen = [x for x in items if str(x["id"]) not in set(known)]
    notes = [{"id": f"video:{x['id']}", "kind": "video", "title": x["title"],
              "message": f"ANUNCIO DA ISINHA: NOVO VIDEO: {x['title']}",
              "channel": "IsadoraGameOverLives", "url": x["url"],
              "thumbnail": x.get("thumbnail", ""), "publishedAt": x.get("publishedAt", ""),
              "createdAt": datetime.now(timezone.utc).isoformat()}
             for x in reversed(unseen)]
    return list(dict.fromkeys(ids + known))[:300], notes, True
