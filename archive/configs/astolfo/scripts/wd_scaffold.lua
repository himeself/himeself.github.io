local module_name = "scuffold"
local speed_name = "watchdog_speed"

local ray_trace = {
    nothing = 1,
    block = 2,
    entity = 3
}

local ticks = {
    off_ground = 0,
    on_ground = 0
}

local slot = {
    current = nil,
    best = nil,
    start = nil
}

local rotations = {
    yaw = 0,
    pitch = 0
}

local rotation_modes = {
    backwards = 1,
    closest = 2,
    dynamic = 3,
    dynamic_diagonal = 4,
    forward = 5,
    diagonal_strict = 6
}

local last_place = {
    tick = 0,
    face = nil,
    position = {
        x = nil,
        y = nil,
        z = nil
    }
}

local last_search = {
    face = nil
}

local first_place = false

local function is_valid_pitch(pitch)
    return true
end

local function is_moving()
    local forward, strafe = player.strafe()
    return forward ~= 0 or strafe ~= 0
end

local function is_empty(x,y,z)
    return world.block(x,y,z) == "tile.air"
end

local hitbox_size = .3

local hitbox_corners = {
    {x = -hitbox_size, z = -hitbox_size},
    {x = hitbox_size, z = -hitbox_size},
    {x = hitbox_size, z = hitbox_size},
    {x = -hitbox_size, z = hitbox_size}
}

local function pos_on_ground(x,y,z)
    for index, offset in pairs(hitbox_corners) do
        if not is_empty(x + offset.x, y - .1, z + offset.z) then
            return true
        end
    end
    return false
end

local function corners_in_air(x,y,z)
    local corners = 0
    for index, offset in pairs(hitbox_corners) do
        if is_empty(x + offset.x, y - .5, z + offset.z) then
            corners = corners + 1
        end
    end
    return corners
end

local function is_on_edge(x, y, z)
    if not player.on_ground() then
        return false
    end

    local mx, _, mz = player.motion()

    if corners_in_air(x, y, z) <= 1 then
        return false
    end

    local fx = x - math.floor(x)
    local fz = z - math.floor(z)

    local margin = module_manager.option(module_name, "edge-margin")

    local motion_threshold = 0.01

    if fx < margin or fx > 1 - margin or fz > 1 - margin or fz < margin then
        return true
    end

    return false
end

local last_forward, last_strafe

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

local faces = {
    down = 1,
    up = 2,
    north = 3,
    south = 4,
    west = 5,
    east = 6
}

local function moved_diagonally_from_last_place(x,y,z)
    if not last_place.position.x then return true end
    if math.floor(x) ~= math.floor(last_place.position.x) and math.floor(z) ~= math.floor(last_place.position.z) then
        return true
    end
    return false
end

local function next_position(prevent_fall)
    local x,y,z = player.position()
    local mx,my,mz = player.motion()
    return x + mx, y + (prevent_fall and 0 or my), z + mz
end

local function simulate_ticks(t)
    local x, y, z = player.position()
    local mx, my, mz = player.motion()

    for i = 1, t do
        x = x + mx
        z = z + mz
    end

    return { x = x, y = y, z = z }
end

local function yaw_difference(yaw_a, yaw_b)
    local a = yaw_a % 360
    local b = yaw_b % 360
    local diff = a - b
    diff = (diff + 180) % 360 - 180
    return math.abs(diff)
end

local function offset_block_position(x,y,z,face) 
    if face == faces.down then
        return x, y - 1, z
    elseif face == faces.up then
        return x, y + 1, z
    elseif face == faces.north then
        return x, y, z - 1
    elseif face == faces.south then
        return x, y, z + 1
    elseif face == faces.west then
        return x - 1, y, z
    elseif face == faces.east then
        return x + 1, y, z
    end
end

local function block_face_center(x,y,z,face,random)
    local function offset()
        if not random then return .5 end
        return 0.1 + (0.9 - 0.1) * math.random()
    end
    if face == faces.down then
        return x + offset(), y, z + offset()
    elseif face == faces.up then
        return x + offset(), y + 1, z + offset()
    elseif face == faces.north then
        return x + offset(), y + offset(), z
    elseif face == faces.south then
        return x + offset(), y + offset(), z + 1
    elseif face == faces.west then
        return x, y + offset(), z + offset()
    elseif face == faces.east then
        return x + 1, y + offset(), z + offset()
    end
end

local function opposite_face(face)
    if face == faces.down then
        return faces.up
    elseif face == faces.up then
        return faces.down
    elseif face == faces.north then
        return faces.south
    elseif face == faces.south then
        return faces.north
    elseif face == faces.west then
        return faces.east
    elseif face == faces.east then
        return faces.west
    end
end

local function angles_to_from(tx, ty, tz, px, py, pz)
    py = py + player.eye_height()

    local dx = tx - px
    local dy = ty - py
    local dz = tz - pz

    local horizontal = math.sqrt(dx*dx + dz*dz)
    local distance_sq = dx*dx + dy*dy + dz*dz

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

local function is_diagonal(limit)
    limit = limit or 35
    local normalized = (movement_yaw() % 90 + 90) % 90
    local dist_to_diagonal = math.abs(normalized - 45)
    return dist_to_diagonal <= limit
end

local quarter = 1
local last_diagonal = false

local function godbridge_offset()
    local backwards_yaw = movement_yaw() - 180
    local normalized = movement_yaw() % 360
    if is_diagonal() then
        last_diagonal = true
        return backwards_yaw
    elseif last_diagonal then
        quarter = ((normalized - (normalized % 45)) / 45) % 2 == 0 and 1 or -1
        last_diagonal = false
    end
    return backwards_yaw + (45 * quarter)
