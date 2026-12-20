local module_name = "aura"
local scaffold_name = "scuffold"

exports.target = nil

local rotations = {
    yaw = 0,
    pitch = 0
}

local blocking = false
local autoblock_swapped = false

local last_forward, last_strafe = nil, nil

local function yaw_difference(yaw_a, yaw_b)
    local a = yaw_a % 360
    local b = yaw_b % 360
    local diff = a - b
    diff = (diff + 180) % 360 - 180
    return math.abs(diff)
end

local function found_in_string(str, search)
    if not str or not search then return false end
    return string.find(string.lower(str), string.lower(search))
end

local function is_scaffold()
    return module_manager.is_module_on(scaffold_name)
end

local pointers = {
    left = {index, number},
    right = {index, number}
}

local function is_moving()
    local forward, strafe = player.strafe()
    return forward ~= 0 or strafe ~= 0
end

local function movement_yaw()
    local yaw, pitch = player.angles()
    local forward, strafe = player.strafe()
 
    if not is_moving() then
        if last_forward then
            forward, strafe = last_forward, last_strafe
        end
    else
        last_forward, last_strafe = player.strafe()
    end
 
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

local function angles_to(tx, ty, tz)
    local px, py, pz = player.position()
    py = py + player.eye_height()

    local dx = tx - px
    local dy = ty - py
    local dz = tz - pz

    local horizontal = math.sqrt(dx * dx + dz * dz)
    local distance_sq = dx * dx + dy * dy + dz * dz

    if distance_sq < 1e-8 then
        return movement_yaw() - 180, 0
    end

    if horizontal < 1e-8 then
        if dy > 0 then return movement_yaw() - 180, -90 end
        if dy < 0 then return movement_yaw() - 180, 90 end
        return movement_yaw() - 180, 0
    end

    local yaw = math.deg(math.atan2(dz, dx)) - 90
    local pitch = -math.deg(math.atan2(dy, horizontal))
    pitch = math.max(-90, math.min(90, pitch))

    return yaw, pitch
end

local function angles_for_entity_basic(entity_id)
    local ex, ey, ez = world.position(entity_id)
    local e_max_y = ey + 1.8
    local px, py, pz = player.position()
    local player_eye_pos = py + player.eye_height()
    if player_eye_pos >= ey and player_eye_pos <= e_max_y then
        return angles_to(ex, player_eye_pos, ez)
    end
    return angles_to(ex, ey + 1.62, ez)
end

local y_offsets = {
    1.8, 1.7, 1.62, 1.5, 1.3,
    1.1, 0.9, 0.6, 0.3, 0
}

local h_offsets = {
    {0, 0},
    {0.2, 0},
    {-0.2, 0},
    {0, 0.2},
    {0, -0.2}
}

local function angles_for_entity(entity_id, reach)
    local ex, ey, ez = world.position(entity_id)

    local px, py, pz = player.position()
    local player_eye_y = py + player.eye_height()

    local dx = ex - px
    local dy = ey - py
    local dz = ez - pz

    local range = reach or (math.sqrt(dx * dx + dy * dy + dz * dz) + 5)

    local yaw
    local pitch

    if player_eye_y >= ey and player_eye_y <= ey + 1.8 then
        yaw, pitch = angles_to(ex, player_eye_y, ez)
    else
        yaw, pitch = angles_to(ex, ey + 1.62, ez)
    end

    do
        local result, hit_id = player.ray_cast(
            yaw,
            rotations.pitch,
            range
        )

        if result == 3 and hit_id == entity_id then
            return yaw, rotations.pitch
        end
    end

    do
        local result, hit_id = player.ray_cast(
            yaw,
            pitch,
            range
        )

        if result == 3 and hit_id == entity_id then
            return yaw, pitch
        end
    end

    local best_valid_yaw
    local best_valid_pitch
    local best_valid_abs_pitch = math.huge

    local best_fallback_yaw
    local best_fallback_pitch
    local best_fallback_abs_pitch = math.huge

    for i = 1, #y_offsets do
        local y = ey + y_offsets[i]

        for j = 1, #h_offsets do
            local off = h_offsets[j]

            local test_yaw, test_pitch = angles_to(
                ex + off[1],
                y,
                ez + off[2]
            )

            local abs_pitch = math.abs(test_pitch)

            if abs_pitch < best_fallback_abs_pitch then
                best_fallback_abs_pitch = abs_pitch
                best_fallback_yaw = test_yaw
                best_fallback_pitch = test_pitch
            end

            local result, hit_id = player.ray_cast(
                test_yaw,
                test_pitch,
                range
            )

            if result == 3 and hit_id == entity_id then
                if abs_pitch < best_valid_abs_pitch then
                    best_valid_abs_pitch = abs_pitch
                    best_valid_yaw = test_yaw
                    best_valid_pitch = test_pitch
                end
            end
        end
    end

    yaw = best_valid_yaw or best_fallback_yaw
    pitch = best_valid_pitch or best_fallback_pitch

    return yaw, pitch
end

