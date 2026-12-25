--[[
Wayfarer - core/fame.lua
Your fame. The game never sends it, but a town's fame checker does when you talk to them: the event they start says the level.
Between two visits the quests you finish add to it, so Wayfarer keeps a lowest and a highest level it can be.
]]
local db = require('core.db')
local F = {}
F.cfg = nil

F.AREAS = {
    { key = 'sandoria', name = "San d'Oria", who = 'Namonutice', where = "Southern San d'Oria" },
    { key = 'bastok', name = 'Bastok', who = 'Flaco', where = 'Port Bastok' },
    { key = 'windurst', name = 'Windurst', who = 'Zabirego-Hajigo', where = 'Windurst Waters' },
    { key = 'jeuno', name = 'Jeuno', who = 'Mendi', where = 'Lower Jeuno' },
    { key = 'selbina_rabao', name = 'Selbina and Rabao', who = 'Waylea', where = 'Rabao' },
    { key = 'norg', name = 'Norg', who = 'Vaultimand', where = 'Norg' },
}
F.by_key = {}
for _, a in ipairs(F.AREAS) do F.by_key[a.key] = a end

-- points for each level: the server's own, before and after the game made fame easier (its era setting picks one)
local SCALES = { { 0, 200, 500, 900, 1300, 1700, 1950, 2200, 2450 }, { 0, 50, 125, 225, 325, 425, 488, 550, 613 } }
local function level_at(scale, points)
    local l = 1
    for i, p in ipairs(scale) do if points >= p then l = i end end
    return l
end

-- { [zone] = function(event, number) -> area, level }: the events in the server's fame checker scripts
local CHECK = {
    [230] = function(ev, n) if ev == 31 and n and n >= 0 then return 'sandoria', level_at(SCALES[2], n) end end,
    [236] = function(ev) if ev >= 211 and ev <= 219 then return 'bastok', ev - 210 end end,
    [238] = function(ev) if ev >= 688 and ev <= 695 then return 'windurst', ev - 687 elseif ev == 784 then return 'windurst', 9 end end,
    [250] = function(ev) if ev >= 252 and ev <= 260 then return 'windurst', ev - 251 end end,
    [245] = function(ev, n) if ev == 82 and n and n >= 0 then return 'jeuno', level_at(SCALES[2], n) end end,
    [252] = function(ev) if ev >= 100 and ev <= 108 then return 'norg', ev - 99 end end,
    [247] = function(ev) if ev >= 57 and ev <= 65 then return 'selbina_rabao', ev - 56 end end,
}
local WHO = { namonutice = true, flaco = true, zabiregohajigo = true, neyhiparujah = true, mendi = true, vaultimand = true, waylea = true }

-- kept as "level|gained for sure|gained at most|when"
local function get(key)
    local t = F.cfg and F.cfg.fame and F.cfg.fame[key]
    if type(t) ~= 'string' then return nil end
    local l, a, b, w = t:match('^(%d+)|(%d+)|(%d+)|(%d+)$')
    if l == nil then return nil end
    return tonumber(l), tonumber(a), tonumber(b), tonumber(w)
end
local function put(key, l, a, b, w)
    F.cfg.fame = F.cfg.fame or {}
    F.cfg.fame[key] = string.format('%d|%d|%d|%d', l, a, b, w)
    F.version = (F.version or 0) + 1
end

-- an event with an NPC. Returns area, level when it was a fame checker
function F.packet(id, data, zone, npc)
    if F.cfg == nil or npc == nil or not WHO[db.norm(npc)] then return nil end
    local function u16(o) return data:byte(o + 1) + data:byte(o + 2) * 256 end
    local ev, n
    if id == 0x034 and #data >= 0x30 then
        ev = u16(0x2C)
        n = u16(8) + u16(10) * 65536
    elseif id == 0x032 and #data >= 0x10 then
        ev = u16(0x0C)
    else
        return nil
    end
    local f = CHECK[zone]
    if f == nil then return nil end
    local key, level = f(ev, n)
    if key == nil then return nil end
    put(key, math.max(1, math.min(9, level)), 0, 0, os.time())
    return F.by_key[key], level
end

-- a quest was finished: its fame counts from now on
function F.earned(e)
    if e.gain == nil or F.cfg == nil then return end
    for _, a in ipairs(F.AREAS) do
        local l, sure, most, w = get(a.key)
        if l then
            if a.key == e.gain[1] then
                put(a.key, l, sure + e.gain[2], most + e.gain[2], w)
            elseif (a.key == 'jeuno' or a.key == 'selbina_rabao') and e.gain[1] ~= 'norg' then      -- (made partly of the nations' fame)
                put(a.key, l, sure, most + e.gain[2], w)
            end
        end
    end
end

-- the lowest and highest your level can be, or nil when it was never read
function F.level(key)
    local l, sure, most = get(key)
    if l == nil then return nil end
    local lo, hi = 9, 1
    for _, s in ipairs(SCALES) do
        lo = math.min(lo, level_at(s, s[l] + sure))
        hi = math.max(hi, level_at(s, (s[l + 1] and s[l + 1] - 1 or 99999) + most))
    end
    return math.max(lo, l), math.max(hi, l)
end

function F.when(key) return (select(4, get(key))) end

-- a quest's fame: 'ok', 'no', 'maybe' (risen since, perhaps enough) or 'unknown' (never read); nil when it asks for none
function F.check(e)
    if e.fame == nil then return nil end
    local lo, hi = F.level(e.fame[1])
    if lo == nil then return 'unknown' end
    if lo >= e.fame[2] then return 'ok' end
    return hi < e.fame[2] and 'no' or 'maybe'
end

-- "Windurst fame 4 (yours: 3)"
function F.text(e)
    if e.fame == nil then return nil end
    local a = F.by_key[e.fame[1]]
    local s = F.check(e)
    local lo = F.level(e.fame[1])
    local head = string.format('%s fame %d', a.name, e.fame[2])
    if s == 'unknown' then return string.format('%s  (to know yours, talk to %s in %s)', head, a.who, a.where) end
    if s == 'maybe' then return string.format('%s  (yours was %d, now maybe more: ask %s in %s)', head, lo, a.who, a.where) end
    return string.format('%s  (yours: %d)', head, lo)
end

return F
