-- + y - ajustan el módulo de Waybar que tiene el ratón encima (brillo, volumen).
-- Un toque: ±1. Mantenida: ±1 lento y, a los 2 s, ±5.
--
-- Waybar no recibe teclado, así que las teclas se capturan aquí. hover-bridge
-- (.config/waybar/hover-bridge/) llama a waybar_hover() cuando un módulo gana o
-- pierde el :hover, y los binds solo están activos mientras tanto: fuera de ahí
-- + y - llegan a la ventana con normalidad.

---@module 'hl'

-- Para añadir un módulo basta con una entrada aquí (la clave es su #id de CSS).
local dials = {
    backlight = {
        -- -n1: el brillo no baja de 1 (con 0 el panel se queda a oscuras)
        up   = "brightnessctl -q -n1 set %d%%+",
        down = "brightnessctl -q -n1 set %d%%-",
    },
    pulseaudio = {
        up   = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ %d%%+",
        down = "wpctl set-volume @DEFAULT_AUDIO_SINK@ %d%%-",
    },
}

local keys = { plus = "up", KP_Add = "up", minus = "down", KP_Subtract = "down" }

local REPEAT_DELAY_MS = 400 -- Soltar antes de esto cuenta como un solo toque
local SLOW_PERIOD_MS  = 150
local FAST_AFTER_MS   = 2000
local FAST_PERIOD_MS  = 200
local FAST_STEP       = 5

local hovered = nil -- módulo bajo el ratón
local held    = nil -- { command, elapsed } mientras hay una tecla mantenida
local binds   = {}
local repeater

local function step(amount)
    hl.exec_cmd(held.command:format(amount))
end

local function stop_repeat()
    held = nil
    repeater:set_enabled(false)
end

repeater = hl.timer(function()
    local fast   = held.elapsed >= FAST_AFTER_MS
    local period = fast and FAST_PERIOD_MS or SLOW_PERIOD_MS

    step(fast and FAST_STEP or 1)
    held.elapsed = held.elapsed + period

    -- set_timeout solo afecta al siguiente disparo: luego vuelve al de creación
    repeater:set_timeout(period)
end, { timeout = REPEAT_DELAY_MS, type = "repeat" })

for key, direction in pairs(keys) do
    table.insert(binds, hl.bind(key, function()
        held = { command = dials[hovered][direction], elapsed = REPEAT_DELAY_MS }
        step(1)
        repeater:set_timeout(REPEAT_DELAY_MS)
        repeater:set_enabled(true)
    end))

    -- ignore_mods: si se pulsa SHIFT antes de soltar, el timer no debe quedar en marcha
    table.insert(binds, hl.bind(key, stop_repeat, { release = true, locked = true, ignore_mods = true }))
end

local function set_hovered(module)
    hovered = module
    stop_repeat()

    for _, bind in ipairs(binds) do
        bind:set_enabled(module ~= nil)
    end
end

set_hovered(nil)

-- Global: se llama desde hover-bridge por el socket de Hyprland
function waybar_hover(module, active)
    if active and dials[module] then
        set_hovered(module)
    elseif not active and hovered == module then
        set_hovered(nil)
    end
end

-- Si Waybar muere o se recarga con el ratón encima, nadie avisa de la salida y
-- + y - seguirían capturadas.
hl.on("layer.closed", function(layer)
    if layer.namespace == "waybar" then
        set_hovered(nil)
    end
end)
