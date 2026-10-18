#!/bin/sh
# Perfil de energía de asusd (Quiet / Balanced / Performance) para waybar (salida JSON).
# Se lee de sysfs en vez de `asusctl profile get` para no abrir un cliente D-Bus
# cada pocos segundos. El cambio de perfil se hace con `asusctl profile next`
# (on-click en modules.json), que luego refresca el módulo con la señal 8.

read -r profile < /sys/firmware/acpi/platform_profile 2>/dev/null

case $profile in
    quiet)       icon="󰾆" name="Quiet" ;;
    balanced)    icon="󰾅" name="Balanced" ;;
    performance) icon="󰓅" name="Performance" ;;
    *)           echo '{"text": ""}'; exit 0 ;;
esac

printf '{"text": "%s", "alt": "%s", "class": "%s", "tooltip": "Perfil: <b>%s</b>\\nClick: siguiente perfil\\nClick derecho: ROG Control Center"}\n' \
    "$icon" "$profile" "$profile" "$name"
