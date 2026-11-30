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
if [[ -f "$HYPR_MODULE" ]] && rg -q '^-- Isadora Radar Glassmorphism notifications:' "$HYPR_MODULE"; then
  rm -f -- "$HYPR_MODULE"
  HYPRLAND_CONFIG="${HOME}/.config/hypr/hyprland.lua" python3 - <<'PY'
import os
from pathlib import Path
path = Path(os.environ["HYPRLAND_CONFIG"])
if path.exists():
    lines = path.read_text(encoding="utf-8").splitlines()
    lines = [line for line in lines if line.strip() not in {
        '-- Glass blur scoped to Isadora Radar notifications.',
        'require("hypr.isadora-radar")',
    }]
    path.write_text("\n".join(lines).rstrip() + "\n", encoding="utf-8")
PY
  if command -v hyprctl >/dev/null 2>&1; then hyprctl reload || true; fi
fi
echo "Plugin e serviço removidos. Estado e configurações foram preservados em ~/.local/state/isadora-radar."
echo "Para apagar esses dados: rm -rf ~/.local/state/isadora-radar"
