#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${HOME}/.config/omarchy/plugins/community.isadora-radar"
if ! command -v omarchy >/dev/null 2>&1; then echo "Omarchy não foi encontrado." >&2; exit 1; fi
if ! command -v yt-dlp >/dev/null 2>&1; then echo "Instale yt-dlp (pacman -S yt-dlp) e execute novamente." >&2; exit 1; fi
mkdir -p "$(dirname "$DEST")"
if [[ ! -s "$ROOT/data/timezone-boundaries.json" ]]; then
  python3 "$ROOT/data/build_timezone_boundaries.py"
fi
if [[ -e "$DEST" && "$ROOT" != "$DEST" ]]; then
  backup_dir="${HOME}/.local/state/isadora-radar/install-backups"
  mkdir -p "$backup_dir"
  backup="${backup_dir}/community.isadora-radar-$(date +%Y%m%d-%H%M%S)"
  mv "$DEST" "$backup"
  echo "Instalação anterior guardada em $backup"
fi
mkdir -p "$DEST"
cp -a "$ROOT/manifest.json" "$ROOT/BarWidget.qml" "$ROOT/Panel.qml" "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/backend" "$ROOT/components" "$ROOT/services" "$ROOT/data" "$ROOT/scripts" "$ROOT/systemd" "$DEST/"
find "$DEST" -type d -name __pycache__ -prune -exec rm -rf -- {} +
chmod 700 "$DEST"
mkdir -p "$HOME/.config/systemd/user" "$HOME/.local/state/isadora-radar"
chmod 700 "$HOME/.local/state/isadora-radar"
cp "$DEST/systemd/isadora-radar.service" "$HOME/.config/systemd/user/isadora-radar.service"
chmod 644 "$HOME/.config/systemd/user/isadora-radar.service"
if [[ -f "$HOME/.config/hypr/hyprland.lua" ]]; then
  cp "$DEST/scripts/hyprland-layer-rule.lua" "$HOME/.config/hypr/isadora-radar.lua"
  chmod 600 "$HOME/.config/hypr/isadora-radar.lua"
  HYPRLAND_CONFIG="$HOME/.config/hypr/hyprland.lua" python3 - <<'PY'
import os
from pathlib import Path
path = Path(os.environ["HYPRLAND_CONFIG"])
text = path.read_text(encoding="utf-8")
line = 'require("hypr.isadora-radar")'
if line not in text:
    path.write_text(text.rstrip() + "\n\n-- Glass blur scoped to Isadora Radar notifications.\n" + line + "\n", encoding="utf-8")
PY
  if command -v hyprctl >/dev/null 2>&1; then hyprctl reload; fi
fi
systemctl --user daemon-reload
systemctl --user enable --now isadora-radar.service
# The running shell discovers plugin folders at startup or via this IPC call.
# Rescan before enable so a freshly copied local plugin is in its registry.
omarchy-shell shell rescanPlugins
omarchy plugin enable community.isadora-radar
echo "Plugin instalado e habilitado em $DEST"
echo "Reinicie o shell se o widget ainda não aparecer: omarchy restart shell"
