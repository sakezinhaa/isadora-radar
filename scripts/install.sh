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
enable_blur="no"
case "${ISADORA_ENABLE_HYPR_BLUR:-}" in
  1|[Yy]|[Yy][Ee][Ss]|[Ss]|[Ss][Ii][Mm]) enable_blur="yes" ;;
  0|[Nn]|[Nn][Oo]) enable_blur="no" ;;
  *)
    if [[ -t 0 ]]; then
      if read -r -p "Deseja habilitar o blur personalizado do Isadora Radar no Hyprland? [s/N] " answer; then
        case "$answer" in 1|[Yy]|[Yy][Ee][Ss]|[Ss]|[Ss][Ii][Mm]) enable_blur="yes" ;; esac
      fi
    fi
    ;;
esac

if [[ "$enable_blur" == "yes" ]]; then
  HYPR_DIR="${HOME}/.config/hypr"
  HYPRLAND_CONFIG="$HYPR_DIR/hyprland.lua"
  HYPR_MODULE="$HYPR_DIR/isadora-radar.lua"
  MODULE_MARKER="-- Isadora Radar Glassmorphism notifications:"
  IMPORT_LINE='require("hypr.isadora-radar")'
  IMPORT_BEGIN="-- BEGIN Isadora Radar managed blur import"
  IMPORT_END="-- END Isadora Radar managed blur import"

  if [[ ! -f "$HYPRLAND_CONFIG" ]]; then
    echo "Blur não habilitado: $HYPRLAND_CONFIG não existe; nenhuma configuração Hyprland foi alterada."
  elif [[ -L "$HYPRLAND_CONFIG" ]]; then
    echo "Blur não habilitado: $HYPRLAND_CONFIG é um link simbólico; por segurança, nenhuma configuração Hyprland foi alterada." >&2
  elif [[ -L "$HYPR_MODULE" ]]; then
    echo "Blur não habilitado: $HYPR_MODULE é um link simbólico; arquivo preservado." >&2
  elif [[ -e "$HYPR_MODULE" ]] && ! rg -F -q -- "$MODULE_MARKER" "$HYPR_MODULE"; then
    echo "Blur não habilitado: $HYPR_MODULE já existe e não pertence ao Isadora Radar; arquivo preservado." >&2
  else
    mkdir -p "$HYPR_DIR"
    module_created="no"
    if [[ ! -e "$HYPR_MODULE" ]]; then
      # noclobber prevents replacing a file created concurrently by the user.
      if (set -o noclobber; cat "$DEST/scripts/hyprland-layer-rule.lua" > "$HYPR_MODULE") 2>/dev/null; then
        chmod 600 "$HYPR_MODULE"
        module_created="yes"
      else
        echo "Blur não habilitado: não foi possível criar $HYPR_MODULE sem sobrescrever um arquivo existente." >&2
      fi
    fi

    if [[ -f "$HYPR_MODULE" ]] && rg -F -q -- "$MODULE_MARKER" "$HYPR_MODULE"; then
      if ! rg -F -x -q "$IMPORT_LINE" "$HYPRLAND_CONFIG"; then
        backup_dir="${HOME}/.local/state/isadora-radar/hyprland-backups"
        mkdir -p "$backup_dir"
        chmod 700 "$backup_dir"
        backup="$backup_dir/hyprland.lua.before-install-$(date +%Y%m%d-%H%M%S)-$$.bak"
        cp -p -- "$HYPRLAND_CONFIG" "$backup"
        {
          if [[ -s "$HYPRLAND_CONFIG" ]]; then
            [[ "$(tail -c 1 "$HYPRLAND_CONFIG" | wc -l)" -gt 0 ]] || printf '\n'
            printf '\n'
          fi
          printf '%s\n-- Glass blur scoped to Isadora Radar notifications.\n%s\n%s\n' \
            "$IMPORT_BEGIN" "$IMPORT_LINE" "$IMPORT_END"
        } >> "$HYPRLAND_CONFIG"
        echo "Backup do Hyprland salvo em $backup"
        if command -v hyprctl >/dev/null 2>&1; then hyprctl reload; fi
      else
        echo "A referência do Isadora Radar já existe; nenhuma linha duplicada foi adicionada."
      fi
      [[ "$module_created" == "yes" ]] && echo "Módulo de blur personalizado instalado."
    fi
  fi
else
  echo "Blur personalizado não habilitado; a configuração do Hyprland foi preservada."
fi
systemctl --user daemon-reload
systemctl --user enable --now isadora-radar.service
# The running shell discovers plugin folders at startup or via this IPC call.
# Rescan before enable so a freshly copied local plugin is in its registry.
omarchy-shell shell rescanPlugins
omarchy plugin enable community.isadora-radar
echo "Plugin instalado e habilitado em $DEST"
echo "Reinicie o shell se o widget ainda não aparecer: omarchy restart shell"
