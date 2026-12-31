--[[
Wayfarer - core/quick.lua
"I have 15 minutes": picks a few short quests near you, checks with the run planner (core/plan.lua) how long they take
together, and offers them as one trip. Only quests that hold no surprise: you can take them now, you carry what they need,
every monster area on the way suits your level, and nothing in them says to wait, fish or craft.
While a trip is on, your own pins are put aside (cfg.parked); they come back when it's done or ended.
Worked out a little each frame.
]]
local db = require('core.db')
local graph = require('core.graph')
local guide = require('core.guide')
local needs = require('core.needs')
local bag = require('core.bag')
local fame = require('core.fame')
local plan = require('core.plan')
local suggest = require('core.suggest')
local unlocks = require('core.unlocks')

local Q = { state = 'none', list = {}, minutes = 0, asked = 15 }
local job = nil
local WALK = 300                                               -- yalms a minute on foot
local STOP, KILL, UNKNOWN, PERSON = 0.5, 0.75, 1, 0.75         -- minutes for a talk, a monster, a step that names no place, one more person in a step
local SLOW = { 'wait', 'next day', 'game day', 'vana\'diel day', 'midnight', 'full moon', 'new moon', 'synth', 'craft', 'fish',
    'farm', 'excavat', 'harvest', 'logging', 'mining', 'chocobo', 'battlefield', 'burning circle', 'party', 'alliance', 'conquest',
    'latent', 'weapon skill', 'skillchain', 'timed', 'time limit', 'until you win', 'random', 'steps not added', 'asks for', 'he wants', 'she wants',
    'will pay', 'any of', 'any one of', 'wearing', 'equipped', 'must first', 'quest follows', 'must have completed' }
local HAND = { 'trade', 'bring', 'donate', 'deliver', 'give him', 'give her', 'give them', 'hand over' }     -- (then we must know what)

function Q.reset() job = nil; Q.state, Q.list, Q.minutes = 'none', {}, 0 end

