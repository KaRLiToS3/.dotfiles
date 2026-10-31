# Rediseño de Waybar: islas flotantes rojo/negro

## Problema

La barra se veía simple: mezclaba emojis (🌗 🕒 🗓️ 🌡️) con iconos de
FontAwesome y texto plano (`CPU`, `RAM`, `Apps`), cada módulo tenía colores
distintos y el CSS pedía `Fira Sans Semibold`, que no estaba instalada (caía a
Noto Sans). `group/quicklinks` estaba en la barra sin estar definido.

## Solución

Estilo de **islas flotantes**: fondo transparente (Hyprland ya aplica blur a la
capa `waybar`) y los módulos agrupados en píldoras negras con borde rojo.

| Isla | Módulos |
|---|---|
| Izquierda | logo Arch (rofi) · reproductor MPRIS (se oculta si no suena nada) |
| Centro | workspaces |
| `group/stats` | CPU · temperatura · RAM · GPU NVIDIA |
| `group/controls` | perfil ROG · inhibidor de reposo · brillo · volumen · batería |
| Sueltas | reloj (fecha y calendario en el tooltip) · tray · apagado |

Ficheros:

| Fichero | Qué hace |
|---|---|
| [`config`](../.config/waybar/config) | Layout. Márgenes laterales de 20 px = `gaps_out` de Hyprland, para que las islas se alineen con las ventanas. |
| [`modules.json`](../.config/waybar/modules.json) | Módulos con iconos Material Design de Nerd Font; los `<span color>` colorean solo el icono. Los no usados (ventana, red, bluetooth, disco…) siguen definidos al final. |
| [`style.css`](../.config/waybar/style.css) | Tema y animaciones. Colores sacados del borde activo de Hyprland (`#ff3333 → #990000`). |
| [`scripts/gpu.sh`](../.config/waybar/scripts/gpu.sh) | Uso/temperatura de la RTX 4070. |
| [`scripts/asus-profile.sh`](../.config/waybar/scripts/asus-profile.sh) | Perfil de asusd. Click: `asusctl profile next`; click derecho: ROG Control Center. |
| [`hover-bridge/`](../.config/waybar/hover-bridge/) | Módulo CFFI invisible para ajustar brillo y volumen con + y - (ver [waybar-hover-keys.md](waybar-hover-keys.md)). |

Fuente: `JetBrainsMono Nerd Font Propo` (`ttf-jetbrains-mono-nerd`). La
variante *Propo* deja los iconos con su ancho natural; los números son de ancho
fijo y la barra no "baila" al cambiar los porcentajes.

Detalles:

- **La GPU no se despierta para consultarla.** `gpu.sh` lee
  `/sys/bus/pci/devices/<dGPU>/power/runtime_status` y solo llama a
  `nvidia-smi` si ya está `active`; si no, muestra `off`. Llamar a
  `nvidia-smi` en bucle sacaría a la dGPU de D3cold y gastaría batería.
- **El perfil se lee de `/sys/firmware/acpi/platform_profile`** en vez de con
  `asusctl profile get`, para no abrir un cliente D-Bus cada 3 s. Tras el
  click se refresca al momento con `pkill -RTMIN+8 waybar` (`"signal": 8`).
- **Animaciones**: las transiciones (hover, pastilla del workspace activo que se
  estira con la curva `easeOutQuint` de Hyprland, entrada de las islas al
  arrancar) solo corren al cambiar de estado. Las infinitas (`@keyframes`) se
  reservan a alertas transitorias: batería crítica, temperatura crítica,
  workspace urgente y cargando (solo con cargador). Mientras una animación
  corre GTK redibuja la barra en cada frame, así que no se usan en estados
  normales.
- **Batería al 80 %**: con el límite de carga el estado es `Not charging`, que
  Waybar no trata como `Plugged`; hace falta `format-not-charging` para que
  salga el icono de enchufe.
- **Temperatura crítica a 90 °C** (antes 80): el i9-14900HX supera 80 °C en
  carga normal y el aviso parpadearía todo el rato.
- GTK3 no soporta `transform` en CSS: las animaciones juegan con color,
  degradados, `box-shadow`, `min-width`, márgenes y opacidad.

## wlogout (menú de apagado)

Los iconos por defecto de wlogout (`/usr/share/wlogout/icons/*.png`) son
morados y GTK3 no puede recolorear imágenes desde CSS. Se sustituyen por PNG
propios de 512 px en [`.config/wlogout/icons/`](../.config/wlogout/icons/),
generados a partir de los mismos glifos Material de Nerd Font que usa Waybar
(`md-lock_outline`, `md-logout`, `md-power_sleep`, `md-snowflake`,
`md-power`, `md-restart`): `<nombre>.png` en rojo `#ff3333` y
`<nombre>-hover.png` en blanco. En [`style.css`](../.config/wlogout/style.css)
el `:hover` cambia a la versión blanca (GTK hace el fundido) y rellena el
botón de rojo con glow.

- Las rutas son relativas (`url("icons/lock.png")`): GTK las resuelve desde la
  carpeta del CSS.
- Se usan PNG y no SVG porque GTK3 rasteriza los `url()` a su tamaño
  intrínseco antes de escalarlos.

## Comandos útiles

```bash
pkill -SIGUSR2 waybar                    # recargar config y CSS
killall waybar; waybar                   # reiniciar viendo errores en la terminal
~/.config/waybar/scripts/gpu.sh          # probar la salida JSON de un script
cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status   # estado de la dGPU
```

Validar el CSS sin arrancar Waybar (si hay errores, Waybar no arranca):

```bash
python -c "import gi; gi.require_version('Gtk','3.0'); from gi.repository import Gtk; Gtk.CssProvider().load_from_path('$HOME/.config/waybar/style.css')"
```
