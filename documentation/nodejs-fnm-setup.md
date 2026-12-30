# Node.js con fnm

**Actualizado:** 2026-12-30

Node se gestiona solo con `fnm`, que guarda las versiones en
`~/.local/share/fnm/` (sin sudo). No hace falta `nodejs` ni `npm` de pacman:
cada Node de fnm trae su propio `npm` y `npx`.

```bash
sudo pacman -S fnm
fnm install --lts
fnm default lts-latest
```

[`.zsh/fnm.zsh`](../.zsh/fnm.zsh) lo carga en cada terminal, y `--use-on-cd`
cambia de versión al entrar en una carpeta con `.node-version`.

- Los paquetes de `npm install -g` son de **cada versión** de Node.
- Fuera de zsh (servicios, scripts del sistema) no existe `node`.
- Claude Code ya no se instala con npm, sino con `claude install`
  (ver [`pkgs/manual.md`](../pkgs/manual.md)).
