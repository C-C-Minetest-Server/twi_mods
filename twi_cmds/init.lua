-- twi_mods/twi_cmds/init.lua
-- commands
-- Copyright (C) 2024  1F616EMO
-- SPDX-License-Identifier: LGPL-3.0-or-later

local S = core.get_translator("twi_cmds")

local cooldowns_expire = {}

tips.register_tips("twi_cmds:basic_settime",
    S("Use @1 to set time to day, and use @2 to set time to night.", "/day", "/night"))

local chat_send_all = core.global_exists("beerchat") and beerchat.chat_send_all or core.chat_send_all

function do_settime_cmd(name, param, time_desc, time_value, time_sound, reason_mandatory)
    local now = os.time()
    if cooldowns_expire[name] and now < cooldowns_expire[name] then
        return false, S("Be patient! Try this command again in @1 seconds.", cooldowns_expire[name] - now)
    end

    local current_time = core.get_timeofday()
    if math.abs(current_time - time_value) < 0.042 then
        return false, S("Be patient!")
    end

    param = string.trim(param or "")
    if reason_mandatory and param == "" then
        return false, S("Please give a reason for making it @1. Usage: /@2 <reason>", time_desc, time_desc)
    end

    cooldowns_expire[name] = now + 60

    core.set_timeofday(time_value)
    core.sound_play(time_sound, { gain = 1.0 })

    core.log("action",
        name .. " set time to " .. time_desc .. (param == "" and " with no reason." or (". Reason: " .. param)))

    if param == "" then
        chat_send_all("*** " .. S("@1 set time to @2.", name, time_desc))
    else
        chat_send_all("*** " .. S("@1 set time to @2. Reason: @3", name, time_desc, param))
    end

    for _, player in ipairs(core.get_connected_players()) do
        local pname = player:get_player_name()

        background_music.set_start_play_gap(pname, 2)
        background_music.decide_and_play(player, true)

        tips.unlock_tips(pname, "twi_cmds:basic_settime")
    end

    return true
end

core.register_chatcommand("day", {
    privs = { basic_settime = true },
    params = S("[<reason>]"),
    description = S("Set time to day"),
    func = function(name, param)
        return do_settime_cmd(name, param, "day", 0.3125, "ui_morning")
    end,
})

core.register_chatcommand("night", {
    privs = { basic_settime = true },
    params = S("[<reason>]"),
    description = S("Set time to night"),
    func = function(name, param)
        local reason_mandatory = #core.get_connected_players() > 1
        return do_settime_cmd(name, param, "night", 0.8958, "ui_owl", reason_mandatory)
    end,
})

core.register_privilege("basic_settime", {
    description = S("Can set time to day using /day"),
    give_to_singleplayer = true,
})

core.register_on_newplayer(function(player)
    -- Assume new players have privs properly set
    local meta = player:get_meta()
    meta:set_int("twi_cmds_basic_settime", 1)
end)

core.register_on_joinplayer(function(player)
    local meta = player:get_meta()
    if meta:get_int("twi_cmds_basic_settime") == 1 then
        return
    end

    local name = player:get_player_name()
    local privs = core.get_player_privs(name)
    if not privs.basic_settime then
        privs.basic_settime = true
        core.set_player_privs(name, privs)
    end
    meta:set_int("twi_cmds_basic_settime", 1)
end)

modlib.minetest.register_globalstep(60, function()
    local now = os.time()
    for name, expire in pairs(cooldowns_expire) do
        if now >= expire or not core.get_player_by_name(name) then
            cooldowns_expire[name] = nil
        end
    end
end)

-- /ping
core.register_chatcommand("ping", {
    description = S("Check your latency to the server"),
    func = function(name)
        local player = core.get_player_by_name(name)
        if not player then
            return false, S("You must be online to run this command.")
        end

        local info = core.get_player_information(name)
        local rtt = string.format("%.2f", info.avg_rtt * 1000)
        local jitter = string.format("%.2f", info.avg_jitter * 1000)
        return true, S("PONG! RTT: @1 ms, Jitter: @2 ms", rtt, jitter)
    end,
})

-- /hover
core.register_chatcommand("hover", {
    description = S("Teleport to the above of another player, avoiding jumpscares"),
    privs = { teleport = true, bring = true },
    func = function(name, param)
        local player = core.get_player_by_name(name)
        if not player then
            return false, S("You must be online to run this command.")
        end

        local target = core.get_player_by_name(param)
        if not target then
            return false, S("Target player @1 is not online.", param)
        end

        local pos = vector.add(target:get_pos(), { x = 0, y = 3, z = 0 })
        player:set_pos(pos)

        return true, S("Successfully teleported to @1.", param)
    end,
})
