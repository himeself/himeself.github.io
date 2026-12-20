--[[TODO
    - arraylist [
        - render modules [
            outline
        ]
    ]
]]
local module_names = {
    killaura = "aura",
    scaffold = "scuffold",
    bedaura = "Breaker",
    velocity = "antiknockback",
    arraylist = "arraylist",
    notifications = "notifications",
    blockcounter = "blockcounter",
    tabgui = "tabgui",
    timerrange = "timerrange",
    fakelag = "fakelag"
}

-- arraylist

local module_table_indexes = {
    module_name = 1,
    render_string = 2,
    suffix = 3
}
-- {module name, nick (Upper Case Words Separated), Suffix}
local main_modules = {
    {module_names.killaura, "Kill Aura", "Switch"},
    {module_names.scaffold, "Scaffold", nil},
    {module_names.bedaura, "Breaker", "Bed"},
    {module_names.timerrange, "Timer Range", nil},
    {module_names.fakelag, "Fake Lag", "Dynamic"},
    {module_names.velocity, "Velocity", "Legit"},
    {"inventorymanager", "Inventory Manager", "100ms"},
    {"flight", "Flight", "Vanilla"},
    {"autoblock", "Auto Block", "Lag"},
    {"custom", "Blink", "Test"},
    {"test", "Test", "Test"},
    {"stasis", "Stasis", nil},
    {"strafe", "Strafe", nil},
    {"bowjump", "Long Jump", "Bow"},
    {"timer", "Timer", nil},
}
-- {module name, nick (Upper Case Words Separated), Suffix}
local optional_modules = {
    {"velocity", "Velocity", "0% 0%"},
    {"watchdog_speed", "Speed", "Watchdog"},
    {"watchdog_flight", "Flight", "Watchdog"},
    {"nofall", "No Fall", "Watchdog"},
}

local suffix_modes = {
    none = 1,
    space = 2,
    dash = 3,
    colon = 4
}

local function get_suffix_symbol(mode)
    if mode == suffix_modes.none then
        return nil
    elseif mode == suffix_modes.space then
        return " "
    elseif mode == suffix_modes.dash then
        return " - "
    elseif mode == suffix_modes.colon then
        return  " : "
    end
end

local lettercase_modes = {
    normal = 1,
    lower = 2,
    CamelCase = 3,
}

local function format_case_n_separation(string)
    local case_mode = module_manager.option(module_names.arraylist, "case")
    local remove_spaces = not module_manager.option(module_names.arraylist, "spaces")
    local result = string
    if case_mode == lettercase_modes.lower then
        result = string.lower(result)
    elseif case_mode == lettercase_modes.normal then
        result = string.lower(result)
        result = string.upper(string.sub(result, 1, 1))..string.sub(result, 2)
    elseif case_mode == lettercase_modes.CamelCase then
        result = string
    end
    if remove_spaces then
        result = result:gsub("%s+", "")
    end
    return result
end

local function get_render_string(module_table, suffix_mode)
    local render_string = format_case_n_separation(module_table[module_table_indexes.render_string])

    local suffix = module_table[module_table_indexes.suffix]
    local suffix_symbol = get_suffix_symbol(suffix_mode)
    local suffix_color = "\194\1677"

    if not suffix or not suffix_symbol then
        return {prefix = render_string, suffix = nil}
    end
    return {prefix = render_string, suffix = tostring(suffix_color .. suffix_symbol .. format_case_n_separation(suffix))}
end

local function fps_multiplier()
    return 100 / client.fps()
end

local function clamp(min, value, max)
    return math.min(math.max(value, min), max)
end

local function round2(x)
    return math.floor(x * 100 + 0.5) / 100
end

local animation_origins = {
    corner = 1,
    middle = 2
}

local animation_modes = {
    none = 1,
    linear = 2,
    exponential = 3
}

local function update_scale(current_scale, current_state, animation_mode)
    if animation_mode == animation_modes.none then
        return current_state and 1 or 0
    elseif animation_mode == animation_modes.linear then
        local speed = 0.15 * fps_multiplier()
        return clamp(0, current_scale + (current_state and speed or -speed), 1)
    elseif animation_mode == animation_modes.exponential then
        local target = current_state and 1 or 0
        local speed = 0.6 * fps_multiplier()
        local exponential_speed = math.max(math.abs(target - current_scale) * speed, 0.01)
        local new_scale = current_scale + (current_state and exponential_speed or -exponential_speed)
        if math.abs(target - new_scale) < 0.01 then
            new_scale = target
        end
        return clamp(0, new_scale, 1) 
    end
