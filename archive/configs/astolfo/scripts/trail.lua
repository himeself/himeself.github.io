local module_name = "Trail"

local points = {}

local function distance(x1, y1, z1, x2, y2, z2)
    local dx = x2 - x1
    local dy = y2 - y1
    local dz = z2 - z1
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function vec3(x,y,z)
    return 
    {
        x = x,
        y = y,
        z = z
    }
end

module_manager.register(module_name, {
    on_enable = function()
        points = {}
        prev_x,prev_y,prev_z = player.camera_position()
    end,
    on_render_screen = function(event)
        should_remove = 0
        x,y,z = player.camera_position()
        if distance(x,y,z,prev_x,prev_y,prev_z) > 0 then
            table.insert(points, {vec3(x,y + module_manager.option(module_name, "height"),z),client.time()})
        end
        render.scale(1/event.scale_factor)
        current_point = nil
        for index, point in pairs(points) do
            if client.time() - point[2] > module_manager.option(module_name, "decay-time") then
                should_remove = should_remove + 1
            else
                if current_point then
                    current_point = next_point
                else
                    current_point = vec3(render.world_to_screen(point[1].x - x,point[1].y - y,point[1].z - z))
                end
                next_index = math.min(#points,index + 1)
                next_point = vec3(render.world_to_screen(points[next_index][1].x - x,points[next_index][1].y - y,points[next_index][1].z - z))
                if next_point.z < 1 and current_point.z < 1 then
                    render.line(current_point.x, current_point.y, next_point.x, next_point.y, 1, 255, 255, 255, math.max(math.min(((module_manager.option(module_name, "decay-time") - (client.time() - point[2]))), 255), 0))
                end
            end
        end
        render.scale(event.scale_factor)
        for i = 1, should_remove do
            table.remove(points, 1)
        end
        prev_x,prev_y,prev_z = player.camera_position()
    end
})

module_manager.register_number(module_name, "height", 0.01, 1.01, 0.51)
module_manager.register_number(module_name, "decay-time", 250, 2500, 1000)