--[[
Wayfarer - core/ready.lua
Before a battlefield: its level limit, how many may go in, the time, what you trade or must carry, and who in your party is too low.
The rules are in cdata/fights.lua (from the server's own files). A card says it when you enter the area with that quest in progress.
]]
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local S = require('core.style')
local R = {}
local SEP = package.config:sub(1, 1)
local data

local function fights()
    if data == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'fights.lua')
        data = ok and type(d) == 'table' and d or {}
    end
    return data
end
R.all = fights

-- the fights of a quest that are for you: same rules in the same area only once, other jobs' left out
function R.of(e, job)
    local out, seen = {}, {}
    for _, f in ipairs(fights()[e.key] or {}) do
        local sig = table.concat({ f.zone, f.cap or 0, f.most or 0, f.minutes or 0, f.items and f.items[1][1] or 0, f.keys and f.keys[1][1] or 0 }, '|')
        if (f.job == nil or f.job == job) and not seen[sig] then seen[sig] = true; out[#out + 1] = f end
    end
    return out
end

function R.rules(f)
    local t = {}
    if f.cap then t[#t + 1] = 'level limit ' .. f.cap end
    t[#t + 1] = f.most == 1 and 'you go in alone' or 'up to ' .. (f.most or 6) .. ' people'
    if f.minutes then t[#t + 1] = f.minutes .. ' minutes' end
    if f.nosub then t[#t + 1] = 'no support job' end
    local s = table.concat(t, ', ')
    return s:sub(1, 1):upper() .. s:sub(2)
end

local function item_name(id)
    local ok, n = pcall(function() return AshitaCore:GetResourceManager():GetItemById(id).Name[1] end)
    return ok and type(n) == 'string' and n ~= '' and n or require('core.sources').name(id) or '?'
end
R.item_name = item_name
local function key_name(id)
    local ok, n = pcall(function() return AshitaCore:GetResourceManager():GetString('keyitems.names', id) end)
    return ok and type(n) == 'string' and n ~= '' and n or '?'
end
R.key_name = key_name
local function has_key(id)
    local ok, h = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():HasKeyItem(id) end)
    return ok and h == true
end
R.has_key = has_key

-- what it takes to get in: { { name, have, stored, key, id }, ... }
function R.needs(f)
    local out = {}
    for _, g in ipairs(f.items or {}) do                       -- (any one of a group will do)
        local r = { id = g[1], have = false, stored = 0 }
        local names = {}
        for i, id in ipairs(g) do
            local a, b = bag.have_id(id)
            names[i] = item_name(id)
            r.have, r.stored = r.have or a > 0, r.stored + b
        end
        r.name = table.concat(names, ' or ')
        out[#out + 1] = r
    end
    for _, g in ipairs(f.keys or {}) do
        local r, names = { key = true, have = false, stored = 0 }, {}
        for i, id in ipairs(g) do names[i] = key_name(id); r.have = r.have or has_key(id) end
        r.name = table.concat(names, ' or ')
        out[#out + 1] = r
    end
    return out
end

-- who is in your party, in this area
function R.party()
    local out = {}
    pcall(function()
        local p = AshitaCore:GetMemoryManager():GetParty()
        local here = p:GetMemberZone(0)
        for i = 0, 5 do
            if p:GetMemberIsActive(i) == 1 and p:GetMemberZone(i) == here then
                out[#out + 1] = { name = p:GetMemberName(i), level = tonumber(p:GetMemberMainJobLevel(i)) or 0, me = i == 0 }
            end
        end
    end)
    return out
end

-- what is wrong with the party for this fight: words, or nil
function R.party_line(f, level)
    local party = R.party()
    local goal, low = f.cap or math.max(1, (level or 1) - 3), {}   -- (no limit: clearly below you)
    for _, m in ipairs(party) do
        local l = m.me and (level or m.level) or m.level
        if l > 0 and l < goal and not (f.most == 1 and not m.me) then low[#low + 1] = (m.me and 'you' or m.name) .. ' (' .. l .. ')' end
    end
    local t = {}
    if #low > 0 then t[1] = (f.cap and 'Below the level limit: ' or 'Well below your level: ') .. table.concat(low, ', ') end
    if #party > (f.most or 6) then t[#t + 1] = f.most == 1 and 'Your party stays outside' or 'Only ' .. f.most .. ' of you ' .. #party .. ' can go in' end
    return #t > 0 and table.concat(t, '. ') or nil
end

local zone, at
function R.reset() zone, at = nil, nil end
function R.update(win, card)
    local cfg, ctx = win.cfg, win.ctx
    if ctx.zone_id == nil or not state.loaded then return end
    if ctx.zone_id ~= zone then zone, at = ctx.zone_id, os.clock() return end
    if at == nil or os.clock() - at < 6 or not bag.loaded then return end      -- (the bags and the party arrive a moment after you)
    at = nil
    if cfg.alert_ready == false then return end
    for key in pairs(fights()) do
        local e = db.by_key[key]
        if e and not cfg.hidden[key] and db.status(e, ctx.level) == db.ACTIVE then
            for _, f in ipairs(R.of(e, ctx.job)) do
                if f.zone == zone then
                    local items, lacks = { { key = key, text = e.name }, { key = key, text = R.rules(f) } }, {}
                    local needs = R.needs(f)
                    for _, n in ipairs(needs) do if not n.have then lacks[#lacks + 1] = n.name .. (n.stored > 0 and ' (in storage)' or '') end end
                    if #lacks > 0 then items[#items + 1] = { key = key, text = (f.first and 'Whoever opens it needs: ' or 'Not with you: ') .. table.concat(lacks, ', ') }
                    elseif #needs > 0 then items[#items + 1] = { key = key, text = 'You have what it takes to get in' } end
                    local p = R.party_line(f, ctx.level)
                    if p then items[#items + 1] = { key = key, text = p } end
                    card('BEFORE THE FIGHT', (#lacks > 0 or p) and S.C.active or S.C.done, items)
                    return
                end
            end
        end
    end
end

return R
