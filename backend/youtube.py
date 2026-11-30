"""Public YouTube channel data using yt-dlp's public extractor and Atom feeds.

The official liveBroadcasts.list endpoint requires channel-owner OAuth. This
backend deliberately uses no private/authenticated channel access.
"""
from __future__ import annotations
import json
import subprocess
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

LIVE_CHANNEL = "https://www.youtube.com/@IsadoraGameOver"
VIDEO_HANDLE = "https://www.youtube.com/@IsadoraGameOverLives"
ATOM = "http://www.w3.org/2005/Atom"
YT = "http://www.youtube.com/xml/schemas/2015"
MEDIA = "http://search.yahoo.com/mrss/"

def _run_ytdlp(url: str, timeout: int = 45) -> list[dict]:
    cmd = ["yt-dlp", "--ignore-errors", "--no-warnings", "--flat-playlist",
           "--dump-single-json", "--playlist-end", "30", url]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, check=False)
    if p.returncode not in (0, 1) or not p.stdout.strip():
        raise RuntimeError((p.stderr or "yt-dlp não retornou dados")[-1200:])
    data = json.loads(p.stdout.splitlines()[-1])
    entries = data.get("entries") or [data]
    return [e for e in entries if isinstance(e, dict) and e.get("id")]

def _entry(e: dict, default_live: bool = False) -> dict:
    vid = str(e["id"])
    title = str(e.get("title") or "Sem título").replace("\x00", "")[:500]
    ts = e.get("release_timestamp") or e.get("timestamp") or e.get("scheduled_start_time")
    scheduled = None
    if isinstance(ts, (float, int)):
        from datetime import datetime, timezone
        scheduled = datetime.fromtimestamp(ts, timezone.utc).isoformat().replace("+00:00", "Z")
    elif isinstance(ts, str): scheduled = ts
    status = str(e.get("live_status") or ("is_live" if default_live else "unknown"))
    return {"id": vid, "title": title, "url": f"https://www.youtube.com/watch?v={vid}",
            "thumbnail": e.get("thumbnail") or f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg",
            "scheduledStartTime": scheduled,
            "isLive": status in ("is_live", "live"), "liveStatus": status}

def scheduled_lives() -> list[dict]:
    # /streams is the channel's public live/upcoming listing; extractors return
    # scheduled timestamps where YouTube exposes them.
    rows = _run_ytdlp(LIVE_CHANNEL.rstrip("/") + "/streams")
    return [_entry(e) for e in rows if e.get("live_status") in ("is_upcoming", "is_live", "live")
            or e.get("release_timestamp") or e.get("scheduled_start_time")]

def _resolve_video_channel_id() -> str:
    rows = _run_ytdlp(VIDEO_HANDLE)
    for e in rows:
        channel = e.get("channel_id") or e.get("uploader_id")
        if channel and str(channel).startswith("UC"): return str(channel)
    # Resolve handle from channel page's public canonical link.
    request = urllib.request.Request(VIDEO_HANDLE, headers={"User-Agent": "IsadoraRadar/1.0"})
    with urllib.request.urlopen(request, timeout=15) as response: html = response.read(2_000_000).decode("utf-8", "replace")
    import re
    m = re.search(r'"channelId":"(UC[A-Za-z0-9_-]{20,})"', html)
    if not m: raise RuntimeError("Não foi possível resolver o ID público do canal de vídeos")
    return m.group(1)

def resolve_video_channel_id() -> str:
    return _resolve_video_channel_id()

def recent_videos(channel_id: str | None = None) -> list[dict]:
    cid = channel_id or _resolve_video_channel_id()
    url = f"https://www.youtube.com/feeds/videos.xml?channel_id={cid}"
    req = urllib.request.Request(url, headers={"User-Agent": "IsadoraRadar/1.0"})
    with urllib.request.urlopen(req, timeout=20) as response: raw = response.read(1_000_000)
    root = ET.fromstring(raw)
    items = []
    for item in root.findall(f"{{{ATOM}}}entry"):
        vid = item.findtext(f"{{{YT}}}videoId")
        if not vid: continue
        group = item.find(f"{{{MEDIA}}}group")
        thumb = None
        if group is not None:
            t = group.find(f"{{{MEDIA}}}thumbnail")
            if t is not None: thumb = t.attrib.get("url")
        items.append({"id": vid, "title": item.findtext(f"{{{ATOM}}}title", "Sem título")[:500],
                      "url": f"https://www.youtube.com/watch?v={vid}", "thumbnail": thumb or f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg",
                      "publishedAt": item.findtext(f"{{{ATOM}}}published"), "channel": "IsadoraGameOverLives"})
    return items
