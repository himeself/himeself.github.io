-- particle.lua — spawn particles on the entity you hit.
-- Exposes a GUI toggle for EVERY built-in shape and a GUI option for EVERY key of the particle
-- options table. The opts table is rebuilt live on each spawn, so changing an option applies at once.
--
-- API used: particles.shape_world(name, x, y, z, opts)   (3D world space, coords in blocks)

local module_name = "particles"

-- every built-in shape (each gets its own on/off toggle below)
local shapes = {
    "circle", "square", "triangle", "diamond", "star", "heart", "cross",
    "ring", "spiral", "helix", "hexagon", "crescent", "burst",
}

local rend = false
local x, y, z

local function opt(name) return module_manager.option(module_name, name) end

-- compose the animation string ("fade,scale,quad") from the three animation toggles
local function build_animation()
    local a = {}
    if opt("anim-fade")  then a[#a + 1] = "fade"  end
    if opt("anim-scale") then a[#a + 1] = "scale" end
    if opt("anim-quad")  then a[#a + 1] = "quad"  end
    return table.concat(a, ",")
end

-- build a FULL options table (every supported key) from the current GUI option values
local function build_opts(outline)
    local o = {
        color          = { opt("color-r"), opt("color-g"), opt("color-b"), opt("color-a") },
        size           = opt("size"),            -- radius in blocks
        life           = opt("life"),            -- seconds alive
        count          = opt("count"),           -- particles per spawn
        velocity       = { opt("vel-x"), opt("vel-y"), opt("vel-z") },  -- blocks/sec
        spread         = opt("spread"),          -- random speed added per particle
        gravity        = opt("gravity"),         -- blocks/sec^2 on vy (- = down)
        jitter         = opt("jitter"),          -- random spawn offset (blocks)
        fade           = opt("fade"),            -- linear alpha fade over life
        rot_speed      = opt("rot-speed"),       -- spin speed (deg/sec)
        rot_axis       = { opt("axis-x"), opt("axis-y"), opt("axis-z") },  -- 3D spin axis
        line_thickness = opt("line-thickness"),  -- outline / curve thickness (px)
        animation      = build_animation(),      -- start+end ease
        animation_time = opt("anim-time"),       -- length of each ease window (sec)
        glow           = opt("glow"),            -- additive bloom halo intensity (0 = off)
        outline        = outline,                -- filled pass = false, outline pass = true
    }
    -- rotation: random by default, or a fixed start angle when "random-rotation" is off
    if not opt("random-rotation") then o.rotation = opt("rotation") end
    return o
end

local function spawn()
    if not (rend and x) then return end
    local yo         = opt("offset")
    local do_fill    = opt("fill")
    local do_outline = opt("outline")
    for _, name in ipairs(shapes) do
        if opt(name) then
            if do_fill    then particles.shape_world(name, x, y + yo, z, build_opts(false)) end
            if do_outline then particles.shape_world(name, x, y + yo, z, build_opts(true))  end
        end
    end
    rend = false
end

module_manager.register(module_name, {
    on_enable = function()
        rend = false
    end,
    on_render_screen = function(screen)
        spawn()
    end,
    on_send_packet = function(event)
        -- activation 1: when YOU attack an entity (C02 use-entity, action 2 = ATTACK)
        if event.packet_id == 0x02 and event.action == 2 and opt("activation") == 1 then
            x, y, z = world.render_position(event.entity_id)
            rend = true
        end
    end,
    on_receive_packet = function(event)
        -- activation 2: when an entity plays the "hurt" status (S1A entity-status 2)
        if event.packet_id == 0x1A and event.entity_status == 2 and opt("activation") == 2 then
            x, y, z = world.render_position(event.entity_id)
            rend = true
        end
    end,
})

-- ── shape toggles (one per built-in shape) ─────────────────────────────────────────────────────
module_manager.register_boolean(module_name, "circle",   false)
module_manager.register_boolean(module_name, "square",   false)
module_manager.register_boolean(module_name, "triangle", false)
module_manager.register_boolean(module_name, "diamond",  false)
module_manager.register_boolean(module_name, "star",     false)
module_manager.register_boolean(module_name, "heart",    true)
module_manager.register_boolean(module_name, "cross",    false)
module_manager.register_boolean(module_name, "ring",     false)
module_manager.register_boolean(module_name, "spiral",   false)
module_manager.register_boolean(module_name, "helix",    false)
module_manager.register_boolean(module_name, "hexagon",  false)
module_manager.register_boolean(module_name, "crescent", true)
module_manager.register_boolean(module_name, "burst",    false)

-- ── trigger / render passes ────────────────────────────────────────────────────────────────────
module_manager.register_number (module_name, "activation", 1, 2, 1)   -- 1 = on your hit, 2 = on hurt status
module_manager.register_number (module_name, "offset", 0.01, 2.01, 1.01)      -- y offset (blocks) above the entity pos
module_manager.register_boolean(module_name, "fill",    true)         -- draw the filled pass
module_manager.register_boolean(module_name, "outline", true)         -- draw the outline pass

-- ── colour (r,g,b,a 0-255) ─────────────────────────────────────────────────────────────────────
module_manager.register_number(module_name, "color-r", 0, 255, 103)
module_manager.register_number(module_name, "color-g", 0, 255, 61)
module_manager.register_number(module_name, "color-b", 0, 255, 162)
module_manager.register_number(module_name, "color-a", 0, 255, 255)

-- ── motion / lifetime ──────────────────────────────────────────────────────────────────────────
module_manager.register_number(module_name, "size",    0.01, 3, 0.1)
module_manager.register_number(module_name, "life",    0.1,  5, 0.6)
module_manager.register_number(module_name, "count",   1,   30, 5)
module_manager.register_number(module_name, "spread",  0,   20, 4)
module_manager.register_number(module_name, "gravity", -15, 15, -3)
module_manager.register_number(module_name, "jitter",  0,    3, 0)
module_manager.register_number(module_name, "vel-x",  -15,  15, 0)
module_manager.register_number(module_name, "vel-y",  -15,  15, 0)
module_manager.register_number(module_name, "vel-z",  -15,  15, 0)

-- ── rotation (spin axis + angle) ───────────────────────────────────────────────────────────────
module_manager.register_number (module_name, "rot-speed", 0, 360, 90)
module_manager.register_number (module_name, "axis-x",   -1,   1, 0)
module_manager.register_number (module_name, "axis-y",   -1,   1, 1)
module_manager.register_number (module_name, "axis-z",   -1,   1, 0)
module_manager.register_boolean(module_name, "random-rotation", true)
module_manager.register_number (module_name, "rotation",  0, 360, 0)   -- used when random-rotation is off

-- ── outline / glow ─────────────────────────────────────────────────────────────────────────────
module_manager.register_number(module_name, "line-thickness", 1, 8, 2)
module_manager.register_number(module_name, "glow",           0, 5, 1)  -- 0 = off

-- ── start/end animation ────────────────────────────────────────────────────────────────────────
module_manager.register_boolean(module_name, "anim-fade",  true)
module_manager.register_boolean(module_name, "anim-scale", true)
module_manager.register_boolean(module_name, "anim-quad",  true)
module_manager.register_number (module_name, "anim-time", 0.01, 2, 0.15)
module_manager.register_boolean(module_name, "fade",       true)
