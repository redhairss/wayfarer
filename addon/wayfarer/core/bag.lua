--[[
Wayfarer - core/bag.lua
What you have: the items in your bags and storage and your key items, by name. The names a quest can mention are looked up
in the game's own item list (a slice each frame, only the ones made of words our quests use), so "Obtain Bee Pollen x3" can
show 2/3 and tick itself.
]]
local B = {}

local CARRIED = { 0, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16 }  -- bag, satchel, sack, case, wardrobes
local STORED = { 1, 2, 4, 9 }                                  -- safe, storage, locker, safe 2 (as last seen)
local ITEM_MAX, KEY_MAX, SLICE = 32000, 4500, 1000

B.names = {}             -- plain name -> { name, ids = { ... } } or { name, key = id }
B.by_word = {}           -- first word -> { plain names, longest first }
B.version = 0            -- bumped when what you have changes
B.ready = false          -- the names are read
local words, next_item, next_key = nil, 1, 0
local carried, stored, held, last = {}, {}, {}, -100

-- lower case, without marks: "Dragon's Tear" -> "dragons tear"
function B.plain(s)
    s = tostring(s or ''):lower():gsub('\226\128\153', ''):gsub("[%'`%.]", ''):gsub('[^%w%+]+', ' ')
    return (s:gsub('^ ', ''):gsub(' $', ''))
end

-- the words our quests use (core/needs.lua gives them): only names made of these are kept
function B.want(set)
    words, next_item, next_key = set, 1, 0
    B.names, B.by_word, B.ready = {}, {}, false
end

local function known_words(p)
    for w in p:gmatch('%S+') do
        if not words[w] then return false end
    end
    return p ~= ''
end

-- "pinch of Valkurm sunsand": the quests leave out what it comes in
local MEASURE = {}
for w in ('bag bar block bolt bottle bowl box bunch chunk clump cluster coil cup dish ear flask handful head jar jug loaf lump pair piece '
    .. 'pinch plate pot scoop serving set sheet slab slice spool sprig square stalk stick strip suit tin tube vial'):gmatch('%S+') do MEASURE[w] = true end

local function keep(name, id, is_key)
    if type(name) ~= 'string' or name == '' or name == '.' then return end
    local p = B.plain(name)
    if #p < 3 or not known_words(p) then return end
    local n = B.names[p]
    if n == nil then
        n = { name = name, plain = p }
        B.names[p] = n
        local first = p:match('^%S+')
        B.by_word[first] = B.by_word[first] or {}
        table.insert(B.by_word[first], p)
    end
    if is_key then
        n.keys = n.keys or {}
        table.insert(n.keys, id)
    else
        n.ids = n.ids or {}
        if n.ids[#n.ids] ~= id then table.insert(n.ids, id) end
    end
end

local function read_names()
    local ok, rm = pcall(function() return AshitaCore:GetResourceManager() end)
    if not ok or rm == nil then return end
    if next_item <= ITEM_MAX then
        for id = next_item, math.min(next_item + SLICE - 1, ITEM_MAX) do
            local got, name, long = pcall(function()
                local it = rm:GetItemById(id)
                if it == nil then return nil end
                return it.Name[1], it.LogNameSingular[1]
            end)
            if got and name then                               -- ("Blk. Tiger Fang" and "black tiger fang")
                keep(name, id, false)
                if type(long) == 'string' and long ~= '' then
                    long = long:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
                    local first, rest = long:match('^(%a+) Of (.+)$')
                    keep(long, id, false)
                    if first and MEASURE[first:lower()] then keep(rest, id, false) end
                end
            end
        end
        next_item = next_item + SLICE
        return
    end
    for id = next_key, math.min(next_key + SLICE - 1, KEY_MAX) do
        local got, name = pcall(function() return rm:GetString('keyitems.names', id) end)
        if got then keep(name, id, true) end
    end
    next_key = next_key + SLICE
    if next_key > KEY_MAX then
        for _, l in pairs(B.by_word) do table.sort(l, function(a, b) return #a > #b end) end
        B.ready = true
        B.version = B.version + 1
    end
end

local function has_key_id(id)
    local ok, h = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():HasKeyItem(id) end)
    return ok and h == true
end

local function same(a, b)
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function count(inv, list)
    local out, seen = {}, 0
    for _, c in ipairs(list) do
        local ok, max = pcall(function() return inv:GetContainerCountMax(c) end)
        for slot = 1, (ok and tonumber(max)) or 0 do
            local got, id, n = pcall(function()
                local it = inv:GetContainerItem(c, slot)
                if it == nil then return 0, 0 end
                return it.Id, it.Count
            end)
            if got and id and id > 0 and id ~= 65535 and n > 0 then
                out[id] = (out[id] or 0) + n
                seen = seen + 1
            end
        end
    end
    return out, seen
end

B.MEASURE = MEASURE

-- each frame: a slice of the names, then a look in the bags every two seconds
function B.update(force)
    if words ~= nil and not B.ready then
        read_names()
        return
    end
    local now = os.clock()
    if not force and now - last < 2 then return end
    last = now
    local ok, inv = pcall(function() return AshitaCore:GetMemoryManager():GetInventory() end)
    if not ok or inv == nil then return end
    local c, seen = count(inv, CARRIED)
    if seen == 0 then return end                               -- (between zones the bags read empty: keep what was known)
    local s = count(inv, STORED)
    local changed = not same(c, carried) or not same(s, stored)
    carried, stored = c, s
    for id, was in pairs(held) do
        local is = has_key_id(id)
        if is ~= was then held[id] = is; changed = true end
    end
    B.loaded = true
    if changed then B.version = B.version + 1 end
end

-- another character: nothing of the last one's bags
function B.reset()
    carried, stored, held, last, B.loaded = {}, {}, {}, -100, false
    B.version = B.version + 1
end

-- how many you carry, and how many are in storage. A key item: 1 or 0
function B.have(plain)
    local n = B.names[plain]
    if n == nil then return 0, 0 end
    local a, b = 0, 0
    for _, id in ipairs(n.ids or {}) do
        a, b = a + (carried[id] or 0), b + (stored[id] or 0)
    end
    if a == 0 then
        for _, id in ipairs(n.keys or {}) do
            if held[id] == nil then held[id] = has_key_id(id) end
            if held[id] then a = 1 end
        end
    end
    return a, b
end

-- how many of this item number you carry, and how many are in storage
function B.have_id(id) return carried[id] or 0, stored[id] or 0 end

-- a key item by its name: true, false, or nil when the names aren't read yet
function B.has_key(name)
    if not B.ready then return nil end
    local n = B.names[B.plain(name)]
    if n == nil or n.keys == nil then return nil end
    for _, id in ipairs(n.keys) do
        if has_key_id(id) then return true end
    end
    return false
end

return B
