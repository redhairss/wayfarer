--[[
Wayfarer - core/suggest.lua
"What should I do next?": the quests you can take now, best first, each with the reasons. Counted for: near you, opens a job
or a limit break, leads on to other quests, a good reward, you already have what it needs. Against: a long way, monsters far
above your level on the way, fame you may not have.
]]
local db = require('core.db')
local guide = require('core.guide')
local graph = require('core.graph')
local needs = require('core.needs')
local bag = require('core.bag')
local fame = require('core.fame')
local unlocks = require('core.unlocks')

local G = { list = {} }
local at, sig, leads = -100, nil, nil

-- how many quests a quest opens
local function build_leads()
    leads = {}
    for _, e in ipairs(db.entries) do
        local p = e.nprereq and db.by_name[e.nprereq]
        if p and p ~= e then leads[p.key] = (leads[p.key] or 0) + 1 end
    end
end

local job = nil
function G.reset() leads, sig, job, G.list = nil, nil, nil, {} end

-- the hardest zone the steps send you to: from level, name
function G.danger(e, zone_name_of)
    if e.danger == nil then
        guide.ensure(zone_name_of)
        local lo, name = 0, nil
        for _, s in ipairs(e.steps or {}) do
            local z = guide.zone_in(s)
            local l = z and db.zone_levels[z.id]
            if l and l[1] > lo then lo, name = l[1], z.name end
        end
        e.danger = { lo, name }
    end
    return e.danger[1], e.danger[2]
end

local function score(e, ctx, cost, zone_name_of)
    local why, s = {}, 0
    local t = guide.place_of(e, nil, zone_name_of)
    if t == nil then return nil end
    local d = cost and cost(t.zone_id, t.x, t.y)
    if cost and d == nil then return nil end
    if t.zone_id == ctx.zone_id then
        s = s + 30
        why[#why + 1] = 'in this zone'
    elseif d then
        s = s + 20 - math.min(45, d / 150)
        if d < 700 then why[#why + 1] = 'close by' end
    end
    local lvl = ctx.level or 1
    local lo, where = G.danger(e, zone_name_of)
    if lo > lvl + 5 then
        s = s - 25 - (lo - lvl)
        why[#why + 1] = string.format('%s is Lv.%d and up', where, lo)
    end
    if e.level and e.level > 1 then
        if lvl - e.level <= 12 then s = s + 8; why[#why + 1] = 'your level' else s = s - math.min(10, (lvl - e.level) / 5) end
    end
    local what = unlocks.of(e)
    if what and lvl < (what.level or 1) then return nil end    -- (some of these don't say their level in the quest data)
    if what and not what.done then s = s + 35; table.insert(why, 1, 'opens ' .. what.name) end
    local n = leads[e.key] or 0
    if n > 0 then s = s + math.min(12, 4 * n); why[#why + 1] = n == 1 and 'leads to another quest' or ('leads to ' .. n .. ' quests') end
    local gil = tostring(e.reward or ''):gsub(',', ''):match('(%d+) gil')
    if gil then s = s + math.min(10, tonumber(gil) / 600) elseif e.reward and e.reward ~= '' then s = s + 7 end
    if e.gain then s = s + 2 end
    local f = fame.check(e)
    if f == 'unknown' then s = s - 5 * (e.fame[2] - 1) elseif f == 'maybe' then s = s - 6 end
    if e.steps and #e.steps > 0 then
        s = s + 6 - math.min(10, #e.steps / 2)
        local want = needs.remaining(e, 1)
        local all = #want > 0 and bag.loaded
        for _, g in ipairs(want) do if not needs.group(g).full then all = false end end
        if all then s = s + 22; table.insert(why, 1, 'you have the items') end
    else
        s = s - 12
    end
    return s, why, d
end

local function work(ctx, win, zone_name_of)
    if leads == nil then build_leads() end
    guide.ensure(zone_name_of)
    coroutine.yield()
    local cost = graph.from(ctx.zone_id, ctx.x, ctx.y, ctx)
    coroutine.yield()
    local out, n = {}, 0
    for _, e in ipairs(db.entries) do
        local area = e.kind == 'quest' and db.area('quest', e.area)
        if area and (area.era or win.cfg.all_eras) and e.id and not win.pinned(e.key) and not win.cfg.hidden[e.key] and db.status(e, ctx.level) == db.OPEN then
            local s, why, d = score(e, ctx, cost, zone_name_of)
            if s and s > 0 then out[#out + 1] = { e = e, score = s, why = why, d = d } end
            n = n + 1
            if n % 12 == 0 then coroutine.yield() end
        end
    end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.e.key < b.e.key end)
    local best = {}
    for i = 1, math.min(5, #out) do best[i] = out[i] end
    return best
end

-- the best few, worked out again when something changed (a dozen quests a frame, and no more than every 4 seconds)
function G.update(win, zone_name_of)
    local ctx = win.ctx
    if ctx.zone_id == nil or ctx.x == nil then return G.list end
    if job then
        local ok, res = coroutine.resume(job)
        if not ok then job = nil; error(res, 0) end
        if coroutine.status(job) == 'dead' then
            job, G.list = nil, res
        end
        return G.list
    end
    local now = os.clock()
    if now - at < 4 then return G.list end
    local new = table.concat({ require('core.state').version, tostring(ctx.level), ctx.zone_id, bag.version, fame.version or 0, win.version,
        tostring(win.cfg.all_eras), math.floor(ctx.x / 40), math.floor(ctx.y / 40) }, '|')
    if new == sig then return G.list end
    at, sig = now, new
    local c = {}
    for k, v in pairs(ctx) do c[k] = v end                     -- (you may walk on while it works)
    job = coroutine.create(function() return work(c, win, zone_name_of) end)
    return G.list
end

return G
