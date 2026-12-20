local color = {
    ["w"] = 11,
    ["a"] = 11,
    ["s"] = 11,
    ["d"] = 11,
    ["space"] = 11,
    ["LMB"] = 11,
    ["RMB"] = 11
}

local keycolor = {
    ["w"] = 255,
    ["a"] = 255,
    ["s"] = 255,
    ["d"] = 255,
    ["space"] = 255,
    ["LMB"] = 255,
    ["RMB"] = 255
}

local alpha = {
    ["w"] = 255,
    ["a"] = 255,
    ["s"] = 255,
    ["d"] = 255,
    ["space"] = 255,
    ["LMB"] = 255,
    ["RMB"] = 255
}

local function update_color(cur, anni)
    if anni then

        color[cur] = math.min(255, color[cur] + 10)

        keycolor[cur] = math.max(11, keycolor[cur] - 10)

        alpha[cur] = 200

    else

        color[cur] = math.max(11, color[cur] - 10)

        keycolor[cur] = math.min(255, keycolor[cur] + 10)

        alpha[cur] = 130

    end
end

function render_outlined_rect(x, y, x2, y2, r, g, b, a)
    render.rect(x, y, x2, y2, r, g, b, a)
    local size = .5
    local color = {
        r = 11,
        g = 11,
        b = 11
    }
    local alpha = 255
    render.rect(
        x - size, y - size,
        x2 + size, y,
        color.r, color.g, color.b, alpha
    )
    render.rect(
        x - size, y2,
        x2 + size, y2 + size,
        color.r, color.g, color.b, alpha
    )
    render.rect(
        x - size, y,
        x, y2,
        color.r, color.g, color.b, alpha
    )
    render.rect(
        x2, y,
        x2 + size, y2,
        color.r, color.g, color.b, alpha
    )
end

local rmbclicks = {}
local lmbclicks = {}

module_manager.register("keystrokes", {
    on_render_screen = function(event)

        size = 26
        gap = 2
        x, y = 3, 120

        -- W

        update_color("w", input.is_key_down(17))

        render_outlined_rect(x + size + gap, y, x + size + gap + size, y + size, color["w"], color["w"], color["w"], alpha["w"])
        
        -- A

        update_color("a", input.is_key_down(30))

        render_outlined_rect(x, y + size + gap, x + size, y + size + gap + size, color["a"], color["a"], color["a"], alpha["a"])

        -- S

        update_color("s", input.is_key_down(31))

        render_outlined_rect(x + size + gap, y + size + gap, x + size + gap + size, y + size + gap + size, color["s"], color["s"], color["s"], alpha["s"])

        -- D

        update_color("d", input.is_key_down(32))
        render_outlined_rect(x + size + gap + size + gap, y + size + gap, x + size + gap + size + gap + size, y + size + gap + size, color["d"], color["d"], color["d"], alpha["d"])

        -- space

        update_color("space", input.is_key_down(57))
        render_outlined_rect(x, y + size + gap + size + gap, x + size + gap + size + gap + size, y + size + gap + size + gap + size / 2, color["space"], color["space"], color["space"], alpha["space"])

        -- lmb

        -- rmb

        local cfont_correction = render.is_cfont() and 1.5 or 0

        render.string("W", x + size + gap + size / 2 - render.get_string_width("W") / 2, y + size / 2 - 3 - cfont_correction, keycolor["w"], keycolor["w"], keycolor["w"], 255)
        render.string("D", x + size + gap + size + gap + size / 2 - render.get_string_width("D") / 2, y + size + gap + size / 2 - 3 - cfont_correction, keycolor["d"], keycolor["d"], keycolor["d"], 255)
        render.string("S", x + size + gap + size / 2 - render.get_string_width("S") / 2, y + size + gap + size / 2 - 3 - cfont_correction, keycolor["s"], keycolor["s"], keycolor["s"], 255)
        render.string("A", x + size / 2 - render.get_string_width("A") / 2, y + size + gap + size / 2 - 3 - cfont_correction, keycolor["a"], keycolor["a"], keycolor["a"], 255)

        render.line(x + size + gap - size / 4, y + size + gap + size + gap + size / 4, x + size + gap + size + size / 4, y + size + gap + size + gap + size / 4, 2, keycolor["space"], keycolor["space"], keycolor["space"], 255)
            
    end
})