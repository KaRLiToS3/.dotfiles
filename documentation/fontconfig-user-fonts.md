# Fuentes de usuario tras fontconfig 2.19

**Fecha:** 2026-12-30 · **Versión:** fontconfig 2:2.19.0-1

## Problema

Tras actualizar, Alacritty mostraba el texto con las letras mal espaciadas.
fontconfig 2.19 ya no busca en `~/.fonts`, donde estaba `MesloLGS NF`, y la
sustituía por Noto Sans, que no es monoespaciada.

## Solución

Enlazar las fuentes en `~/.local/share/fonts` y abrir una terminal nueva:

```bash
mkdir -p ~/.local/share/fonts
ln -sf ~/.dotfiles/.fonts/* ~/.local/share/fonts/
fc-match "MesloLGS NF"   # debe responder MesloLGS NF, no Noto Sans
```

[`postInstall.sh`](../install/postInstall.sh) ya lo hace en instalaciones nuevas.

⚠️ No mover las fuentes a `.dotfiles/.local/share/fonts`: el bucle de enlaces de
`postInstall.sh` borraría `~/.local/share` entero para enlazarlo.
