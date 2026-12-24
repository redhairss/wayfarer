--[[
Chronicle - core/state.lua
Your quest and mission progress, read from the game's own log packet (0x056: the server sends it at every log in
and zone change, and when a quest or mission moves). Kept per character between sessions (cache.lua in the
addon's settings) so the log is right even before the first packet after a reload.

Quest logs: each 0x056 of a quest kind carries 32 bytes = 256 bits, one bit per quest id of an area, for the
quests in progress (current) or done (completed). Mission kinds carry the current mission numbers and bitfields of
the missions done.
]]

local S = {}

S.quest = { current = {}, completed = {} }       -- [area][id] = true
S.mission = { current = {}, completed = {} }     -- current[area] = number; completed[area][id] = true
S.nation = nil                                   -- 0 San d'Oria, 1 Bastok, 2 Windurst
S.loaded = false                                 -- a packet (or the cache) has been read
S.version = 0                                    -- bumped at every change (the UI rebuilds its lists then)

local QUEST_LOGS = {
    [0x0050] = { 'current', 'sandoria' },  [0x0090] = { 'completed', 'sandoria' },
    [0x0058] = { 'current', 'bastok' },    [0x0098] = { 'completed', 'bastok' },
    [0x0060] = { 'current', 'windurst' },  [0x00A0] = { 'completed', 'windurst' },
    [0x0068] = { 'current', 'jeuno' },     [0x00A8] = { 'completed', 'jeuno' },
    [0x0070] = { 'current', 'other' },     [0x00B0] = { 'completed', 'other' },
    [0x0078] = { 'current', 'outlands' },  [0x00B8] = { 'completed', 'outlands' },
    [0x0088] = { 'current', 'wotg' },      [0x00C8] = { 'completed', 'wotg' },
    [0x00E0] = { 'current', 'abyssea' },   [0x00E8] = { 'completed', 'abyssea' },
    [0x00F0] = { 'current', 'adoulin' },   [0x00F8] = { 'completed', 'adoulin' },
    [0x0100] = { 'current', 'coalition' }, [0x0108] = { 'completed', 'coalition' },
}

local function u32(data, offset)
    local a, b, c, d = data:byte(offset + 1, offset + 4)
    if d == nil then
        return nil
    end
    return a + b * 0x100 + c * 0x10000 + d * 0x1000000
end

local function i32(data, offset)
    local v = u32(data, offset)
    if v and v >= 0x80000000 then
        v = v - 0x100000000
    end
    return v
end

local function bits(data, offset, count)
    local set = {}
    for i = 0, count - 1 do
        local byte = data:byte(offset + i + 1) or 0
        for b = 0, 7 do
            if bit.band(byte, bit.lshift(1, b)) ~= 0 then
                set[i * 8 + b] = true
            end
        end
    end
    return set
end

local function changed()
    S.loaded = true
    S.version = S.version + 1
end

function S.on_packet(data)
    if data == nil or #data < 0x28 then
        return
    end

    local kind = u32(data, 0x24)
    if kind == nil then
        return
    end

    local log = QUEST_LOGS[kind]
    if log then
        S.quest[log[1]][log[2]] = bits(data, 0x04, 32)
        return changed()
    end

    if kind == 0x0080 then                                       -- Aht Urhgan quests in progress + current missions
        S.quest.current.toau = bits(data, 0x04, 16)
        S.mission.current.assault = i32(data, 0x14)
        S.mission.current.toau = i32(data, 0x18)
        S.mission.current.wotg = i32(data, 0x1C)
        S.mission.current.campaign = i32(data, 0x20)
    elseif kind == 0x00C0 then                                   -- Aht Urhgan quests done + Assaults done
        S.quest.completed.toau = bits(data, 0x04, 16)
        S.mission.completed.assault = bits(data, 0x14, 16)
    elseif kind == 0x00D0 then                                   -- nation and Zilart missions done
        S.mission.completed.sandoria = bits(data, 0x04, 8)
        S.mission.completed.bastok = bits(data, 0x0C, 8)
        S.mission.completed.windurst = bits(data, 0x14, 8)
        S.mission.completed.zilart = bits(data, 0x1C, 8)
    elseif kind == 0x00D8 then                                   -- Aht Urhgan and Goddess missions done
        S.mission.completed.toau = bits(data, 0x04, 8)
        S.mission.completed.wotg = bits(data, 0x0C, 8)
    elseif kind == 0xFFFF then                                   -- nation, current nation / Zilart / Promathia mission
        S.nation = i32(data, 0x04)
        local cur = i32(data, 0x08)
        for n, area in pairs({ [0] = 'sandoria', [1] = 'bastok', [2] = 'windurst' }) do
            S.mission.current[area] = (n == S.nation) and cur or nil
        end
        S.mission.current.zilart = i32(data, 0x0C)
        S.mission.current.cop = i32(data, 0x10)
    else
        return
    end
    changed()
end

-----------------------------------
-- cache (per character, kept in the addon's settings: plain strings, so the settings file stays simple)
-----------------------------------
local function setstr(set)
    local out = {}
    for k in pairs(set or {}) do
        out[#out + 1] = k
    end
    table.sort(out)
    return table.concat(out, ',')
end

local function strset(s)
    local set = {}
    for n in tostring(s or ''):gmatch('%d+') do
        set[tonumber(n)] = true
    end
    return set
end

function S.to_table()
    local t = { nation = S.nation or -1 }
    for _, kind in ipairs({ 'quest', 'mission' }) do
        for _, part in ipairs({ 'current', 'completed' }) do
            for area, v in pairs(S[kind][part]) do
                local key = kind .. '.' .. part .. '.' .. area
                t[key] = (type(v) == 'table') and ('s' .. setstr(v)) or ('n' .. tostring(v))
            end
        end
    end
    return t
end

function S.from_table(t)
    if type(t) ~= 'table' then
        return
    end
    local any = false
    for key, v in pairs(t) do
        local kind, part, area = tostring(key):match('^(%a+)%.(%a+)%.(%w+)$')
        if kind and S[kind] and S[kind][part] and type(v) == 'string' then
            if v:sub(1, 1) == 's' then
                S[kind][part][area] = strset(v:sub(2))
            else
                S[kind][part][area] = tonumber(v:sub(2))
            end
            any = true
        end
    end
    if tonumber(t.nation) and tonumber(t.nation) >= 0 then
        S.nation = tonumber(t.nation)
    end
    if any then
        changed()
    end
end

function S.reset()
    S.quest = { current = {}, completed = {} }
    S.mission = { current = {}, completed = {} }
    S.nation = nil
    S.loaded = false
    S.version = S.version + 1
end

return S
