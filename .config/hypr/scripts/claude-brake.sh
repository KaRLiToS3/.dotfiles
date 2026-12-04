#!/usr/bin/env bash
# Freno de emergencia para la skill desktop-live de Claude Code (SUPER+Esc).
# Pulsar una vez: bloquea deskctl y corta cualquier tecleo/clic en curso.
# Pulsar otra vez: libera el freno. Solo el usuario lo libera.
# Ver ~/.dotfiles/documentation/claude-desktop-control.md

dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/claude-desk"
stop="$dir/stop"
mkdir -p "$dir"

if [[ -e "$stop" ]]; then
    rm -f "$stop"
    hyprctl notify 5 2500 0 "Freno de Claude liberado"
else
    touch "$stop"
    pkill -x wtype
    pkill -f '^ydotool (click|mousemove|key|type)'
    ydotool click 0x80 0x81 0x82 >/dev/null 2>&1   # suelta botones del ratón
    hyprctl notify 3 4000 "rgb(ff3333)" "FRENO: Claude ya no puede usar el escritorio (SUPER+Esc para liberar)"
fi

pkill -RTMIN+9 -x waybar   # refresca el indicador de Claude en waybar
