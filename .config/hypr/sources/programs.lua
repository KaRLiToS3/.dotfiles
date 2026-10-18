-- Programas por defecto.
-- Módulo compartido: lo usan tanto hyprland.lua como binds.lua.

---@module 'hl'

return {
    terminal    = "alacritty",
    -- --new-window: Nautilus es de instancia única; sin él, con una ventana ya
    -- abierta puede limitarse a enfocarla (igual que su .desktop)
    fileManager = "nautilus --new-window",
    -- app_id de Wayland (hyprctl clients), no el nombre del binario. Lo usa SUPER+SHIFT+D
    fileManagerClass = "org.gnome.Nautilus",
    browser     = "brave --ozone-platform-hint=auto --enable-features=WaylandWindowDecorations",
    menu        = "wofi --show drun",
}
