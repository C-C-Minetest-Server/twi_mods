-- twi_mods/static_spawn/init.lua
--[[
    Copyright (C) 2014-2021 AndrejIT, spfar, mightyjoe781
    Copyright (C) 2024 1F616EMO

    This library is free software; you can redistribute it and/or
    modify it under the terms of the GNU Lesser General Public
    License as published by the Free Software Foundation; either
    version 2.1 of the License, or (at your option) any later version.

    This library is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
    Lesser General Public License for more details.

    You should have received a copy of the GNU Lesser General Public
    License along with this library; if not, write to the Free Software
    Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301
    USA
]]

-- Definition of /spawn moved to cmd_alias

local S = core.get_translator("static_spawn")

local default_spawn = "grapehills"
local locations = {
    origin = {
        name = S("Origin"),
        pos = vector.new(37, 18, -42),
        yaw = 0,
        newplayers_spawn = false,
    },
    grapehills = {
        name = S("Grape Hills"),
        pos = vector.new(-3299, 19, 1135),
        yaw = 3 * math.pi / 2,
        newplayers_spawn = true,
    },
    solatio = {
        name = S("Solatio"),
        pos = vector.new(-4955, 30, -251),
        yaw = 0,
        newplayers_spawn = false,
    },
}

local spawn_candidates = {}
for command, def in pairs(locations) do
    core.register_chatcommand(command, {
        description = S("Teleport to @1", def.name),
        privs = { home = true },
        func = function(name)
            local player = core.get_player_by_name(name)
            if not player then
                return false, S("Player not online!")
            end

            player:set_pos(def.pos)
            player:set_look_horizontal(def.yaw)

            background_music.set_start_play_gap(name, 2)
            background_music.decide_and_play(player, true)

            return true, S("Teleported to @1!", def.name)
        end
    })

    if def.newplayers_spawn then
        spawn_candidates[#spawn_candidates + 1] = command
    end
end

assert(locations[default_spawn], "default_spawn not in locations!")
assert(#spawn_candidates > 0, "No newcomers spawn candidates!")

-- Never use engine spawn
core.settings:set("static_spawnpoint", "")
core.settings:set("engine_spawn", "false")

function spawn.get_default_pos()
    return locations[default_spawn].pos
end

local get_newplayer_spawn_candidate

if core.get_modpath("centralauth") then
    get_newplayer_spawn_candidate = function(name)
        local gu = centralauth.get_global_user_by_name(name)
        local index

        if gu then
            index = gu.id % #spawn_candidates + 1
        else
            -- This should not happen, but just in case
            core.log("warning",
                "[static_spawn] CentralAuth not returning a valid global user for " .. name ..
                ", using pure randomness.")
            index = math.random(#spawn_candidates)
        end

        return spawn_candidates[index]
    end
else
    get_newplayer_spawn_candidate = function()
        return spawn_candidates[math.random(#spawn_candidates)]
    end
end

local function delayed_message(name, spawn_choice)
    if not core.get_player_by_name(name) then
        return
    end

    core.chat_send_player(name, core.colorize("#FFD700",
        S("You have been assigned to spawn point: @1. Use /@2 to come back.",
            locations[spawn_choice].name, spawn_choice)))
end

spawn.register_on_spawn(function(player, is_new)
    local name = player:get_player_name()
    local meta = player:get_meta()
    local spawn_choice

    -- If the player is new, assign a spawn from the pool of candidates
    if is_new then
        spawn_choice = get_newplayer_spawn_candidate(name)
        meta:set_string("twi_spawn_choice", spawn_choice)
    else
        spawn_choice = meta:get_string("twi_spawn_choice")

        if spawn_choice == "" or not locations[spawn_choice] then
            spawn_choice = default_spawn
            meta:set_string("twi_spawn_choice", spawn_choice)
        end
    end

    local def = locations[spawn_choice]

    if is_new then
        core.after(0, core.chat_send_all, "*** " .. S("@1 spawns at @2.", name, def.name))
    end

    player:set_pos(def.pos)
    player:set_look_horizontal(def.yaw)

    background_music.set_start_play_gap(name, 2)
    background_music.decide_and_play(player, true)

    if is_new and #spawn_candidates > 1 then
        core.after(1, delayed_message, name, spawn_choice)
    end

    return true
end)
