local module_name = "watchdog_speed"

local last_distance = nil
local stage = nil
local move_speed = nil
local on_ground = nil
local last_x, last_y, last_z = nil, nil, nil

local jump_flag = false

local function found_in_string(str,search)
    return string.find(string.lower(str), string.lower(search))
end

local function player_is_moving()
    local forward, strafe = player.strafe()
    return forward ~= 0 or strafe ~= 0
end

local function get_base_move_speed(apply_speed_potion)
    local speed_amplifier = player.get_potion_amplifier(1)
    local speed = 0.221
    if player.is_in_cobweb() then speed = speed * 0.4751131221719457 end
    if player.is_in_water() then speed = speed * 0.5203619909502263 end
    if player.is_sneaking() then speed = speed * 0.5882352941176471 end
    if player.sprinting() then speed = speed * 1.3 end
    if apply_speed_potion and speed_amplifier then speed = speed * (1.0 + 0.2 * (speed_amplifier + .65)) end
    return speed
end

local function set_x(x)
    local mx,my,mz = player.motion()
    player.set_motion(x,my,mz)
end

local function set_y(y)
    local mx,my,mz = player.motion()
    player.set_motion(mx,y,mz)
end

local function set_z(z)
    local mx,my,mz = player.motion()
    player.set_motion(mx,my,z)
end

local function hypot(a, b)
    return math.sqrt(a * a + b * b)
end

local function angle_between(x1, z1, x2, z2)
    if x1 == x2 and z1 == z2 then return -1 end
    local a = math.atan2(x2 - x1, z1 - z2) + math.pi
    if a < 0 then a = a + math.pi * 2 end
    return math.deg(a)
end

local function last_move_angle()
    local x, y, z = player.position()
    return angle_between(last_x, last_z, x, z)
end

local function last_move_distance()
    local x, y, z = player.position()
    return hypot(x - last_x, z - last_z)
end

local function to_vetor(yaw_deg, len)
    return len * math.cos(math.rad(yaw_deg + 90)), len * math.sin(math.rad(yaw_deg + 90))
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

local function wrap_yaw(yaw)
    yaw = yaw % 360
    if yaw > 180 then yaw = yaw - 360 end
    return yaw
end

local function should_target_strafe()
    return jump_flag and module_manager.option(module_name, "target-strafe")
end

local function is_void(x, y, z)
    while y > 0 do
        if world.block(x, y, z) ~= "tile.air" then
            return false
        end
        y = y - 1
    end
    return true
end

local clock_wise = true

local function is_safe(p)
    local x, y, z = player.position()
    return not is_void(p.x, math.min(p.y + 1, y + 1), p.z)
end

local function step_index(i, dir, count)
    return ((i - 1 + dir) % count) + 1
end

local function target_strafe_yaw()
    local target = variables.wd_killaura.target
    if not target then return nil end

    local strafe_points = module_manager.option(module_name, "strafe-points")
    local reach_threshold = module_manager.option(module_name, "reach-threshold")

    local x, y, z = world.position(target)
    local px, py, pz = player.position()
    local distance = module_manager.option(module_name, "target-strafe-distance")

    local points = {}
    for i = 0, strafe_points - 1 do
        local angle = (i / strafe_points) * math.pi * 2
        local p = {
            x = x + math.cos(angle) * distance,
            z = z + math.sin(angle) * distance,
            y = y
        }
        p.safe = is_safe(p)
        points[i + 1] = p
    end

    local closest_index, closest_dist = nil, math.huge
    for i, p in ipairs(points) do
        if p.safe then
            local dx, dz = p.x - px, p.z - pz
            local d = math.sqrt(dx * dx + dz * dz)
            if d < closest_dist then
                closest_dist = d
                closest_index = i
            end
        end
    end

    if not closest_index then return nil end

    local target_index = closest_index
    if closest_dist <= reach_threshold then
        local dir = clock_wise and 1 or -1
        local next_index = step_index(closest_index, dir, strafe_points)

        if not points[next_index].safe then
            clock_wise = not clock_wise
            dir = -dir
            next_index = step_index(closest_index, dir, strafe_points)

            if not points[next_index].safe then
                next_index = closest_index
            end
        end

        target_index = next_index
    end

    local point = points[target_index]

    local yaw = math.deg(math.atan2(point.z - pz, point.x - px)) - 90
    return wrap_yaw(yaw)
end

local function vec3(x, y, z)
    return { x = x, y = y, z = z }
end

local function get_strafe_points(target)
    local strafe_points = module_manager.option(module_name, "strafe-points")

    local x, y, z = world.render_position(target)
    local radius = module_manager.option(module_name, "target-strafe-distance")

    local points = {}
    for i = 0, strafe_points - 1 do
        local angle = (i / strafe_points) * math.pi * 2
        points[i + 1] = vec3(
            x + math.cos(angle) * radius,
            y,
            z + math.sin(angle) * radius
        )
    end
    return points
end

