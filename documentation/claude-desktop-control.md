# Control del escritorio por Claude Code (Hyprland)

## Problema

La función "computer use" de Claude, que maneja apps de escritorio con capturas,
clics y teclado, solo existe en la app de escritorio de Claude para Windows y
macOS. En Arch + Hyprland no hay app oficial, así que Claude Code no podía
manejar apps gráficas.

## Solución

Dos skills de Claude Code, versionadas aquí y enlazadas en `~/.claude/skills/`:

| Skill | Qué hace | Estado |
|---|---|---|
| `desktop-live` | Controla la **sesión real** de Hyprland. Comparte tu ratón y teclado, así que no puedes trabajar a la vez. | hecha |
| `desktop-virtual` | Escritorio X11 virtual (`Xvfb :99`) aparte, que puedes ir revisando por VNC mientras trabajas. | hecha |

### desktop-live

| Fichero | Qué hace |
|---|---|
| [`.claude/skills/desktop-live/SKILL.md`](../.claude/skills/desktop-live/SKILL.md) | Instrucciones para Claude: reglas, bucle captura → acción → captura, comandos. |
| [`.claude/skills/desktop-live/deskctl`](../.claude/skills/desktop-live/deskctl) | Script en Python (solo stdlib) con todos los subcomandos. |
| [`.config/hypr/scripts/claude-brake.sh`](../.config/hypr/scripts/claude-brake.sh) | Freno de emergencia: activa o libera el bloqueo y corta `wtype`/`ydotool` en curso. |
| [`.config/hypr/sources/binds.lua`](../.config/hypr/sources/binds.lua) | `SUPER+Esc` → `claude-brake.sh`. |

Herramientas usadas:

- **`grim`** para las capturas: monitor, ventana o región, reducidas para que el lado largo mida 1568 px.
- **`hyprctl`** para la lista de ventanas, el foco, el workspace, lanzar apps, mover el cursor (`hl.dsp.cursor.move`) y enviar atajos a una ventana sin enfocarla (`hl.dsp.send_shortcut`).
- **`ydotool`** solo para los botones del ratón y la rueda. Mover el cursor con `ydotool --absolute` es impreciso por la aceleración, así que el cursor se mueve con Hyprland.
- **`wtype`** para escribir texto y combinaciones de teclas. `ydotool type` asume teclado US y rompe `ñ`, `@`, tildes, etc.; `wtype` sube su propio keymap y escribe cualquier carácter Unicode.

Detalles:

- **Coordenadas:** cada `shot` guarda en `$XDG_RUNTIME_DIR/claude-desk/last_shot.json` el origen y el factor de escala. `click X Y` usa píxeles de esa imagen y el script los convierte a coordenadas lógicas globales. Con `--abs` se usan coordenadas lógicas directamente.
- **Sesiones:** las acciones de entrada exigen `deskctl begin "razón"`, que muestra una notificación roja y espera 3 s. La sesión caduca tras 5 min sin acciones. `deskctl end` avisa de que Claude ha devuelto el control y **vuelve a enfocar la ventana del chat de Claude** (la terminal o app que aloja la sesión: se busca subiendo por los procesos padre de `deskctl` hasta uno que tenga ventana en Hyprland; si no se encuentra, la ventana que estaba enfocada al hacer `begin`). No lo hace si el freno está echado; `end --stay` deja el foco donde está.
- **Freno:** `SUPER+Esc` crea `$XDG_RUNTIME_DIR/claude-desk/stop`. Mientras exista, `deskctl` rechaza toda acción de entrada y Claude debe pararse y preguntar. Solo lo libera el usuario, pulsando `SUPER+Esc` otra vez.
- **Hyprland 0.57 con config Lua:** `hyprctl dispatch` ya no acepta la sintaxis antigua (`movecursor 10 10`). Hay que pasarle Lua: `hyprctl dispatch 'hl.dsp.cursor.move({ x = 10, y = 10 })'`. Ver `hyprland-lua-migration.md`.

### desktop-virtual

| Fichero | Qué hace |
|---|---|
| [`.claude/skills/desktop-virtual/SKILL.md`](../.claude/skills/desktop-virtual/SKILL.md) | Instrucciones para Claude. |
| [`.claude/skills/desktop-virtual/vdesk`](../.claude/skills/desktop-virtual/vdesk) | Script en Python (solo stdlib): arranque/parada, visor, capturas, ratón, teclado, portapapeles. |
| [`.config/hypr/sources/binds.lua`](../.config/hypr/sources/binds.lua) | `SUPER+O` → `claude-vdesk-view.sh`: muestra/oculta el workspace especial `claude`, donde vive el visor; si el escritorio virtual está encendido pero el visor no, lo abre antes; si no hay escritorio virtual, avisa con una notificación. |

Cómo está montado:

