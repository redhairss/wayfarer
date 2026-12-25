-- the server's item and key item names, as the game's own lists would give them: names.items[id], names.keys[id]
local S = os.getenv('SERVER')
local M = { items = {}, keys = {}, long = {} }
for line in io.lines(S .. '/sql/item_basic.sql') do
    local id, long, name = line:match("VALUES %((%d+),%d+,'([^']*)','([^']*)'")
    if id then M.long[tonumber(id)] = (long:gsub('_', ' ')) M.items[tonumber(id)] = (name:gsub('_', ' '):gsub("(%a)([%w]*)", function(a, b) return a:upper() .. b end)) end
end
for line in io.lines(S .. '/scripts/enum/key_item.codegen.lua') do
    local name, id = line:match('^%s+([A-Z0-9_]+)%s*=%s*(%d+)')
    if id then M.keys[tonumber(id)] = (name:lower():gsub('_', ' ')) end
end
-- the names as the game spells them, where the Journal add-on is there to tell
local J = S .. '/../Ashita/addons/journal/data/items/i%d.lua'
for k = 1, 8 do
    local ok, d = pcall(loadfile(J:format(k)) or error)
    if ok and type(d) == 'table' then for i, id in ipairs(d.i) do M.items[id] = d.n[i] end end
end
return M