local function is_within_reach(entity_id, reach)
    if not world.name(entity_id) then return false end

    local entity_x, entity_y, entity_z = world.position(entity_id)
    local player_x, player_y, player_z = player.position()
    local player_eye_y = player_y + player.eye_height()

    local yaw, pitch = angles_for_entity(entity_id, reach)

    local result, hit_id = player.ray_cast(
        yaw,
        pitch,
        reach
    )

    if result == 3 and hit_id == entity_id then
        return true
    end

    local yaw_radians = math.rad(yaw)
    local pitch_radians = math.rad(pitch)

    local cos_pitch = math.cos(pitch_radians)
    local direction_x = -math.sin(yaw_radians) * cos_pitch
    local direction_y = -math.sin(pitch_radians)
    local direction_z = math.cos(yaw_radians) * cos_pitch

    local ray_origin_x = player_x
    local ray_origin_y = player_eye_y
    local ray_origin_z = player_z

    local aabb_min_x = entity_x - 0.3
    local aabb_max_x = entity_x + 0.3
    local aabb_min_y = entity_y
    local aabb_max_y = entity_y + 1.8
    local aabb_min_z = entity_z - 0.3
    local aabb_max_z = entity_z + 0.3

    local t_min = 0
    local t_max = reach

    if math.abs(direction_x) > 1e-8 then
        local t_x1 = (aabb_min_x - ray_origin_x) / direction_x
        local t_x2 = (aabb_max_x - ray_origin_x) / direction_x
        if t_x1 > t_x2 then t_x1, t_x2 = t_x2, t_x1 end
        t_min = math.max(t_min, t_x1)
        t_max = math.min(t_max, t_x2)
        if t_min > t_max then return false end
    elseif ray_origin_x < aabb_min_x or ray_origin_x > aabb_max_x then
        return false
    end

    if math.abs(direction_y) > 1e-8 then
        local t_y1 = (aabb_min_y - ray_origin_y) / direction_y
        local t_y2 = (aabb_max_y - ray_origin_y) / direction_y
        if t_y1 > t_y2 then t_y1, t_y2 = t_y2, t_y1 end
        t_min = math.max(t_min, t_y1)
        t_max = math.min(t_max, t_y2)
        if t_min > t_max then return false end
    elseif ray_origin_y < aabb_min_y or ray_origin_y > aabb_max_y then
        return false
    end

    if math.abs(direction_z) > 1e-8 then
        local t_z1 = (aabb_min_z - ray_origin_z) / direction_z
        local t_z2 = (aabb_max_z - ray_origin_z) / direction_z
        if t_z1 > t_z2 then t_z1, t_z2 = t_z2, t_z1 end
        t_min = math.max(t_min, t_z1)
        t_max = math.min(t_max, t_z2)
        if t_min > t_max then return false end
    elseif ray_origin_z < aabb_min_z or ray_origin_z > aabb_max_z then
        return false
    end

    return true
end

local function reach_to_target(entity_id)
    if not world.name(entity_id) then return nil end

    local entity_x, entity_y, entity_z = world.position(entity_id)
    local player_x, player_y, player_z = player.position()
    local player_eye_y = player_y + player.eye_height()

    local yaw, pitch = angles_for_entity(entity_id)

    local yaw_radians = math.rad(yaw)
    local pitch_radians = math.rad(pitch)

    local cos_pitch = math.cos(pitch_radians)
    local direction_x = -math.sin(yaw_radians) * cos_pitch
    local direction_y = -math.sin(pitch_radians)
    local direction_z = math.cos(yaw_radians) * cos_pitch

    local ray_origin_x = player_x
    local ray_origin_y = player_eye_y
    local ray_origin_z = player_z

    local aabb_min_x = entity_x - 0.3
    local aabb_max_x = entity_x + 0.3
    local aabb_min_y = entity_y
    local aabb_max_y = entity_y + 1.8
    local aabb_min_z = entity_z - 0.3
    local aabb_max_z = entity_z + 0.3

    local t_min = 0
    local t_max = math.huge

    if math.abs(direction_x) > 1e-8 then
        local t_x1 = (aabb_min_x - ray_origin_x) / direction_x
        local t_x2 = (aabb_max_x - ray_origin_x) / direction_x
        if t_x1 > t_x2 then t_x1, t_x2 = t_x2, t_x1 end
        t_min = math.max(t_min, t_x1)
        t_max = math.min(t_max, t_x2)
        if t_min > t_max then return nil end
    elseif ray_origin_x < aabb_min_x or ray_origin_x > aabb_max_x then
        return nil
    end

    if math.abs(direction_y) > 1e-8 then
        local t_y1 = (aabb_min_y - ray_origin_y) / direction_y
        local t_y2 = (aabb_max_y - ray_origin_y) / direction_y
        if t_y1 > t_y2 then t_y1, t_y2 = t_y2, t_y1 end
        t_min = math.max(t_min, t_y1)
        t_max = math.min(t_max, t_y2)
        if t_min > t_max then return nil end
    elseif ray_origin_y < aabb_min_y or ray_origin_y > aabb_max_y then
        return nil
    end

    if math.abs(direction_z) > 1e-8 then
        local t_z1 = (aabb_min_z - ray_origin_z) / direction_z
        local t_z2 = (aabb_max_z - ray_origin_z) / direction_z
        if t_z1 > t_z2 then t_z1, t_z2 = t_z2, t_z1 end
        t_min = math.max(t_min, t_z1)
        t_max = math.min(t_max, t_z2)
        if t_min > t_max then return nil end
    elseif ray_origin_z < aabb_min_z or ray_origin_z > aabb_max_z then
        return nil
    end

    return t_min