end

local function sort_modules(a, b)
    return render.get_string_width(b.string) <= render.get_string_width(a.string)
end

local module_dict = {}

local function update_module(module_table, suffix_mode, animation_mode, optional_module)
    local module_name = module_table[module_table_indexes.module_name]
    local render_string = get_render_string(module_table, suffix_mode)
    local current_module_state = module_manager.is_module_on(module_name)
    if not module_dict[module_name] then module_dict[module_name] = {scale = 0} end
    local target_scale = current_module_state and 1 or 0
    if module_dict[module_name].scale ~= target_scale then
        module_dict[module_name].scale = update_scale(
            module_dict[module_name].scale, 
            current_module_state,
            animation_mode
        )
    end
    module_dict[module_name].string = render_string.prefix .. (render_string.suffix ~= nil and render_string.suffix or "")
    module_dict[module_name].string_parts = {prefix = render_string.prefix , suffix = render_string.suffix}
    module_dict[module_name].show = not optional_module or module_manager.option(module_names.arraylist, "show-all")
end

local function to_array(dict)
    local array = {}
    for key, module in pairs(dict) do
        table.insert(array, module)
    end
    return array
end

local spacings = {
    small = 1,
    normal = 2,
    large = 3
}

local function get_spacing(mode)
    if mode == spacings.small then
        return 9
    elseif mode == spacings.normal then
        return 10
    elseif mode == spacings.large then
        return 11
    end
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

local function get_color_fade(start_r, start_g, start_b, end_r, end_g, end_b, offset)
    local fade_time = 1500

    local t = ((client.time() - offset) % fade_time) / fade_time
    t = t < 0.5 and (t * 2) or (2 - t * 2)
    local r = lerp(start_r, end_r, t)
    local g = lerp(start_g, end_g, t)
    local b = lerp(start_b, end_b, t)

    return r, g, b
end

local function render_rect_outline(size, x, y, x2, y2, r, g, b, a)
    render.rect(x, y, x2, y + size, r, g, b, a)
    render.rect(x, y2 - size, x2, y2, r, g, b, a)
    render.rect(x, y, x + size, y2, r, g, b, a)
    render.rect(x2 - size, y, x2, y2, r, g, b, a)
end

local red_1, green_1, blue_1, red_2, green_2, blue_2 = 103, 61, 162, 188, 105, 255

local moving_hud = false
local mouse_offset_x, mouse_offset_y
local origin_x, origin_y

local function is_color_command(string)
    local r1, g1, b1, r2, g2, b2 = string:match("^color%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)$")
    if not (r1 and g1 and b1 and r2 and g2 and b2) then 
        if string:match("([^ ]+)") == "color" then
            client.print("red1  green1  blue1  red2  green2  blue2")
            return true
        end
        return false
    end
    red_1, green_1, blue_1, red_2, green_2, blue_2 = r1, g1, b1, r2, g2, b2
    client.print("color updated")
    return true
end