-- the minutes a quest takes besides the walking, or nil when it doesn't suit a short trip
function Q.handling(e, chain, ticks, lvl)
    local req = tostring(e.req or ''):lower()
    if req:find('not implemented', 1, true) or req:find('mission', 1, true) or req:find('skill', 1, true) then return nil end
    if (e.items or '') ~= '' then
        local list = needs.list(e.items)
        if #list == 0 then return nil end
        for _, g in ipairs(list) do if not needs.group(g).full then return nil end end
    end
    local at, m, gifts = {}, 0, false
    for _, s in ipairs(chain) do
        m = m + STOP
        for _, st in ipairs(s.steps) do at[st.i] = guide.place_of(e, st.text, Q.zone_name) ~= nil end
    end
    for i, text in ipairs(e.steps) do
        if not ticks[i] then
            local low = text:lower()
            for _, w in ipairs(SLOW) do if low:find(w, 1, true) then return nil end end
            for n in low:gmatch('level (%d+)') do if tonumber(n) > (lvl or 1) and not low:find('fame', 1, true) then return nil end end
            local r, n = needs.read(text), 0
            if r.unsure then return nil end
            if #r.give + #r.get == 0 and not gifts then        -- (unless it's what the quest itself gave you)
                for _, w in ipairs(HAND) do if low:find(w, 1, true) and #r.gift == 0 then return nil end end
            end
            for _, g in ipairs(r.get) do                       -- to be found: only when the step says where to look
                if not needs.group(g).full and not at[i] and not low:find('???', 1, true) then return nil end
            end
            gifts = gifts or #r.gift > 0
            for _, k in ipairs(r.kills) do n = n + k.n end
            if n > 6 then return nil end
            m = m + n * KILL + (at[i] and 0 or UNKNOWN) + math.max(0, #guide.npcs_in(text) - 1) * PERSON
        end
    end
    return m
end

local function work(win, ctx, minutes, zone_name_of)
    local cfg, lvl, found = win.cfg, ctx.level or 1, {}
    local fields = {}
    guide.ensure(zone_name_of)
    local cost = graph.from(ctx.zone_id, ctx.x, ctx.y, ctx)
    coroutine.yield()
    for n, e in ipairs(db.entries) do
        if n % 40 == 0 then coroutine.yield() end
        local area = e.kind == 'quest' and db.area('quest', e.area)
        if area and (area.era or cfg.all_eras) and e.id and #(e.steps or {}) > 0 then
            local s = db.status(e, lvl)
            local what = unlocks.of(e)
            local f = s == db.OPEN and fame.check(e) or nil
            if (s == db.OPEN or s == db.ACTIVE) and not win.cfg.hidden[e.key] and (f == nil or f == 'ok') and not (what and lvl < (what.level or 1))
                    and suggest.danger(e, zone_name_of) <= lvl + 2 then
                local ticks, ready = win.ticks(e.key), true
                for _, g in ipairs(needs.remaining(e, 1, ticks)) do if not needs.group(g).full then ready = false end end
                local c = ready and plan.chain(e, cfg, lvl, zone_name_of) or {}
                local m = #c > 0 and #c <= 6 and Q.handling(e, c, ticks, lvl)
                local d = m and cost(c[1].t.zone_id, c[1].t.x, c[1].t.y)
                if d and m + d / WALK <= minutes then
                    found[#found + 1] = { e = e, handling = m, near = m + d / WALK, bonus = (s == db.ACTIVE and 3 or 0) + (what and not what.done and 4 or 0) }
                end
            end
        end
    end
    table.sort(found, function(a, b) if a.near ~= b.near then return a.near < b.near end return a.e.key < b.e.key end)
    local fit = {}
    for i = 1, math.min(24, #found) do                         -- (how long each takes alone, its own stops included)
        local c = found[i]
        local _, total = plan.order({ c.e.key }, cfg, ctx, zone_name_of, fields)
        c.alone = c.handling + total / WALK
        if c.alone <= minutes then fit[#fit + 1] = c end
    end
    table.sort(fit, function(a, b)
        local x, y = a.alone - a.bonus, b.alone - b.bonus
        if x ~= y then return x < y end
        return a.e.key < b.e.key
    end)
    local keys, list, time, handling = {}, {}, 0, 0
    for i = 1, math.min(12, #fit) do                           -- add one at a time while they still fit together
        if #keys < 5 then
            keys[#keys + 1] = fit[i].e.key
            local _, total = plan.order(keys, cfg, ctx, zone_name_of, fields)
            local m = handling + fit[i].handling + total / WALK
            if m <= minutes then
                list[#list + 1], handling, time = fit[i], handling + fit[i].handling, m
            else
                keys[#keys] = nil
            end
        end
    end
    return list, time
end

function Q.start(win, minutes, zone_name_of)
    Q.reset()
    Q.asked, Q.zone_name = minutes, zone_name_of
    if not db.journal_found then Q.state = 'no steps' return end
    local ctx = {}
    for k, v in pairs(win.ctx) do ctx[k] = v end               -- (you may walk on while it works)
    if ctx.zone_id == nil or ctx.x == nil or not require('core.state').loaded or not bag.ready or not bag.loaded then Q.state = 'wait' return end
    Q.state = 'working'
    job = coroutine.create(function() return work(win, ctx, minutes, zone_name_of) end)
end

function Q.on(cfg) return cfg.trip ~= nil and #cfg.trip > 0 end

-- start the trip that was offered
function Q.go(win, zone_name_of)
    local cfg = win.cfg
    if Q.state ~= 'ready' or #Q.list == 0 or Q.on(cfg) then return end
    cfg.parked, cfg.trip = T{}, T{}
    for i, k in ipairs(cfg.pins) do cfg.parked[i] = k end
    cfg.pins = T{}
    for i, c in ipairs(Q.list) do cfg.pins[i], cfg.trip[i] = c.e.key, c.e.key end
    cfg.run_on, cfg.guide_on, cfg.hunt = true, true, ''
    Q.reset()
    plan.start(win, zone_name_of)
    win.changed()
end

-- your own pins back, and what you pinned on the way
function Q.stop(win)
    local cfg, out, have, trip = win.cfg, T{}, {}, {}
    if not Q.on(cfg) then return end
    for _, k in ipairs(cfg.trip) do trip[k] = true end
    local function add(k)
        local e = db.by_key[k]
        if e and not have[k] and #out < 8 and (cfg.unpin_done == false or db.status(e, win.ctx.level) ~= db.DONE) then
            have[k] = true
            out[#out + 1] = k
        end
    end
    for _, k in ipairs(cfg.parked or {}) do add(k) end
    for _, k in ipairs(cfg.pins) do if not trip[k] then add(k) end end
    cfg.pins, cfg.parked, cfg.trip, cfg.run_on = out, T{}, T{}, false
    plan.reset()
    win.changed()
end

function Q.update(win)
    if job then
        local ok, list, time = coroutine.resume(job)
        if not ok then
            Q.reset()
            error(list, 0)
        end
        if coroutine.status(job) == 'dead' then
            job, Q.list, Q.minutes, Q.state = nil, list, time, 'ready'
        end
    end
    local cfg = win.cfg
    if Q.on(cfg) and require('core.state').loaded then
        for _, k in ipairs(cfg.trip) do
            local e = db.by_key[k]
            if e and win.pinned(k) and db.status(e, win.ctx.level) ~= db.DONE then return end
        end
        Q.stop(win)
        if win.say then win.say('The quick trip is done. Your own pins are back.') end
    end
end

return Q
