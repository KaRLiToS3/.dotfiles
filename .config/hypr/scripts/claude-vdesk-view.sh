#!/usr/bin/env bash
# SUPER+O: muestra/oculta el visor VNC del escritorio virtual de Claude (skill desktop-virtual).
# Si el escritorio virtual está encendido pero nadie abrió el visor, lo abre antes de mostrarlo,
# para que SUPER+O nunca enseñe un workspace vacío. Si no hay escritorio virtual, avisa.
# Ver ~/.dotfiles/documentation/claude-desktop-control.md

vdesk="$HOME/.claude/skills/desktop-virtual/vdesk"
num="${VDESK_DISPLAY:-99}"

# ¿El workspace especial ya está a la vista? Entonces solo ocultarlo.
if hyprctl -j monitors | grep -q '"name": *"special:claude"'; then
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("claude")' >/dev/null
    exit 0
fi

if ! systemctl --user is-active --quiet "claudevdesk${num}-xvfb.service"; then
    hyprctl notify 1 3000 0 "Claude no está usando el escritorio virtual ahora mismo"
    exit 0
fi

if ! pgrep -f "vncviewer.*127.0.0.1::$((5900 + num))" >/dev/null; then
    "$vdesk" -d "$num" view >/dev/null 2>&1
    # espera a que la ventana del visor aparezca para no mostrar el workspace vacío
    for _ in $(seq 30); do
        hyprctl clients | grep -q 'workspace: .*(special:claude)' && break
        sleep 0.1
    done
fi

hyprctl dispatch 'hl.dsp.workspace.toggle_special("claude")' >/dev/null
