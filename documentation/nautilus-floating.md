# Gestor de archivos flotante con apps de instancia única (Nautilus)

**Fecha:** 2026-10-17 · **Versión:** Hyprland 0.56.2

## Problema

`SUPER+SHIFT+D` abría nemo flotante con `nemo --name="floating-filemanager"` y
una regla que casaba esa clase. Con Nautilus no funciona:

- **GTK4 eliminó `--name`**: no hay forma de cambiar la clase al lanzarlo.
- **Nautilus es de instancia única** (GApplication por D-Bus). Si ya hay una
  ventana abierta, el `nautilus` lanzado le pide otra al proceso existente y
  sale. Por eso las reglas de `exec_cmd` (`hl.exec_cmd(cmd, { float = true })`)
  no casan: van por el PID del proceso lanzado.
- **Una regla por tag tampoco sirve**: aunque se ponga el tag en
  `window.open_early`, `float` es un efecto estático y ya se ha evaluado.

## Solución

`actions.launch_floating(cmd, class, w_ratio, h_ratio)` en
[`window_actions.lua`](../.config/hypr/sources/window_actions.lua):

1. Apunta "la próxima ventana de `class` debe flotar" (caduca a los 8 s) y
   lanza `cmd`.
2. En el evento `window.open` (ventana ya colocada y con reglas aplicadas) la
   pone flotante, la redimensiona a esa proporción del monitor y la centra,
   con dispatchers dirigidos a `address:<ventana>`.

Solo afecta a la primera ventana de esa clase: el resto se abre normal. La
ventana puede verse un instante en mosaico antes de flotar.

`programs.lua` define `fileManager` y `fileManagerClass`. Los binds lo usan en
[`binds.lua`](../.config/hypr/sources/binds.lua).

- **La clase es el app_id de Wayland, no el nombre del binario**: para Nautilus
  es `org.gnome.Nautilus`, no `nautilus`. Con la clase mal no da error, la
  ventana simplemente no flota. Se comprueba con
  `hyprctl clients -j | jq '.[].class'`.
- `fileManager = "nautilus --new-window"`, igual que su `.desktop`, para que
  `SUPER+D` abra siempre una ventana nueva.

Las carpetas se abren con Nautilus por defecto gracias a
`inode/directory=org.gnome.Nautilus.desktop` en
[`.config/mimeapps.list`](../.config/mimeapps.list). Se editó a mano porque
`xdg-mime default` reescribe el fichero con `mv` y rompería el enlace
`~/.config/mimeapps.list` → dotfiles.

## "Abrir en terminal" flotante (nautilus-open-any-terminal)

La extensión (`yay -S nautilus-open-any-terminal`, trae `nautilus-python`)
añade "Abrir en terminal" al menú contextual y el atajo `Ctrl+Alt+T` en
Nautilus. Se usa su modo `custom` para lanzar Alacritty con el título
`floating-terminal`, el mismo que `SUPER+SHIFT+Return`, así que la regla
`float-terminal` de [`window_rules.lua`](../.config/hypr/sources/window_rules.lua)
lo hace flotar (70 % × 60 %, centrado). Alacritty no es de instancia única,
así que aquí sí basta una regla estática.

La configuración vive en dconf, no en el repo:

```bash
K=com.github.stunkymonkey.nautilus-open-any-terminal
gsettings set $K terminal 'custom'
gsettings set $K custom-local-command  'alacritty --title floating-terminal --working-directory %s'
gsettings set $K custom-remote-command 'alacritty --title floating-terminal -e %s'   # sftp, admin://
```

La extensión sustituye `%s` por la ruta ya entrecomillada (`shlex.join`), así
que las carpetas con espacios funcionan. Si Nautilus estaba abierto al
instalarla, hay que cerrarlo (`nautilus -q`) para que la cargue.

Probado de punta a punta en un Hyprland anidado: `Ctrl+Alt+T` enviado a
Nautilus con `hl.dsp.send_shortcut` → Alacritty flotante, con la shell en la
carpeta de Nautilus.

## ⚠️ No usar `window.open_early` para esto

Primer intento: `float` + `resize` + `center` en `window.open_early`. Tumbó la
sesión (SIGSEGV, Hyprland volvió en modo seguro):

```
Layout::CSpace::resizeTarget(...)
Layout::CLayoutManager::resizeTarget(...)
```

En `open_early` la ventana aún no está en el layout. `resize()` desreferencia
un espacio nulo, y `float` no da error pero se ignora.

## Cómo probar cambios de Lua sin arriesgar la sesión

Hyprland puede correr **anidado** como ventana dentro de la sesión. Si se cae,
solo se cae el anidado. Así se reprodujo el fallo y se validó la solución:

```bash
# 1. Config mínima de prueba (sin autostart). Para usar módulos reales:
#    package.path = "/ruta/a/copia/?.lua;" .. package.path
#    local actions = require("sources.window_actions")

# 2. Lanzarlo flotante y pequeño desde la sesión principal
hyprctl dispatch 'hl.dsp.exec_cmd("Hyprland -c /tmp/test/hyprland.lua > /tmp/test/log 2>&1",
                  { float = true, size = {1200, 750} })'

# 3. Apuntar SIEMPRE al anidado con -i (firma nueva en `hyprctl instances`)
hyprctl -i <firma> eval 'require("sources.window_actions").launch_floating("nemo", "nemo", 0.7, 0.75)'
hyprctl -i <firma> clients -j | jq '.[] | {class, floating, size, at}'
hyprctl -i <firma> dispatch 'hl.dsp.exit()'
```

Antes de copiar a la config real, validar la copia completa sin arrancar nada:

```bash
Hyprland --verify-config -c /ruta/a/copia/hyprland.lua
```

Resultados (monitor anidado de 600×375 lógicos, 70 % × 75 % = 420×281):

| Variante | Resultado |
|---|---|
| `float`+`resize`+`center` en `open_early` | SIGSEGV (mismo backtrace que en la sesión real) |
| `float` en `open_early`, resto en `open` | No se cae, pero queda en mosaico |
| Todo en `window.open` | ✅ flotante 420×281 centrada, también con la app ya abierta |

## Tema GTK: de Colloid-Orange a Colloid-Red

Parte de que nemo desentonara era el tema: GTK usaba `Colloid-Orange-Dark`
(acento `#FF8A65`) en un setup rojo. Se cambió a `Colloid-Red-Dark` (mismo
fondo `#0F0F0F`, acento `#F44336`) en todos los sitios donde estaba:

```bash
# .config/gtk-3.0/settings.ini y .config/gtk-4.0/settings.ini → gtk-theme-name
# .config/gtk-4.0/{gtk.css,gtk-dark.css,assets} → ~/.themes/Colloid-Red-Dark/gtk-4.0/...
# ~/.config/xsettingsd/xsettingsd.conf (Net/ThemeName) y ~/.local/share/nwg-look/gsettings
gsettings set org.gnome.desktop.interface gtk-theme 'Colloid-Red-Dark'
gsettings set org.gnome.desktop.interface accent-color 'red'   # libadwaita (Nautilus)
```
