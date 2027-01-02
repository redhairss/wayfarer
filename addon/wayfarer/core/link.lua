--[[
Wayfarer - core/link.lua
Mistglass's maps and Wayfarer, when both are loaded: Mistglass asks to be led to a quest's place, Wayfarer answers with the way
(the zones it goes through, and the line in this one) so the maps can draw it. Also for whatever else the arrow leads to.

  from Mistglass   'go'    { name = the quest, places = { { zone, x, y, height, what }, ... } }   the nearest of them by the way there
                   'stop'  ends that
                   'keep?' asks for what you carry that a quest still wants (and to be told when it changes)
  to Mistglass     'way'   { on, name, quest, zone, here, steps = { { zone, kind, name }, ... }, points = { x, y, height, ... }, why }
                   'keep'  { items = { { item number, its name, a quest, how many more quests }, ... } }
]]
local go = require('core.go')
local route = require('core.route')
local keep = require('core.keep')
local bag = require('core.bag')
local graph = require('core.graph')
local V = rawget(_G, 'vana')
local L = { win = nil }
local sent, sent_at, asked = nil, 0, nil

local function send(topic, data)
    local ok, yes = pcall(function() return V.addons.send('mistglass', topic, data) end)
    return ok and yes ~= false
end

-- the nearest by the way you would take
local function nearest(places, ctx)
    local ok, cost = pcall(graph.from, ctx.zone_id, ctx.x, ctx.y, ctx)
    local best, at
    for _, p in ipairs(places) do
        local c = ok and cost(p[1], p[2], p[3]) or (p[1] == ctx.zone_id and 0 or 1e8)
        if best == nil or c < best then best, at = c, p end
    end
    return at
end

local function number(v) return type(v) == 'number' and v == v and math.abs(v) < 1e5 end
function L.hear(e)
    if e.from ~= 'mistglass' or L.win == nil then return end
    if e.topic == 'keep?' then
        L.keep, L.kept = true, nil
    elseif e.topic == 'stop' then
        L.win.go(nil); sent = nil
    elseif e.topic == 'go' and type(e.data) == 'table' and type(e.data.places) == 'table' then
        local ok = {}
        for _, p in ipairs(e.data.places) do
            if type(p) == 'table' and number(p[1]) and number(p[2]) and number(p[3]) then ok[#ok + 1] = p end
        end
        local p = nearest(ok, L.win.ctx)
        if p == nil then return end
        L.win.go({ name = tostring(p[5] or '???'), zone_id = p[1], x = p[2], y = p[3], z = number(p[4]) and p[4] or nil, kind = 'place', quest = tostring(e.data.name or '') })
        sent = nil
    end
end

-- what the maps should know now; `t`: what the arrow leads to
function L.way(t, ctx)
    if t == nil then return { on = false } end
    local out = { on = true, name = t.npc or t.label or t.zone, quest = t.quest, zone = t.zone_id, here = ctx.zone_id, x = t.x, y = t.y, why = route.why ~= '' and route.why or nil, steps = {}, points = {} }
    for _, c in ipairs(route.chain or {}) do out.steps[#out.steps + 1] = { c[1], c[2], c[3] } end
    local P = route.points
    if P then
        local step = math.max(3, math.ceil(#P / 500))
        for i = 1, #P, step do local p = P[i]; out.points[#out.points + 1] = p.x; out.points[#out.points + 1] = p.y; out.points[#out.points + 1] = p.h end
        local p = P[#P]; out.points[#out.points + 1] = p.x; out.points[#out.points + 1] = p.y; out.points[#out.points + 1] = p.h
    end
    return out
end

-- one row for each item number with that name
function L.keep_list()
    local out = {}
    for _, r in ipairs(keep.list) do
        for _, id in ipairs((bag.names[r.plain] or {}).ids or {}) do
            if bag.have_id(id) > 0 then out[#out + 1] = { id, r.name, r.quests[1].name, #r.quests - 1 } end
        end
    end
    return { items = out }
end

-- each frame. `quiet`: one of Mistglass's screens is open and the arrow isn't drawn, but the way is still looked for
function L.frame(quiet)
    if V == nil or type(V.addons) ~= 'table' or L.win == nil then return end
    local ctx, t = L.win.ctx, L.target and L.target() or nil
    if L.keep and keep.at ~= nil and L.kept ~= keep.list then L.kept = keep.list; send('keep', L.keep_list()) end
    if quiet and go.on and L.win.cfg.guide_on then
        t = go.on
        pcall(route.update, t, ctx)
    end
    local sig = t and table.concat({ tostring(t.zone_id), tostring(t.npc), tostring(t.x), tostring(ctx.zone_id), tostring(route.version), tostring(route.points and #route.points), route.why }, '|') or ''
    local now = os.clock()
    if sig ~= sent or now - sent_at > 20 or now < sent_at then
        if sent == nil and sig == '' and asked then return end
        sent, sent_at, asked = sig, now, sig == ''
        send('way', L.way(t, ctx))
    end
end

function L.start(win, target)
    L.win, L.target = win, target
    pcall(function() V.on('addon_message', L.hear) end)
end

return L
