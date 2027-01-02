--[[
Wayfarer - core/autotick.lua
Ticks the step you're on by itself, for quests and missions in progress:

  - you talk to the NPC the step names: ticked when that conversation or cutscene ends (the game's "event" packets:
    0x032 / 0x033 / 0x034 start one with an NPC, 0x052 lets you go again; a zone change ends it too)
  - a quest has just started (the game's quest log says so): its first step is ticked when it names the NPC who
    gives the quest, or is a "talk to" step
  - you enter the zone a step sends you to: ticked when the step names that zone, no NPC, and nothing to do there
  - a step asks only for items (or a key item) and you carry them all (core/needs.lua, core/bag.lua)
  - a step asks only to defeat something and it was defeated by you, your party or your alliance, as often as it says

One step per quest at a time, so two things at once don't tick two steps. A step that also asks you to trade, return or talk
to someone waits for that. This file also notices when a quest or mission is finished.
]]

local db = require('core.db')
local state = require('core.state')
local guide = require('core.guide')
local needs = require('core.needs')
local bag = require('core.bag')
local hunts = require('core.hunts')
local wait = require('core.wait')

local T = {}

local talking = nil              -- { name, zone } while an event with an NPC runs
local last_zone = nil
local prev = nil                 -- key -> status, the last time the quest log changed
local prev_version = -1
local recent = {}                -- key -> os.clock() of its last automatic tick
local left = {}                  -- key -> os.clock() when it stopped being in progress (its "done" comes in another packet)
local next_items = 0             -- the next look at the item steps
local dead = {}                  -- monster id -> os.clock(), so one death counts once
local since = nil                -- when you came into the world (the quest log arrives in parts for a few seconds)

local function u32(data, off)
    local a, b, c, d = data:byte(off + 1, off + 4)
    return a + b * 256 + c * 65536 + d * 16777216
end

local function npc_name(server_id)
    local name = nil
    pcall(function()
        local ent = AshitaCore:GetMemoryManager():GetEntity()
        for i = 0, 1023 do
            if ent:GetRawEntity(i) ~= nil and ent:GetServerId(i) == server_id then
                name = ent:GetName(i)
                return
            end
        end
    end)
    return name
end

local function names(step)
    local out = {}
    for _, n in ipairs(guide.npcs_in(step)) do
        out[db.norm(n.name)] = true
    end
    return out
end

-- tick e's current step, once per moment (now_too: even right after another, for something that won't come again)
local function tick(win, e, why, say, now_too)
    local i, step = db.current_step(e, win.cfg.ticks)
    if i == nil then
        return false
    end
    local now = os.clock()
    if not now_too and recent[e.key] and now - recent[e.key] < 4 then
        return false
    end
    recent[e.key] = now
    win.set_tick(e.key, i, true)
    if say and win.cfg.autotick_say ~= false then
        say(string.format('%s: step %d of %d done (%s).', e.name, i, #e.steps, why))
    end
    return true
end

-- "Travel to Beadeaux and defeat 20 Copper Quadavs": being there isn't all of it
local MORE = { 'defeat', 'kill', 'obtain', 'collect', 'examine', 'trade', 'touch', 'open', 'find', 'get', 'use', 'check', 'click', 'search', 'buy' }
local function only_go(step)
    local low = ' ' .. bag.plain(step) .. ' '
    for _, w in ipairs(MORE) do
        if low:find(' ' .. w .. ' ', 1, true) then return false end
    end
    return true
end

local function in_progress(lvl)
    local out = {}
    for _, e in ipairs(db.entries) do
        if e.steps and #e.steps > 0 and db.status(e, lvl) == db.ACTIVE then
            out[#out + 1] = e
        end
    end
    return out
end

T.tick, T.active = tick, in_progress

-- an NPC conversation finished: every quest in progress whose step names them
local function talked(win, who, say)
    local key = db.norm(who)
    for _, e in ipairs(in_progress(win.ctx.level)) do
        local i, step = db.current_step(e, win.cfg.ticks)
        if step and names(step)[key] and not wait.holds(e, i) then      -- (too early: they have nothing for you yet)
            tick(win, e, 'talked to ' .. who, say)
        end
    end
end

-----------------------------------
-- events from wayfarer.lua
-----------------------------------
-- another character: nothing of the last one's log counts
function T.reset()
    talking, last_zone, prev, prev_version, recent, since, left, dead = nil, nil, nil, -1, {}, nil, {}, {}
end

local function in_group(id)
    local party = AshitaCore:GetMemoryManager():GetParty()
    for i = 0, 17 do
        if party:GetMemberIsActive(i) == 1 and party:GetMemberServerId(i) == id then return true end
    end
    return false
end

-- "... defeats ..." (message 6) and "... falls to the ground" (20): by your group, or a monster your group had claimed
-- (its name, or nil)
local function killed(win, data)
    if #data < 0x1A then return end
    local message = (data:byte(0x19) + data:byte(0x1A) * 256) % 32768
    if message ~= 6 and message ~= 20 then return end
    local target, index = u32(data, 0x08), data:byte(0x17) + data:byte(0x18) * 256
    if index <= 0 or index >= 0x900 then return end
    local ent = AshitaCore:GetMemoryManager():GetEntity()
    if not in_group(u32(data, 0x04)) then
        local ok, claim = pcall(function() return ent:GetClaimStatus(index) end)
        if not ok or (tonumber(claim) or 0) == 0 or not in_group(claim) then return end
    end
    local now = os.clock()
    if dead[target] and now - dead[target] < 5 then return end
    dead[target] = now
    local name = ent:GetName(index)
    return type(name) == 'string' and name ~= '' and name or nil
end

local function count(win, name, say)
    for _, e in ipairs(T.active(win.ctx.level)) do
        local i, step = db.current_step(e, win.cfg.ticks)
        if step then
            local key = e.key .. '#' .. i
            local counts = needs.count_kill(step, win.cfg.kills[key], name)
            if counts then
                win.cfg.kills[key] = counts
                win.on_change()
                if needs.killed_all(step, counts) then
                    if T.tick(win, e, 'defeated ' .. name, say, true) then win.cfg.kills[key] = nil end
                end
            end
        end
    end
end

-- a monster of the HUNTS tab fell: counted, ticking or not
local function beaten(win, name)
    local h = hunts.by_norm[db.norm(name)]
    if h and h.zone_id == win.ctx.zone_id then
        win.cfg.beaten[h.name] = (tonumber(win.cfg.beaten[h.name]) or 0) + 1
        win.on_change()
    end
end

function T.packet(win, id, data, say)
    if id == 0x029 then
        local name = killed(win, data)
        if name == nil then return end
        beaten(win, name)
        if win.cfg.autotick then count(win, name, say) end
        return
    end
    if not win.cfg.autotick then
        return
    end
    if (id == 0x032 or id == 0x033 or id == 0x034) and #data >= 8 then
        local name = npc_name(u32(data, 0x04))
        talking = name and { name = name, zone = win.ctx.zone_id } or nil
    elseif id == 0x052 and talking then
        local who = talking.name
        talking = nil
        talked(win, who, say)
    end
end

function T.update(win, zone_name_of, say)
    local cfg, ctx = win.cfg, win.ctx
    if ctx.zone_id == nil then
        return
    end
    guide.ensure(zone_name_of)
    since = since or os.clock()
    T.watch(win, say)
    if not cfg.autotick then
        last_zone = ctx.zone_id
        return
    end

    -- items: what you carry is all the step asks for
    if bag.ready and bag.loaded and state.loaded and os.clock() > next_items and os.clock() - since > 6 then
        next_items = os.clock() + 1.5
        for _, e in ipairs(in_progress(ctx.level)) do
            local _, step = db.current_step(e, cfg.ticks)
            if step then
                local all, what = needs.have_all(step)
                if all then tick(win, e, 'you have ' .. what, say) end
            end
        end
    end

    -- a zone change: the end of a cutscene that moved you, and maybe a step's destination
    if ctx.zone_id ~= last_zone then
        local was = last_zone
        last_zone = ctx.zone_id
        if talking then
            local who = talking.name
            talking = nil
            talked(win, who, say)
        end
        if was ~= nil then
            for _, e in ipairs(in_progress(ctx.level)) do
                local _, step = db.current_step(e, cfg.ticks)
                if step and #guide.npcs_in(step) == 0 and only_go(step) then
                    local z = guide.zone_in(step)
                    if z and z.id == ctx.zone_id then
                        tick(win, e, 'reached ' .. z.name, say)
                    end
                end
            end
        end
    end
end

-- the quest log changed: what has just started, and what was finished
function T.watch(win, say)
    local cfg, ctx = win.cfg, win.ctx
    if not state.loaded or state.version == prev_version then
        return
    end
    prev_version = state.version
    local now, clock = {}, os.clock()
    for _, e in ipairs(db.entries) do
        if e.id ~= nil then now[e.key] = db.status(e, ctx.level) end
    end
    if prev and clock - since > 12 then
        for key, s in pairs(now) do
            local e, was = db.by_key[key], prev[key]
            if was == db.ACTIVE and s ~= db.ACTIVE then left[key] = clock end
            if s == db.DONE and left[key] and clock - left[key] < 10 then
                left[key] = nil
                win.finished(e)
            end
            if s == db.ACTIVE and was ~= nil and was ~= db.ACTIVE and e.kind == 'quest' then win.accepted(e) end
            if s == db.ACTIVE and was ~= nil and was ~= db.ACTIVE and e.kind == 'quest' and e.steps and #e.steps > 0 then
                if was == db.DONE and cfg.ticks[key] then      -- a repeatable quest taken again: from the top
                    cfg.ticks[key] = nil
                    win.on_change()
                end
                local i, step = db.current_step(e, cfg.ticks)
                if i == 1 and cfg.autotick then
                    local giver = db.norm(e.npc or '')
                    local hit = step:lower():find('talk', 1, true) or step:lower():find('speak', 1, true)
                    for n in pairs(names(step)) do
                        if giver ~= '' and giver:find(n, 1, true) then
                            hit = true
                        end
                    end
                    if hit then
                        tick(win, e, 'quest started', say)
                    end
                end
            end
        end
    end
    prev = now
end

return T
