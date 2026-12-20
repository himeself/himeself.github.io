local speeds = {}

module_manager.register("info", {
    on_render_screen = function(event)
        avg = 0
        for i=1, #speeds do
            avg = avg + (speeds[i] * 20)
        end
        avg = tostring(math.floor(((avg / #speeds) + 0.005) * 100) / 100).." BPS"
        render.string_shadow(avg, 2, event.height - 34, 255, 255, 255, 255)
        render.string_shadow(tostring(client.fps()).. " FPS", 2, event.height - 24, 255, 255, 255, 255)
    end,
    on_player_move = function(event)
        event.priority = 1337
        local speed = math.sqrt(event.x * event.x + event.z * event.z)
        table.insert(speeds, speed)
        while #speeds > 20 do
            table.remove(speeds, 1)
        end
    end,
    on_enable = function(event)
        speeds = {}
    end
})

module_manager.register("register", { 
    on_pre_update = function()
        local reg = nil
        if module_manager.option("register", "short") then
            reg = "reg"
        else
            reg = "register"
        end
        local pass = "Yurr17"
        str = "/".. reg .." ".. pass .. (module_manager.option("register", "repeat") and (" ".. pass) or "")
        player.message(str)
        --client.print(str)
        player.message(".register")
    end
})

module_manager.register_boolean("register", "short")
module_manager.register_boolean("register", "repeat")
module_manager.register_boolean("register", "Yurr17")

local function found_in_string(str, search)
    if not str or not search then return false end
    return string.find(string.lower(str), string.lower(search))
end

local function holding_sword()
    local held_item = player.inventory.item_information(35 + player.held_item_slot())
    return found_in_string(held_item, "sword")
end

local clicked = nil

local function click()
    if not input.is_mouse_down(0) then
        clicked = true
    elseif clicked and input.is_mouse_down(0) then
        mousedown = true
        clicked = false
    end
    if mousedown then
        mousedown = false
        return true
    else
        return false
    end
end

local swinged = false
local swing_tick = -1

module_manager.register("swing",{
    on_post_player_input = function()
        swinged = false
        aim, f = player.over_mouse()
        if player.using_item() and holding_sword() and (click() or (aim == 2 and input.is_mouse_down(0))) then
            swing_tick = player.ticks_existed()
            swinged = true
            player.swing_item()
        end
    end,
    on_send_packet = function(event)
        if event.packet_id == 0x0A then
            if player.ticks_existed() == swing_tick and swinged then
                swinged = false
                event.cancel = true
            end
        end
        return event
    end,
})

module_manager.register("cross", { 
    on_render_screen = function(t)
        style = module_manager.option("cross", 'style')
        render.string_shadow("", 0, 0, 255, 255, 255, 255)
        if style == 1 then
            render.rect(t.width / 2 - 2, t.height / 2  - 1, t.width / 2 + 3, t.height / 2, 255, 255, 255, 255)
            render.rect(t.width / 2, t.height / 2 - 3, t.width / 2 + 1, t.height / 2 + 2, 255, 255, 255, 255)
        elseif style == 2 then
            render.rect(t.width / 2 - 1, t.height / 2  - 1, t.width / 2 + 2, t.height / 2, 255, 255, 255, 255)
            render.rect(t.width / 2, t.height / 2 - 2, t.width / 2 + 1, t.height / 2 + 1, 255, 255, 255, 255)
        elseif style == 3 then

            render.rect(t.width / 2 , t.height / 2  , t.width / 2 + 1, t.height / 2 + 1, 255, 255, 255, 255)
            
            render.rect(t.width / 2 - 5, t.height / 2  , t.width / 2 -2, t.height / 2 + 1, 255, 255, 255, 255)

            render.rect(t.width / 2 + 3, t.height / 2  , t.width / 2 + 6, t.height / 2 + 1, 255, 255, 255, 255)

            render.rect(t.width / 2 - 1, t.height / 2  - 2, t.width / 2 + 2, t.height / 2 - 1, 255, 255, 255, 255)
            render.rect(t.width / 2 - 1, t.height / 2  + 2, t.width / 2 + 2, t.height / 2 + 3, 255, 255, 255, 255)

            render.rect(t.width / 2 + 2, t.height / 2 - 1, t.width / 2 + 3, t.height / 2 + 2, 255, 255, 255, 255)
            render.rect(t.width / 2 - 2, t.height / 2 - 1, t.width / 2 - 1, t.height / 2 + 2, 255, 255, 255, 255)

        elseif style == 4 then

            render.rect(t.width / 2 - 2, t.height / 2  , t.width / 2 + 3, t.height / 2 + 1, 255, 255, 255, 255)
            render.rect(t.width / 2, t.height / 2 - 2, t.width / 2 + 1, t.height / 2 + 5, 255, 255, 255, 255)

        end
        
    end
})

module_manager.register_number("cross", 'style',1,4,1)