local function render_strafe_points(event)
    local target = variables.wd_killaura.target
    if not target then return nil end

    local points = get_strafe_points(target)
    local cx, cy, cz = player.camera_position()

    local screen = {}
    for i, p in ipairs(points) do
        screen[i] = vec3(render.world_to_screen(p.x - cx, p.y - cy, p.z - cz))
    end

    render.scale(1 / event.scale_factor)
    for i = 1, #screen do
        local a = screen[i]
        local b = screen[(i % #screen) + 1]
        if a.z < 1 and b.z < 1 then
            render.line(a.x, a.y, b.x, b.y, 2, 103, 61, 162, 200)
        end
    end
    render.scale(event.scale_factor)
end

local function get_move_direction360()
    local direction = should_target_strafe() and target_strafe_yaw() or get_move_direction()
    while direction < 0 do direction = direction + 360 end
    return direction
end

local function add(a, b, a2, b2)
    return a + a2, b + b2
end

local function sub(a, b, a2, b2)
    return a - a2, b - b2
end

local function shorten_vector(x, y, length)
    local magnitude = math.sqrt(x * x + y * y)

    if magnitude == 0 then
        return 0, 0
    end

    local scale = length / magnitude

    return x * scale, y * scale
end

local function strafe_limited(event, speed, max_strafe)
    local prev_x, prev_z = to_vetor(last_move_angle(), last_move_distance())
    local wanted_x, wanted_z = to_vetor(get_move_direction360(), speed)
    local result_x, result_z = nil, nil
    if hypot(sub(prev_x, prev_z, wanted_x, wanted_z)) > max_strafe then
        result_x, result_z = add(prev_x, prev_z, to_vetor(get_move_direction360(), max_strafe))
    else
        result_x, result_z = wanted_x, wanted_z
    end
    if hypot(result_x, result_z) > speed then result_x, result_z = shorten_vector(result_x, result_z, speed) end
    set_x(result_x)
    event.x = result_x
    set_z(result_z)
    event.z = result_z
end

module_manager.register(module_name, {
    on_enable = function()
        last_distance = 0
        stage = 2
        move_speed = get_base_move_speed()
        on_ground = player.on_ground()
        last_x, last_y, last_z = player.position()
    end,
    on_disable = function()

    end,
    on_pre_update = function(xZto)
        if input.is_key_down(57) then 
            input.set_pressed("key.jump", false) 
            jump_flag = true 
        else
            jump_flag = false
        end
    end,
    on_post_update = function()
        on_ground = player.on_ground()
    end,
    on_pre_motion = function()
        local px, py, pz = player.prev_position()
        local x, y, z = player.position()
        last_distance = hypot(x - px, z - pz)
    end,
    on_player_move = function(event)
        local base_speed = get_base_move_speed(true)
        if not player_is_moving() then
            move_speed = base_speed
        end

        player.set_sprinting(true)

        if stage == 2 then
            if player_is_moving() and on_ground then
                local jump_y = module_manager.option(module_name, "jump-motion")
                set_y(jump_y)
                event.y = jump_y
                move_speed = base_speed * 2.0356
            end
        elseif stage == 3 then
            move_speed = last_distance - 0.73 * (last_distance - base_speed)
        else
            local x, y, z = player.position()
            local ground_below = world.block(x, y - event.y, z) ~= "tile.air"
            if (player.collided_vertically()) and stage > 0 then
                stage = player_is_moving() and 1 or 0
            end
            move_speed = last_distance - (last_distance / 100)
        end

        local x, y, z = player.position()
        local below = world.block(x, y -0.001, z)
        if move_speed > 1.1 and (found_in_string(below, "stair") or found_in_string(below, "slab")) then
            move_speed = base_speed
        end

        move_speed = math.max(move_speed, base_speed)

        if not player_is_moving() then
            set_x(0)
            event.x = 0
            set_z(0)
            event.z = 0
            move_speed = 0
        end

        if player.hurt_time() == 9 then
            move_speed = move_speed * module_manager.option(module_name, "damage-boost")
        end

        strafe_limited(event, move_speed, module_manager.option(module_name, "strafe-amount"))

        if player_is_moving() then stage = stage + 1 end

        last_x, last_y, last_z = player.position()

        return event
    end,
    on_render_screen = function(event)
        if should_target_strafe() then
            render_strafe_points(event)
        end
    end
})

module_manager.register_number(module_name, "jump-motion", 0.00, 1.00, 0.4011)
module_manager.register_number(module_name, "strafe-amount", 0.00, 1.00, 0.20)
module_manager.register_number(module_name, "damage-boost", 1.00, 2.00, 1.25)
module_manager.register_boolean(module_name, "target-strafe")
module_manager.register_number(module_name, "target-strafe-distance", 0.00, 6.00, 1.75)
module_manager.register_number(module_name, "strafe-points", 3, 32, 7)
module_manager.register_number(module_name, "reach-threshold", 0.00, 2.00, .75)