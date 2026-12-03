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
| `desktop-virtual` | Escritorio X11 virtual (`Xvfb :99`) aparte, que puedes ir revisando por VNC mientras trabajas. | pendiente |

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
- **Sesiones:** las acciones de entrada exigen `deskctl begin "razón"`, que muestra una notificación roja y espera 3 s. La sesión caduca tras 5 min sin acciones. `deskctl end` avisa de que Claude ha devuelto el control.
- **Freno:** `SUPER+Esc` crea `$XDG_RUNTIME_DIR/claude-desk/stop`. Mientras exista, `deskctl` rechaza toda acción de entrada y Claude debe pararse y preguntar. Solo lo libera el usuario, pulsando `SUPER+Esc` otra vez.
- **Hyprland 0.57 con config Lua:** `hyprctl dispatch` ya no acepta la sintaxis antigua (`movecursor 10 10`). Hay que pasarle Lua: `hyprctl dispatch 'hl.dsp.cursor.move({ x = 10, y = 10 })'`. Ver `hyprland-lua-migration.md`.

## Instalación

```bash
sudo pacman -S ydotool wtype          # grim, slurp y python ya estaban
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
