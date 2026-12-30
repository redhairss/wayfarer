--[[
Wayfarer - core/gear.lua
What an item is, for the card that shows when you point at it: its level and jobs, and the game's own words for its stats.
With VanaCore they are read from this game's own files, else from Ashita's item list.
]]
local bit = require('bit')

local G = {}
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local ELEMENTS = { 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark' }     -- (their signs in the game's text: 0xEF 0x1F and on)
local RARE, EX = 0x8000, 0x4000
local known = {}

function G.words(s)
    if type(s) ~= 'string' then return '' end
    s = s:gsub('%z.*$', ''):gsub('\239([\031-\038])', function(c) return ELEMENTS[c:byte() - 30] end):gsub('\129\096', '~'):gsub('[{}]', '')
    s = s:gsub('\r\n?', '\n'):gsub('[^\n\032-\126]', ''):gsub('[ \n]+$', '')
    return s:find('^[%.%s]*$') and '' or s
end

local function jobs(mask)
    local t = {}
    for j, n in ipairs(JOBS) do
        if bit.band(mask, bit.lshift(1, j)) ~= 0 then t[#t + 1] = n end
    end
    return #t >= 20 and 'All jobs' or table.concat(t, ' ')
end

-- { who = 'Lv 75  WAR PLD', about = its text, marks = 'Rare Ex' }, or nil when there is nothing to say
function G.info(id)
    if known[id] ~= nil then return known[id] or nil end
    local level, mask, flags, about
    local ok = pcall(function()
        local i = vana.game.item(id)
        level, mask, flags, about = i.level or 0, i.jobs or 0, i.flags or 0, i.description
    end)
    if not ok then
        ok = pcall(function()
            local i = AshitaCore:GetResourceManager():GetItemById(id)
            local worn = i.Type == 4 or i.Type == 5                      -- weapons and armor
            level, mask, flags, about = worn and i.Level or 0, worn and i.Jobs or 0, i.Flags or 0, i.Description[1]
        end)
    end
    known[id] = false
    if ok then
        local r = { about = G.words(about), who = level > 0 and ('Lv ' .. level .. '  ' .. jobs(mask)) or '', marks = {} }
        if bit.band(flags, RARE) ~= 0 then r.marks[1] = 'Rare' end
        if bit.band(flags, EX) ~= 0 then r.marks[#r.marks + 1] = 'Ex' end
        r.marks = table.concat(r.marks, ' ')
        if r.about ~= '' or r.who ~= '' then known[id] = r end
    end
    return known[id] or nil
end
return G