module_manager.register(module_names.arraylist, {
    on_enable = function()
        module_dict = {}
    end,
    on_pre_update = function()

    end,
    on_render_screen = function(xzto)
        origin_x, origin_y = module_manager.option(module_names.arraylist, "x"), module_manager.option(module_names.arraylist, "y")
        local suffix_mode = module_manager.option(module_names.arraylist, "suffix-mode")
        local animation_mode = module_manager.option(module_names.arraylist, "animation-mode")
        local animation_origin = module_manager.option(module_names.arraylist, "animation-origin")
        local spacing = get_spacing(module_manager.option(module_names.arraylist, "spacing"))
        local draw_outline = module_manager.option(module_names.arraylist, "outline")
        local outline_size = .5

        local cfont_correction = render.is_cfont() and 1.5 or 0

        for index, module_table in ipairs(main_modules) do
            update_module(module_table, suffix_mode, animation_mode, false)
        end
        for index, module_table in ipairs(optional_modules) do
            update_module(module_table, suffix_mode, animation_mode, true)
        end

        local modules = to_array(module_dict)
        table.sort(modules, sort_modules)

        local max_width = modules[1] and render.get_string_width(modules[1].string) or 100
        local y_offset = 0
        local x_offset = 0
        local align_right = origin_x + max_width / 2 > xzto.width / 2

        local padding = 4

        origin_x = math.min(xzto.width - max_width - padding, origin_x)

        local first_rendered = true

        local last_rendered_x_offset = 0
        local last_rendered_height = 0
        local last_rendered_string_width = 0
        
        if #modules > 0 then
            for index, module_table in ipairs(modules) do
                local scale = module_table.scale
                local string_width = render.get_string_width(module_table.string) * scale
                if module_table.show and scale > 0 then
    
                    if animation_origin == animation_origins.corner then
                        x_offset = (align_right and max_width - string_width or 0)
                    elseif animation_origin == animation_origins.middle then
                        local half = string_width / 2
                        x_offset = (
                            align_right and 
                                max_width - string_width + half - half / scale or
                                half / scale - half
                        )
                    end

                    local r, g, b = get_color_fade(red_1, green_1, blue_1, red_2, green_2, blue_2, y_offset * 25)

                    local height = (spacing * scale)

                    local bg_padding_x = 2
                    local bg_padding_top = first_rendered and 2 or 0

                    if draw_outline then

                        if first_rendered then
                            render.rect(origin_x + x_offset - bg_padding_x - outline_size, origin_y + y_offset - bg_padding_top - outline_size, origin_x + x_offset + string_width + bg_padding_x + outline_size, origin_y + y_offset - bg_padding_top, r, g, b, 255)
                        else
                            local top = origin_y + y_offset - bg_padding_top - outline_size
                            local bottom = origin_y + y_offset - bg_padding_top

                            local r, g, b = get_color_fade(red_1, green_1, blue_1, red_2, green_2, blue_2, (y_offset - last_rendered_height) * 25)

                            if align_right then
                                render.rect(
                                    origin_x + last_rendered_x_offset - bg_padding_x - outline_size,
                                    top,
                                    origin_x + x_offset - bg_padding_x,
                                    bottom,
                                    r, g, b, 255
                                )
                                
                            else
                                render.rect(
                                    origin_x + x_offset + string_width + bg_padding_x,
                                    top,
                                    origin_x + last_rendered_x_offset + last_rendered_string_width + bg_padding_x + outline_size,
                                    bottom,
                                    r, g, b, 255
                                )
                            end
                        end

                        render.rect(origin_x + x_offset - bg_padding_x - outline_size, origin_y + y_offset - bg_padding_top, origin_x + x_offset - bg_padding_x, origin_y + y_offset + height, r, g, b, 255)
                        render.rect(origin_x + x_offset + string_width + bg_padding_x, origin_y + y_offset - bg_padding_top, origin_x + x_offset + string_width + bg_padding_x + outline_size, origin_y + y_offset + height, r, g, b, 255)
                    end

                    local bg_alpha = module_manager.option(module_names.arraylist, "background")
                    if bg_alpha > 0 then
                        render.rect(origin_x + x_offset - bg_padding_x, origin_y + y_offset - bg_padding_top, origin_x + x_offset + string_width + bg_padding_x, origin_y + y_offset + height, 0, 0, 0, bg_alpha)
                    end

                    render.scale(scale)
                    render.string_shadow(
                        module_table.string,
                        (origin_x + x_offset) / scale,
                        (origin_y + y_offset - cfont_correction) / scale,
                        r, g, b
                    )
                    render.scale(1/scale)
                    y_offset = y_offset + height
                    first_rendered = false
                    last_rendered_x_offset = x_offset
                    last_rendered_height = height
                    last_rendered_string_width = string_width
                end
            end
        end

        local bg_padding_x = 2
        if draw_outline then
            local bottom_y_offset = y_offset - last_rendered_height
            local r, g, b = get_color_fade(red_1, green_1, blue_1, red_2, green_2, blue_2, bottom_y_offset * 25)
            render.rect(origin_x + x_offset - bg_padding_x - outline_size, origin_y + bottom_y_offset + last_rendered_height, origin_x + x_offset + last_rendered_string_width + bg_padding_x + outline_size, origin_y + bottom_y_offset + last_rendered_height + outline_size, r, g, b, 255)
        end

        if client.gui_name() == "chat" or client.gui_name() == "astolfo" then
            local r,g,b,a
            if moving_hud then r,g,b,a = 0, 0, 0, 120 else r,g,b,a = 11, 11, 11, 90 end
            render.rect(origin_x - padding, origin_y - padding, origin_x + max_width + padding, origin_y + y_offset + padding - 2, r, g, b, a)
            render_rect_outline(0.5, origin_x - padding, origin_y - padding, origin_x + max_width + padding, origin_y + y_offset + padding - 2, 11, 11, 11, 255)
            if not moving_hud then
                local advice = "drag to move"
                render.string_shadow(advice, origin_x + max_width / 2 - render.get_string_width(advice) / 2, origin_y + y_offset / 2 - 4 - cfont_correction, 255, 255, 255, 255)
                local mouse_x = xzto.mouse_x
                local mouse_y = xzto.mouse_y
                if input.is_mouse_down(0) then
                    if mouse_x >= origin_x and mouse_x <= origin_x + max_width then
                        if mouse_y >= origin_y and mouse_y <= origin_y + y_offset then
                            moving_hud = true
                            mouse_offset_x, mouse_offset_y = origin_x - mouse_x, origin_y - mouse_y
                        end
                    end
                end
            else
                player.message("." .. module_names.arraylist .. " x " .. (xzto.mouse_x + mouse_offset_x))
                player.message("." .. module_names.arraylist .. " y " .. (xzto.mouse_y + mouse_offset_y))
                if not input.is_mouse_down(0) then
                    moving_hud = false
                end
            end
        else
            moving_hud = false
        end
    end,
    on_send_packet = function(event)
        if event.packet_id == 0x01 then
            event.cancel = is_color_command(event.message)
        end
        return event
    end,
    on_receive_packet = function(event)
        if event.packet_id == 0x08 then
            --client.notify("Claude", "im sorry for making this swamp-ass client flag", "info", noti_time)
        end
    end,
    on_disable = function()

    end
})

