--[[
Wayfarer - core/miles.lua
Milestones: round numbers worth a card, worked out from the server's lifetime numbers (core/stats.lua). What a character
had already passed when this first looked is only noted, without a card. Kept for each character in the settings:
  cfg.miles[word] = the highest one passed;  cfg.miles_log = the ones that got a card, "text|time", newest last.
]]
local stats = require('core.stats')

local M = {}

local function comma(n)
    local s, k = tostring(math.floor(n)), nil
    repeat s, k = s:gsub('^(%d+)(%d%d%d)', '%1,%2') until k == 0
    return s
end
local function many(first, rest) return function(n) return n == 1 and first or comma(n) .. ' ' .. rest end end

-- { word, steps, words for a step, unit of the numbers }
M.LIST = {
    { 'kills', { 100, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000 }, many('', 'monsters defeated') },
    { 'nms', { 1, 10, 25, 50, 100, 250, 500, 1000 }, many('First notorious monster defeated', 'notorious monsters defeated') },
    { 'play', { 10, 50, 100, 250, 500, 1000, 2000 }, many('', 'hours played'), 3600 },
    { 'ws', { 100, 1000, 5000, 10000, 25000, 50000 }, many('', 'weapon skills used') },
    { 'spells', { 100, 1000, 5000, 10000, 25000, 50000 }, many('', 'spells cast') },
    { 'dist', { 100000, 500000, 1000000, 5000000, 10000000 }, many('', 'yalms travelled') },
    { 'bfwins', { 1, 10, 25, 50, 100, 250 }, many('First battlefield won', 'battlefields won') },
    { 'dyna', { 1, 10, 25, 50, 100 }, many('First Dynamis run', 'Dynamis runs') },
    { 'brclears', { 1, 5, 10, 25, 50, 100 }, many('First Boss Rush clear', 'Boss Rush clears') },
    { 'brhard', { 1, 5, 10, 25, 50 }, many('First Hard Mode Boss Rush clear', 'Hard Mode Boss Rush clears') },
    { 'bm', { 1000, 5000, 10000, 25000, 50000 }, many('', 'Battle Marks earned') },
    { 'rm', { 50, 100, 500, 1000, 2500 }, many('', 'Relic Marks earned') },
}
for i, name in ipairs(stats.JOBS) do
    M.LIST[#M.LIST + 1] = { 'job' .. i, { 10, 50, 100, 250, 500, 1000 }, many('', 'hours as ' .. name), 3600 }
end

local function passed(m, value)
    local top = 0
    for _, n in ipairs(m[2]) do if value >= n * (m[4] or 1) then top = n end end
    return top
end

-- looks at new numbers; returns the texts of the milestones just passed (none the first time)
function M.check(cfg)
    local v, out = stats.have, {}
    if v == nil then return out end
    local first = next(cfg.miles) == nil
    local function reached(text)
        out[#out + 1] = text
        cfg.miles_log[#cfg.miles_log + 1] = text .. '|' .. os.time()
        while #cfg.miles_log > 20 do table.remove(cfg.miles_log, 1) end
    end
    for _, m in ipairs(M.LIST) do
        local top, was = passed(m, v[m[1]] or 0), cfg.miles[m[1]]
        if was == nil or top > was then
            cfg.miles[m[1]] = top
            if was ~= nil and top > 0 then reached(m[3](top)) end
        end
    end
    for _, b in ipairs(stats.bosses or {}) do
        local key = 'boss ' .. b.name
        if cfg.miles[key] == nil then
            cfg.miles[key] = 1
            if not first then reached('First win over ' .. b.name) end
        end
    end
    return out, first
end

-- the closest ones ahead: { text, have, need (both in the milestone's own unit) }
function M.ahead(n)
    local out, v = {}, stats.have or {}
    for _, m in ipairs(M.LIST) do
        local value = (v[m[1]] or 0) / (m[4] or 1)
        for _, need in ipairs(m[2]) do
            if value < need then
                if value > 0 then out[#out + 1] = { text = m[3](need), have = value, need = need } end
                break
            end
        end
    end
    table.sort(out, function(a, b)
        local x, y = a.have / a.need, b.have / b.need
        if x ~= y then return x > y end
        return a.text < b.text
    end)
    while #out > n do table.remove(out) end
    return out
end

-- the last ones that got a card, newest first: { text, time }
function M.lately(cfg, n)
    local out = {}
    for i = #cfg.miles_log, math.max(1, #cfg.miles_log - n + 1), -1 do
        local text, t = tostring(cfg.miles_log[i]):match('^(.*)|(%d+)$')
        if text then out[#out + 1] = { text = text, time = tonumber(t) } end
    end
    return out
end

return M
