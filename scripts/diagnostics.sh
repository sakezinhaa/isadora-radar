#!/usr/bin/env bash
set -u
echo "== Isadora Radar diagnostics =="
echo "Quickshell: $(quickshell --version 2>&1 | head -1)"
echo "Omarchy: $(omarchy --version 2>&1 | head -1 || true)"
for tool in yt-dlp python3; do command -v "$tool" || true; done
if rg -q 'import QtQuick3D|View3D' "$(dirname -- "${BASH_SOURCE[0]}")/../components" 2>/dev/null; then echo "QtQuick3D: in use"; else echo "QtQuick3D: not used (globe uses Canvas projection to avoid the Qt 6.12 renderer crash)"; fi
systemctl --user is-active isadora-radar.service 2>&1 || true
systemctl --user --no-pager --full status isadora-radar.service 2>&1 | head -20 || true
printf '\nState files: %s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/isadora-radar"
ls -la "${XDG_STATE_HOME:-$HOME/.local/state}/isadora-radar" 2>/dev/null || true