end


local function is_tm8(entity_id)
    local function get_color_code(name)
        if not name then
            return nil
        end
    
        local i = 1
        while i <= #name - 2 do
            if string.byte(name, i) == 194 and string.byte(name, i + 1) == 167 then
                local code_byte = string.byte(name, i + 2)

                if code_byte >= 48 and code_byte <= 57 then
                    return code_byte
                end

                if code_byte >= 97 and code_byte <= 102 then
                    return code_byte
                end
            end

            i = i + 1
        end

        return nil
    end

    local my_name = world.display_name(player.id())
    local other_name = world.display_name(entity_id)

    if not my_name or not other_name then
        return false
    end

    local my_color = get_color_code(my_name)
    local other_color = get_color_code(other_name)

    if not my_color or not other_color then
        return false
    end

    return my_color == other_color
end

local function is_shopkeeper(entity_id)
    local inventory = world.inventory(entity_id)
    --if inventory.leggings == nil and inventory.chestplate == nil and inventory.helmet == nil and inventory.boots == nil then
    if inventory.leggings == nil then
        return true
    end
    return false
end

local function holding_weapon()
    local held_item = player.inventory.item_information(35 + player.held_item_slot())
    return not module_manager.option(module_name, "weapon-only") or (found_in_string(held_item, "sword") or found_in_string(held_item, "hatchet") or found_in_string(held_item, "axe"))
end

local function get_target(reach)
    if is_scaffold() or input.is_key_down(12) or not holding_weapon() then return nil end
    local entities = world.entities()
    local in_range = {}
    for index, entity_id in pairs(entities) do
        if
            entity_id ~= player.id() and
            (world.is_player(entity_id) or module_manager.option(module_name, "mob")) and
            not world.is_friend(entity_id) and
            (not module_manager.option(module_name, "naked") or not is_shopkeeper(entity_id)) and
            (not module_manager.option(module_name, "teams") or not is_tm8(entity_id)) and
            player.distance_to_entity(entity_id) and player.distance_to_entity(entity_id) <= reach + 8
        then
            table.insert(in_range, entity_id)
        end
    end
    local function find_best(a, b)
        if player.distance_to_entity(a) > reach + 1 or player.distance_to_entity(b) > reach + 1 then
            return player.distance_to_entity(a) < player.distance_to_entity(b)
        end
        if is_within_reach(a, reach) and is_within_reach(b, reach) then
            if (world.hurt_time(a) > 0 and world.hurt_time(b) > 0) or world.hurt_time(a) == world.hurt_time(b) then
                local yaw_a, pitch_a = angles_for_entity(a)
                local yaw_b, pitch_b = angles_for_entity(b)
                local yaw, pitch = player.angles()
                return yaw_difference(yaw, yaw_a) < yaw_difference(yaw, yaw_b)
            end
            return world.hurt_time(a) <= world.hurt_time(b)
        end
        return player.distance_to_entity(a) < player.distance_to_entity(b)
    end
    table.sort(in_range, find_best)
    return in_range[1]
end

local function send_hit(entity_id, interact, silent_swing)
    --if player.ticks_existed() % 3 == 0 then return end
    if silent_swing then
        player.send_packet(0x0a)
    else
        player.swing_item()
    end
    player.send_packet(0x02, entity_id, 2)
    if interact then
        player.send_packet(0x02, entity_id, 3)
        player.send_packet(0x02, entity_id, 1)
    end
end

local function block(check)
    if not check or not blocking then
        player.send_packet(0x08)
        blocking = true
    end
end

local function unblock(check)
    if not check or blocking then
        player.send_packet(0x07, 6, 0, 0, 0, 1)
        blocking = false
    end
end


local function reset_autoblock()
    unblock(true)
end

local in_reach = false

local function reset_aura()
    reset_autoblock()
    exports.target = nil
    in_reach = false
end

local autoblock_modes = {
    none = 0,
    normal = 1,
    constant = 2,
    swap = 3,
    post = 4
}

local function handle_attack(entity_id, reach, is_post)
    if not world.name(entity_id) or is_scaffold() then reset_autoblock() return end
    local mode = module_manager.option(module_name, "autoblock")
    if not is_post then
        in_reach = is_within_reach(entity_id, reach)
    end
    if mode == autoblock_modes.none and not in_reach then return end
    if mode > autoblock_modes.none then player.fake_use_item() end

    if mode == autoblock_modes.none then
        if not is_post then
            send_hit(entity_id, false, false)
        end
    elseif mode == autoblock_modes.normal then
        if not is_post then
            unblock(true)
            if in_reach then
                send_hit(entity_id, true, false)
            end
            block(true)
        end
    elseif mode == autoblock_modes.constant then
        if not is_post then
            if in_reach then
                send_hit(entity_id, true, false)
            end
            block()
        end
    elseif mode == autoblock_modes.swap then
        if not is_post then
            if in_reach then
                send_hit(entity_id, true, false)
            end
            player.send_packet(0x09, player.held_item_slot() % 8 + 1)
            player.send_packet(0x09, player.held_item_slot())
            block()
        end
    elseif mode == autoblock_modes.post then
        if is_post then
            block(true)
        else
            unblock(true)
            if in_reach then
                send_hit(entity_id, true, false)
            end
        end
    end
end

