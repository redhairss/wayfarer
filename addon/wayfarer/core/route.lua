--[[
Wayfarer - core/route.lua
The line on the ground to where the guided quest goes: the way to walk in this zone (core/navmesh.lua), to the place itself
or to the exit, ship or crystal that leads there soonest (core/graph.lua), drawn as a ribbon with arrows running along it.
What a wall hides is drawn faint. The maps are read from the server's folder; without them there is no line, only the arrow.
]]
local imgui = require('imgui')
local S = require('core.style')
local N = require('core.navmesh')
local graph = require('core.graph')
local SEP = package.config:sub(1, 1)
local V = rawget(_G, 'vana')

local R = { points = nil, length = nil, left = nil, exit = nil, hops = 0, why = '' }
local AHEAD, WIDTH = 60, 0.32                                  -- yalms drawn in front of you, half the ribbon's width
local mesh, mesh_zone, folder
local job, job_sig, goal, retry_at, at, seen, turn = nil, nil, nil, 0, 1, {}, 0

local routes = graph.data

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
        local m, why = N.open(d .. SEP .. 'navmeshes' .. SEP .. name .. '.nav', graph.bridges[zone])
        if m then mesh, folder = m, d; return m end
        problem = why
    end
    return nil, problem
end

local function far(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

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

local function plan(t, here, x, y, h, ctx)
    if graph.aboard(ctx.zone_name) then return nil, 'aboard' end
    local m, no = open_mesh(here)
    local from = { x = x, y = y, h = h }
    local list, last
    if t.zone_id == here then
        if m == nil then return nil, no or 'no walking map' end
        local p, why = m:path(from, { x = t.x, y = t.y, h = t.z or h }, 12, 300)
        if p then
            last = { points = even(p), hops = 0, climb = p.climb }
            no = p.climb and not t.live and graph.not_in(t.zone_id, t.x, t.y, t.z)
            if not no then return last end                     -- (up a step nobody has proven, and another way in does without: that one)
        end
        if p == nil then
            if t.live or graph.aboard(ctx.zone_name) then return nil, why end
            no = graph.not_in(t.zone_id, t.x, t.y, t.z)            -- (closed off from here: out, and back in where it does lead there)
            if no == nil then return nil, why end
        end
        local out = graph.exits_to(here, x, y, t.zone_id, t.x, t.y, ctx, no)
        if #out == 0 then return last, why end
        list = out
    else
        list = graph.exits_to(here, x, y, t.zone_id, t.x, t.y, ctx, graph.not_in(t.zone_id, t.x, t.y, t.z))
        if #list == 0 then list = graph.exits_to(here, x, y, t.zone_id, t.x, t.y, ctx) end      -- (none you can take: then as near as it gets)
    end
    if #list == 0 then return nil, m == nil and (no or 'no walking map') or 'no way there that you can take' end
    for _, c in ipairs(list) do c.chain = graph.chain(c.node) end                -- (now: the next search starts the nodes afresh)
    local best
    for i = 1, math.min(#list, 8) do                           -- the first ones may be in a part of the zone you can't reach
        local c = list[i]
        local e = c.exit
        if best and c.d >= best.rank then break end
        if c.kind == 'spell' then
            best = { chain = c.chain, d = c.d, rank = c.d, hops = c.hops, exit = { zone_id = c.to, kind = 'spell', name = c.name } }
        elseif m then
            local p, len = m:path(from, { x = e[2], y = e[3], h = e[4] }, 12, 300)
            if len == 'the place is off the walking map' then p, len = m:path(from, { x = e[2], y = e[3], h = e[4] }, 40, 300) end
            if p then
                c.d = c.d - far(x, y, e[2], e[3]) + len
                local rank = c.d + (p.climb and 4000 or 0)
                if best == nil or rank < best.rank then
                    best = { chain = c.chain, d = c.d, rank = rank, climb = p.climb, points = even(p), hops = c.hops,
                             exit = { zone_id = c.to, kind = c.kind, name = c.name, out = c.out, x = e[2], y = e[3], z = e[4] } }
                end
            end
        end
    end
    if last and (best == nil or best.climb) then return last end
    if best == nil then                                        -- no line to draw, but the arrow can still point at the best way out
        local c = list[1]
        local e = c.exit
        return { chain = c.chain, d = c.d, hops = c.hops, exit = { zone_id = c.to, kind = c.kind, name = c.name, out = c.out, x = e[2], y = e[3], z = e[4] } }
    end
    return best
end

function R.stop()
    R.chain, R.climb = nil, nil
    job, job_sig, R.points, R.exit, R.left, R.hops, R.why = nil, nil, nil, nil, nil, 0, ''
    seen = {}
end

-- each frame: keeps the way to `t` (core/guide.lua's target) up to date
function R.update(t, ctx)
    if t == nil or ctx.x == nil or ctx.zone_id == nil or t.zone_id == nil or (t.zone_id == ctx.zone_id and not t.x) then return R.stop() end
    local now = os.clock()
    local sig = ctx.zone_id .. '|' .. tostring(ctx.job) .. '|' .. t.zone_id .. '|' .. tostring(t.key) .. '|' .. tostring(t.npc) .. '|' .. graph.signature()
    if sig ~= job_sig then R.stop(); job_sig, retry_at, goal = sig, 0, nil end
    local moved = goal and t.x and far(goal.x, goal.y, t.x, t.y) > 3   -- (they walk about: the old line stays till the new one is there)
    local off = (R.points == nil and not (R.exit and R.exit.kind == 'spell')) or moved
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
            job = coroutine.create(function() return plan(t, ctx.zone_id, x, y, z, ctx) end)
        end
    end
    if job then
        local ok, res, why = coroutine.resume(job)
        if not ok or coroutine.status(job) == 'dead' then
            job, retry_at = nil, now + 1.5
            if ok and res then
                R.chain, R.version, R.climb = res.chain, (R.version or 0) + 1, res.climb
                R.points, R.exit, R.hops, R.why, at, seen = res.points, res.exit, res.hops, '', 1, {}
                R.left = R.points and R.points[1].left or nil
                if R.points == nil then retry_at = now + 8 end
            else
                R.points, R.exit, R.left, R.climb = nil, nil, nil, nil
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