- **Unidades systemd `--user` transitorias** dentro de `claudevdesk99.slice`: `Xvfb :99` (por defecto, del tamaño del área útil del monitor, 2560×1548: el visor es la única ventana de `special:claude`, Hyprland le da justo ese hueco y se ve a escala 1:1 sin bordes negros; TigerVNC no sabe escalar), un `dbus-daemon` de sesión propio, `openbox` y `x11vnc` (solo `127.0.0.1:5999`, contraseña aleatoria en `$XDG_RUNTIME_DIR/claude-vdesk-99/vncpass`). Cada app lanzada con `vdesk launch` es otra unidad en la misma slice, así que `vdesk stop` lo cierra todo de una vez.
- **Aislamiento de la sesión real:** todo arranca con `env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE` y con X11 forzado (`GDK_BACKEND=x11`, `QT_QPA_PLATFORM=xcb`, `ELECTRON_OZONE_PLATFORM_HINT=x11`…). El D-Bus propio evita que apps GTK de instancia única (Nautilus) abran la ventana en tu sesión. El portapapeles de `:99` también es independiente.
- **`--profile NAME`** da a una app sus propios `XDG_CONFIG_HOME`/`CACHE`/`DATA`/`STATE` en `~/.local/share/claude-vdesk/profiles/NAME`, para navegadores y apps Electron que ya tengas abiertos.
- **Entrada** con `xdotool` contra `:99` y **capturas** con `magick import -window root`.
- **Visor:** TigerVNC (`vncviewer -ViewOnly -passwd …`) lanzado con `hl.dsp.exec_cmd(cmd, { workspace = "special:claude silent" })`, así que no aparece hasta que pulsas `SUPER+O`. Se abre solo con `vdesk start` y con cada `vdesk launch` si estaba cerrado (antes había que pedir `vdesk view` a mano y, si Claude no lo hacía, `SUPER+O` enseñaba un workspace vacío aunque KiCad estuviera corriendo). Con `vdesk view --interactive` puedes tomar el control (por ejemplo, para escribir una contraseña).
- **El freno `SUPER+Esc`** también bloquea `vdesk`.

Problemas encontrados:

- `x11vnc` se niega a arrancar si ve `WAYLAND_DISPLAY` o `XDG_SESSION_TYPE=wayland` ("Wayland sessions are as of now only supported via -rawfb"). El entorno del gestor systemd de usuario hereda las variables de Hyprland, de ahí el `env -u` y `XDG_SESSION_TYPE=x11`.
- RealVNC Connect también instala `/usr/bin/vncviewer`, choca con `tigervnc` y no acepta `-ViewOnly` ni `-passwd`. Se sustituyó por `tigervnc`.
- Alacritty cuenta doble cada clic de rueda que llega por XTEST. Es cosa de Alacritty, no de `vdesk`.

### Indicador en Waybar

Mientras Claude usa cualquiera de las dos skills, aparece una isla en Waybar (a la izquierda, tras el lanzador) con ✻ Claude y un botón de grabar 󰑊 que late en rojo. En reposo está oculta.

| Fichero | Qué hace |
|---|---|
| [`.config/waybar/scripts/claude-remote.sh`](../.config/waybar/scripts/claude-remote.sh) | Lee el estado y saca el JSON del módulo `custom/claude-remote`. |
| [`.config/waybar/modules.json`](../.config/waybar/modules.json) / [`style.css`](../.config/waybar/style.css) | Módulo (`signal: 9`, `interval: 5`) y animación `claude-rec`. |

- **Cuándo se enciende:** con una sesión de `deskctl` activa (`begin` hasta `end` o 5 min sin acciones), durante los 20 s siguientes a cada `deskctl shot` (Claude mirando la pantalla), o si ha habido algún comando de `vdesk` en los últimos 90 s (fichero `activity` en `$XDG_RUNTIME_DIR/claude-vdesk-N/`; `status`, `logs`, `wait` y `unview` no cuentan).
- **Al instante:** `deskctl` (`begin`, `end`, `shot`), `vdesk` (al pasar de reposo a actividad y en `stop`) y `claude-brake.sh` mandan `pkill -RTMIN+9 waybar`. El `interval` solo sirve para apagarlo cuando caduca.
- **Parpadeo:** el markup colorea el ✻ y el texto; el icono de grabar va sin color y hereda el `color` animado del CSS, así que es lo único que parpadea (la isla brilla a la vez). La animación solo existe con la clase `recording`, así que en reposo no gasta batería.
- **Click** = `claude-brake.sh` (igual que `SUPER+Esc`). Con el freno echado, la isla se queda gris con 󰏤.

## Instalación

```bash
sudo pacman -S ydotool wtype          # grim, slurp y python ya estaban
sudo pacman -S xorg-server-xvfb openbox imagemagick x11vnc xclip xorg-setxkbmap tigervnc
ln -sfn ~/.dotfiles/.claude/skills/desktop-virtual ~/.claude/skills/desktop-virtual
systemctl --user enable --now ydotool
ln -sfn ~/.dotfiles/.claude/skills/desktop-live ~/.claude/skills/desktop-live
```

`/dev/uinput` debe ser escribible por el grupo `input` (el usuario está en ese grupo). El paquete `ydotool` ya trae la regla en `/usr/lib/udev/rules.d/80-uinput.rules`, y el módulo se carga al arrancar con `/etc/modules-load.d/uinput.conf` (contenido: `uinput`).

## Comprobación

```bash
D=~/.claude/skills/desktop-live/deskctl
$D status     # brake off, ydotool daemon running
$D windows
$D shot       # imprime la ruta del PNG
```
