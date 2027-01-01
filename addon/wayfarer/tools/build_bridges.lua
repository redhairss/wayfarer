-- Where the walking maps have a hole (a door, a ledge you drop from, a lift): the fewest and shortest bridges that join the world up.
-- A hole is only bridged when a place could be reached by nothing else, so a pocket you enter through the cave next door stays one.
-- usage, in the add-on's folder: luajit tools/build_bridges.lua <server folder> <routes table> <places.lua> <doors.tsv> <out.lua> <falls.tsv>   (the two from tools/list_falls.py)
-- it takes a minute or more: with `part 1 3 file` .. `part 3 3 file` after that, three at once each look at a third; then `join file file file`
package.path = './?.lua;' .. package.path
local N, R, places = require('core.navmesh'), dofile(arg[2]), dofile(arg[3])
local FAR, SMALL = 26, 12
local par = {}
local function find(a) par[a] = par[a] or a; while par[a] ~= a do par[a] = par[par[a]]; a = par[a] end; return a end
local into, spots, doors = {}, {}, {}
for from, l in pairs(R.exits) do for i, e in ipairs(l) do into[e[1]] = into[e[1]] or {}; table.insert(into[e[1]], { from, i, e }) end end
for _, p in ipairs(places) do spots[p[1]] = spots[p[1]] or {}; table.insert(spots[p[1]], p) end
for l in io.lines(arg[4]) do local z, x, y, h = l:match('(%S+)%s(%S+)%s(%S+)%s(%S+)'); z = tonumber(z); doors[z] = doors[z] or {}; table.insert(doors[z], { tonumber(x), tonumber(y), tonumber(h) }) end
local falls = {}
for l in io.lines(arg[6]) do local v = {}; for n in l:gmatch('%S+') do v[#v + 1] = tonumber(n) end; falls[v[1]] = falls[v[1]] or {}; table.insert(falls[v[1]], v) end
local at, used, gaps = {}, {}, {}
local zones = {}; for z in pairs(R.nav) do if z < 1000 and (R.exits[z] or into[z]) then zones[#zones + 1] = z end end; table.sort(zones)
local part, parts = arg[7] == 'part' and tonumber(arg[8]), tonumber(arg[9])
if arg[7] == 'join' then
    for i = 8, #arg do
        local d = dofile(arg[i])
        for k, v in pairs(d.at) do at[k] = v end
        for k, v in pairs(d.used) do used[k] = v end
        for _, g in ipairs(d.gaps) do gaps[#gaps + 1] = g end
    end
    zones = {}
end
for zi, z in ipairs(zones) do if not part or zi % parts == part - 1 then
    local m = N.open(arg[1] .. '/navmeshes/' .. R.nav[z] .. '.nav')
    if m then
        local lab, size, n = {}, {}, 0
        for t = 1, #m.tiles do
            for p in pairs(m:tile(t).polys) do
                local k = t * 16384 + p
                if not lab[k] then
                    n = n + 1; lab[k] = n; local todo, c = { k }, 0
                    while #todo > 0 do local a = table.remove(todo); c = c + 1; for _, l in ipairs(m:links(a)) do if not lab[l[1]] then lab[l[1]] = n; todo[#todo + 1] = l[1] end end end
                    size[n] = c
                end
            end
        end
        local function id(x, y, h) local k = m:nearest(x, -h, -y, 12) or m:nearest(x, -h, -y, 40); return k and z .. '#' .. lab[k] or nil end
        for i, e in ipairs(R.exits[z] or {}) do local s = id(e[2], e[3], e[4]); at['o' .. z .. ':' .. i] = s; if s then used[s] = true end end
        for _, w in ipairs(into[z] or {}) do local s = id(w[3][5], w[3][6], w[3][7]); at['i' .. w[1] .. ':' .. w[2]] = s; if s then used[s] = true end end
        for _, p in ipairs(spots[z] or {}) do local k = m:nearest(p[2], -p[4], -p[3], 12); if k and size[lab[k]] >= SMALL then used[z .. '#' .. lab[k]] = 'place' end end
        -- what the server drops you through: from the nearest ground above to the nearest below
        for _, v in ipairs(falls[z] or {}) do
            local top, low
            for t = 1, #m.tiles do for p, P in pairs(m:tile(t).polys) do
                local x, hh, zz = 0, 0, 0
                for i = 0, P.n - 1 do x, hh, zz = x + P.x[i] / P.n, hh + P.h[i] / P.n, zz + P.z[i] / P.n end
                local d, h = math.sqrt((x - v[2]) ^ 2 + (zz + v[3]) ^ 2), -hh
                if d < 14 then
                    local q = { x, hh, zz, lab[t * 16384 + p], sure = true }
                    if h < v[4] + 1 then local c = d + math.abs(v[4] - h); if not top or c < top[1] then top = { c, q } end
                    elseif h > v[7] then local c = d + (h - v[7]); if not low or c < low[1] then low = { c, q } end end
                end
            end end
            if top and low and top[2][4] ~= low[2][4] then
                gaps[#gaps + 1] = { cost = 0.01, rise = -5, z = z, a = z .. '#' .. top[2][4], b = z .. '#' .. low[2][4], from = top[2], to = low[2], flat = 0, up = low[1], kind = 'drop' }
            else print('fall', z, v[2], v[3], top and 'top' or 'no top', low and 'low' or 'no low', 'same ground or none') end
        end
        -- the rims of every piece of ground of some size, and the shortest way between two of them
        local cells, pts = {}, {}
        for k, l in pairs(lab) do
            if size[l] >= SMALL then
                local P = m:poly(k)
                local mx, mh, mz = 0, 0, 0
                local near = {}
                for _, d in ipairs(doors[z] or {}) do if (d[1] - P.x[0]) ^ 2 + (d[2] + P.z[0]) ^ 2 < 2500 then near[#near + 1] = d end end
                for i = 0, P.n - 1 do mx, mh, mz = mx + P.x[i] / P.n, mh + P.h[i] / P.n, mz + P.z[i] / P.n end
                for i = 0, P.n - 1 do
                    if P.nei[i] == 0 or P.nei[i] >= 0x8000 then
                        local j = (i + 1) % P.n
                        local dx, dh, dz = P.x[j] - P.x[i], P.h[j] - P.h[i], P.z[j] - P.z[i]
                        local c = math.max(1, math.floor(math.sqrt(dx * dx + dz * dz) / 1.5))
                        for s = 0, c do local q = { P.x[i] + dx * s / c, P.h[i] + dh * s / c, P.z[i] + dz * s / c, l, mx, mh, mz }
                            for _, d in ipairs(near) do if (d[1] - q[1]) ^ 2 + (d[2] + q[3]) ^ 2 < 30 and math.abs(d[3] + q[2]) < 5 then q.door = true break end end
                            pts[#pts + 1] = q end
                    end
                end
            end
        end
        local many = {}; for _, q in ipairs(pts) do many[q[4]] = true end; local cn = 0; for _ in pairs(many) do cn = cn + 1 end
        if cn > 1 then
            local big; for l in pairs(many) do if not big or size[l] > size[big] then big = l end end
            for _, q in ipairs(pts) do local c = math.floor(q[1] / 6) * 65536 + math.floor(q[3] / 6); cells[c] = cells[c] or {}; table.insert(cells[c], q) end
            local best = {}
            for _, q in ipairs(pts) do
                if q[4] ~= big then
                    local cx, cz = math.floor(q[1] / 6), math.floor(q[3] / 6)
                    for r = 0, 4 do for ax = -r, r do for az = -r, r do
                        if math.max(math.abs(ax), math.abs(az)) == r then
                            for _, o in ipairs(cells[(cx + ax) * 65536 + cz + az] or {}) do
                                if o[4] ~= q[4] then
                                    local flat, up = math.sqrt((o[1] - q[1]) ^ 2 + (o[3] - q[3]) ^ 2), math.abs(o[2] - q[2])
                                    local door = q.door and o.door and up < 2.5
                                    local d = (flat + up * 0.7) * (door and 0.3 or 1)
                                    local a, b = math.min(o[4], q[4]), math.max(o[4], q[4])
                                    local key = a * 100000 + b
                                    if d < FAR and (best[key] == nil or d < best[key][1]) then best[key] = { d, q, o, flat, up, door } end
                                end
                            end
                        end
                    end end if r >= 1 then local nb = false for _ in pairs(best) do nb = true break end if nb and r >= 3 then break end end end
                end
            end
            local function inner(q)                           -- a little inside its own ground, so it is found there again
                local dx, dh, dz = q[5] - q[1], q[6] - q[2], q[7] - q[3]
                local l = math.sqrt(dx * dx + dz * dz)
                local f = l > 0 and math.min(0.6, 0.35 / l) or 0
                local p = { q[1] + dx * f, q[2] + dh * f, q[3] + dz * f }
                local k = m:nearest(p[1], p[2], p[3], 2)
                p.sure = k and lab[k] == q[4]
                return p
            end
            for _, g in pairs(best) do
                local door, pit = g[6], 1                     -- (the rim of a hole you drop through: that is how you get in)
                for _, v in ipairs(falls[z] or {}) do if (v[2] - g[2][1]) ^ 2 + (v[3] + g[2][3]) ^ 2 < 400 and g[5] < 2.5 then pit = 0.02 end end
                gaps[#gaps + 1] = { cost = g[1] * pit, rise = g[3][2] - g[2][2], z = z, a = z .. '#' .. g[2][4], b = z .. '#' .. g[3][4], from = inner(g[2]), to = inner(g[3]), flat = g[4], up = g[5], kind = door and 'door' or g[5] > 2.5 and 'drop' or 'gap' }
            end
        end
    end
    m = nil; collectgarbage()
end end
if part then
    local f = io.open(arg[10], 'w')
    f:write('return {at={'); for k, v in pairs(at) do f:write(('[%q]=%q,'):format(k, v)) end
    f:write('},used={'); for k, v in pairs(used) do f:write(('[%q]=%s,'):format(k, v == 'place' and '"place"' or 'true')) end
    f:write('},gaps={\n')
    for _, g in ipairs(gaps) do f:write(('{cost=%.4f,rise=%.3f,z=%d,a=%q,b=%q,from={%.4f,%.4f,%.4f,sure=%s},to={%.4f,%.4f,%.4f,sure=%s},flat=%.3f,up=%.3f,kind=%q},\n'):format(g.cost, g.rise, g.z, g.a, g.b,
        g.from[1], g.from[2], g.from[3], tostring(g.from.sure or false), g.to[1], g.to[2], g.to[3], tostring(g.to.sure or false), g.flat, g.up, g.kind)) end
    f:write('}}'); f:close(); os.exit(0)
end
for from, l in pairs(R.exits) do if from < 1000 then for i, e in ipairs(l) do if e[1] < 1000 then local a, b = at['o' .. from .. ':' .. i], at['i' .. from .. ':' .. i]; if a and b then par[find(a)] = find(b) end end end end end
table.sort(gaps, function(a, b) if a.cost ~= b.cost then return a.cost < b.cost end if a.a ~= b.a then return a.a < b.a end return a.b < b.b end)
local took = {}
-- outwards from Jeuno, the cheapest hole first; up a ledge only when nothing else leads there (nobody climbs: you drop from it)
local home = at['i244:1']
local doors_of = {}; for k, v in pairs(at) do if k:sub(1, 1) == 'o' then doors_of[v] = (doors_of[v] or 0) + 1 end end
-- a bit of ground with one way in and nothing on it: it must lead on, or nobody would have made it
local function dead_end(i) return doors_of[i] == 1 and used[i] ~= 'place' end
while true do
    local core, pick, pc = find(home), nil, nil
    for _, g in ipairs(gaps) do
        local a, b = find(g.a) == core, find(g.b) == core
        if a ~= b then
            local rise = a and g.rise or -g.rise
            local c = dead_end(a and g.a or g.b) and g.up < 5 and g.cost * 0.05 or g.cost + (rise > 2.5 and 100 or 0)
            if pc == nil or c < pc then pick, pc = g, c end
        end
    end
    if not pick then break end
    par[find(pick.a)] = find(pick.b); took[#took + 1] = pick
end
for _, g in ipairs(gaps) do if find(g.a) ~= find(g.b) then par[find(g.a)] = find(g.b); took[#took + 1] = g end end
repeat                                                       -- (ground nobody needs: off again)
    local deg, cut = {}, false
    for _, g in ipairs(took) do deg[g.a] = (deg[g.a] or 0) + 1; deg[g.b] = (deg[g.b] or 0) + 1 end
    for i = #took, 1, -1 do local g = took[i]; if deg[g.a] == 1 and not used[g.a] or deg[g.b] == 1 and not used[g.b] then table.remove(took, i); cut = true end end
until not cut
table.sort(took, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.cost < b.cost end)
local f = io.open(arg[5], 'w')
f:write("-- Holes in the walking maps, bridged: doors, ledges, lifts (generated by tools/build_bridges.lua). Do not edit.\n-- [zone] = { { x, y, height, x, y, height, kind }, ... }\nreturn {\n")
-- seen in the game, where the guess above was wrong: { zone, the guessed one's start (left out), what takes its place }
local HAND = { { 193, -138.33, 174.65, '{-138.33,174.65,-2.32,-138.68,175.46,-0.08,"down"},{-41.30,-74.00,-1.00,-46.00,-74.00,27.50,"down"},' } }      -- (Ordelle's Caves: a ledge nobody climbs; the eastern hole leads to the water headstone)
-- what the steps are (the rest over a yalm stays unproven: core/navmesh.lua goes round them when it can, and says so when it can't):
-- down: nobody climbs back; lift: a lift, ladder or teleporter; step: the game's own floor was walked (its ximesh files)
local KIND = {
    down = { { 208, 216.83, -21.44 }, { 208, -137.62, -170.31 }, { 208, 497, -811.77 }, { 208, -290.38, 417.19 }, { 167, -14.18, 23.2 }, { 100, -197.16, 414.09 } },
    lift = { { 237, -31.67, 4.4 }, { 11, 199.44, -65.34 }, { 12, 160.74, 137.17 }, { 130, -457.39, -120.88 }, { 130, 297.51, 365.47 }, { 130, 460.98, -124.58 }, { 130, -244.25, -391.07 }, { 130, 244.11, -390.97 }, { 130, 292.04, -354.96 }, { 130, 425.55, 172.02 }, { 130, -445.79, 115.61 }, { 130, 27.51, 458.08 }, { 130, -273.99, -370.93 }, { 130, 273.17, -371.05 }, { 130, 451.5, 140.95 }, { 130, 3.42, 461 }, { 130, -447.47, 141.04 }, { 9, 288.82, -47.36 }, { 9, 128.17, -351.38 }, { 9, 123, -335.85 }, { 9, 295.18, -43.14 }, { 9, 126.43, -328.84 }, { 9, 313.61, -48.83 }, { 266, -103.18, 179.84 }, { 27, 103.09, -101.25 }, { 27, 22.51, 139.11 }, { 27, -217.49, 19.11 }, { 27, 102.51, 180.88 }, { 27, 102.51, -19.12 }, { 27, 192.69, 56.47 } },
    step = { { 208, -141.65, -188.39 }, { 208, 208.3, -10.26 }, { 208, -287.81, 410.27 }, { 208, 487.81, -810.15 }, { 7, 246.62, -45.97 }, { 7, 247.17, -54.7 }, { 7, 268.61, 17.83 } },
}
local function kind(g)
    for k, l in pairs(KIND) do for _, x in ipairs(l) do if x[1] == g.z and math.abs(x[2] - g.from[1]) < 0.1 and math.abs(x[3] + g.from[3]) < 0.1 then return k end end end
    return g.kind
end
local last
for _, g in ipairs(took) do
    if g.z ~= last then if last then f:write('},\n') end; f:write(('[%d]={'):format(g.z)); last = g.z end
    if not (g.from.sure and g.to.sure) then print('NOT SURE') end
    local by_hand; for _, x in ipairs(HAND) do if x[1] == g.z and math.abs(x[2] - g.from[1]) < 0.1 and math.abs(x[3] + g.from[3]) < 0.1 then by_hand = x[4] end end
    f:write(by_hand or ('{%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%q},'):format(g.from[1], -g.from[3], -g.from[2], g.to[1], -g.to[3], -g.to[2], kind(g)))
    print(('%-28s %s-%s %-4s flat %.1f up %.1f at %.0f, %.0f'):format(R.nav[g.z], g.a:match('#.*'), g.b:match('#.*'), g.kind, g.flat, g.up, g.from[1], -g.from[3]))
end
if last then f:write('},\n') end
-- ways out of ground that is still apart (teleporters): how you get to them isn't known, so the graph guesses
local apart, core = {}, find(at['i244:1'] or '')
f:write('apart={')
local ks = {}; for k in pairs(at) do ks[#ks + 1] = k end; table.sort(ks)
for _, k in ipairs(ks) do if k:sub(1, 1) == 'o' and find(at[k]) ~= core then f:write(('[%q]=true,'):format(k:sub(2))) end end
f:write('},\n}\n'); f:close()
for _, v in pairs(at) do if find(v) ~= core then apart[find(v)] = (apart[find(v)] or '') .. ' ' .. R.nav[tonumber(v:match('%d+'))] .. v:match('#.*') end end
for _, s in pairs(apart) do print('STILL APART', s:sub(1, 200)) end
