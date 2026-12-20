local module_name = "watchdog_flight"

local flight_modes = {
    damage = 1,
    fall = 2,
    disabler = 3
}

local disabler_length = 100
local flight_mode = nil
local flight_active = false
local s08 = false
local damage = false
local jump = false
local damage_speed = nil
local pearled = false

local function packet_damage()
    local x, y, z = player.position()
    for stop = 1, 3 do
        player.send_packet_no_event(0x04, x, y, z, true)
    end
    local y_offsets = module_manager.option(module_name, "damage-y-offset")
    local packet_amount = math.floor(3.125 / y_offsets) + 2
    for dmg = 1, packet_amount do
        player.send_packet_no_event(0x04, x, y + y_offsets, z, false)
        player.send_packet_no_event(0x04, x, y, z, false)
    end
    player.send_packet_no_event(0x04, x, y, z, true)
end

local function get_move_direction()
    local yaw, pitch = player.angles()
    local forward, strafe = player.strafe()
    local strafing_yaw
    local reversed = forward < 0
    if forward > 0 then
        strafing_yaw = 45
    elseif reversed then
        strafing_yaw = -45
    else
        strafing_yaw = 90
    end
    if reversed then
        yaw = yaw + 180
    end
    if strafe > 0 then
        yaw = yaw - strafing_yaw
    elseif strafe < 0 then
        yaw = yaw + strafing_yaw
    end
    return yaw
end

local function get_move_direction360()
    local direction = get_move_direction()
    while direction < 0 do direction = direction + 360 end
    return direction
end

local function to_vetor(yaw_deg, len)
    return len * math.cos(math.rad(yaw_deg + 90)), len * math.sin(math.rad(yaw_deg + 90))
end

local function get_base_move_speed(apply_speed_potion)
    local speed_amplifier = player.get_potion_amplifier(1)
    local speed = 0.221
    if player.is_in_cobweb() then speed = speed * 0.4751131221719457 end
    if player.is_in_water() then speed = speed * 0.5203619909502263 end
    if player.is_sneaking() then speed = speed * 0.5882352941176471 end
    if player.sprinting() then speed = speed * 1.3 end
    if apply_speed_potion and speed_amplifier then speed = speed * (1.0 + 0.1 * (speed_amplifier + 1)) end
    return speed
end

local function player_is_moving()
    local forward, strafe = player.strafe()
    return forward ~= 0 or strafe ~= 0
end

local function found_in_string(str, search)
    if not str or not search then return false end
    return string.find(string.lower(str), string.lower(search))
end

local function holding_pearl()
    local held_item = player.inventory.item_information(35 + player.held_item_slot())
    return found_in_string(held_item, "ender") and found_in_string(held_item, "pearl")
end

local start_time = client.time() * 1000

local function create_color(r, g, b)
    return {
        r = r,
        g = g,
        b = b
    }
end

local function create_fade_table(color, color_2, steps)
    local fade_table = {}
    local time_offset = (client.time() - start_time) * 0.005
    for step = 1, steps do
        local progress = 1 - (step / steps)
        local offset = 0.5 * (math.sin(time_offset + progress * math.pi * 2) + 1)
        table.insert(fade_table, {
            r = math.min(math.max(color.r * offset + color_2.r * (1 - offset), 0), 255),
            g = math.min(math.max(color.g * offset + color_2.g * (1 - offset), 0), 255),
            b = math.min(math.max(color.b * offset + color_2.b * (1 - offset), 0), 255)
        })
    end
    return fade_table
end

local function color_fade_bar(x, y, x2, y2, color_fade_table)
    local steps = #color_fade_table
    local segment = (x2 - x) / steps
    for index, color in pairs(color_fade_table) do
        render.rect(
            x + segment * (index - 1),
            y,
            x + segment * index,
            y2,
            color.r, color.g, color.b, 255
        )
    end
end

local bar_length_max = 130
local bar_length = bar_length_max

local function exp(x, x2, speed)
    local fps_multiplier = 60 / client.fps()
    local factor = math.min(speed * fps_multiplier, 1)
    return x + (x2 - x) * factor
end