module_manager.register_boolean(module_names.arraylist, "show-all")
module_manager.register_number(module_names.arraylist, "spacing", 1, 3, 1)
module_manager.register_number(module_names.arraylist, "case", 1, 3, 1)
module_manager.register_boolean(module_names.arraylist, "spaces")
module_manager.register_number(module_names.arraylist, "suffix-mode", 1, 4, 1)
module_manager.register_number(module_names.arraylist, "animation-origin", 1, 2, 1)
module_manager.register_number(module_names.arraylist, "animation-mode", 1, 3, 1)
module_manager.register_boolean(module_names.arraylist, "outline")
module_manager.register_number(module_names.arraylist, "background", 0, 255, 90)
module_manager.register_number(module_names.arraylist, "x", 0, 1280, 1200)
module_manager.register_number(module_names.arraylist, "y", 0, 720, 5)

-- tab gui

local categories = { "Combat", "Player", "Movement", "Render", "Exploits" }

local text_scale = 0.75
local text_height = 10.5
local bg_offset_y = 1
local bg_offset_x = 0
local tab_x = 3
local tab_y = 12
local string_offset_x = 0
local string_offset_y = 0
local width = 64
local height = 10.8

local function fade_to_in_steps(red_1, green_1, blue_1, red_2, green_2, blue_2, steps)
    local blended_colors = {}
    for i = 0, steps do
        local t = i / steps
        table.insert(blended_colors, {
            lerp(red_1, red_2, t),
            lerp(green_1, green_2, t),
            lerp(blue_1, blue_2, t),
        })
    end
    return blended_colors
end

local function render_fade_bg(start_x, start_y, end_x, end_y, steps)
    local bg_color = fade_to_in_steps(
        red_1, green_1, blue_1, red_2, green_2, blue_2,
        steps
    )
    local seg_width = (end_x - start_x) / steps
    for i = 1, steps do
        local x1 = (start_x + seg_width * (i - 1)) / text_scale
        local x2 = (start_x + seg_width * i) / text_scale
        local color = bg_color[i]
        render.rect(x1, start_y / text_scale, x2, end_y / text_scale, color[1], color[2], color[3], 255)
    end
end

