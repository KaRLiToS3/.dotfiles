#!/bin/bash
# Uso y temperatura de la dGPU NVIDIA para waybar (salida JSON).
# Si la dGPU está suspendida (runtime PM / D3cold) NO se llama a nvidia-smi:
# hacerlo la despertaría y en batería costaría varios W.

icon_on="<span color='#ff3333'>󰢮</span>"
icon_off="<span color='#7a7a7a'>󰢮</span>"

for d in /sys/bus/pci/devices/*; do
    [ "$(<"$d/vendor")" = 0x10de ] || continue
    case $(<"$d/class") in 0x03*) dev=$d; break ;; esac
done

# Sin dGPU NVIDIA: texto vacío oculta el módulo
[ -n "$dev" ] || { echo '{"text": ""}'; exit 0; }

if [ "$(<"$dev/power/runtime_status")" != active ]; then
    printf '{"text": "%s off", "class": "suspended", "tooltip": "dGPU en reposo (D3cold)\\nNo se consulta para no despertarla"}\n' "$icon_off"
    exit 0
fi

IFS=',' read -r util temp mem_used mem_total power name < <(
    nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,name \
               --format=csv,noheader,nounits 2>/dev/null)

util=${util// /} temp=${temp// /} mem_used=${mem_used// /} mem_total=${mem_total// /} power=${power// /}
name=${name# }

[ -n "$util" ] || { printf '{"text": "%s ?", "class": "error", "tooltip": "nvidia-smi no responde"}\n' "$icon_off"; exit 0; }

class=active
[ "$temp" -ge 85 ] 2>/dev/null && class=hot

printf '{"text": "%s %s%% %s°", "class": "%s", "tooltip": "<b>%s</b>\\nUso: %s%%\\nTemperatura: %s °C\\nVRAM: %s / %s MiB\\nConsumo: %s W"}\n' \
    "$icon_on" "$util" "$temp" "$class" "$name" "$util" "$temp" "$mem_used" "$mem_total" "$power"
