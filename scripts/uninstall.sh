#!/usr/bin/env bash
set -euo pipefail
ID=community.isadora-radar
DEST="${HOME}/.config/omarchy/plugins/${ID}"
systemctl --user disable --now isadora-radar.service 2>/dev/null || true
rm -f "${HOME}/.config/systemd/user/isadora-radar.service"
systemctl --user daemon-reload 2>/dev/null || true
if command -v omarchy >/dev/null 2>&1; then omarchy plugin disable "$ID" || true; fi
if [[ -d "$DEST" ]]; then rm -rf -- "$DEST"; fi
HYPR_MODULE="${HOME}/.config/hypr/isadora-radar.lua"
HYPRLAND_CONFIG="${HOME}/.config/hypr/hyprland.lua"
if [[ -f "$HYPR_MODULE" && ! -L "$HYPR_MODULE" ]] && rg -F -q -- '-- Isadora Radar Glassmorphism notifications:' "$HYPR_MODULE"; then
  changed="no"
  if [[ -f "$HYPRLAND_CONFIG" && ! -L "$HYPRLAND_CONFIG" ]]; then
    if HYPRLAND_CONFIG="$HYPRLAND_CONFIG" python3 - <<'PY'
import os
import shutil
from datetime import datetime
from pathlib import Path

path = Path(os.environ["HYPRLAND_CONFIG"])
text = path.read_text(encoding="utf-8")
lines = text.splitlines(keepends=True)
kept = []
changed = False
i = 0
while i < len(lines):
    line = lines[i].rstrip("\r\n")
    if line == "-- BEGIN Isadora Radar managed blur import":
        end = i + 1
        while end < len(lines) and lines[end].rstrip("\r\n") != "-- END Isadora Radar managed blur import":
            end += 1
        if end < len(lines):
            i = end + 1
            changed = True
            continue
    # Compatibility with the exact two-line block created by the old installer.
    if (line == "-- Glass blur scoped to Isadora Radar notifications."
            and i + 1 < len(lines)
            and lines[i + 1].rstrip("\r\n") == 'require("hypr.isadora-radar")'):
        i += 2
        changed = True
        continue
    kept.append(lines[i])
    i += 1

if changed:
    backup_dir = Path.home() / ".local/state/isadora-radar/hyprland-backups"
    backup_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        backup_dir.chmod(0o700)
    except OSError:
        pass
    backup = backup_dir / f"hyprland.lua.before-uninstall-{datetime.now().strftime('%Y%m%d-%H%M%S')}-{os.getpid()}.bak"
    shutil.copy2(path, backup)
    path.write_text("".join(kept), encoding="utf-8")
    print(f"Backup do Hyprland salvo em {backup}")
    raise SystemExit(0)
raise SystemExit(1)
PY
    then
      changed="yes"
    fi
  fi

  # Keep the module if an unmarked, user-owned require still points to it.
  if [[ -f "$HYPRLAND_CONFIG" ]] && ! rg -F -x -q 'require("hypr.isadora-radar")' "$HYPRLAND_CONFIG"; then
    rm -f -- "$HYPR_MODULE"
    if command -v hyprctl >/dev/null 2>&1; then hyprctl reload || true; fi
  elif [[ ! -f "$HYPRLAND_CONFIG" ]]; then
    rm -f -- "$HYPR_MODULE"
  else
    echo "A configuração ainda referencia hypr.isadora-radar; módulo preservado para não quebrar a configuração do usuário."
  fi
fi
echo "Plugin e serviço removidos. Estado e configurações foram preservados em ~/.local/state/isadora-radar."
echo "Para apagar esses dados: rm -rf ~/.local/state/isadora-radar"
