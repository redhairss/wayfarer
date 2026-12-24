--[[
Chronicle - core/autotick.lua
Ticks the step you're on by itself, for quests and missions in progress:

  - you talk to the NPC the step names: ticked when that conversation or cutscene ends (the game's "event" packets:
    0x032 / 0x033 / 0x034 start one with an NPC, 0x052 lets you go again; a zone change ends it too)
  - a quest has just started (the game's quest log says so): its first step is ticked when it names the NPC who
    gives the quest, or is a "talk to" step
  - you enter the zone a step sends you to: ticked when the step names that zone and no NPC

One step per quest at a time, so two things at once don't tick two steps. Steps to defeat something or get an item
are left for you to tick.
]]

local db = require('core.db')
local state = require('core.state')
local guide = require('core.guide')

local T = {}

local talking = nil              -- { name, zone } while an event with an NPC runs
local last_zone = nil
local prev = nil                 -- key -> status, the last time the quest log changed
local prev_version = -1
local recent = {}                -- key -> os.clock() of its last automatic tick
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

-- tick e's current step, once per moment
local function tick(win, e, why, say)
    local i, step = db.current_step(e, win.cfg.ticks)
    if i == nil then
        return false
    end
    local now = os.clock()
    if recent[e.key] and now - recent[e.key] < 4 then
        return false
    end
    recent[e.key] = now
    win.set_tick(e.key, i, true)
    if say and win.cfg.autotick_say ~= false then
        say(string.format('%s: step %d of %d done (%s).', e.name, i, #e.steps, why))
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

-- an NPC conversation finished: every quest in progress whose step names them
local function talked(win, who, say)
    local key = db.norm(who)
    for _, e in ipairs(in_progress(win.ctx.level)) do
        local _, step = db.current_step(e, win.cfg.ticks)
        if step and names(step)[key] then
            tick(win, e, 'talked to ' .. who, say)
        end
    end
end

-----------------------------------
-- events from chronicle.lua
-----------------------------------
-- another character: nothing of the last one's log counts
function T.reset()
    talking, last_zone, prev, prev_version, recent, since = nil, nil, nil, -1, {}, nil
end

function T.packet(win, id, data, say)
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
    if not cfg.autotick or ctx.zone_id == nil then
        return
    end
    guide.ensure(zone_name_of)

    -- a zone change: the end of a cutscene that moved you, and maybe a step's destination
    if ctx.zone_id ~= last_zone then
        local was = last_zone
        last_zone = ctx.zone_id
        since = since or os.clock()
        if talking then
            local who = talking.name
            talking = nil
            talked(win, who, say)
        end
        if was ~= nil then
            for _, e in ipairs(in_progress(ctx.level)) do
                local _, step = db.current_step(e, cfg.ticks)
                if step and #guide.npcs_in(step) == 0 then
                    local z = guide.zone_in(step)
                    if z and z.id == ctx.zone_id then
                        tick(win, e, 'reached ' .. z.name, say)
                    end
                end
            end
        end
    end

    -- the quest log changed: quests that have just started
    if state.loaded and state.version ~= prev_version then
        prev_version = state.version
        local now = {}
        for _, e in ipairs(db.entries) do
            if e.kind == 'quest' and e.steps and #e.steps > 0 then
                now[e.key] = db.status(e, ctx.level)
            end
        end
        if prev and os.clock() - since > 12 then
            for key, s in pairs(now) do
                if s == db.ACTIVE and prev[key] ~= nil and prev[key] ~= db.ACTIVE then
                    local e = db.by_key[key]
                    if prev[key] == db.DONE and cfg.ticks[key] then      -- a repeatable quest taken again: from the top
                        cfg.ticks[key] = nil
                        win.on_change()
                    end
                    local i, step = db.current_step(e, cfg.ticks)
                    if i == 1 then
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
end

return T
