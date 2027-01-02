--[[
Wayfarer - core/keep.lua
"Don't sell that": the items you carry that a quest you have not finished asks for. Every quest is read, a few a frame.
]]
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local needs = require('core.needs')

local K = { list = {} }                                        -- { { name, have, quests = { { key, name }, ... } }, ... }
local sig, job, want = nil, nil, nil

function K.reset() sig, job, want, K.at, K.list = nil, nil, nil, nil, {} end

-- what every unfinished quest still asks for: plain name -> { name, quests }
local function read(cfg, ctx)
    local by, n = {}, 0
    for _, e in ipairs(db.entries) do
        local area = db.area(e.kind, e.area)
        if e.id and e.scripted ~= false and (area == nil or area.era or cfg.all_eras) and not cfg.hidden[e.key] and db.status(e, ctx.level) ~= db.DONE then
            local groups = needs.remaining(e, 1, K.ticks(e.key))
            if #groups == 0 and #(e.steps or {}) == 0 then groups = needs.list(e.items) end
            for _, g in ipairs(groups) do
                for _, it in ipairs(g) do
                    if not it.key then
                        local r = by[it.plain] or { name = it.name, quests = {} }
                        by[it.plain] = r
                        if r.quests[#r.quests] == nil or r.quests[#r.quests].key ~= e.key then r.quests[#r.quests + 1] = { key = e.key, name = e.name, n = it.n } end
                    end
                end
            end
        end
        n = n + 1
        if n % 15 == 0 then coroutine.yield() end
    end
    return by
end

function K.update(win)
    local cfg, ctx = win.cfg, win.ctx
    if not (bag.ready and bag.loaded and state.loaded) then return K.list end
    K.ticks = win.ticks
    if job then
        local ok, res = coroutine.resume(job)
        if not ok then job = nil; error(res, 0) end
        if coroutine.status(job) == 'dead' then job, want, K.at = nil, res, nil end
        if job then return K.list end
    end
    local new = table.concat({ state.version, win.version, tostring(cfg.all_eras) }, '|')
    if new ~= sig then
        sig = new
        job = coroutine.create(function() return read(cfg, ctx) end)
        return K.list
    end
    if want and K.at ~= bag.version then
        K.at, K.list = bag.version, {}
        for plain, r in pairs(want) do
            local have = bag.have(plain)
            if have > 0 then K.list[#K.list + 1] = { plain = plain, name = r.name, have = have, quests = r.quests } end
        end
        table.sort(K.list, function(a, b) return a.name < b.name end)
    end
    return K.list
end

return K