module_manager.register(module_names.tabgui, {
    on_render_screen = function(event)
        local bx, by = tab_x + bg_offset_x, tab_y + bg_offset_y
        local bg_height = height * #categories

        render.rect(bx, by, bx + width, by + bg_height, 11, 11, 11, 255)
        render.rect(bx + 0.5, by + 0.5, bx + width - 0.5, by + bg_height - 0.5, 30, 30, 30, 200)

        local cfont_correction = render.is_cfont() and 1.5 or 0

        render.scale(text_scale)
        for index, category in pairs(categories) do
            local text_x = (tab_x + 3) / text_scale
            local text_y = (tab_y + 3.5 + text_height * (index - 1)) / text_scale

            if category == "Combat" then
                render_fade_bg(bx, by, bx + width, by + text_height, 32)
                render.string_shadow(category, text_x + string_offset_x, text_y + string_offset_y - cfont_correction, 255, 255, 255, 255)
            else
                render.string(category, text_x + string_offset_x, text_y + string_offset_y - cfont_correction, 170, 170, 170, 255)
            end
        end
        render.scale(1 / text_scale)
    end
})

-- block counter

local function is_scaffold()
    return module_manager.is_module_on(module_names.scaffold)
end

local block_counter = {
    scale = 0,
    amount = 0
}

local invalid_blocks = {
    "tile.gravel", "tile.anvil", "tile.chest", "tile.chestTrap", "tile.enderChest",
    "tile.anvil","tile.dropper", "tile.ladder", "tile.dispenser", "Rail", "tile.rail",
    "tile.sapling", "tile.web", "tile.workbench", "tile.furnace", "tile.cactus", "tile.jukebox",
    "tile.fenceIron", "tile.thinGlass","Gate", "tile.doublePlant", "Fence", "fence", "gate", "tile.deadbush",
    "tile.flower2", "tile.musicBlock", "tile.mushroom", "slab", "tile.torch", "tile.notGate", "tile.lever",
    "tile.button", "pressurePlate", "weightedPlate", "stairs", "tile.hopper", "tile.endPortalFrame",
    "tile.enchantmentTable", "tile.tripWireSource", "tile.waterlily", "tile.vine", "tile.daylightDetector",
    "tile.woolCarpet", "tile.trapdoor", "tile.ironTrapdoor", "tile.banner","tile.clay"
}

local function found_in_string(str, search)
    return string.find(string.lower(str), string.lower(search))
end

local function is_same(str, compared)
    return string.lower(str) == string.lower(compared)
end

local function is_valid_block(item_name)
    if item_name == nil or not found_in_string(item_name, "tile") then
        return false
    end
    for index, invalid_block in pairs(invalid_blocks) do
        if is_same(item_name,invalid_block) then
            return false
        end
    end
    return true
end

local function get_total_valid_blocks()
    local total_blocks = 0
    local hotbar_offset = 35
    for hotbar_slot = 1, 9 do
        local item_name = player.inventory.item_information(hotbar_offset + hotbar_slot)
        if item_name ~= nil and is_valid_block(item_name) then
            local item_count = player.inventory.get_item_stack(hotbar_offset + hotbar_slot)
            total_blocks = total_blocks + item_count
        end
    end
    return total_blocks
end

local function reset_counter()
    block_counter.scale = 0
    block_counter.amount = 0
end

module_manager.register(module_names.blockcounter, {
    on_enable = function()
        reset_counter()
    end,
    on_player_join = function()
        reset_counter()
    end,
    on_pre_update = function()
        block_counter.amount = get_total_valid_blocks()
    end,
    on_render_screen = function(event)
        if not player or not player.inventory then
            reset_counter()
            return
        end
        local cfont_correction = render.is_cfont() and 1.5 or 0

        block_counter.scale = update_scale(block_counter.scale, is_scaffold(), animation_modes.exponential)
        if block_counter.scale > 0 then
            local block_count_string = tostring(block_counter.amount) .. " Blocks"
            local string_width = render.get_string_width(block_count_string)
            local origin_x = (event.width / 2 + 12) / block_counter.scale
            local origin_y = (event.height / 2 + 6) / block_counter.scale
            local offset_x = string_width / 2 / block_counter.scale - string_width / 2
            render.scale(block_counter.scale)
            render.string_shadow(
                block_count_string,
                origin_x + offset_x,
                origin_y - cfont_correction,
                255, 255, 255, 255
            )
            render.scale(1/block_counter.scale)
        end
    end
})