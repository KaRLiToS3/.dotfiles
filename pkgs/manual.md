# Manually Installed Packages

Programs installed outside of pacman/yay. Each entry needs source, install method, and why it couldn't be packaged normally.

| Name | Source | Method | Reason |
|------|--------|--------|--------|
| Claude Code | https://claude.com/claude-code | `claude install` | Versión nativa en `~/.local/bin`: se actualiza sola y no depende de la versión de Node. |
| PlatformIO (`pio`) | Extensión PlatformIO IDE de VS Code | La extensión crea `~/.platformio/penv`; enlace en `~/.local/bin/pio` | Lo instala y actualiza la extensión. |
| markitdown | PyPI | `uv tool install 'markitdown[all]'` | Herramienta de Python; uv la aísla en su propio entorno. |
