-- Every place Wayfarer can lead to, for build_ways_in.lua: its people, steps, hunts, shops and monsters, and more tables given as
-- files (Mistglass's maps/marks.lua, the Journal add-on's data/npc_positions.lua). usage, in the add-on's folder: luajit tools/list_places.lua <out.lua> all|quests [file ...]
-- quests: without the monsters and shops (for build_bridges.lua: what has to be reachable)
local seen, out = {}, {}
local function add(z, x, y, h)
    h = h or 0
    local k = z .. '/' .. math.floor(x + .5) .. '/' .. math.floor(y + .5) .. '/' .. math.floor(h / 4)
    if z > 0 and z < 300 and not seen[k] then seen[k] = true; out[#out + 1] = ('{%d,%g,%g,%g}'):format(z, x, y, h) end
end
local function look(t)                                         -- any { zone, x, y, height } in it
    for _, v in pairs(t) do
        if type(v) == 'table' then
            if type(v[1]) == 'number' and type(v[2]) == 'number' and type(v[3]) == 'number' and v[1] % 1 == 0 and v[1] > 0 then add(v[1], v[2], v[3], tonumber(v[4])) else look(v) end
        end
    end
end
for _, f in ipairs({ 'npcs', 'walkthroughs', 'fuller' }) do look(dofile('cdata/' .. f .. '.lua')) end
for i = 3, #arg do look(dofile(arg[i])) end
if arg[2] == 'all' then
for _, g in ipairs(dofile('cdata/hunts.lua')) do for _, m in ipairs(g) do for _, p in ipairs(m.spots or {}) do add(m[2], p[1], p[2], p[3]) end end end
local D = dofile('cdata/sources.lua')
for _, l in ipairs(D.people or {}) do local z, x, y, h = l:match('^[^|]*|(%d+)|(%-?[%d.]+),(%-?[%d.]+),(%-?[%d.]+)'); if z then add(tonumber(z), tonumber(x), tonumber(y), tonumber(h)) end end
for _, l in ipairs(D.monsters or {}) do local z, x, y, h = l:match('^[^|]*|(%d+)|.*|(%-?[%d.]+),(%-?[%d.]+),(%-?[%d.]+)'); if z then add(tonumber(z), tonumber(x), tonumber(y), tonumber(h)) end end
end
local f = io.open(arg[1], 'w'); f:write('return {\n' .. table.concat(out, ',\n') .. '\n}\n'); f:close(); print(#out .. ' places')