local function render_player_outline(x, y, z, screen)
    local camera_x, camera_y, camera_z = player.camera_position()
    local min_x, min_y, min_z, max_x, max_y, max_z = x - .3, y, z - .3, x + .3, y + 1.8, z + .3
    local red, green, blue, alpha = 255, 255, 255, 255
    local line_width = 2

    local delta_min_x = min_x - camera_x
    local delta_min_y = min_y - camera_y
    local delta_min_z = min_z - camera_z
    local delta_max_x = max_x - camera_x
    local delta_max_y = max_y - camera_y
    local delta_max_z = max_z - camera_z

    local x1, y1, z1 = render.world_to_screen(delta_max_x, delta_min_y, delta_min_z)
    local x2, y2, z2 = render.world_to_screen(delta_max_x, delta_max_y, delta_min_z)
    local x3, y3, z3 = render.world_to_screen(delta_min_x, delta_min_y, delta_max_z)
    local x4, y4, z4 = render.world_to_screen(delta_min_x, delta_max_y, delta_max_z)
    local x5, y5, z5 = render.world_to_screen(delta_min_x, delta_min_y, delta_min_z)
    local x6, y6, z6 = render.world_to_screen(delta_min_x, delta_max_y, delta_min_z)
    local x7, y7, z7 = render.world_to_screen(delta_max_x, delta_min_y, delta_max_z)
    local x8, y8, z8 = render.world_to_screen(delta_max_x, delta_max_y, delta_max_z)
    
    render.scale(1/screen.scale_factor)

    if z1 < 1 and z2 < 1 and z3 < 1 and z4 < 1 and z5 < 1 and z6 < 1 and z7 < 1 and z8 < 1 then

        render.line(x1, y1, x2, y2, line_width, red, green, blue, alpha)
        render.line(x3, y3, x4, y4, line_width, red, green, blue, alpha)
        render.line(x5, y5, x6, y6, line_width, red, green, blue, alpha)
        render.line(x7, y7, x8, y8, line_width, red, green, blue, alpha)
        render.line(x1, y1, x5, y5, line_width, red, green, blue, alpha)
        render.line(x2, y2, x6, y6, line_width, red, green, blue, alpha)
        render.line(x3, y3, x7, y7, line_width, red, green, blue, alpha)
        render.line(x4, y4, x8, y8, line_width, red, green, blue, alpha)
        render.line(x5, y5, x3, y3, line_width, red, green, blue, alpha)
        render.line(x6, y6, x4, y4, line_width, red, green, blue, alpha)
        render.line(x7, y7, x1, y1, line_width, red, green, blue, alpha)
        render.line(x8, y8, x2, y2, line_width, red, green, blue, alpha)

    end
    
    render.scale(screen.scale_factor)
end

local function render_player_hitbox(x, y, z, r, g, b, a, outline, screen)
    local horizontal_size = 0.3
    local vertical_size = 1.9
    local min_x = x - horizontal_size
    local max_x = x + horizontal_size

    local min_y = y
    local max_y = y + vertical_size

    local min_z = z - horizontal_size
    local max_z = z + horizontal_size

    render.rect_3d(
        min_x, max_y, min_z,
        max_x, max_y, min_z,
        max_x, max_y, max_z,
        min_x, max_y, max_z,
        r, g, b, a
    )

    render.rect_3d(
        min_x, min_y, min_z,
        min_x, min_y, max_z,
        max_x, min_y, max_z,
        max_x, min_y, min_z,
        r, g, b, a
    )

    render.rect_3d(
        min_x, min_y, max_z,
        min_x, max_y, max_z,
        max_x, max_y, max_z,
        max_x, min_y, max_z,
        r, g, b, a
    )

    render.rect_3d(
        max_x, min_y, min_z,
        max_x, max_y, min_z,
        min_x, max_y, min_z,
        min_x, min_y, min_z,
        r, g, b, a
    )

    render.rect_3d(
        min_x, min_y, min_z,
        min_x, max_y, min_z,
        min_x, max_y, max_z,
        min_x, min_y, max_z,
        r, g, b, a
    )

    render.rect_3d(
        max_x, min_y, max_z,
        max_x, max_y, max_z,
        max_x, max_y, min_z,
        max_x, min_y, min_z,
        r, g, b, a
    )

    if not outline then return end

    local camera_x, camera_y, camera_z = player.camera_position()

    local d_min_x = min_x - camera_x
    local d_min_y = min_y - camera_y
    local d_min_z = min_z - camera_z

    local d_max_x = max_x - camera_x
    local d_max_y = max_y - camera_y
    local d_max_z = max_z - camera_z

    local outline_r = 0
    local outline_g = 0
    local outline_b = 0
    local outline_a = 255

    local x1, y1, z1 = render.world_to_screen(d_max_x, d_min_y, d_min_z)
    local x2, y2, z2 = render.world_to_screen(d_max_x, d_max_y, d_min_z)
    local x3, y3, z3 = render.world_to_screen(d_min_x, d_min_y, d_max_z)
    local x4, y4, z4 = render.world_to_screen(d_min_x, d_max_y, d_max_z)
    local x5, y5, z5 = render.world_to_screen(d_min_x, d_min_y, d_min_z)
    local x6, y6, z6 = render.world_to_screen(d_min_x, d_max_y, d_min_z)
    local x7, y7, z7 = render.world_to_screen(d_max_x, d_min_y, d_max_z)
    local x8, y8, z8 = render.world_to_screen(d_max_x, d_max_y, d_max_z)

    render.scale(1 / screen.scale_factor)

    local line_width = 1

    if z1 < 1 and z2 < 1 and z3 < 1 and z4 < 1 and z5 < 1 and z6 < 1 and z7 < 1 and z8 < 1 then

        -- vertical edges
        render.line(x1, y1, x2, y2, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x3, y3, x4, y4, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x5, y5, x6, y6, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x7, y7, x8, y8, line_width, outline_r, outline_g, outline_b, outline_a)

        -- front/back edges
        render.line(x1, y1, x5, y5, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x2, y2, x6, y6, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x3, y3, x7, y7, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x4, y4, x8, y8, line_width, outline_r, outline_g, outline_b, outline_a)

        -- top/bottom edges
        render.line(x5, y5, x3, y3, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x6, y6, x4, y4, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x7, y7, x1, y1, line_width, outline_r, outline_g, outline_b, outline_a)
        render.line(x8, y8, x2, y2, line_width, outline_r, outline_g, outline_b, outline_a)
    end

    render.scale(screen.scale_factor)
