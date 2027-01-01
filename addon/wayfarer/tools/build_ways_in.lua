-- Which ways into an area really lead to a place (a headstone behind a wall is only reached through the cave next door).
-- usage, in the add-on's folder: luajit tools/build_ways_in.lua <server folder> <out.lua> <places.lua> [zone,zone,...]
-- places.lua returns { { zone, x, y, height }, ... }. Only what differs is written: a place some ways in lead to and others don't.
package.path = './?.lua;' .. package.path
local N, R = require('core.navmesh'), dofile('cdata/routes.lua')
local server, out, places = arg[1], arg[2], dofile(arg[3])
local B = dofile('cdata/bridges.lua')
local only; if arg[4] then only = {}; for z in arg[4]:gmatch('%d+') do only[tonumber(z)] = true end end
local by, into = {}, {}
for _, p in ipairs(places) do if R.nav[p[1]] and (not only or only[p[1]]) then by[p[1]] = by[p[1]] or {}; table.insert(by[p[1]], p) end end
for from, l in pairs(R.exits) do for i, e in ipairs(l) do into[e[1]] = into[e[1]] or {}; table.insert(into[e[1]], { from .. ':' .. i, e }) end end
local zones = {}; for z in pairs(by) do zones[#zones + 1] = z end; table.sort(zones)
local f = io.open(out, 'w')
local count, all = 0, 0
for _, z in ipairs(zones) do
    local m = into[z] and #into[z] > 1 and N.open(server .. '/navmeshes/' .. R.nav[z] .. '.nav', B[z])
    if m then
        local label, n = {}, 0
        local flat = m                                         -- (a drop goes one way only: there every piece of ground counts for itself)
        for _, b in ipairs(B[z] or {}) do if b[7] == 'down' then flat = N.open(server .. '/navmeshes/' .. R.nav[z] .. '.nav') end end
        local function island(key)                             -- the piece of ground a polygon belongs to
            if label[key] then return label[key] end
            n = n + 1; label[key] = n
            local todo = { key }
            while #todo > 0 do local k = table.remove(todo); for _, l in ipairs(flat:links(k)) do if not label[l[1]] then label[l[1]] = n; todo[#todo + 1] = l[1] end end end
            return n
        end
        local sets, lists, mine, known = {}, {}, {}, {}
        for _, p in ipairs(by[z]) do
            local key = m:nearest(p[2], -(p[4] or 0), -p[3], 12)
            if key then
                all = all + 1
                local id = island(key)
                if known[id] == nil then
                    local bad, good, steep = {}, 0, {}
                    for _, w in ipairs(into[z]) do
                        local e = w[2]
                        local pts, why = m:path({ x = e[5], y = e[6], h = e[7] }, { x = p[2], y = p[3], h = p[4] }, 12)
                        if pts and pts.climb then steep[#steep + 1] = w[1] elseif pts then good = good + 1 else bad[#bad + 1] = w[1] end
                    end
                    if good > 0 then for _, k in ipairs(steep) do bad[#bad + 1] = k end else good = #steep end      -- (up a step nobody has proven: only when nothing else leads there)
                    table.sort(bad)
                    known[id] = good > 0 and #bad > 0 and table.concat(bad, ' ') or false
                end
                local b = known[id]
                if b then
                    if not sets[b] then lists[#lists + 1] = b; sets[b] = #lists end
                    mine[#mine + 1] = ('{%g,%g,%g,%d}'):format(p[2], p[3], p[4] or 0, sets[b]); count = count + 1
                end
            end
        end
        if #mine > 0 then f:write(('[%d]={no={'):format(z)); for _, b in ipairs(lists) do f:write(('%q,'):format(b)) end; f:write('},' .. table.concat(mine, ',') .. '},\n') end
    end
    m = nil; collectgarbage()
end
f:close()
print(all .. ' places looked at, ' .. count .. ' with only some ways in')