module_manager.register(module_name, {
    on_enable = function()
        jump = false
        bar_length = bar_length_max
        flight_active = false
        if player.fall_distance() >= 3 then
            flight_mode = flight_modes.fall
            flight_active = true
        elseif not player.on_ground() then
            flight_mode = flight_modes.disabler
        elseif player.on_ground() then
            flight_mode = flight_modes.damage
        end
        s08 = false
        damage = false
        disabler_length = module_manager.option(module_name, "disabler-ticks")
        pearled = false
    end,
    on_pre_update = function(xZto)
        if s08 and player.on_ground() then
            flight_active = true
        end
        if flight_mode == flight_modes.disabler then
            if flight_active then
                disabler_length = disabler_length - 1
                if disabler_length < 0 then
                    player.message(".watchdog_flight")
                end
            else
                if holding_pearl() and not pearled then
                    local yaw, pitch = player.angles()
                    player.send_packet_no_event(0x05, yaw, 90, false)
                    player.send_packet_no_event(0x08)
                    player.send_packet_no_event(0x05, yaw, pitch, false)
                    pearled = true
                end
            end
        end
        if flight_mode == flight_modes.damage and not flight_active then
            if player.on_ground() then
                if not damage then
                    packet_damage()
                    damage = true
                end
                if player.hurt_time() == 9 then
                    player.jump()
                    jump = true
                end
            elseif damage and jump then
                damage_speed = module_manager.option(module_name, "damage-speed")
                flight_active = true
            end
        end
    end,
    on_pre_motion = function(event)
        if flight_active then
            if module_manager.option(module_name, "spoof-ground") then
                event.on_ground = true
            end
            if flight_mode == flight_modes.damage then
                event.y = event.y - 0.0001
                player.set_position(event.x, event.y, event.z)
            end
        end
        return event
    end,
    on_player_move = function(event)
        if flight_mode == flight_modes.disabler and not flight_active and not s08 then
            player.set_motion(0, 0, 0)
            event.x = 0
            event.y = 0
            event.z = 0
        end
        if flight_active then
            if (flight_mode == flight_modes.disabler or flight_mode == flight_modes.fall) then
                local vanilla_speed = module_manager.option(module_name, "vanilla-speed")
                local motion_y = 0
                if flight_mode == flight_modes.disabler then
                    if input.is_pressed("key.jump") then
                        motion_y = motion_y + vanilla_speed
                    end
                    if input.is_pressed("key.sneak") then
                        motion_y = motion_y - vanilla_speed
                    end
                end
                local motion_x, motion_z = to_vetor(get_move_direction360(), vanilla_speed)
                if not player_is_moving() then
                    motion_x, motion_z = 0, 0
                end
                player.set_motion(motion_x, motion_y, motion_z)
                event.x = motion_x
                event.y = motion_y
                event.z = motion_z
            elseif flight_mode == flight_modes.damage then
                local motion_x, motion_z = to_vetor(get_move_direction360(), math.max(get_base_move_speed(true), damage_speed))
                local motion_y = 0
                player.set_motion(motion_x, motion_y, motion_z)
                event.x = motion_x
                event.y = motion_y
                event.z = motion_z
                damage_speed = damage_speed - damage_speed / 159 -- idk best
            end
        end
        return event
    end,
    on_send_packet = function(event)
        if not flight_active and flight_mode == flight_modes.disabler and not s08 then
            if event.packet_id >= 0x03 and event.packet_id <= 0x06 then
                event.cancel = true
                player.send_packet_no_event(0x03, false)
            end
        end
        return event
    end,
    on_receive_packet = function(event)
        if not flight_active and flight_mode == flight_modes.disabler and event.packet_id == 0x08 then
            s08 = true
        end
    end,
    on_render_screen = function(event)
        if flight_mode == flight_modes.disabler and flight_active then
            local steps = 32
            local color_table = create_fade_table(create_color(188, 105, 255), create_color(103, 61, 162), steps)
            local girth = 3
            local bar_x, bar_y = event.width / 2, event.height / 2 + 28
            local percentage = (disabler_length / module_manager.option(module_name, "disabler-ticks"))
            bar_length = exp(bar_length, bar_length_max * percentage, .32)
            local bg_offset_1 = 1
            local bg_offset_2 = .5
            render.rect(
                bar_x - bar_length_max / 2 - bg_offset_1, bar_y - bg_offset_1,
                bar_x + bar_length_max / 2 + bg_offset_1, bar_y + girth + bg_offset_1,
                11, 11, 11, 255
            )
            render.rect(
                bar_x - bar_length_max / 2 - bg_offset_2, bar_y - bg_offset_2,
                bar_x + bar_length_max / 2 + bg_offset_2, bar_y + girth + bg_offset_2,
                30, 30, 30, 200
            )
            color_fade_bar(bar_x - bar_length_max / 2, bar_y, (bar_x - bar_length_max / 2) + bar_length, bar_y + girth, color_table)
        end
        return event
    end,
    on_disable = function()
        player.set_motion(0, 0, 0)
    end
})

module_manager.register_number(module_name, "vanilla-speed", 0.00, 10.00, 2.55)
module_manager.register_number(module_name, "damage-y-offset", 0.01, 0.1, 0.0625)
module_manager.register_number(module_name, "damage-speed", 0.00, 10.00, 1.71)
module_manager.register_number(module_name, "disabler-ticks", 0, 100, 90)
module_manager.register_boolean(module_name, "spoof-ground")