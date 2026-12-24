--[[
Chronicle - core/route.lua
The line on the ground to where the guided quest goes: the way to walk in this zone (core/navmesh.lua), to the place itself
or to the exit that leads there soonest (cdata/routes.lua), drawn as a ribbon with arrows running along it.
What a wall hides is drawn faint. The maps are read from the server's folder; without them there is no line, only the arrow.
]]
local imgui = require('imgui')
local S = require('core.style')
local N = require('core.navmesh')
local SEP = package.config:sub(1, 1)
local V = rawget(_G, 'vana')

local R = { points = nil, length = nil, left = nil, exit = nil, hops = 0, why = '' }
local AHEAD, WIDTH = 60, 0.32                                  -- yalms drawn in front of you, half the ribbon's width
local data, mesh, mesh_zone, folder
local job, job_sig, goal, retry_at, at, seen, turn = nil, nil, nil, 0, 1, {}, 0

local function routes()
    if data == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'routes.lua')
        data = (ok and type(d) == 'table') and d or { nav = {}, exits = {} }
    end
    return data
end

local function open_mesh(zone)
    if mesh_zone == zone and mesh then return mesh end
    mesh, mesh_zone = nil, zone
    local name = routes().nav[zone]
    if name == nil then return nil, 'no walking map for this zone' end
    local problem
    local up = '..' .. SEP
    local tries = folder and { folder } or { S.addon_path .. up .. up .. up .. 'server', S.addon_path .. up .. up .. up .. up .. 'server' }
    if folder == nil then
        pcall(function()
            local i = AshitaCore:GetInstallPath()
            tries[#tries + 1] = i .. up .. 'server'; tries[#tries + 1] = i .. SEP .. up .. 'server'
        end)
    end
    for _, d in ipairs(tries) do
        local m, why = N.open(d .. SEP .. 'navmeshes' .. SEP .. name .. '.nav')
        if m then mesh, folder = m, d; return m end
        problem = why
    end
    return nil, problem
end

local function far(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- the exits of this zone that lead to `zone`, best first: { exit, zones to go, yalms }. `x, y`: the place in that zone
function R.exits_to(here, x0, y0, zone, x, y)
    local D = routes()
    local list = {}
    for z, l in pairs(D.exits) do
        for i, e in ipairs(l) do list[#list + 1] = { z = z, i = i, e = e } end
    end
    local into = {}
    for _, n in ipairs(list) do
        into[n.e[1]] = into[n.e[1]] or {}; table.insert(into[n.e[1]], n)
        if n.e[1] == zone then n.d, n.hops = 30 + (x and far(n.e[5], n.e[6], x, y) or 0), 1 end
    end
    while true do                                              -- (from the goal back: 800 exits, so a plain search will do)
        local b
        for _, n in ipairs(list) do if n.d and not n.done and (b == nil or n.d < b.d) then b = n end end
        if b == nil then break end
        b.done = true
        for _, n in ipairs(into[b.z] or {}) do
            local walk = n.e[8][b.i] or -1
            if walk >= 0 and n.z ~= zone and not n.done then
                local d = b.d + walk + 30 + ((D.dungeon or {})[b.z] and 2500 or 0)   -- (round a dungeon, unless it's that or nothing)
                if n.d == nil or d < n.d then n.d, n.hops = d, b.hops + 1 end
            end
        end
    end
    local out = {}
    for _, n in ipairs(list) do
        if n.z == here and n.d then out[#out + 1] = { exit = n.e, hops = n.hops, d = n.d + far(x0, y0, n.e[2], n.e[3]) } end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- the points a yalm apart, each with the way left to go
local function even(path)
    local out, carry = {}, 0
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        local l = far(a.x, a.y, b.x, b.y)
        while carry <= l and l > 0 do
            local f = carry / l
            out[#out + 1] = { x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f, h = a.h + (b.h - a.h) * f }
            carry = carry + 1
        end
        carry = carry - l
    end
    out[#out + 1] = path[#path]
    local left = 0
    for i = #out, 1, -1 do
        if i < #out then left = left + far(out[i].x, out[i].y, out[i + 1].x, out[i + 1].y) end
        out[i].left = left
    end
    return out
end

local function plan(t, here, x, y, h)
    local m, no = open_mesh(here)
    if m == nil then return nil, no or 'no walking map' end
    local from = { x = x, y = y, h = h }
    if t.zone_id == here then
        local p, why = m:path(from, { x = t.x, y = t.y, h = t.z or h }, 12, 300)
        if p == nil then return nil, why end
        return { points = even(p), hops = 0 }
    end
    local list = R.exits_to(here, x, y, t.zone_id, t.x, t.y)
    if #list == 0 then return nil, 'no way there on foot' end
    local best
    for i = 1, math.min(#list, 6) do                           -- the first ones may be in a part of the zone you can't reach
        local c = list[i]
        local e = c.exit
        if best and c.d >= best.d then break end
        local p, len = m:path(from, { x = e[2], y = e[3], h = e[4] }, 12, 300)
        if p then
            c.d = c.d - far(x, y, e[2], e[3]) + len
            if best == nil or c.d < best.d then best = { d = c.d, points = even(p), hops = c.hops, exit = { zone_id = e[1], x = e[2], y = e[3], z = e[4] } } end
        end
    end
    if best == nil then return nil, 'no way to an exit from here' end
    return best
end

function R.stop()
    job, job_sig, R.points, R.exit, R.left, R.hops, R.why = nil, nil, nil, nil, nil, 0, ''
    seen = {}
end

-- each frame: keeps the way to `t` (core/guide.lua's target) up to date
function R.update(t, ctx)
    if t == nil or ctx.x == nil or ctx.zone_id == nil or t.zone_id == nil or (t.zone_id == ctx.zone_id and not t.x) then return R.stop() end
    local now = os.clock()
    local sig = ctx.zone_id .. '|' .. t.zone_id .. '|' .. tostring(t.key) .. '|' .. tostring(t.npc)
    if sig ~= job_sig then R.stop(); job_sig, retry_at, goal = sig, 0, nil end
    local moved = goal and t.x and far(goal.x, goal.y, t.x, t.y) > 3   -- (they walk about: the old line stays till the new one is there)
    local off = R.points == nil or moved
    if R.points then
        local best
        for i = math.max(1, at - 15), math.min(#R.points, at + 40) do
            local p = R.points[i]
            local d = far(p.x, p.y, ctx.x, ctx.y) + math.abs(p.h - (ctx.z or p.h)) * 0.5
            if best == nil or d < best then best, at = d, i end
        end
        off = off or best > 7
        R.left = R.points[at].left
    end
    if job == nil and now >= retry_at then
        if off then
            local x, y, z = ctx.x, ctx.y, ctx.z or 0
            goal = t.x and { x = t.x, y = t.y } or nil
            job = coroutine.create(function() return plan(t, ctx.zone_id, x, y, z) end)
        end
    end
    if job then
        local ok, res, why = coroutine.resume(job)
        if not ok or coroutine.status(job) == 'dead' then
            job, retry_at = nil, now + 1.5
            if ok and res then
                R.points, R.exit, R.hops, R.why, at, seen = res.points, res.exit, res.hops, '', 1, {}
                R.left = R.points[1].left
            else
                R.points, R.exit, R.left = nil, nil, nil
                if why or not ok then R.why = tostring(why or res) end
                retry_at = now + 5
            end
        end
    end
end

-- a point some way along the line, for the arrow to turn to
function R.ahead(yalms)
    return R.points and R.points[math.min(#R.points, at + yalms)] or nil
end

function R.draw()
    if R.points == nil or V == nil or type(V.world) ~= 'table' or type(V.world.to_screen) ~= 'function' then return end
    local dl
    pcall(function() dl = imgui.GetBackgroundDrawList() end)
    if dl == nil then return end
    local W, P = V.world, R.points
    local first, last = math.min(at + 1, #P), math.min(#P, at + AHEAD)
    turn = turn + 1
    if type(W.visible) == 'function' then                      -- a few points a frame: walls don't move
        for i = first + turn % 6, last, 6 do
            local ok, v = pcall(W.visible, P[i].x, P[i].y, P[i].h - 0.6)
            seen[i] = not (ok and v == false)
        end
    end
    local clock = os.clock()
    local pl, pr, pm
    for i = first, last do
        local a, b = P[math.max(1, i - 1)], P[math.min(#P, i + 1)]
        local dx, dy = b.x - a.x, b.y - a.y
        local l = math.sqrt(dx * dx + dy * dy)
        local cl, cr, cm
        if l > 0.01 then
            dx, dy = dx / l, dy / l
            local p = P[i]
            local h = p.h - 0.08
            local function at_screen(side, on)
                local sx, sy = W.to_screen(p.x - dy * side + dx * on, p.y + dx * side + dy * on, h)
                return sx and { sx, sy } or nil
            end
            cl, cr = at_screen(WIDTH, 0), at_screen(-WIDTH, 0)
            local fade = math.min(1, (i - first + 1) / 3, (last - i + 4) / 14) * (seen[i] == false and 0.22 or 1)
            if cl and cr and pl and pr then
                dl:AddQuadFilled(pl, cl, cr, pr, S.col(S.C.accent, 0.34 * fade))
            end
            if (i - math.floor(clock * 5)) % 4 == 0 then       -- the arrows run along it
                local tip, bl, br, mid = at_screen(0, 0.75), at_screen(WIDTH * 1.5, -0.25), at_screen(-WIDTH * 1.5, -0.25), at_screen(0, 0.1)
                if tip and bl and br and mid then
                    dl:AddTriangleFilled(tip, bl, mid, S.col(S.C.text, 0.85 * fade))
                    dl:AddTriangleFilled(tip, mid, br, S.col(S.C.accent, 0.95 * fade))
                end
            end
        end
        pl, pr = cl, cr
    end
end

return R
