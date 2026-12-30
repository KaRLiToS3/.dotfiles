# Manually Installed Packages

Programs installed outside of pacman/yay. Each entry needs source, install method, and why it couldn't be packaged normally.

| Name | Source | Method | Reason |
|------|--------|--------|--------|
| Claude Code | https://claude.com/claude-code | `claude install` | Versión nativa en `~/.local/bin`: se actualiza sola y no depende de la versión de Node. |
| PlatformIO (`pio`) | Extensión PlatformIO IDE de VS Code | La extensión crea `~/.platformio/penv`; enlace en `~/.local/bin/pio` | Lo instala y actualiza la extensión. |
| markitdown | PyPI | `uv tool install --managed-python --python 3.14 'markitdown[all]>=0.1.5'` | Herramienta de Python; uv la aísla en su propio entorno. Con Python 3.15, sin fijar versión, instala la 0.0.2 porque `onnxruntime` aún no lo soporta. |
| whisper | PyPI (`openai-whisper`) | `uv tool install openai-whisper` | Transcribe audio; la usa la skill `markitdown`. En uv no llena el sistema de dependencias. Ocupa 5,6 GB (PyTorch con CUDA). |