end

local function signed_yaw_diff(from, to)
    local diff = (to - from + 180) % 360 - 180
    return diff
end

local function yaw_distance_to_arc(a, b, y)
    local ab = signed_yaw_diff(a, b)
    local ay = signed_yaw_diff(a, y)

    if (ab >= 0 and ay >= 0 and ay <= ab) or
    (ab <  0 and ay <= 0 and ay >= ab) then
        return 0
    end

    return math.min(math.abs(ay), math.abs(signed_yaw_diff(b, y)))
end

local face_inset = 0.012

local function place_reach()
    return module_manager.option(module_name, "place-reach") or 4.5
end

local engine_ray_budget = 64
local eye_plane_eps = 1e-4

local function aim_margin()
    return module_manager.option(module_name, "aim-margin") or 0.35
end

local face_axis = {
    [faces.down]  = { axis = 2, dir = -1 },
    [faces.up]    = { axis = 2, dir =  1 },
    [faces.north] = { axis = 3, dir = -1 },
    [faces.south] = { axis = 3, dir =  1 },
    [faces.west]  = { axis = 1, dir = -1 },
    [faces.east]  = { axis = 1, dir =  1 },
}

local function face_rect(bx, by, bz, face, inset)
    local info = face_axis[face]
    if not info then return nil end

    inset = inset or face_inset

    local min_x, min_y, min_z = bx + inset, by + inset, bz + inset
    local max_x, max_y, max_z = bx + 1 - inset, by + 1 - inset, bz + 1 - inset

    if info.axis == 1 then
        local c = info.dir < 0 and bx or bx + 1
        min_x, max_x = c, c
    elseif info.axis == 2 then
        local c = info.dir < 0 and by or by + 1
        min_y, max_y = c, c
    else
        local c = info.dir < 0 and bz or bz + 1
        min_z, max_z = c, c
    end

    return min_x, min_y, min_z, max_x, max_y, max_z, info.axis, info.dir
end

local function face_center(bx, by, bz, face)
    local min_x, min_y, min_z, max_x, max_y, max_z = face_rect(bx, by, bz, face, 0)
    if not min_x then return nil end
    return (min_x + max_x) * .5, (min_y + max_y) * .5, (min_z + max_z) * .5
end

local function block_from_face_point(x, y, z, face)
    local info = face_axis[face]
    if not info then return nil end

    local ox, oy, oz = 0, 0, 0
    if info.axis == 1 then
        ox = info.dir * .5
    elseif info.axis == 2 then
        oy = info.dir * .5
    else
        oz = info.dir * .5
    end

    return math.floor(x - ox), math.floor(y - oy), math.floor(z - oz)
end

local transparent_to_rays = {
    ["tile.air"]         = true,
    ["tile.water"]       = true,
    ["tile.waterMoving"] = true,
    ["tile.lava"]        = true,
    ["tile.lavaMoving"]  = true,
    ["tile.portal"]      = true,
}

local block_cache = {}
local block_cache_key = nil
local world_revision = 0

local function invalidate_block_cache()
    world_revision = world_revision + 1
end

local function cached_block(x, y, z)
    local key = player.ticks_existed() .. "|" .. world_revision
    if key ~= block_cache_key then
        block_cache = {}
        block_cache_key = key
    end

    local id = x .. ":" .. y .. ":" .. z
    local name = block_cache[id]
    if name == nil then
        name = world.block(x, y, z) or "tile.air"
        block_cache[id] = name
    end

    return name
end

local function blocks_ray(x, y, z)
    return not transparent_to_rays[cached_block(x, y, z)]
end

local function path_obstructed(ex, ey, ez, tx, ty, tz, bx, by, bz)
    local vx, vy, vz = math.floor(ex), math.floor(ey), math.floor(ez)
    if vx == bx and vy == by and vz == bz then return false end

    local dx, dy, dz = tx - ex, ty - ey, tz - ez

    local step_x = dx > 0 and 1 or -1
    local step_y = dy > 0 and 1 or -1
    local step_z = dz > 0 and 1 or -1

    local function setup(o, d, v, step)
        local ad = math.abs(d)
        if ad < 1e-9 then return math.huge, math.huge end
        local boundary = (step > 0) and (v + 1 - o) or (o - v)
        return boundary / ad, 1 / ad
    end

    local t_max_x, t_delta_x = setup(ex, dx, vx, step_x)
    local t_max_y, t_delta_y = setup(ey, dy, vy, step_y)
    local t_max_z, t_delta_z = setup(ez, dz, vz, step_z)

    for _ = 1, 64 do
        if math.min(t_max_x, t_max_y, t_max_z) > 1 then
            return false
        end

        if t_max_x <= t_max_y and t_max_x <= t_max_z then
            vx = vx + step_x
            t_max_x = t_max_x + t_delta_x
        elseif t_max_y <= t_max_z then
            vy = vy + step_y
            t_max_y = t_max_y + t_delta_y
        else
            vz = vz + step_z
            t_max_z = t_max_z + t_delta_z
        end

        if vx == bx and vy == by and vz == bz then
            return false
        end

        if blocks_ray(vx, vy, vz) then
            return true
        end
    end

    return true
end

local function look_direction(yaw, pitch)
    local yr, pr = math.rad(yaw), math.rad(pitch)
    local cp = math.cos(pr)
    return -math.sin(yr) * cp, -math.sin(pr), math.cos(yr) * cp
