local name = "inventory helper"
local chest_open_time = 0
local autoarmor_open_time = 0

function set_module_state(module, state)
    if module_manager.is_module_on(module) ~= state then
        player.message("."..module)
    end
end

module_manager.register(name, {
    on_pre_update = function()
        if client.gui_name() ~= "chest" then
            set_module_state("stealer", false)
        end
        if client.gui_name() ~= "inventory" then
            set_module_state("autoarmor", false)
        end
    end,
    on_render_screen = function()
        if client.gui_name() ~= "chest" then
            chest_open_time = client.time()
        elseif client.time() - chest_open_time > module_manager.option(name, "chest open delay") then
            set_module_state("stealer", true)
        end
        if client.gui_name() ~= "inventory" then
            autoarmor_open_time = client.time()
        elseif client.time() - autoarmor_open_time > module_manager.option(name, "autoarmor open delay") then
            set_module_state("autoarmor", true)
        end
    end
})

module_manager.register_number(name, "chest open delay", 1, 150, 100)
module_manager.register_number(name, "autoarmor open delay", 1, 150, 100)