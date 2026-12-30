# Compilación en paralelo con makepkg/yay

**Fecha:** 2026-12-30

## Problema

Los paquetes de AUR que usan `make` compilaban en un solo hilo de los 32
disponibles, porque `MAKEFLAGS` viene comentado en `/etc/makepkg.conf`. Se notó
con `nodejs-lts-iron`, que compila V8 entero.

## Solución

[`.config/pacman/makepkg.conf`](../.config/pacman/makepkg.conf) define
`MAKEFLAGS="-j16"`. makepkg lo carga después de `/etc/makepkg.conf`, así que
tiene prioridad y no hace falta versionar el fichero del sistema.

```bash
ln -s ~/.dotfiles/.config/pacman ~/.config/pacman
```

Son 16 hilos y no 32 para no agotar los 30 GB de RAM con proyectos grandes de
C++. Para cambiarlo solo una vez: `MAKEFLAGS="-j8" yay -S <paquete>`.

## Paquetes `-debug`

El mismo fichero añade `OPTIONS+=(!debug)`. Arch activa `debug` por defecto y
cada paquete de AUR generaba otro `-debug`; entre 12 ocupaban casi 2 GB.
