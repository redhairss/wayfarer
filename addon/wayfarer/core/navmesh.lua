--[[
Wayfarer - core/navmesh.lua
Walking paths over the server's own navmeshes (server\navmeshes\*.nav, Detour tiles: what trusts and monsters walk on).
Positions here are the game's: x, y across the ground, h the height (down is plus). In the file: x, -h, -y.

  local m = N.open(path)                       one zone's mesh, tiles are read as they're needed
  local points, length = m:path(from, to, reach, slice)   { x, y, h } each; nil, why when there is no way
With `slice` it yields after every so many polygons (call it in a coroutine), so a big zone doesn't stop the game for a moment.
]]
local ffi = require('ffi')
local bit = require('bit')
local band, rshift = bit.band, bit.rshift
local floor, sqrt, abs, min, max, huge = math.floor, math.sqrt, math.abs, math.min, math.max, math.huge

local N, M = {}, {}
M.__index = M
local STEP = 16384                                             -- (a polygon's key: tile * STEP + polygon)

local function i32(s, off) return ffi.cast('const int32_t*', ffi.cast('const uint8_t*', s) + off)[0] end
local function f32(s, off) return ffi.cast('const float*', ffi.cast('const uint8_t*', s) + off)[0] end

-- `bridges`: cdata/bridges.lua's for this zone, { x, y, h, x, y, h, kind }: over a door, a ledge or a lift the map has a hole at
function N.open(path, bridges)
    local f = io.open(path, 'rb')
    if not f then return nil, 'no walking map for this zone' end
    local s = f:read('*a'); f:close()
    if #s < 40 or s:sub(1, 4) ~= 'TESM' or i32(s, 4) ~= 1 then return nil, 'the walking map can\'t be read' end
    local m = setmetatable({ s = s, tiles = {}, at = {}, ox = f32(s, 12), oz = f32(s, 20), tw = f32(s, 24), th = f32(s, 28) }, M)
    local off = 40
    for t = 1, i32(s, 8) do
        if off + 8 > #s then return nil, 'the walking map is cut short' end
        local size = i32(s, off + 4); off = off + 8
        if size < 100 or off + size > #s or s:sub(off + 1, off + 4) ~= 'VAND' then return nil, 'the walking map can\'t be read' end
        m.tiles[t] = { off = off, x = i32(s, off + 8), z = i32(s, off + 12) }
        local k = m.tiles[t].x * 65536 + m.tiles[t].z
        m.at[k] = m.at[k] or {}; table.insert(m.at[k], t)
        off = off + size
    end
    m.bridges = bridges
    return m
end

-- each bridge as a link both ways ("down": only from its first end, nobody climbs back): a narrow doorway where it starts.
-- Up a ledge costs more: there may be another way round. Up one that nothing proves can be climbed costs the most, and the way
-- carries it (points.climb)
function M:bridged()
    local out = {}
    self.over = out
    for _, b in ipairs(self.bridges or {}) do
        local k1, x1, h1, z1 = self:nearest(b[1], -b[3], -b[2], 2)
        local k2, x2, h2, z2 = self:nearest(b[4], -b[6], -b[5], 2)
        if k1 and k2 and k1 ~= k2 then
            local function add(k, to, x, h, z, dx, dz, up)
                local P = self:poly(k)
                local area = 0
                for i = 0, P.n - 1 do local j = (i + 1) % P.n; area = area + P.x[i] * P.z[j] - P.x[j] * P.z[i] end
                local l = sqrt(dx * dx + dz * dz)
                if l < 0.01 then dx, dz, l = 1, 0, 1 end
                local s = (area > 0 and 0.1 or -0.1) / l
                out[k] = out[k] or {}
                table.insert(out[k], { to, x + dz * s, h, z - dx * s, x - dz * s, h, z + dx * s, up > 1 and (b[7] == "lift" or b[7] == "step") and 250 or up > 1 and 4000 or 0, up > 1 and b[7] ~= "lift" and b[7] ~= "step" and { x = x, y = -z, up = up } or nil })
            end
            add(k1, k2, x1, h1, z1, x2 - x1, z2 - z1, h2 - h1)
            if b[7] ~= 'down' then add(k2, k1, x2, h2, z2, x1 - x2, z1 - z2, h1 - h2) end
        end
    end
    return out
end

-- a tile's polygons: { n, vx, vh, vz (file axes), nei }, and its edges on each side
function M:tile(t)
    local T = self.tiles[t]
    if T.polys then return T end
    local base = ffi.cast('const uint8_t*', self.s) + T.off
    local h = ffi.cast('const int32_t*', base)
    local np, nv = h[6], h[7]
    local v = ffi.cast('const float*', base + 100)
    local pb = base + 100 + nv * 12
    T.polys, T.sides = {}, { [0] = {}, [2] = {}, [4] = {}, [6] = {} }
    for p = 0, np - 1 do
        local q = pb + p * 32
        local u = ffi.cast('const uint16_t*', q + 4)           -- 6 corners, 6 neighbours, flags
        local n = q[30]
        if rshift(q[31], 6) == 0 and n >= 3 and u[12] ~= 0 then
            local P = { n = n, x = {}, h = {}, z = {}, nei = {} }
            for i = 0, n - 1 do
                local a = u[i] * 3
                P.x[i], P.h[i], P.z[i], P.nei[i] = v[a], v[a + 1], v[a + 2], u[6 + i]
                if u[6 + i] >= 0x8000 then
                    local side = T.sides[band(u[6 + i], 15)]
                    if side then side[#side + 1] = { p = p, i = i } end
                end
            end
            T.polys[p] = P
        end
    end
    return T
end

function M:poly(key)
    return self:tile(floor(key / STEP)).polys[key % STEP]
end

-- the polygons next to one: { key, ax, ah, az, bx, bh, bz } (the shared edge, left end first)
function M:links(key)
    self.linked = self.linked or {}
    local out = self.linked[key]
    if out then return out end
    out = {}
    self.linked[key] = out
    for _, l in ipairs((self.over or self:bridged())[key] or {}) do out[#out + 1] = l end
    local t = floor(key / STEP)
    local T = self:tile(t)
    local P = T.polys[key % STEP]
    for i = 0, P.n - 1 do
        local j, nei = (i + 1) % P.n, P.nei[i]
        local ax, ah, az, bx, bh, bz = P.x[i], P.h[i], P.z[i], P.x[j], P.h[j], P.z[j]
        if nei > 0 and nei < 0x8000 then
            if T.polys[nei - 1] then out[#out + 1] = { t * STEP + nei - 1, ax, ah, az, bx, bh, bz } end
        elseif nei >= 0x8000 then
            local side = band(nei, 15)
            local dx, dz = (side == 0 and 1) or (side == 4 and -1) or 0, (side == 2 and 1) or (side == 6 and -1) or 0
            local alongz = dx ~= 0
            local a0, a1 = alongz and az or ax, alongz and bz or bx
            local lo, hi = min(a0, a1), max(a0, a1)
            if dx ~= 0 or dz ~= 0 then
                for _, t2 in ipairs(self.at[(T.x + dx) * 65536 + T.z + dz] or {}) do
                    local T2 = self:tile(t2)
                    for _, e in ipairs(T2.sides[(side + 4) % 8]) do
                        local Q = T2.polys[e.p]
                        local k = (e.i + 1) % Q.n
                        local c0, c1 = alongz and Q.z[e.i] or Q.x[e.i], alongz and Q.z[k] or Q.x[k]
                        local s, f = max(lo, min(c0, c1)), min(hi, max(c0, c1))
                        if f - s > 0.02 and a1 ~= a0 and c1 ~= c0 then
                            local mid = (s + f) / 2
                            local h1 = ah + (bh - ah) * (mid - a0) / (a1 - a0)
                            local h2 = Q.h[e.i] + (Q.h[k] - Q.h[e.i]) * (mid - c0) / (c1 - c0)
                            if abs(h1 - h2) < 1.5 then
                                local u, w = (a1 > a0) and s or f, (a1 > a0) and f or s
                                local fu, fw = (u - a0) / (a1 - a0), (w - a0) / (a1 - a0)
                                out[#out + 1] = { t2 * STEP + e.p, ax + (bx - ax) * fu, ah + (bh - ah) * fu, az + (bz - az) * fu,
                                                  ax + (bx - ax) * fw, ah + (bh - ah) * fw, az + (bz - az) * fw }
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

-- the nearest place on a polygon: x, h, z, distance squared (height counts too)
local function nearest_on(P, x, h, z)
    local inside, sign = true, nil
    local best, bx, bh, bz = huge, nil, nil, nil
    for i = 0, P.n - 1 do
        local j = (i + 1) % P.n
        local ex, ez = P.x[j] - P.x[i], P.z[j] - P.z[i]
        local c = ex * (z - P.z[i]) - ez * (x - P.x[i])
        if abs(c) > 1e-6 then
            if sign == nil then sign = c > 0 elseif sign ~= (c > 0) then inside = false end
        end
        local l = ex * ex + ez * ez
        local f = l > 0 and max(0, min(1, ((x - P.x[i]) * ex + (z - P.z[i]) * ez) / l)) or 0
        local px, ph, pz = P.x[i] + ex * f, P.h[i] + (P.h[j] - P.h[i]) * f, P.z[i] + ez * f
        local d = (px - x) ^ 2 + (pz - z) ^ 2 + (ph - h) ^ 2
        if d < best then best, bx, bh, bz = d, px, ph, pz end
    end
    if inside then
        for i = 1, P.n - 2 do                                  -- the height under the point, from the triangle it is in
            local x0, z0, x1, z1, x2, z2 = P.x[0], P.z[0], P.x[i], P.z[i], P.x[i + 1], P.z[i + 1]
            local d = (z1 - z2) * (x0 - x2) + (x2 - x1) * (z0 - z2)
            if abs(d) > 1e-9 then
                local a = ((z1 - z2) * (x - x2) + (x2 - x1) * (z - z2)) / d
                local b = ((z2 - z0) * (x - x2) + (x0 - x2) * (z - z2)) / d
                if a >= -1e-4 and b >= -1e-4 and a + b <= 1.0001 then
                    local ph = a * P.h[0] + b * P.h[i] + (1 - a - b) * P.h[i + 1]
                    return x, ph, z, (ph - h) ^ 2
                end
            end
        end
    end
    return bx, bh, bz, best
end

-- `skip`: polygons not to take; `only`: polygons to choose from
function M:nearest(x, h, z, reach, skip, only)
    local best, key, nx, nh, nz = reach * reach, nil, nil, nil, nil
    for tx = floor((x - reach - self.ox) / self.tw), floor((x + reach - self.ox) / self.tw) do
        for tz = floor((z - reach - self.oz) / self.th), floor((z + reach - self.oz) / self.th) do
            for _, t in ipairs(self.at[tx * 65536 + tz] or {}) do
                for p, P in pairs(self:tile(t).polys) do
                    local k = t * STEP + p
                    local px, ph, pz, d
                    if not (skip and skip[k]) and (only == nil or only[k]) then px, ph, pz, d = nearest_on(P, x, h, z) end
                    if d and d < best then best, key, nx, nh, nz = d, k, px, ph, pz end
                end
            end
        end
    end
    return key, nx, nh, nz
end

local function cross(ax, az, bx, bz, cx, cz) return (bx - ax) * (cz - az) - (cx - ax) * (bz - az) end
local function same(a, b) return (a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2 < 1e-6 end

-- the shortest line through the doorways between polygons, with the ground's height where it crosses each
local function pull(ports)
    local pts = { ports[1][1] }
    local apex, left, right, ai, li, ri = ports[1][1], ports[1][1], ports[1][2], 1, 1, 1
    local corners, i, guard = { { ports[1][1], 1 } }, 2, 0
    while i <= #ports and guard < 200000 do
        guard = guard + 1
        local l, r, again = ports[i][1], ports[i][2], false
        if cross(apex[1], apex[3], right[1], right[3], r[1], r[3]) <= 0 then
            if same(apex, right) or cross(apex[1], apex[3], left[1], left[3], r[1], r[3]) > 0 then right, ri = r, i
            else
                corners[#corners + 1] = { left, li }
                apex, ai = left, li; left, right, ri = apex, apex, ai; i = ai + 1; again = true
            end
        end
        if not again and cross(apex[1], apex[3], left[1], left[3], l[1], l[3]) >= 0 then
            if same(apex, left) or cross(apex[1], apex[3], right[1], right[3], l[1], l[3]) < 0 then left, li = l, i
            else
                corners[#corners + 1] = { right, ri }
                apex, ai = right, ri; left, right, li = apex, apex, ai; i = ai + 1; again = true
            end
        end
        if not again then i = i + 1 end
    end
    corners[#corners + 1] = { ports[#ports][1], #ports }
    for c = 2, #corners do
        local a, b = corners[c - 1], corners[c]
        local dx, dz = b[1][1] - a[1][1], b[1][3] - a[1][3]
        for k = a[2] + 1, b[2] - 1 do
            local l, r = ports[k][1], ports[k][2]
            local ex, ez = r[1] - l[1], r[3] - l[3]
            local d = dx * ez - dz * ex
            if abs(d) > 1e-9 then
                local f = ((a[1][1] - l[1]) * dz - (a[1][3] - l[3]) * dx) / -d
                f = max(0, min(1, f))
                pts[#pts + 1] = { l[1] + ex * f, l[2] + (r[2] - l[2]) * f, l[3] + ez * f }
            end
        end
        pts[#pts + 1] = b[1]
    end
    return pts
end

-- A mesh has scraps of floor nothing leads to (a table top, a ledge). When the search ends without the goal: the nearest
-- floor to it that was reached will do, and a start on a scrap is moved off it.
function M:path(from, to, reach, slice)
    local skip = {}
    for _ = 1, 5 do
        local pts, len, seen, cost, done = self:search(from, to, reach, slice, skip, nil)
        if pts then return pts, len, seen, cost end
        if done == nil then return nil, len end
        local near = self:nearest(to.x, -(to.h or 0), -to.y, 5, nil, done)
        if near then return self:search(from, to, reach, slice, skip, done) end
        local n = 0
        for k in pairs(done) do n = n + 1; skip[k] = true end
        if n > 60 then return nil, len end
    end
    return nil, 'no way to walk there from here'
end

function M:search(from, to, reach, slice, skip, only)
    local s, sx, sh, sz = self:nearest(from.x, -(from.h or 0), -from.y, 8, skip)
    if not s then return nil, 'you are off the walking map' end
    local g, gx, gh, gz = self:nearest(to.x, -(to.h or 0), -to.y, reach or 10, nil, only)
    if not g then return nil, 'the place is off the walking map' end
    local px, ph, pz, cost, prev, door, done = { [s] = sx }, { [s] = sh }, { [s] = sz }, { [s] = 0 }, {}, {}, {}
    local heap, score, n, seen = { s }, { 0 }, 1, 0
    while n > 0 do
        local key = heap[1]
        local lk, ls = heap[n], score[n]
        heap[n], score[n] = nil, nil; n = n - 1
        if n > 0 then
            local i = 1
            while true do
                local c = i * 2
                if c > n then break end
                if c < n and score[c + 1] < score[c] then c = c + 1 end
                if score[c] >= ls then break end
                heap[i], score[i] = heap[c], score[c]; i = c
            end
            heap[i], score[i] = lk, ls
        end
        if key == g then break end
        if not done[key] then
            done[key] = true
            seen = seen + 1
            if slice and seen % slice == 0 then coroutine.yield() end
            local x, h, z, c0 = px[key], ph[key], pz[key], cost[key]
            for _, L in ipairs(self:links(key)) do
                local k = L[1]
                if not done[k] then
                    local nx, nh, nz
                    if k == g then nx, nh, nz = gx, gh, gz
                    else                                       -- where on the doorway: the nearest place to where we come from, pulled to its middle
                        nx, nh, nz = (L[2] + L[5]) / 2, (L[3] + L[6]) / 2, (L[4] + L[7]) / 2
                        local ex, ez = L[5] - L[2], L[7] - L[4]
                        local l = ex * ex + ez * ez
                        if l > 4 then
                            local f = max(0.1, min(0.9, ((x - L[2]) * ex + (z - L[4]) * ez) / l))
                            nx, nh, nz = L[2] + ex * f, L[3] + (L[6] - L[3]) * f, L[4] + ez * f
                        end
                    end
                    local c = c0 + sqrt((nx - x) ^ 2 + (nh - h) ^ 2 + (nz - z) ^ 2) + (L[8] or 0)
                    if c < (cost[k] or huge) then
                        cost[k], prev[k], door[k], px[k], ph[k], pz[k] = c, key, L, nx, nh, nz
                        local f = c + sqrt((nx - gx) ^ 2 + (nh - gh) ^ 2 + (nz - gz) ^ 2)
                        n = n + 1
                        local i = n
                        while i > 1 do
                            local p = floor(i / 2)
                            if score[p] <= f then break end
                            heap[i], score[i] = heap[p], score[p]; i = p
                        end
                        heap[i], score[i] = k, f
                    end
                end
            end
        end
    end
    if s ~= g and not prev[g] then return nil, 'no way to walk there from here', nil, nil, done end
    local goal, start = { gx, gh, gz }, { sx, sh, sz }
    local back, k = {}, g
    while k ~= s do back[#back + 1] = door[k]; k = prev[k] end
    local ports = { { start, start } }
    local climb
    for i = #back, 1, -1 do
        local L = back[i]
        climb = climb or L[9]
        ports[#ports + 1] = { { L[2], L[3], L[4] }, { L[5], L[6], L[7] } }
    end
    ports[#ports + 1] = { goal, goal }
    if #ports > 2 then                                         -- which end is left depends on how the mesh was wound: look at one doorway
        local a = ports[2]
        local P = self:poly(s)
        local mx, mz = 0, 0
        for i = 0, P.n - 1 do mx, mz = mx + P.x[i] / P.n, mz + P.z[i] / P.n end
        if cross(mx, mz, a[1][1], a[1][3], a[2][1], a[2][3]) < 0 then
            for i = 2, #ports - 1 do ports[i][1], ports[i][2] = ports[i][2], ports[i][1] end
        end
    end
    local pts, len = pull(ports), 0
    local out = {}
    for i, p in ipairs(pts) do
        out[i] = { x = p[1], y = -p[3], h = -p[2] }
        if i > 1 then len = len + sqrt((p[1] - pts[i - 1][1]) ^ 2 + (p[2] - pts[i - 1][2]) ^ 2 + (p[3] - pts[i - 1][3]) ^ 2) end
    end
    out.climb = climb
    return out, len, seen, cost[g]
end

return N
