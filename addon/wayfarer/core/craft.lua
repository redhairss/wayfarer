--[[
Wayfarer - core/craft.lua
What to craft, fish and gather at your skill (cdata/recipes.lua, from the server's own files; read the first time somebody looks).
]]
local bag = require('core.bag')
local sources = require('core.sources')
local S = require('core.style')
local C = {}
local SEP = package.config:sub(1, 1)
-- skill = the game's number of it
C.CRAFTS = { { name = 'Woodworking', skill = 1 }, { name = 'Smithing', skill = 2 }, { name = 'Goldsmithing', skill = 3 }, { name = 'Clothcraft', skill = 4 },
    { name = 'Leathercraft', skill = 5 }, { name = 'Bonecraft', skill = 6 }, { name = 'Alchemy', skill = 7 }, { name = 'Cooking', skill = 8 },
    { name = 'Fishing', skill = 0, fish = true }, { name = 'Harvesting', gather = true }, { name = 'Excavation', gather = true }, { name = 'Logging', gather = true }, { name = 'Mining', gather = true } }
local D, names = nil, {}

local function split(text, by)
    local t = {}
    for part in (text .. by):gmatch('([^' .. by .. ']*)' .. by) do t[#t + 1] = part end
    return t
end

local function pairs_of(text)                                  -- "688:1,1657:2" -> { { 688, 1 }, { 1657, 2 } }
    local t = {}
    for a, b in text:gmatch('(%d+):([%d%.]+)') do t[#t + 1] = { tonumber(a), tonumber(b) } end
    return t
end

local function read()
    if D then return D end
    local ok, raw = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'recipes.lua')
    raw = ok and type(raw) == 'table' and raw or { craft = {}, fish = {}, gather = {} }
    D = { craft = {}, fish = {}, gather = {}, by = {}, used = {} }
    for c = 1, 8 do
        D.craft[c] = {}
        for i, l in ipairs(raw.craft[c] or {}) do
            local p = split(l, '|')
            local r = { kind = 'recipe', craft = c, n = i, level = tonumber(p[1]), others = pairs_of(p[2]), crystal = tonumber(p[3]), items = pairs_of(p[4]), id = tonumber(p[5]), makes = tonumber(p[6]) or 1,
                hq = tonumber(p[7]), key = tonumber(p[8]) }
            D.craft[c][i] = r
            for _, id in ipairs({ r.id, r.hq }) do
                local was = D.by[id]
                if was == nil or r.level < was.level then D.by[id] = r end
            end
        end
    end
    for i, l in ipairs(raw.fish or {}) do
        local p = split(l, '|')
        local f = { kind = 'fish', craft = 9, n = i, level = tonumber(p[1]), id = tonumber(p[2]), baits = {}, zones = {}, legend = p[5]:find('l') ~= nil, big = p[5]:find('b') ~= nil }
        for b in p[3]:gmatch('%d+') do f.baits[#f.baits + 1] = tonumber(b) end
        for z in p[4]:gmatch('%d+') do f.zones[#f.zones + 1] = tonumber(z) end
        D.fish[i] = f
    end
    for g, l in ipairs(raw.gather or {}) do
        D.gather[g] = {}
        for i, z in ipairs(l.zones) do
            local zone, rest = z:match('^(%d+)|(.*)$')
            D.gather[g][i] = { kind = 'gather', craft = 9 + g, n = i, zone = tonumber(zone), items = pairs_of(rest), tool = l.tool }
        end
    end
    return D
end
C.data = read

-- an item's name as the game writes it
function C.name(id)
    if names[id] == nil then
        local ok, n = pcall(function() return AshitaCore:GetResourceManager():GetItemById(id).Name[1] end)
        names[id] = ok and type(n) == 'string' and n ~= '' and n or sources.name(id) or 'Item ' .. id
    end
    return names[id]
end

-- your skill in it: the number, and true at its limit. nil: not something with a skill
function C.skill(c)
    local k = C.CRAFTS[c].skill
    if k == nil then return nil end
    local ok, v, full = pcall(function()
        local s = AshitaCore:GetMemoryManager():GetPlayer():GetCraftSkill(k)
        return s:GetSkill(), s:IsCapped()
    end)
    if ok then return tonumber(v) or 0, full == true end
    return 0, false
end

-- the recipes (or fish) from one level to another
function C.list(c, lo, hi)
    local out = {}
    for _, r in ipairs(C.CRAFTS[c].fish and read().fish or read().craft[c] or {}) do if r.level >= lo and r.level <= hi then out[#out + 1] = r end end
    return out
end
function C.zones(c) return read().gather[c - 9] or {} end

-- can it be made from what you carry: true, and how many of its things you have
function C.ready(r)
    local have, all = 0, #r.items + 1
    if bag.have_id(r.crystal) > 0 then have = have + 1 end
    for _, i in ipairs(r.items) do if bag.have_id(i[1]) >= i[2] then have = have + 1 end end
    return have == all, have, all
end

-- what it costs in shops that always have it, or nil when a part isn't sold anywhere
function C.cost(r)
    local sum = 0
    for _, i in ipairs(r.items) do
        local p = sources.price(i[1])
        if p == nil then return nil end
        sum = sum + p * i[2]
    end
    return sum
end

-- recipes, fish and places with these words: what it makes first, then what it is made of
function C.find(text, most, zone_name)
    text = bag.plain(text)
    if text == '' then return {} end
    local function has(id) return id and bag.plain(C.name(id)):find(text, 1, true) ~= nil end
    local out = {}
    for c = 1, 8 do
        for _, r in ipairs(read().craft[c]) do
            local rank = (bag.plain(C.name(r.id)) == text) and 0 or (has(r.id) or has(r.hq)) and 1 or nil
            if rank == nil then for _, i in ipairs(r.items) do if has(i[1]) then rank = 3 break end end end
            if rank then out[#out + 1] = { r, rank } end
        end
    end
    for _, f in ipairs(read().fish) do if has(f.id) then out[#out + 1] = { f, 1 } end end
    for _, l in ipairs(read().gather) do
        for _, z in ipairs(l) do
            local hit = bag.plain(zone_name and zone_name(z.zone) or ''):find(text, 1, true) ~= nil
            for _, i in ipairs(z.items) do hit = hit or has(i[1]) end
            if hit then out[#out + 1] = { z, 2 } end
        end
    end
    table.sort(out, function(a, b)
        if a[2] ~= b[2] then return a[2] < b[2] end
        if (a[1].level or 0) ~= (b[1].level or 0) then return (a[1].level or 0) < (b[1].level or 0) end
        if a[1].craft ~= b[1].craft then return a[1].craft < b[1].craft end
        return a[1].n < b[1].n
    end)
    local list = {}
    for i = 1, math.min(#out, most or 60) do list[i] = out[i][1] end
    return list, #out
end

function C.recipe_of(id) return read().by[id] end

return C