end

local function render_line_to_world(x, y, z, r, g, b, a, screen)
    local camera_x, camera_y, camera_z = player.camera_position()

    local screen_x, screen_y, depth = render.world_to_screen(
        x - camera_x,
        y - camera_y,
        z - camera_z
    )

    if depth < 1 then
        render.scale(1 / screen.scale_factor)

        render.line(
            screen.width / 2 * screen.scale_factor,
            screen.height / 2 * screen.scale_factor,
            screen_x,
            screen_y,
            1,
            r,
            g,
            b,
            a
        )

        render.scale(screen.scale_factor)
    end
end

local noti_time = 750

module_manager.register(module_name, {
    on_enable = function()
        reset_aura()
    end,
    on_pre_update = function(xZto)
        local reach = module_manager.option(module_name, "reach")
        if reach == 3.001 then reach = 3 end
        exports.target = get_target(reach)
        if exports.target then
            rotations.yaw, rotations.pitch = angles_for_entity(exports.target)
            handle_attack(exports.target, reach, false)
        else
            reset_aura()
        end
    end,
    on_pre_motion = function(event)
        if is_scaffold() or not exports.target then return end
        event.yaw = rotations.yaw
        event.pitch = rotations.pitch
        event.correct_angles = true
        return event
    end,
    on_post_motion = function()
        if exports.target then
            handle_attack(exports.target, reach, true)
        end
    end,
    on_render_screen = function(event)
        if exports.target and module_manager.option(module_name, "render") then
            local x, y, z = world.render_position(exports.target)
            local r, g, b, a = 103, 61, 162, 60
            if world.hurt_time(exports.target) and world.hurt_time(exports.target) > 0 then
                r, g, b, a = 123, 81, 182, 60
            end
            if x then
                render_player_hitbox(x, y, z, r, g, b, a, false)
            
                render_line_to_world(x, y + 1.62, z, 255, 255, 255, 255, event)
            end
        end
    end,
    on_disable = function()
        reset_aura()
    end
})

module_manager.register_number(module_name, "reach", 3.001, 6.001, 3.001)
module_manager.register_boolean(module_name, "weapon-only")

module_manager.register_boolean(module_name, "naked")
module_manager.register_boolean(module_name, "teams")
module_manager.register_boolean(module_name, "mob")

module_manager.register_boolean(module_name, "render")
module_manager.register_number(module_name, "autoblock", 0, 4, 1)

-- !TARGET HUD STARTS HERE!

local text_format = {
    obfuscated = '\194\167k',
    bold = '\194\167l',
    strikethrough = '\194\167m',
    underline = '\194\167n',
    italic = '\194\167o',
    reset = '\194\167r'
}

local symbols = {
    heart = '\226\157\164'
}

local minecraft_colors = {
    dark_red = {
        string = '\194\1674',
        rgb = {
            r = 170,
            g = 0,
            b = 0
        }
    },
    red = {
        string = '\194\167c',
        rgb = {
            r = 255,
            g = 85,
            b = 85
        }
    },
    gold = {
        string = '\194\1676',
        rgb = {
            r = 255,
            g = 170,
            b = 0
        }
    },
    yellow = {
        string = '\194\167e',
        rgb = {
            r = 255,
            g = 255,
            b = 85
        }
    },
    dark_green = {
        string = '\194\1672',
        rgb = {
            r = 0,
            g = 170,
            b = 0
        }
    },
    green = {
        string = '\194\167a',
        rgb = {
            r = 85,
            g = 255,
            b = 85
        }
    },
    aqua = {
        string = '\194\167b',
        rgb = {
            r = 85,
            g = 255,
            b = 255
        }
    },
    dark_aqua = {
        string = '\194\1673',
        rgb = {
            r = 0,
            g = 170,
            b = 170
        }
    },
    dark_blue = {
        string = '\194\1671',
        rgb = {
            r = 0,
            g = 0,
            b = 170
        }
    },
    blue = {
        string = '\194\1679',
        rgb = {
            r = 85,
            g = 85,
            b = 255
        }
    },
    light_purple = {
        string = '\194\167d',
        rgb = {
            r = 255,
            g = 85,
            b = 255
        }
    },
    dark_purple = {
        string = '\194\1675',
        rgb = {
            r = 170,
            g = 0,
            b = 170
        }
    },
    white = {
        string = '\194\167f',
        rgb = {
            r = 255,
            g = 255,
            b = 255
        }
    },
    gray = {
        string = '\194\1677',
        rgb = {
            r = 170,
            g = 170,
            b = 170
        }
    },
    dark_gray = {
        string = '\194\1678',
        rgb = {
            r = 85,
            g = 85,
            b = 85
        }
    },
    black = {
        string = '\194\1670',
        rgb = {
            r = 0,
            g = 0,
            b = 0
        }
    }
}