end

local function yaw_towards(dx, dz)
    return math.deg(math.atan2(dz, dx)) - 90
end

local function engine_hits(yaw, pitch, bx, by, bz, face, reach)
    local result, hit_face, rx, ry, rz = player.ray_cast(yaw, pitch, reach)
    return result == ray_trace.block
        and hit_face == face
        and rx == bx and ry == by and rz == bz
end

local function aim_at_face(bx, by, bz, face, px, py, pz, opts)
    local min_x, min_y, min_z, max_x, max_y, max_z, axis, dir =
        face_rect(bx, by, bz, face)
    if not min_x then return nil end

    local ex, ey, ez = px, py + player.eye_height(), pz

    local plane_c     = (axis == 1 and min_x) or (axis == 2 and min_y) or min_z
    local eye_on_axis = (axis == 1 and ex)    or (axis == 2 and ey)    or ez

    if (eye_on_axis - plane_c) * dir < eye_plane_eps then return nil end

    local reach        = opts.reach or place_reach()
    local max_pitch    = opts.max_pitch or 90
    local prefer_pitch = opts.prefer_pitch or rotations.pitch or 0
    local target_yaw   = opts.target_yaw or rotations.yaw or 0

    local footprint
    if axis == 2 then
        footprint = {
            { min_x, min_z }, { max_x, min_z },
            { max_x, max_z }, { min_x, max_z },
        }
    elseif axis == 1 then
        footprint = { { plane_c, min_z }, { plane_c, max_z } }
    else
        footprint = { { min_x, plane_c }, { max_x, plane_c } }
    end

    local center_x = (min_x + max_x) * .5
    local center_z = (min_z + max_z) * .5

    local yaw_lo, yaw_hi

    local inside_column = axis == 2
        and ex >= bx and ex <= bx + 1
        and ez >= bz and ez <= bz + 1

    if not inside_column then
        local ref = yaw_towards(center_x - ex, center_z - ez)
        local lo, hi = 0, 0
        for i = 1, #footprint do
            local d = signed_yaw_diff(
                ref,
                yaw_towards(footprint[i][1] - ex, footprint[i][2] - ez)
            )
            if d < lo then lo = d end
            if d > hi then hi = d end
        end

        if hi - lo <= 179 then
            yaw_lo, yaw_hi = ref + lo, ref + hi
        end
    end

    local margin = aim_margin()
    if yaw_lo then
        if yaw_hi - yaw_lo > 2 * margin then
            yaw_lo, yaw_hi = yaw_lo + margin, yaw_hi - margin
        else
            local mid = (yaw_lo + yaw_hi) * .5
            yaw_lo, yaw_hi = mid, mid
        end
    end

    local function clamp_yaw(y)
        if not yaw_lo then return y end
        local width = signed_yaw_diff(yaw_lo, yaw_hi)
        local d = signed_yaw_diff(yaw_lo, y)
        if d >= 0 and d <= width then return y end
        if math.abs(d) <= math.abs(signed_yaw_diff(yaw_hi, y)) then
            return yaw_lo
        end
        return yaw_hi
    end

    if opts.lock_yaw and yaw_lo
        and math.abs(signed_yaw_diff(clamp_yaw(target_yaw), target_yaw)) > 1e-6 then
        return nil
    end

    local base_yaw = clamp_yaw(target_yaw)

    local yaw_candidates = {}
    local seen_yaw = {}

    local function push_yaw(y)
        y = clamp_yaw(y)
        local key = string.format("%.4f", y % 360)
        if seen_yaw[key] then return end
        seen_yaw[key] = true
        yaw_candidates[#yaw_candidates + 1] = y
    end

    local function fill_yaws()
        push_yaw(base_yaw)

        if opts.lock_yaw then return end

        local spread = { 0.02, 0.05, 0.09, 0.14, 0.2, 0.27, 0.35, 0.44, 0.54, 0.65, 0.77, 0.9, 1.0 }

        if yaw_lo then
            local width = signed_yaw_diff(yaw_lo, yaw_hi)
            for i = 1, #spread do
                push_yaw(base_yaw + width * spread[i])
                push_yaw(base_yaw - width * spread[i])
            end
        else
            for i = 1, #spread do
                push_yaw(base_yaw + spread[i] * 180)
                push_yaw(base_yaw - spread[i] * 180)
            end
        end
    end

    local function pitch_range(yaw)
        local yr = math.rad(yaw)
        local hdx, hdz = -math.sin(yr), math.cos(yr)

        if axis == 2 then
            local s_lo, s_hi = 1e-6, reach

            local function clip(o, d, lo, hi)
                if math.abs(d) < 1e-9 then
                    return o >= lo and o <= hi
                end
                local t1, t2 = (lo - o) / d, (hi - o) / d
                if t1 > t2 then t1, t2 = t2, t1 end
                if t1 > s_lo then s_lo = t1 end
                if t2 < s_hi then s_hi = t2 end
                return true
            end

            if not clip(ex, hdx, min_x, max_x) then return nil end
            if not clip(ez, hdz, min_z, max_z) then return nil end
            if s_lo > s_hi then return nil end

            local dy = ey - plane_c
            local span = reach * reach - dy * dy
            if span <= 0 then return nil end
            span = math.sqrt(span)
            if s_hi > span then s_hi = span end
            if s_lo > s_hi then return nil end

            local a = math.deg(math.atan(dy / s_hi))
            local b = math.deg(math.atan(dy / s_lo))
            if a > b then a, b = b, a end
            return a, b
        end

        local o, d, o2, d2, t0, t1
        if axis == 1 then
            o, d, o2, d2, t0, t1 = ex, hdx, ez, hdz, min_z, max_z
        else
            o, d, o2, d2, t0, t1 = ez, hdz, ex, hdx, min_x, max_x
        end

        if math.abs(d) < 1e-9 then return nil end

        local s = (plane_c - o) / d
        if s <= 1e-6 or s > reach then return nil end

        local along = o2 + d2 * s
        if along < t0 - 1e-6 or along > t1 + 1e-6 then return nil end

        local span = reach * reach - s * s
        if span <= 0 then return nil end
        span = math.sqrt(span)

        local dy_lo = math.max(ey - max_y, -span)
        local dy_hi = math.min(ey - min_y,  span)
        if dy_lo > dy_hi then return nil end

        return math.deg(math.atan(dy_lo / s)), math.deg(math.atan(dy_hi / s))
    end

    local real_x, real_y, real_z = player.position()
    local verify_with_engine = opts.engine_verify
        and math.abs(px - real_x) < 1e-6
        and math.abs(py - real_y) < 1e-6
        and math.abs(pz - real_z) < 1e-6

    local engine_rays = 0
    local center_hits = {}
    local hit_yaw, hit_pitch

    local function engine_ray(yaw, pitch)
        if engine_rays >= engine_ray_budget then return nil end
        engine_rays = engine_rays + 1
        return engine_hits(yaw, pitch, bx, by, bz, face, reach)
    end

    local function engine_accepts(yaw, pitch, robust)
        local key = string.format("%.5f|%.5f", yaw, pitch)
        local center = center_hits[key]
        if center == nil then
            center = engine_ray(yaw, pitch)
            if center == nil then return false end
            center_hits[key] = center
        end
        if not center then return false end
        if not hit_yaw then hit_yaw, hit_pitch = yaw, pitch end
        if not robust or margin <= 0 then return true end

        for sy = -1, 1, 2 do
            for sp = -1, 1, 2 do
                local corner_pitch = math.max(-90, math.min(90, pitch + sp * margin))
                if not engine_ray(yaw + sy * margin, corner_pitch) then
                    return false
                end
            end
        end
        return true
    end

    local function on_face(hx, hy, hz)
        local e = 1e-6
        if axis == 1 then
            return hy >= min_y - e and hy <= max_y + e and hz >= min_z - e and hz <= max_z + e
        elseif axis == 2 then
            return hx >= min_x - e and hx <= max_x + e and hz >= min_z - e and hz <= max_z + e
        end
        return hx >= min_x - e and hx <= max_x + e and hy >= min_y - e and hy <= max_y + e
    end

    local function sweep(pitch_steps, robust)
        for i = 1, #yaw_candidates do
            local yaw = yaw_candidates[i]
            local p_lo, p_hi = pitch_range(yaw)

            if p_lo then
                local lo = math.max(p_lo, -max_pitch)
                local hi = math.min(p_hi,  max_pitch)

                if lo <= hi then
                    if hi - lo > 2 * margin then
                        lo, hi = lo + margin, hi - margin
                    else
                        local mid = (lo + hi) * .5
                        lo, hi = mid, mid
                    end

                    local pitches = { math.max(lo, math.min(hi, prefer_pitch)) }
                    for k = 0, pitch_steps do
                        pitches[#pitches + 1] = lo + (hi - lo) * (k / pitch_steps)
                    end

                    for j = 1, #pitches do
                        local pitch = pitches[j]

                        if not opts.pitch_filter or is_valid_pitch(pitch) then
                            local dx, dy, dz = look_direction(yaw, pitch)

                            local o = (axis == 1 and ex) or (axis == 2 and ey) or ez
                            local d = (axis == 1 and dx) or (axis == 2 and dy) or dz

                            if math.abs(d) > 1e-9 then
                                local t = (plane_c - o) / d

                                if t > 1e-6 and t <= reach then
                                    local hx, hy, hz = ex + dx * t, ey + dy * t, ez + dz * t

                                    if on_face(hx, hy, hz) then
                                        local nudge = -dir * 0.001
                                        local ix = hx + (axis == 1 and nudge or 0)
                                        local iy = hy + (axis == 2 and nudge or 0)
                                        local iz = hz + (axis == 3 and nudge or 0)

                                        if not path_obstructed(ex, ey, ez, ix, iy, iz, bx, by, bz) then
                                            if not verify_with_engine then
                                                return yaw, pitch
                                            end

                                            if engine_accepts(yaw, pitch, robust) then
                                                return yaw, pitch
                                            end

                                            if engine_rays >= engine_ray_budget then
                                                return nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        return nil
    end

    fill_yaws()

    local yaw, pitch = sweep(3, true)
    if yaw then return yaw, pitch end

    yaw, pitch = sweep(7, true)
    if yaw then return yaw, pitch end

    if hit_yaw then return hit_yaw, hit_pitch end
    return sweep(7, false)
end

local function diagonal_targets(from_yaw)
    local mv = movement_yaw()
    local diagonals = { mv + 45, mv - 45, mv + 135, mv - 135 }
    table.sort(diagonals, function(a, b)
        return math.abs(signed_yaw_diff(a, from_yaw)) < math.abs(signed_yaw_diff(b, from_yaw))
    end)
    return diagonals
end

local function mode_target_yaw(mode)
    local backwards_yaw = movement_yaw() - 180

    if mode == rotation_modes.closest then
        return rotations.yaw
    elseif mode == rotation_modes.forward then
        return movement_yaw()
    elseif mode == rotation_modes.dynamic then
        return rotations.yaw + signed_yaw_diff(rotations.yaw, backwards_yaw) * 0.5
    elseif mode == rotation_modes.dynamic_diagonal then
        return diagonal_targets(rotations.yaw)[1]
    end

    return backwards_yaw
end

local function best_angles_to_light(x, y, z, face, mode, px, py, pz, max_pitch)
    world.entities()
    if x == nil or y == nil or z == nil or face == nil then
        return { yaw = 0, pitch = 0 }, false
    end

    if not px then
        px, py, pz = player.position()
    end

    local bx, by, bz = block_from_face_point(x, y, z, face)
    if not bx then
        return rotations, false
    end

    local yaw, pitch = aim_at_face(bx, by, bz, face, px, py, pz, {
        target_yaw    = mode_target_yaw(mode),
        max_pitch     = max_pitch or 90,
        prefer_pitch  = rotations.pitch,
        pitch_filter  = true,
        engine_verify = true,
    })

    if yaw then
        return { yaw = yaw, pitch = pitch }, true
    end

    return rotations, false
end

local function angles_with_target_yaw(x, y, z, face, target_yaw, max_pitch)
    local bx, by, bz = block_from_face_point(x, y, z, face)
    if not bx then
        return rotations, false
    end

    local px, py, pz = player.position()
    local yaw, pitch = aim_at_face(bx, by, bz, face, px, py, pz, {
        target_yaw    = target_yaw,
        max_pitch     = max_pitch or 90,
        prefer_pitch  = rotations.pitch,
        pitch_filter  = true,
        engine_verify = true,
    })

    if yaw then
        return { yaw = yaw, pitch = pitch }, true
    end

    return rotations, false
end

local function best_angles_to(x, y, z, face, mode, px, py, pz, max_pitch)
    max_pitch = max_pitch or 90
    if not px then
        px,py,pz = player.position()
    end

    if module_manager.option(module_name, "static") and rotations.yaw and math.abs(signed_yaw_diff(rotations.yaw, movement_yaw() - 180)) <= 22.5 then
        local bx, by, bz = block_from_face_point(x, y, z, face)

        if bx then
            local yaw, pitch = aim_at_face(bx, by, bz, face, px, py, pz, {
                target_yaw    = rotations.yaw,
                lock_yaw      = true,
                max_pitch     = max_pitch,
                prefer_pitch  = rotations.pitch,
                pitch_filter  = true,
                engine_verify = true,
            })

            if yaw then
                return { yaw = yaw, pitch = pitch }, true
            end
        end
    end

    return best_angles_to_light(x, y, z, face, mode, px, py, pz, max_pitch)
end

local function get_rotation_mode()
    return module_manager.option(module_name, "rotations")
end

local function placement_sorter(array, x, y, z, px, py, pz)
    if not px then
        px, py, pz = player.position()
    end
    if #array < 2 then
        return array[1]
    end
    local function distance_to_block(bx, by, bz)
        local dx = bx - x
        local dy = by - y
        local dz = bz - z
        return math.sqrt(dx * dx + dy * dy + dz * dz)
    end
    table.sort(array,
        function(a, b)
            if a[4] == faces.down then
                return false
            end
            return distance_to_block(a[1], a[2], a[3]) < distance_to_block(b[1], b[2], b[3])
        end
    )

    local min_dist = distance_to_block(array[1][1], array[1][2], array[1][3])
    for i = 2, #array do
        local d = distance_to_block(array[i][1], array[i][2], array[i][3])
        if d < min_dist then min_dist = d end
    end

    local rotation_mode = get_rotation_mode()
    local best_index, best_yaw = 1, math.huge

    for i = 1, #array do
        if distance_to_block(array[i][1], array[i][2], array[i][3]) <= min_dist + 0.5 then
            local hx, hy, hz = block_face_center(array[i][1], array[i][2], array[i][3], array[i][4])
            local angles, check = best_angles_to(hx, hy, hz, array[i][4], rotation_mode, px, py, pz)
            if check then
                local diff = yaw_difference(rotations.yaw, angles.yaw)
                if diff < best_yaw then
                    best_index, best_yaw = i, diff
                end
            end
        end
    end

    return array[best_index]
end

local valid_place_faces = {
    north = 3,
    south = 4,
    west = 5,
    east = 6
}

local function find_block_placements_from(start_x, start_y, start_z, px, py, pz)
    local floor_x = math.floor(start_x)
    local floor_y = math.floor(start_y)
    local floor_z = math.floor(start_z)

    local search_y = floor_y - 1

    if not is_empty(floor_x, search_y, floor_z) then
        return nil
    end

    local search_range = module_manager.option(module_name, "search-range")

    local player_x, player_y, player_z = player.position()
    local eye_y = player_y + player.eye_height()

    local reach = module_manager.option(module_name, "place-reach")

    local valid_block_placements = {}

    local visited = {}
    visited[floor_x .. ":" .. search_y .. ":" .. floor_z] = true

    local function check_positions(positions, use_valid_faces_only)
        local face_set = use_valid_faces_only and valid_place_faces or faces
        local next_positions = {}
        local next_count = 0
        local valid_count = #valid_block_placements

        for i, pos in ipairs(positions) do
            local pos = positions[i]

            for _, face in pairs(face_set) do
                local current_face = face

                if current_face and current_face ~= faces.up then
                    local block_x, block_y, block_z =
                        offset_block_position(
                            pos[1],
                            pos[2],
                            pos[3],
                            current_face
                        )

                    if not is_empty(block_x, block_y, block_z) then
                        local place_face = opposite_face(current_face)

                        local center_x, center_y, center_z =
                              face_center(
                                  block_x,
                                  block_y,
                                  block_z,
                                  place_face
                              )

                        local dx = center_x - player_x
                        local dy = center_y - eye_y
                        local dz = center_z - player_z

                        if dx * dx + dy * dy + dz * dz <= reach * reach then
                            valid_count = valid_count + 1

                            valid_block_placements[valid_count] = {
                                math.floor(block_x),
                                math.floor(block_y),
                                math.floor(block_z),
                                place_face
                            }
                        end
                    else
                        local key =
                            block_x .. ":" ..
                            block_y .. ":" ..
                            block_z

                        if not visited[key] then
                            visited[key] = true

                            next_count = next_count + 1
                            next_positions[next_count] = {
                                block_x,
                                block_y,
                                block_z
                            }
                        end
                    end
                end
            end
        end

        return next_positions
    end

    local current_positions = {
        {floor_x, search_y, floor_z}
    }

    for iteration = 1, search_range do
        current_positions =
            check_positions(
                current_positions,
                iteration > 2
            )

        if #valid_block_placements > 0 then
            local best_block =
                placement_sorter(
                    valid_block_placements,
                    start_x,
                    start_y,
                    start_z,
                    px,
                    py,
                    pz
                )

            return
                best_block[1],
                best_block[2],
                best_block[3],
                best_block[4]
        end
    end

    return nil
end

local function in_player_bounding_box(x, y, z)
    local px, py, pz = player.position()

    local min_x = math.floor(px - 0.3)
    local max_x = math.floor(px + 0.3)
    local min_y = math.floor(py)
    local max_y = math.floor(py + 1.8)
    local min_z = math.floor(pz - 0.3)
    local max_z = math.floor(pz + 0.3)

    return 
        x >= min_x and x <= max_x and
        y >= min_y and y <= max_y and
        z >= min_z and z <= max_z
end

local function placed_this_tick()
    return player.ticks_existed() == last_place.tick
end

local function place_block(x,y,z,face,save_block_data)
    if x == nil or y == nil or z == nil or face == nil or face < 1 or face > 6 or in_player_bounding_box(x,y,z) or not is_empty(offset_block_position(x,y,z,face)) then return false end
    local function block_face_hit_point(x,y,z,face,yaw,pitch)
        local px, py, pz = player.position()
        py = py + player.eye_height()

        local function get_look_direction(yaw,pitch)
            local yaw_rad = math.rad(yaw)
            local pitch_rad = math.rad(pitch)
            
            local cos_pitch = math.cos(pitch_rad)
            local dx = -math.sin(yaw_rad) * cos_pitch
            local dy = -math.sin(pitch_rad)
            local dz = math.cos(yaw_rad) * cos_pitch
            
            return dx, dy, dz
        end

        local dx, dy, dz = get_look_direction(yaw,pitch)

        local normal_x, normal_y, normal_z
        local plane_x, plane_y, plane_z
        
        if face == faces.down then
            normal_x, normal_y, normal_z = 0, 1, 0
            plane_x, plane_y, plane_z = x + 0.5, y, z + 0.5
        elseif face == faces.up then
            normal_x, normal_y, normal_z = 0, -1, 0
            plane_x, plane_y, plane_z = x + 0.5, y + 1, z + 0.5
        elseif face == faces.north then
            normal_x, normal_y, normal_z = 0, 0, 1
            plane_x, plane_y, plane_z = x + 0.5, y + 0.5, z
        elseif face == faces.south then
            normal_x, normal_y, normal_z = 0, 0, -1
            plane_x, plane_y, plane_z = x + 0.5, y + 0.5, z + 1
        elseif face == faces.west then
            normal_x, normal_y, normal_z = 1, 0, 0
            plane_x, plane_y, plane_z = x, y + 0.5, z + 0.5
        elseif face == faces.east then
            normal_x, normal_y, normal_z = -1, 0, 0
            plane_x, plane_y, plane_z = x + 1, y + 0.5, z + 0.5
        end
        
        local denominator = normal_x * dx + normal_y * dy + normal_z * dz

        if math.abs(denominator) < 1e-6 then
            return plane_x, plane_y, plane_z
        end
        
        local diff_x = plane_x - px
        local diff_y = plane_y - py
        local diff_z = plane_z - pz
        
        local numerator = normal_x * diff_x + normal_y * diff_y + normal_z * diff_z
        local t = numerator / denominator

        local hit_x = px + t * dx
        local hit_y = py + t * dy
        local hit_z = pz + t * dz

        if face == faces.down or face == faces.up then
            hit_x = math.max(x, math.min(x + 1, hit_x))
            hit_z = math.max(z, math.min(z + 1, hit_z))
        elseif face == faces.north or face == faces.south then
            hit_x = math.max(x, math.min(x + 1, hit_x))
            hit_y = math.max(y, math.min(y + 1, hit_y))
        elseif face == faces.west or face == faces.east then
            hit_y = math.max(y, math.min(y + 1, hit_y))
            hit_z = math.max(z, math.min(z + 1, hit_z))
        end
        
        return hit_x, hit_y, hit_z
    end

    local hit_x, hit_y, hit_z = block_face_hit_point(x,y,z,face,rotations.yaw,rotations.pitch)

    local result, hit_face, block_x, block_y, block_z, ray_x, ray_y, ray_z = player.ray_cast(rotations.yaw, rotations.pitch, place_reach())

    if (result ~= 2 or (hit_face ~= face or block_x ~= x or block_y ~= y or block_z ~= z)) then
        client.print("failed")
    end

    player.place_block(slot.current, x,y,z, face, hit_x,hit_y,hit_z)

    invalidate_block_cache()

    if module_manager.option(module_name, "swing") then
        player.swing_item()
    else
        player.send_packet(0x0a)
    end

    local real_x, real_y, real_z = offset_block_position(x,y,z,face)

    last_place.position = {
        x = real_x,
        y = real_y,
        z = real_z
    }
    last_place.tick = player.ticks_existed()
    last_place.face = face

    return true
end

local invalid_blocks = {
    "tile.gravel",
    "tile.anvil",
    "tile.chest",
    "tile.chestTrap",
    "tile.enderChest",
    "tile.anvil",
    "tile.dropper",
    "tile.ladder",
    "tile.dispenser",
    "Rail",
    "tile.rail",
    "tile.sapling",
    "tile.web",
    "tile.workbench",
    "tile.furnace",
    "tile.cactus",
    "tile.jukebox",
    "tile.fenceIron",
    "tile.thinGlass",
    "Gate",
    "tile.doublePlant",
    "Fence",
    "fence",
    "gate",
    "tile.deadbush",
    "tile.flower2",
    "tile.musicBlock",
    "tile.mushroom",
    "slab",
    "tile.torch",
    "tile.notGate",
    "tile.lever",
    "tile.button",
    "pressurePlate",
    "weightedPlate",
    "stairs",
    "tile.hopper",
    "tile.endPortalFrame",
    "tile.enchantmentTable",
    "tile.tripWireSource",
    "tile.waterlily",
    "tile.vine",
    "tile.daylightDetector",
    "tile.woolCarpet",
    "tile.trapdoor",
    "tile.ironTrapdoor",
    "tile.banner",
    "tile.clay"
}

local function found_in_string(str,search)
    return string.find(string.lower(str), string.lower(search))
end

local function is_same(str,compared)
    return string.lower(str) == string.lower(compared)
end

local function can_place_block(held_item_name)
    if held_item_name == nil or not found_in_string(held_item_name, "tile") then
        return false
    end
    for index, invalid_block in pairs(invalid_blocks) do
        if is_same(held_item_name,invalid_block) then
            return false
        end
    end
    return true
end

local function valid_block_slot()
    local valid_slot = nil
    local highest_stack = -1
    for hotbar_slot = 1, 9 do
        local item_name = player.inventory.item_information(35 + hotbar_slot)
        local stack_size = player.inventory.get_item_stack(35 + hotbar_slot)      
        if item_name ~= nil and can_place_block(item_name) then
            if stack_size > highest_stack then
                highest_stack = stack_size 
                valid_slot = hotbar_slot
            end
        end
    end
    return valid_slot
end

local function spoof_item()
    return module_manager.option(module_name, "spoof")
end

local function swap_to_slot(slot)
    if spoof_item() then
        player.send_packet(0x09,slot)
    else
        player.set_held_item_slot(slot - 2)
    end
end

local function hotbar_slot_item_name(slot)
    return player.inventory.item_information(35 + slot)
end

local sx,sy,sz

local function set_module_state(module, state)
    if module_manager.is_module_on(module) ~= state then
        player.message("."..module)
    end
end

local hypixel_first_place = false
local hypixel_iterations = 0

local function rotate_yaw_towards(yaw_from, yaw_to, limit)
    limit = limit - (math.random() * (math.random() * 2))
    local from = yaw_from % 360
    local to = yaw_to % 360

    local diff = (to - from + 180) % 360 - 180

    if math.abs(diff) <= limit then
        return to
    end

    local new_yaw = (from + (diff > 0 and limit or -limit)) % 360
    
    local corrected_yaw = new_yaw

    return corrected_yaw
end

local function rotate_speed(speed, tick, exponent)
    exponent = (exponent or 1.2) + math.random() / 100
    local current_speed = speed / ((tick + 1) ^ exponent)
    return current_speed - (math.random() * (math.random() * 2))
end

local swap_delay = 0

local last_y_level = 0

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

local function render_block_outline(x, y, z, screen)
    local camera_x, camera_y, camera_z = player.camera_position()
    local min_x, min_y, min_z, max_x, max_y, max_z = x, y, z, x + 1, y + 1, z + 1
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

local noti_time = 750

local set_on_ground = false

local towering = false

local update_y = false

module_manager.register(module_name, {
    on_enable = function()
        extra_placed = false
        --client.notify("Module manager", "op fucking scaffold enabled", "success", noti_time)

        local yaw, pitch = player.angles()
        rotations.yaw = yaw
        rotations.pitch = pitch

        slot.start = player.held_item_slot()
        slot.current = player.held_item_slot()

        first_place = false

        swap_delay = 0

        sx,sy,sz = player.position()
        last_y_level = sy
        last_search.face = nil

        towering = false
        update_y = false
    end,
    on_pre_update = function(xZto)
        set_on_ground = false

        swap_delay = swap_delay - 1
        local x,y,z = player.position()
        local px,py,pz = next_position(true)
        local mx,my,mz = player.motion()

        local rotate_limit = module_manager.option(module_name, "rotate-limit")

        if player.on_ground() then
            update_y = false
            ticks.on_ground = ticks.on_ground + 1
            ticks.off_ground = 0
        else
            ticks.off_ground = ticks.off_ground + 1
            ticks.on_ground = 0
        end

        if module_manager.option(module_name, "tower") and (input.is_key_down(57) or towering) then
            if player.on_ground() then
                towering = true
            end
            if towering then
                if ticks.off_ground % 3 == 0 then
                    player.set_motion(mx, .419, mz)
                    player.set_speed(player.get_speed())
                    set_on_ground = true
                elseif ticks.off_ground % 3 == 1 then
                    player.set_motion(mx, .33, mz)
                    player.set_speed(player.get_speed())
                elseif ticks.off_ground % 3 == 2 then
                    player.set_motion(mx, 1 - y % 1, mz)
                    if not input.is_key_down(57) then
                        towering = false
                    end
                end
                update_y = true
            end
        else

        end

        if not module_manager.is_module_on(speed_name) or input.is_key_down(57) or towering or y < sy or update_y then
            sy = y
        end

        sx,sz = x,z

        for place = 1, module_manager.option(module_name, "places") do
            local block_x, block_y, block_z, block_face = find_block_placements_from(sx,sy,sz)

            if block_x then
                first_place = true
                if can_place_block(hotbar_slot_item_name(slot.current)) then
                    local hit_x, hit_y, hit_z = block_face_center(block_x, block_y, block_z, block_face)
                    local best_angles, check = best_angles_to(hit_x, hit_y, hit_z, block_face, get_rotation_mode(), nil, nil, nil, 90)
                    if check then
                        local yaw_diff_under_limit = yaw_difference(rotations.yaw, best_angles.yaw) <= rotate_limit
                        if yaw_diff_under_limit then --
                            rotations.yaw, rotations.pitch = best_angles.yaw, best_angles.pitch
                            place_block(block_x, block_y, block_z, block_face, true)
                        elseif module_manager.option(module_name, "prefer-closest") then

                            rotations.yaw = rotate_yaw_towards(rotations.yaw, best_angles.yaw, rotate_limit - (math.random() * (math.random() * 2)))
                            rotations.pitch = best_angles.pitch

                            local closest_angles, check = best_angles_to(hit_x, hit_y, hit_z, block_face, rotation_modes.closest, nil, nil, nil, 90)
                            if check then
                                if yaw_difference(rotations.yaw, closest_angles.yaw) <= rotate_limit or player.on_ground() then
                                    rotations.yaw, rotations.pitch = closest_angles.yaw, closest_angles.pitch
                                    place_block(block_x, block_y, block_z, block_face, true)
                                end
                            end
                        else
                            rotations.yaw = rotate_yaw_towards(rotations.yaw, best_angles.yaw, rotate_limit - (math.random() * (math.random() * 2)))
                            rotations.pitch = best_angles.pitch
                        end
                    end
                else
                    local hit_x, hit_y, hit_z = block_face_center(block_x, block_y, block_z, block_face)
                    local best_angles, check = best_angles_to(hit_x, hit_y, hit_z, block_face, get_rotation_mode(), px, py, pz)
                    if check then
                        rotations.yaw = rotate_yaw_towards(rotations.yaw, best_angles.yaw, rotate_limit - (math.random() * (math.random() * 2)))
                        rotations.pitch = best_angles.pitch
                    end
                end
            elseif not first_place then
                rotations.yaw, rotations.pitch = player.angles()
            end

            if not placed_this_tick() then
                if not module_manager.option(module_name, "keep-rotations") and not block_x then
                    local yaw, pitch = player.angles()
                    rotations.yaw = movement_yaw()
                end
                if swap_delay <= 0 then
                    slot.best = valid_block_slot()
                    if slot.best then
                        swap_to_slot(slot.best)
                    end
                end
            end
        end

        last_search.face = block_face and block_face or last_search.face
    end,
    on_pre_motion = function(event)
        if set_on_ground then
            event.on_ground = true
            set_on_ground = false
        end
        event.yaw = rotations.yaw
        event.pitch = rotations.pitch
        event.correct_angles = true
        return event
    end,
    on_send_packet = function(event)
        if event.packet_id == 0x09 then
            if (slot.current and event.slot == slot.current - 1) or (slot.best and event.slot ~= slot.best - 1) then
                event.cancel = true
                if spoof_item() then
                    slot.start = player.held_item_slot()
                end
            else
                slot.current = event.slot + 1
            end
        elseif event.packet_id == 0x08 then
            swap_delay = 2
        end
        return event
    end,
    on_disable = function()
        player.set_held_item_slot(slot.start - 2)
        if slot.current ~= player.held_item_slot() then
            player.send_packet_no_event(0x09, player.held_item_slot())
        end
        
    end,
    on_render_screen = function(screen)
        if last_place.position.x then
            render_block_outline(last_place.position.x, last_place.position.y, last_place.position.z, screen)
        end
    end
})

module_manager.register_number(module_name, "places", 1, 4, 2)
module_manager.register_number(module_name, "search-range", 1, 6, 4)
module_manager.register_number(module_name, "place-reach", 1.5, 6.5, 4.5)
module_manager.register_number(module_name, "aim-margin", 0.0, 2.0, 0.35)
module_manager.register_number(module_name, "rotations", 1, 5, 2)
module_manager.register_boolean(module_name, "keep-rotations", true)
module_manager.register_number(module_name, "rotate-limit", 1, 361, 45)
module_manager.register_boolean(module_name, "static", true)
module_manager.register_boolean(module_name, "prefer-closest", true)

module_manager.register_boolean(module_name, "spoof", true)
module_manager.register_boolean(module_name, "swing", false)

module_manager.register_boolean(module_name, "tower", true)