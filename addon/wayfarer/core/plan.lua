--[[
Wayfarer - core/plan.lua
The run: every stop your pinned quests still need, in an order that keeps the walking short. Each quest's own stops stay in
order; the quests are woven into each other one at a time, then taken out and woven in again while that saves anything.
Worked out a little each frame. Distances: core/graph.lua (with the ships, crystals and spells you can use).
]]
local db = require('core.db')
local guide = require('core.guide')
local graph = require('core.graph')

local P = { stops = {}, state = 'none', total = 0, skipped = {} }
local job, sig = nil, nil
local FAR = 60000                                              -- no way known: last, but still in the list
local MAX_CHAIN = 14

local function ticked(cfg, key)
    local set = {}
    for n in tostring(cfg.ticks[key] or ''):gmatch('%d+') do set[tonumber(n)] = true end
    return set
end

local function same_place(a, b)
    if a.zone_id ~= b.zone_id then return false end
    if a.x == nil or b.x == nil then return true end           -- (a zone, then someone in it)
    return a.npc == b.npc or graph.far(a.x, a.y, b.x, b.y) < 6
end

-- one quest's stops: { e, t = target, start = true or nil, steps = { { i, text }, ... } }
local function chain(e, cfg, lvl, zone_name_of)
    local out, waiting, s = {}, {}, db.status(e, lvl)
    if s == db.DONE then return out end
    local function stop(t, start)
        local last = out[#out]
        if last and same_place(last.t, t) then
            if last.t.x == nil then last.t = t end
        else
            last = { e = e, t = t, steps = {} }
            out[#out + 1] = last
        end
        last.start = last.start or start
        for _, w in ipairs(waiting) do last.steps[#last.steps + 1] = w end
        waiting = {}
        return last
    end
    if s ~= db.ACTIVE then
        local t = guide.place_of(e, nil, zone_name_of)
        if t then stop(t, true) end
    end
    local done = ticked(cfg, e.key)
    for i, text in ipairs(e.steps or {}) do
        if not done[i] and #out < MAX_CHAIN then
            local t = guide.place_of(e, text, zone_name_of)
            if t then
                local st = stop(t)
                st.steps[#st.steps + 1] = { i = i, text = text }
            else
                waiting[#waiting + 1] = { i = i, text = text }
            end
        end
    end
    if #out > 0 then for _, w in ipairs(waiting) do table.insert(out[#out].steps, w) end end
    return out
end

-- the keys' stops in a short order: stops, total yalms, what was left out (in a coroutine; fields: kept between calls)
local function plan(keys, cfg, ctx, zone_name_of, fields)
    local chains, skipped = {}, {}
    for _, key in ipairs(keys) do
        local e = db.by_key[key]
        if e then
            local c = chain(e, cfg, ctx.level, zone_name_of)
            if #c > 0 then chains[#chains + 1] = c elseif db.status(e, ctx.level) ~= db.DONE then skipped[#skipped + 1] = e end
        end
        coroutine.yield()
    end
    -- the cost between any two stops
    local all = {}
    for _, c in ipairs(chains) do for _, s in ipairs(c) do all[#all + 1] = s; s.id = #all end end
    local cost = { [0] = {} }
    fields = fields or {}
    local here = { zone_id = ctx.zone_id, x = ctx.x, y = ctx.y }
    for i = 0, #all do
        local a = i == 0 and here or all[i].t
        local k = a.zone_id .. '|' .. math.floor(a.x or -1) .. '|' .. math.floor(a.y or -1)
        if fields[k] == nil then
            fields[k] = graph.from(a.zone_id, a.x, a.y, ctx)
            coroutine.yield()
        end
        cost[i] = {}
        for j, b in ipairs(all) do cost[i][j] = fields[k](b.t.zone_id, b.t.x, b.t.y) or FAR end
    end
    -- weave chain b into the order a, both keeping their own order, for the least walking
    local function weave(a, b)
        local n, m = #a, #b
        local best, back = {}, {}
        local function at(i, j, k) return i * (m + 1) * 2 + j * 2 + k end      -- k: 0 the last stop is a[i], 1 it's b[j]
        for i = 0, n do
            for j = 0, m do
                for k = 0, 1 do
                    local me = k == 0 and a[i] or b[j]
                    if i == 0 and j == 0 then
                        best[at(0, 0, k)] = 0
                    elseif (k == 0 and i > 0) or (k == 1 and j > 0) then
                        local pi, pj = i - (1 - k), j - k
                        for q = 0, 1 do
                            local prev = best[at(pi, pj, q)]
                            local from = q == 0 and a[pi] or b[pj]
                            local valid = (pi == 0 and pj == 0) or from ~= nil
                            if prev and valid then
                                local d = prev + cost[(pi == 0 and pj == 0) and 0 or from.id][me.id]
                                local z = at(i, j, k)
                                if best[z] == nil or d < best[z] then best[z], back[z] = d, q end
                            end
                        end
                    end
                end
            end
        end
        local k = (best[at(n, m, 0)] or math.huge) <= (best[at(n, m, 1)] or math.huge) and 0 or 1
        local total, i, j, out = best[at(n, m, k)] or 0, n, m, {}
        while i + j > 0 do
            local q = back[at(i, j, k)]
            table.insert(out, 1, k == 0 and a[i] or b[j])
            if k == 0 then i = i - 1 else j = j - 1 end
            k = q
        end
        return out, total
    end
    table.sort(chains, function(a, b) return #a > #b end)
    local order, total = {}, 0
    for _, c in ipairs(chains) do
        order, total = weave(order, c)
        coroutine.yield()
    end
    for _ = 1, 4 do
        local before = total
        for _, c in ipairs(chains) do
            local rest, mine = {}, {}
            for _, s in ipairs(c) do mine[s] = true end
            for _, s in ipairs(order) do if not mine[s] then rest[#rest + 1] = s end end
            local o, d = weave(rest, c)
            if d < total then order, total = o, d end
            coroutine.yield()
        end
        if total >= before then break end
    end
    local last = 0
    for i, s in ipairs(order) do
        s.n, s.walk = i, cost[last][s.id]
        s.no_way = s.walk >= FAR
        last = s.id
    end
    return order, total, skipped
end

P.chain, P.order = chain, plan

local function signature(cfg)                                 -- (which quests, in whatever order)
    local t = {}
    for i, k in ipairs(cfg.pins) do t[i] = k end
    table.sort(t)
    return table.concat(t, '|')
end

function P.start(win, zone_name_of)
    local cfg, ctx = win.cfg, {}
    if #cfg.pins == 0 or win.ctx.zone_id == nil then P.state = 'none' return end
    for k, v in pairs(win.ctx) do ctx[k] = v end               -- (where you were when it began)
    sig, P.state = signature(cfg), 'working'
    job = coroutine.create(function() return plan(cfg.pins, cfg, ctx, zone_name_of) end)
end

function P.reset()
    job, sig = nil, nil
    P.stops, P.state, P.total, P.skipped = {}, 'none', 0, {}
end

-- each frame: goes on with the work; makes the run again when the pins change while you follow it
function P.update(win, zone_name_of)
    if job then
        local ok, order, total, skipped = coroutine.resume(job)
        if not ok then
            job, P.state = nil, 'none'
            error(order, 0)
        end
        if coroutine.status(job) == 'dead' then
            job = nil
            P.stops, P.total, P.skipped, P.state = order, total, skipped, 'ready'
        end
    elseif win.cfg.run_on and signature(win.cfg) ~= sig then
        if #win.cfg.pins == 0 then P.reset() else P.start(win, zone_name_of) end
    end
end

function P.stale(cfg) return P.state == 'ready' and signature(cfg) ~= sig end

function P.done(s, cfg, lvl)
    local st = db.status(s.e, lvl)
    if st == db.DONE then return true end
    if s.start and st ~= db.ACTIVE then return false end
    local t = ticked(cfg, s.e.key)
    for _, w in ipairs(s.steps) do if not t[w.i] then return false end end
    return true
end

-- the stop you're on while you follow the run
function P.current(cfg, lvl)
    if not cfg.run_on or P.state ~= 'ready' then return nil end
    for _, s in ipairs(P.stops) do
        if not P.done(s, cfg, lvl) then return s end
    end
    return nil
end

return P