local start_time = client.time() * 1000

local materials = {
    -- !!!
}

local item_util = {
    item_material = function(item)
        -- for pairs(materials) do stuff
    end
}

local string_util = {
    contains = function(string, search)
        return string.find(string.lower(string), string.lower(search))
    end,
    number_to_decimal_string = function(number, decimal)
        local shift = 10^(decimal or 2)
        local number = math.floor(number * shift + 0.5) / shift
        local prefix = number > 0 and '+' or ''
        if number == math.floor(number) then number = tostring(number.."."..("0"):rep(decimal)) end
        number = prefix..number
        return number
    end
}

local color_util = {
    color = {
        new = function(r,g,b)
            return {
                r = r,
                g = g,
                b = b
            }
        end
    },
    create_fade_table = function(color,color_2,steps)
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
    end,
    item_colors = {
        ['diamond'] = minecraft_colors.aqua,
        ['gold'] = minecraft_colors.gold,
        ['iron'] = minecraft_colors.white,
        ['stone'] = minecraft_colors.dark_gray,
        ['wood'] = {
            string = ' nil ',
            color = {
                r = 170,
                g = 85,
                b = 0
            }
        },
        ['none'] = minecraft_colors.gray
    },
    color_for_hearts = function(hearts)
        if hearts >= 15 then
            return minecraft_colors.green
        elseif hearts >= 10 then
            return minecraft_colors.yellow
        elseif hearts >= 5 then
            return minecraft_colors.gold
        end
        return minecraft_colors.red
    end,
    color_for_heart_difference = function(difference)
        if difference > 0 then
            return minecraft_colors.green
        elseif difference == 0 then
            return minecraft_colors.gold
        end
        return minecraft_colors.red
    end
}

local prev_positions = {
    ['exampe'] = {
        x = 1
    }
}

function save_position(name, value)
    prev_positions[name] = value
end

