--[[
Wayfarer - core/news.lua
The cards that tell you something at the right moment:
  - Mog House: what your pinned quests need that is still in storage.
  - A new level: the quests you can take now, the ones that open a job first.
  - A hunt with a drop you starred: you carry everything it takes.
]]
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local hunts = require('core.hunts')
local unlocks = require('core.unlocks')
local S = require('core.style')

local N = { home = false }
local home_at, ready, next_look = nil, nil, 0

function N.reset() home_at, ready, next_look = nil, nil, 0 end

-- the game's "you are in a zone now": its byte 0x80 says 1 in a Mog House
function N.packet(data)
    N.home = #data > 0x80 and data:byte(0x81) == 1
    home_at = N.home and os.clock() or nil
end

-- pinned quests' items that are in storage and not all with you: { { name, stored, more }, ... }
function N.to_take(win)
    local out = {}
    for _, r in ipairs(require('ui.pages').shopping(win)) do
        if not r.full and r.stored > 0 then out[#out + 1] = { name = r.name, take = math.min(r.stored, r.n - r.have) } end
    end
    return out
end

local function level(win, card)
    local cfg, ctx = win.cfg, win.ctx
    if (ctx.level or 0) < 1 or (ctx.job or 0) < 1 or ctx.job > 30 then return end
    local key = 'j' .. ctx.job
    local best = cfg.levels[key]
    if best == nil or ctx.level > best then
        cfg.levels[key] = ctx.level
        win.on_change()
    end
    if best == nil or ctx.level <= best or cfg.alert_level == false then return end     -- (the first look at a job, or level sync wearing off)
    local list = {}
    for _, e in ipairs(db.entries) do
        local area = e.kind == 'quest' and db.area('quest', e.area)
        if area and (area.era or cfg.all_eras) and e.id and not cfg.hidden[e.key] and db.status(e, ctx.level) == db.OPEN then
            local u = unlocks.of(e)
            local at = math.max(e.level or 1, u and not u.done and u.level or 1)
            if at > best and at <= ctx.level then list[#list + 1] = { key = e.key, text = e.name .. (u and not u.done and '  -  opens ' .. u.name or ''), first = u and not u.done and 0 or 1 } end
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) if a.first ~= b.first then return a.first < b.first end return a.text < b.text end)
    card(string.format('LEVEL %d: %s', ctx.level, #list == 1 and '1 NEW QUEST' or #list .. ' NEW QUESTS'), S.C.open, list)
end

-- the starred drops you still lack on this monster
function N.wanted(cfg, h)
    local out = {}
    for _, d in ipairs(h.drops) do
        if cfg.wanted['i' .. d[2]] then
            local a, b = bag.have_id(d[2])
            if a + b == 0 then out[#out + 1] = hunts.drop_name(d) end
        end
    end
    return out
end

function N.update(win, card)
    local cfg, now = win.cfg, os.clock()
    if not state.loaded or win.ctx.zone_id == nil then return end
    level(win, card)
    if now < next_look or not bag.loaded then return end
    next_look = now + 1
    if home_at and now - home_at > 3 and bag.ready then
        home_at = nil
        local items = {}
        for _, r in ipairs(cfg.alert_take ~= false and N.to_take(win) or {}) do items[#items + 1] = { tab = 'run', text = string.format('%s  x%d', r.name, r.take) } end
        card('TAKE THIS WITH YOU', S.C.active, items)
    end
    if next(cfg.wanted) == nil then ready = {} return end
    local is = {}
    for name, h in pairs(hunts.by_name) do
        if hunts.ready(h) then
            local list = N.wanted(cfg, h)
            is[name] = #list > 0 or nil
            if #list > 0 and ready and not ready[name] then
                card('READY TO HUNT', S.C.gold, { { hunt = name, text = name .. '  -  ' .. table.concat(list, ', ') } })
            end
        end
    end
    ready = is
end

return N
