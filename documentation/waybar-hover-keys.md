# Waybar: + y - sobre brillo y volumen

**Date:** 2026-10-31
**Versiones:** Hyprland 0.56.2, waybar-git 0.15.0.r1004

## Qué hace

Con el ratón sobre el brillo o el volumen, `+` y `-` (también los del teclado
numérico) ajustan ese valor:

| Acción | Efecto |
| --- | --- |
| Toque | ±1 |
| Mantener | ±1 cada 150 ms (empieza a los 400 ms) |
| Mantener 2 s | ±5 cada 200 ms |

El dial de brillo (rueda y `+`/`-`) no baja de 1: `brightnessctl -n1`, sin el
cual `1%-` llega a 0 y el panel se queda a oscuras. F5 y `XF86MonBrightnessDown`
no pasan por el dial y sí pueden llegar a 0.

Fuera de esos módulos `+` y `-` llegan a la ventana con normalidad. Durante el
hover solo se capturan esas dos teclas: el resto y los atajos siguen funcionando.

## Problema

Waybar no recibe teclado (`KEYBOARD_MODE_NONE`) ni tiene opción `on-hover`, y no
expone la posición de los módulos, que además cambia con el ancho del texto.

## Solución

El estado que hace falta ya existe: Waybar pone `GTK_STATE_FLAG_PRELIGHT` en la
etiqueta del módulo al entrar el ratón, y es lo que dispara `#backlight:hover` en
el CSS. Pero solo se ve dentro del proceso, y el CSS no puede ejecutar nada.

1. [`hover-bridge`](../.config/waybar/hover-bridge/hover-bridge.c): módulo CFFI
   invisible que escucha `state-flags-changed` y llama a `waybar_hover(módulo, estado)`
   por el socket de Hyprland (equivale a `hyprctl eval`).
2. [`waybar_dials.lua`](../.config/hypr/sources/waybar_dials.lua): activa los binds
   solo mientras el módulo bajo el ratón sea ajustable y lleva la repetición con un
   `hl.timer`.

Los tiempos son constantes al principio de `waybar_dials.lua`. Para añadir otro
módulo basta con una entrada en `dials`; hover-bridge ya avisa de todos.

## Detalles

- **El `.so` no se versiona**: lo compila `install/postInstall.sh` (o `make`).
  Si falta, Waybar solo avisa y `+`/`-` no hacen nada especial.
- **`module_path` es absoluto**: va directo a `dlopen`, sin expandir `~`.
- **Tras recompilar hay que reiniciar Waybar**: `SIGUSR2` no basta, Waybar no hace
  `dlclose` y seguiría con el código anterior.
- **`set_timeout` solo afecta al siguiente disparo** de un timer `repeat`; luego
  vuelve al periodo de creación. Por eso se fija en cada tick.
- **El aviso espera la respuesta de Hyprland** para conservar el orden al pasar de
  un módulo a otro. Con `hyprctl` en segundo plano podrían llegar cambiados y dejar
  `+`/`-` capturadas.
- **Si Waybar muere con el ratón encima** nadie avisa de la salida: `layer.closed`
  desactiva los binds.

## Probarlo sin tocar el teclado

- `wtype` **no sirve**: usa un keymap propio con códigos secuenciales y Hyprland
  resuelve los binds con el layout `es`, así que no reproduce la tecla `+` real
  (el código 1 es Escape). Hace falta un teclado virtual con el keymap `es` y los
  códigos reales: 27 para `+`, 53 para `-`.
- `hl.dsp.cursor.move` **no genera movimiento dentro de una misma superficie**: el
  hover no cambia entre módulos. Hay que usar un puntero virtual
  (`wlr-virtual-pointer`).
- Al subir el puntero hacia la barra `follow_mouse` puede dar el foco a otra
  ventana; las teclas irían a ella.

## Comandos útiles

```bash
make -C ~/.config/waybar/hover-bridge    # compilar
killall waybar; waybar                   # reiniciar viendo errores en la terminal
grep -c hover-bridge /proc/$(pgrep -x waybar)/maps   # ¿está cargado?
```
