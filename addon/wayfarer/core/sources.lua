--[[
Wayfarer - core/sources.lua
"Where do I get this?": who sells an item, what drops it, where it is gathered or fished and who crafts it (cdata/sources.lua,
made from the server's own files). Read from disk the first time somebody asks.
]]
local bag = require('core.bag')

local R = { cfg = nil }
local D, words, SEP = nil, nil, package.config:sub(1, 1)
local CITY = 'n'                                               -- (a shop that only sells it while its nation does well)

local function data()
    if D == nil then
        local ok, d = pcall(dofile, require('core.style').addon_path .. 'cdata' .. SEP .. 'sources.lua')
        D = ok and type(d) == 'table' and d or { items = {}, people = {}, monsters = {}, later = {} }
    end
    return D
end

local function place(text) return tostring(text or ''):match('^(%-?%d+),(%-?%d+),(%-?%d+)$') end

local function split(text)                                     -- "a|b||c" -> a, b, '', c
    local t = {}
    for part in (text .. '|'):gmatch('([^|]*)|') do t[#t + 1] = part end
    return t
end

local function person(n)
    local t = split(data().people[n] or '')
    local x, y, z = place(t[3])
    return { name = t[1], zone_id = tonumber(t[2]), x = tonumber(x), y = tonumber(y), z = tonumber(z), kind = 'person' }
end

local function monster(n)
    local t = split(data().monsters[n] or '')
    local x, y, z = place(t[6])
    return { name = t[1], zone_id = tonumber(t[2]), lo = tonumber(t[3]) or 0, hi = tonumber(t[4]) or 0, nm = (t[5] or ''):find('n') ~= nil,
             fished = (t[5] or ''):find('f') ~= nil, x = tonumber(x), y = tonumber(y), z = tonumber(z), kind = 'monster' }
end

local function shown(zone_id) return zone_id and (not data().later[zone_id] or (R.cfg and R.cfg.all_eras)) end

R.shown = shown

-- every person and monster there is, for /way go
function R.everyone(each)
    for n = 1, #data().people do local p = person(n); if shown(p.zone_id) then each(p) end end
    for n = 1, #data().monsters do local m = monster(n); if shown(m.zone_id) and m.x then each(m) end end
end

-- "how sure": 100 -> always, 15 -> 15%
local function chance(c) return c >= 99.95 and 'always' or c < 1 and string.format('%.1f%%', c) or string.format('%d%%', math.floor(c + 0.5)) end

-- the ways to get an item, best first: { { text, sub, to = a person or monster to be led to }, ... }. here: the zone you are in
function R.of(id, here, zone_name_of)
    local line = data().items[id]
    if line == nil then return {} end
    local sold, dropped, out = {}, {}, {}
    local gathered, fished, crafted = {}, {}, nil
    local function zone(z) return zone_name_of(z) or '?' end
    for w in line:match('|(.*)$'):gmatch('%S+') do
        local k, a, b, c = w:sub(1, 1), w:match('^.([^,]+),?([^,]*),?([^,]*)$')
        if k == 's' then
            local p = person(tonumber(a))
            local price, how = b:match('^(%d+)(%a?)$')
            if shown(p.zone_id) then sold[#sold + 1] = { p = p, price = tonumber(price) or 0, how = how } end
        elseif k == 'm' then
            local m = monster(tonumber(a))
            if shown(m.zone_id) then dropped[#dropped + 1] = { p = m, chance = tonumber(b) or 0 } end
        elseif k == 'g' then
            if shown(tonumber(b)) then gathered[#gathered + 1] = { what = a, zone_id = tonumber(b), chance = tonumber(c) or 0 } end
        elseif k == 'f' then
            if shown(tonumber(a)) then fished[#fished + 1] = tonumber(a) end
        elseif k == 'c' then
            crafted = { a, tonumber(b) or 0 }
        end
    end
    local function near(l)                                     -- (what is in this zone comes first; the order stays otherwise)
        local a, b = {}, {}
        for _, s in ipairs(l) do table.insert((s.p and s.p.zone_id or s.zone_id) == here and a or b, s) end
        for _, s in ipairs(b) do a[#a + 1] = s end
        return a
    end
    for i, s in ipairs(near(sold)) do
        if i > 4 then break end
        local note = s.how == CITY and ', not always' or s.how == 'r' and ', while your nation holds the region' or s.how == 'g' and ', guild shop' or ''
        out[#out + 1] = { text = 'Buy from ' .. s.p.name, sub = zone(s.p.zone_id) .. (s.price > 0 and ', ' .. s.price .. ' gil' or '') .. note, to = s.p }
    end
    for i, s in ipairs(near(dropped)) do
        if i > 5 then break end
        local m = s.p
        out[#out + 1] = { text = m.name .. (m.nm and ' (notorious)' or ''), to = m.x and m or nil,
            sub = zone(m.zone_id) .. (m.hi > 0 and (', Lv.' .. m.lo .. (m.hi > m.lo and '-' .. m.hi or '')) or '') .. ', ' .. chance(s.chance) .. (m.fished and ', fished up' or '') }
    end
    for i, s in ipairs(near(gathered)) do
        if i > 2 then break end
        out[#out + 1] = { text = s.what, sub = zone(s.zone_id) .. ', ' .. chance(s.chance) .. ' of finds', to = { kind = 'zone', zone_id = s.zone_id, name = zone(s.zone_id) } }
    end
    if #fished > 0 then
        local z = {}
        for i = 1, math.min(3, #fished) do z[i] = zone(fished[i]) end
        out[#out + 1] = { text = 'Fishing', sub = table.concat(z, ', ') .. (#fished > 3 and ' and more' or '') }
    end
    if crafted then out[#out + 1] = { text = 'Crafted', sub = crafted[1] .. ' ' .. crafted[2], craft = id } end
    return out
end

-- the lowest price in a shop that always has it
function R.price(id)
    local best
    for a, b in (data().items[id] or ''):gmatch('[| ]s(%d+),(%d+)%f[%s%z]') do
        b = tonumber(b)
        if b > 0 and shown(person(tonumber(a)).zone_id) and (best == nil or b < best) then best = b end
    end
    return best
end

-- "pot_of_honey" -> "Honey", or the game's own name when it is known
local function name_of(raw)
    local n = raw:gsub('_', ' ')
    local first, rest = n:match('^(%a+) of (.+)$')
    if first and bag.MEASURE[first] then n = rest end
    return (n:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end
function R.name(id) local l = data().items[id]; return l and name_of(l:match('^[^|]*')) or nil end
function R.knows(id) return data().items[id] ~= nil end

-- the items with these words in their name, the closest first: { { id, name }, ... }
function R.find(text, most)
    text = bag.plain(text)
    if text == '' then return {} end
    if words == nil then
        words = {}
        for id, l in pairs(data().items) do
            local raw = l:match('^[^|]*')
            words[#words + 1] = { id = id, name = name_of(raw), plain = bag.plain((raw:gsub('_', ' '))) }
        end
        table.sort(words, function(a, b) return a.id < b.id end)
    end
    local out = {}
    for _, w in ipairs(words) do
        local all = true
        for part in text:gmatch('%S+') do all = all and w.plain:find(part, 1, true) ~= nil end
        if all then
            local short = bag.plain(w.name)
            out[#out + 1] = { id = w.id, name = w.name, rank = (short == text or w.plain == text) and 0 or short:sub(1, #text) == text and 1 or 2 }
        end
    end
    table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end if #a.name ~= #b.name then return #a.name < #b.name end return a.id < b.id end)
    while #out > (most or 8) do table.remove(out) end
    return out
end

return R
