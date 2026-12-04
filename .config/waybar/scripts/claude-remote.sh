#!/bin/bash
# Indicador "Claude está usando el escritorio" para waybar (salida JSON).
# Lee el estado que dejan las skills desktop-live (deskctl) y desktop-virtual (vdesk);
# ambas mandan SIGRTMIN+9 a waybar al cambiar de estado, el interval solo sirve para
# que el indicador se apague solo cuando la actividad caduca.
# Ver ~/.dotfiles/documentation/claude-desktop-control.md

rt=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
desk=$rt/claude-desk
now=$(date +%s)

LIVE_TIMEOUT=300   # = SESSION_IDLE_TIMEOUT de deskctl
LOOK_TIMEOUT=20    # una captura de la pantalla real cuenta como "mirando" durante 20 s
VIRT_TIMEOUT=90    # sin comandos de vdesk durante 90 s = Claude ya no lo está usando

age() { local t; t=$(stat -c %Y "$1" 2>/dev/null) || { echo 999999; return; }; echo $((now - t)); }

mode="" reason=""
if (( $(age "$desk/session.json") <= LIVE_TIMEOUT )); then
    mode=control
    reason=$(jq -r '.reason // empty' "$desk/session.json" 2>/dev/null)
elif (( $(age "$desk/last_shot.json") <= LOOK_TIMEOUT )); then
    mode=look
fi

virt=()
for d in "$rt"/claude-vdesk-*/; do
    n=${d%/}; n=${n##*-}
    [[ -S /tmp/.X11-unix/X$n ]] || continue
    (( $(age "$d/activity") <= VIRT_TIMEOUT )) && virt+=(":$n")
done

if [[ -z $mode && ${#virt[@]} -eq 0 ]]; then
    echo '{"text": "", "class": "idle"}'   # texto vacío: waybar oculta el módulo
    exit 0
fi

# Solo el icono de grabar va sin color propio: así toma el color animado del CSS
logo="<span color='#d97757' size='135%' rise='-1pt'>✻</span>"
if [[ -e $desk/stop ]]; then
    text="$logo <span color='#e6e6e6'>Claude</span> <span color='#7a7a7a'>󰏤</span>"
    class=braked
    tip="<b>Freno echado</b>: Claude no puede tocar el escritorio\nClick o SUPER+Esc: liberar el freno"
else
    text="$logo <span color='#e6e6e6'>Claude</span> 󰑊"
    class=recording
    case $mode in
        control) tip="<b>Claude está controlando tu escritorio</b>" ;;
        look)    tip="<b>Claude está mirando tu pantalla</b>" ;;
        *)       tip="" ;;
    esac
    if [[ -n $reason ]]; then
        reason=${reason//&/&amp;}; reason=${reason//</&lt;}; reason=${reason//>/&gt;}
        tip+="\n<i>$reason</i>"
    fi
    if (( ${#virt[@]} )); then
        [[ -n $tip ]] && tip+="\n"
        tip+="<b>Claude está usando el escritorio virtual</b> ${virt[*]}\nSUPER+O: verlo"
    fi
    tip+="\n\nClick o SUPER+Esc: freno de emergencia"
fi

jq -cn --arg text "$text" --arg tip "$tip" --arg class "$class" --arg alt "${mode:-virtual}" \
    '{text: $text, tooltip: ($tip | gsub("\\\\n"; "\n")), class: [$class, $alt], alt: $alt}'