local render_util = {
    outline_rect = function(x,y,x2,y2,size,color,alpha,connect_corners)
        if connect_corners then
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
        else
            render.rect(
                x, y - size,
                x2, y,
                color.r, color.g, color.b, alpha
            )
            render.rect(
                x, y2,
                x2, y2 + size,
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
    end,
    player_head = function(x,y,x2,y2,player_id)
        if not world.name(player_id) then return end
        render.player_head(
            x,y,
            x2-x,
            player_id
        )
    end,
    color_fade_bar = function(x,y,x2,y2,color_fade_table)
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
    end,
    exponential_animation = function(x,x2,speed)
        local fps_multiplier = 60 / client.fps()
        local new_x = x
        if x < x2 then
            new_x = x + (x - x2) * -speed * fps_multiplier
        elseif x > x2 then
            new_x = x - (x - x2) * speed * fps_multiplier
        end
        return new_x
    end,
}

local target_hud_util = {
    module_name = 'targethud',
    colors = {
        back_ground = {
            rgb = color_util.color.new(11, 11, 11),
            alpha = 130
        },
        outline = {
            rgb = color_util.color.new(11, 11, 11),
            alpha = 255
        },
        label = {
            rgb = color_util.color.new(30, 30, 30),
            alpha = 255
        }
    },
    fight_status = {
        winning = 1,
        tie = 0,
        losing = -1,
        null = 42
    },

    get_fight_status_string = function(status, color)
        local fight_status = {
            winning = 1,
            tie = 0,
            losing = -1,
            null = 42
        }
        local color_prefix = ''
        local status_string = ''
        if status == fight_status.winning then
            status_string = 'winning'
            color_prefix = minecraft_colors.green.string
        elseif status == fight_status.losing then
            status_string = 'losing'
            color_prefix = minecraft_colors.red.string
        elseif status == fight_status.tie then
            status_string = 'tie'
            color_prefix = minecraft_colors.gold.string
        else
            status_string = ''
            color_prefix = minecraft_colors.gold.string
        end
        if color then status_string = color_prefix..status_string end
        return status_string
    end,

    get_target_client = function(status, color)
        local function get_random_client()
            local random = math.random()
            if random <= 0.1 then
                return 'Raven b4'
            elseif random <= 0.2 then
                return 'Myau'
            elseif random <= 0.3 then
                return 'Rise'
            elseif random <= 0.4 then
                return 'Vape v4'
            elseif random <= 0.5 then
                return 'Opal'
            elseif random <= 0.6 then
                return 'Dawn'
            elseif random <= 0.7 then
                return 'Novoline'
            elseif random <= 0.8 then
                return 'Adjust'
            elseif random <= 0.9 then
                return 'Raven bs'
            else
                return 'Whiteout'
            end
        end
        return get_random_client()
    end,

    get_fight_status = function(enemy_id)
        if not world.name(enemy_id) then return 42 end
        local player_id = player.id()
        if world.health(player_id) > world.health(enemy_id) then
            return 1
        elseif world.health(player_id) == world.health(enemy_id) then
            return 0
        end
        return -1
    end,

    get_health_percentage = function(enemy_id)
        return math.max(0, math.min(world.health(enemy_id), world.max_health(enemy_id)) / world.max_health(enemy_id))
    end,

    position = {
        x = 675,
        y = 375
    },

    target_hud_width = 0,
    target_hud_height = 0,

    is_moving_hud = false,
    click_offset = {
        x = 0,
        y = 0
    },
    held_last_frame = false,

    health_bar_length = 0,
    health_bar_shadow_length = 0,
    enemy_id = nil
}

local target_hud = {
    set_target = function(enemy_id)
        target_hud_util.enemy_id = enemy_id
    end,
    move = function(event)
        if (client.gui_name() == "chat") then
            if not world.name(target_hud_util.enemy_id) then target_hud_util.enemy_id = player.id() end
            if target_hud_util.is_moving_hud then
                if not input.is_mouse_down(0) then
                    target_hud_util.is_moving_hud = false
                else
                    target_hud_util.position.x = event.mouse_x + target_hud_util.click_offset.x
                    target_hud_util.position.y = event.mouse_y + target_hud_util.click_offset.y
                end
            else
                if event.mouse_x >= target_hud_util.position.x and event.mouse_x <= target_hud_util.position.x + target_hud_util.target_hud_width then
                    if event.mouse_y >= target_hud_util.position.y and event.mouse_y <= target_hud_util.position.y + target_hud_util.target_hud_height then
                        if input.is_mouse_down(0) and not target_hud_util.held_last_frame then
                            target_hud_util.is_moving_hud = true
                            target_hud_util.click_offset.x = target_hud_util.position.x - event.mouse_x
                            target_hud_util.click_offset.y = target_hud_util.position.y - event.mouse_y
                        end
                    end
                end
            end
        else
            target_hud_util.is_moving_hud = false
        end
        target_hud_util.held_last_frame = input.is_mouse_down(0)
    end,
    draw = function(x,y,event)
        local x = math.floor(x) + .5
        local y = math.floor(y) + .5
        local enemy_id = target_hud_util.enemy_id

        if not world.name(enemy_id) then
            target_hud_util.health_bar_length = 0
            target_hud_util.health_bar_shadow_length = 0
            return 0, 0 
        end

        local cfont_correction = {
            label = render.is_cfont() and 1 or 0,
            name = render.is_cfont() and 2.5 or 0,
            health = render.is_cfont() and 1.25 or 0
        }

        local enemy_inv = world.inventory(enemy_id)

        local really_long_name = 'WWWWWWWWWWWWWWWW'
        local player_id = player.id()
        local enemy_name = world.name(enemy_id)
        local enemy_health = world.health(enemy_id)
        local heart_difference = world.health(player_id) - world.health(enemy_id)

        local fade_steps = 32
        local fade_bar_color = color_util.create_fade_table(color_util.color.new(188, 105, 255),color_util.color.new(103, 61, 162),fade_steps)

        local text_scale = 0.85
        local medium_text_scale = 0.75
        local small_text_scale = 0.65

        local line_width = 0.5
        
        local padding = 3
        local padding_medium = 2.5
        local padding_small = 2

        local label = 'Target Hud'
        local label_size = 8

        local head_x, head_y = padding_medium, label_size + padding
        local head_size = 24

        local health_bar_x, health_bar_y = padding_medium, head_y + head_size + padding_medium
        local health_bar_girth = 2

        local health_string = string_util.number_to_decimal_string(heart_difference, 1) .. ' ' .. minecraft_colors.red.string .. symbols.heart

        local enemy_name_length = render.get_string_width(enemy_name) * medium_text_scale

        local name_x, name_y = head_x + head_size + padding, head_y + 1 --head_y + head_size - (8 * text_scale)

        local text_padding = 10
        local hearts_x, hearts_y = name_x + enemy_name_length + padding, name_y

        local health_string_length = render.get_string_width(health_string) * small_text_scale

        local min_width = 120
        local needed_length = enemy_name_length + name_x + padding + health_string_length + padding
        --render.line(x + needed_length,0,x + needed_length, 1000, 2, 255, 255, 255, 255)
        local width = math.max(min_width, needed_length)

        local height = health_bar_y + health_bar_girth + padding_medium

        local item_size = 16

        local health_bar_max_length = width - health_bar_x
        local health_bar_intended_length = health_bar_max_length * target_hud_util.get_health_percentage(enemy_id)
        target_hud_util.health_bar_length = render_util.exponential_animation(target_hud_util.health_bar_length, health_bar_intended_length, 0.32)
        target_hud_util.health_bar_shadow_length = math.max(render_util.exponential_animation(target_hud_util.health_bar_shadow_length, math.max(0,target_hud_util.health_bar_length - 1), 0.16),target_hud_util.health_bar_length)

        local back_ground_color, back_ground_alpha = target_hud_util.colors.back_ground.rgb, target_hud_util.colors.back_ground.alpha
        render.rect(
            x,y,
            x + width, y + height,
            back_ground_color.r, back_ground_color.g, back_ground_color.b, back_ground_alpha
        )

        local label_color, label_alpha = target_hud_util.colors.label.rgb, target_hud_util.colors.label.alpha
        render.rect(
            x,y,
            x + width, y + label_size,
            label_color.r, label_color.g, label_color.b, label_alpha
        )

        local outline_color, outline_alpha = target_hud_util.colors.outline.rgb, target_hud_util.colors.outline.alpha
        render_util.outline_rect(
            x,y,
            x + width, y + height,
            line_width,
            outline_color, outline_alpha,
            false
        )

        render_util.color_fade_bar(
            x,y + label_size,
            x + width, y + label_size + line_width,
            fade_bar_color
        )

        -- head
        render.player_head(
            x + head_x,
            y + head_y,
            head_size,
            enemy_id
        )

        render_util.outline_rect(
            x + head_x , y + head_y,
            x + head_x + head_size, y + head_y + head_size - .5,
            line_width,
            outline_color, outline_alpha,
            false
        )

        -- bar
        render.rect(
            x + health_bar_x, y + health_bar_y,
            x + health_bar_max_length, y + health_bar_y + health_bar_girth,
            label_color.r, label_color.g, label_color.b, label_alpha
        )

        local bar_shadow_color = color_util.color.new(255,255,255)
        render.rect(
            x + health_bar_x, y + health_bar_y,
            x + math.min(target_hud_util.health_bar_shadow_length, health_bar_max_length), y + health_bar_y + health_bar_girth,
            bar_shadow_color.r, bar_shadow_color.g, bar_shadow_color.b, 255
        )

        render_util.color_fade_bar(
            x + health_bar_x, y + health_bar_y,
            x + math.min(target_hud_util.health_bar_length, health_bar_max_length), y + health_bar_y + health_bar_girth,
            fade_bar_color
        )

        render_util.outline_rect(
            x + health_bar_x, y + health_bar_y,
            x + health_bar_max_length, y + health_bar_y + health_bar_girth,
            line_width,
            outline_color, outline_alpha,
            false
        )

        -- label
        local label_scale = label_size / 12
        render.scale(label_scale)
        render.string_shadow(
            label, 
            (x + width / 2 - (render.get_string_width(label) * label_scale) / 2) / label_scale, 
            (y + label_size / 2 - (4 * label_scale) - cfont_correction.label) / label_scale,
            255, 255, 255, 255
        )
        render.scale(1/label_scale)

        -- text
        render.scale(medium_text_scale)

        render.string_shadow(
            enemy_name, 
            (x + name_x) / medium_text_scale, 
            (y + name_y - cfont_correction.name) / medium_text_scale,
            255, 255, 255, 255
        )

        render.scale(1/medium_text_scale)

        local item_y = y + health_bar_y - item_size - padding_medium
        local items = {}

        items[#items + 1] = x + name_x
        for i = 1, 4 do
            items[#items + 1] = x + name_x + ((item_size + padding_small) * i)
        end

        if module_manager.option(target_hud_util.module_name, "slots") then
            for _, item_x in ipairs(items) do
                render.rect(
                    item_x, item_y,
                    item_x + item_size, item_y + item_size,
                    label_color.r, label_color.g, label_color.b, 100
                )
                render_util.outline_rect(
                    item_x, item_y,
                    item_x + item_size, item_y + item_size,
                    line_width,
                    outline_color, outline_alpha,
                    false
                )
            end
        end

        render.item(enemy_inv.hand, x + name_x, item_y)
        render.item(enemy_inv.helmet, x + name_x + ((item_size + padding_small) * 1), item_y)
        render.item(enemy_inv.chestplate, x + name_x + ((item_size + padding_small) * 2), item_y)
        render.item(enemy_inv.leggings, x + name_x + ((item_size + padding_small) * 3), item_y)
        render.item(enemy_inv.boots, x + name_x + ((item_size + padding_small) * 4), item_y)


        render.scale(small_text_scale)
        render.string_shadow(
            --color_util.color_for_hearts(enemy_health).string .. string_util.number_to_decimal_string(enemy_health, 1) .. ' ' .. minecraft_colors.red.string .. symbols.heart,
            health_string, -- color_util.color_for_heart_difference(heart_difference).string .. 
            (x + width - (render.get_string_width(health_string) * small_text_scale) - padding) / small_text_scale, 
            --(y + health_bar_y - (8 * small_text_scale) - padding_medium) / small_text_scale,
            (y + name_y - cfont_correction.health) / small_text_scale,
            255, 255, 255, 255
        )

        render.scale(1/small_text_scale)

        --fill empty space

        target_hud_util.target_hud_width, target_hud_util.target_hud_height = width, height
    end
}

module_manager.register(target_hud_util.module_name, {
    on_enable = function()
        target_hud_util.health_bar_length = 0
        target_hud_util.health_bar_shadow_length = 0
    end,
    on_render_screen = function(event)
        local alpha =  255
        local center_x, center_y = event.width / 2, event.height / 2
        local x,y = center_x - 50, center_y - 50
        local x2,y2 = center_x + 50, center_y + 50
        local player_id = player.id()
        local target_hud_position = target_hud_util.position
        target_hud.set_target(exports.target)
        target_hud.move(event)
        target_hud.draw(target_hud_position.x, target_hud_position.y, event)
    end
})

module_manager.register_boolean(target_hud_util.module_name, "slots")