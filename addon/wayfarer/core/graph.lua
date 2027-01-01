--[[
Wayfarer - core/graph.lua
The ways between zones (cdata/routes.lua): zone lines to walk through, ships and airships, Home Points, Survival Guides and
the White Mage's teleports. Costs are in yalms: a ship counts as the yalms you'd walk in the time it takes.

  back(goal)      what every way out costs to a place, so the best one from where you stand can be picked (core/route.lua)
  from(place)     what every zone costs from a place (core/plan.lua, core/suggest.lua)

A ship needs its pass; a crystal needs to be one you've registered (learned when you use any Home Point or Survival Guide:
the game says then which ones you have); a spell needs you to know it, at the level, with its gate crystal.
]]
local S = require('core.style')
local bag = require('core.bag')
local SEP = package.config:sub(1, 1)

local G = {}
G.cfg = nil                                                    -- the settings (wayfarer.lua)
G.HOME, G.GUIDE, G.SPELL = 1000, 1001, 1002
local LINE = 30                                                -- what a zone line costs on top of the walk
local data, nodes, by_zone, into
local function far(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
G.far = far

function G.data()
    if data == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'routes.lua')
        data = (ok and type(d) == 'table') and d or { nav = {}, exits = {} }
        nodes, by_zone, into = {}, {}, {}
        for z, l in pairs(data.exits) do
            for i, e in ipairs(l) do
                local n = { z = z, i = i, e = e, to = e[1], kind = e[9] }
                nodes[#nodes + 1] = n
                by_zone[z] = by_zone[z] or {}; by_zone[z][i] = n
                into[n.to] = into[n.to] or {}; table.insert(into[n.to], n)
            end
        end
        -- a way out of ground nothing leads to, bridges and all (a teleporter does): it counts as reachable, by a guess at the distance
        local okb, b = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'bridges.lua')
        G.bridges = okb and type(b) == 'table' and b or {}
        local apart = G.bridges.apart or {}
        for _, n in ipairs(nodes) do
            local reached = n.z >= 1000
            for _, a in ipairs(into[n.z] or {}) do
                if a.z ~= n.to and a.z < 1000 and a.kind == nil and a.e[8] and (a.e[8][n.i] or -1) >= 0 then reached = true break end
            end
            n.loose = not reached and (not okb or apart[G.id(n)] == true)
        end
    end
    return data
end

-----------------------------------
-- which ways you can take
-----------------------------------
-- the Home Points / Survival Guides you have, kept as "a,b,c,d" (four masks of 32)
local masks = {}
local function registered(hub, index)
    local text = G.cfg and G.cfg.crystals and G.cfg.crystals[hub == G.HOME and 'home' or 'guide']
    if type(text) ~= 'string' or type(index) ~= 'number' then return false end
    local m = masks[text]
    if m == nil then
        m = {}
        for n in text:gmatch('%-?%d+') do m[#m + 1] = tonumber(n) end
        masks[text] = m
    end
    return bit.band(m[math.floor(index / 32) + 1] or 0, bit.lshift(1, index % 32)) ~= 0
end

function G.knows_crystals(hub)
    local c = G.cfg and G.cfg.crystals
    return c ~= nil and c[hub == G.GUIDE and 'guide' or 'home'] ~= nil
end

-- what the ways depend on besides where you are: a new Home Point or a changed setting means a new way
function G.signature()
    local c = G.cfg or {}
    local k = c.crystals or {}
    return table.concat({ tostring(c.go_ships), tostring(c.go_crystals), tostring(c.go_spells), tostring(k.home), tostring(k.guide) }, ';')
end

local function i32(data_, off)
    local a, b, c, d = data_:byte(off + 1, off + 4)
    local v = a + b * 256 + c * 65536 + d * 16777216
    return v >= 2147483648 and v - 4294967296 or v
end

-- a Home Point's or Survival Guide's window (packet 0x034): its numbers say which ones you've registered
function G.packet(id, packet)
    if id ~= 0x034 or #packet < 0x30 or G.cfg == nil then return false end
    local event = packet:byte(0x2D) + packet:byte(0x2E) * 256
    local key, first
    if event >= 8700 and event <= 8704 and i32(packet, 8) == 1 then key, first = 'home', 1
    elseif event == 8500 then key, first = 'guide', 3 end
    if key == nil then return false end
    local m = {}
    for i = 0, 3 do m[#m + 1] = i32(packet, 8 + (first + i) * 4) end
    local text = table.concat(m, ',')
    G.cfg.crystals = G.cfg.crystals or {}
    if G.cfg.crystals[key] == text then return false end
    local was = G.cfg.crystals[key] ~= nil
    G.cfg.crystals[key] = text
    return true, not was and key or nil
end

local function spell_ready(need, ctx)
    local spell, level, crystal = tostring(need):match('^(%d+)|(%d+)|(.+)$')
    if spell == nil then return false end
    local main = ctx.job == 3 and (ctx.level or 0) or 0        -- (3: White Mage)
    local sub = ctx.sub == 3 and (ctx.sublevel or 0) or 0
    if math.max(main, sub) < tonumber(level) then return false end
    local ok, knows = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():HasSpell(tonumber(spell)) end)
    return ok and knows == true and bag.has_key(crystal) == true
end

local function usable(n, ctx)
    local cfg, kind = G.cfg or {}, n.kind
    if kind == nil then return true end
    if kind == 'ship' then
        if cfg.go_ships == false then return false end
        return n.e[12] == '' or bag.has_key(n.e[12]) ~= false  -- (nil: not known yet, so it's offered)
    elseif kind == 'crystal' then
        if cfg.go_crystals == false then return false end
        if n.z >= 1000 then return registered(n.z, n.e[12]) end
        return G.knows_crystals(n.to)
    elseif kind == 'spell' then
        return cfg.go_spells ~= false and spell_ready(n.e[12], ctx)
    end
    return false
end

local stamp = 0
local function mark_usable(ctx)
    stamp = stamp + 1
    for _, n in ipairs(nodes) do
        n.d, n.hops, n.done, n.next = nil, nil, nil, nil
        n.ok = usable(n, ctx)
    end
end

-----------------------------------
-- a heap and the two searches
-----------------------------------
local function push(h, n, d)
    local i = #h + 1
    while i > 1 do
        local p = math.floor(i / 2)
        if h[p][1] <= d then break end
        h[i] = h[p]; i = p
    end
    h[i] = { d, n }
end
local function pop(h)
    local top, last = h[1], h[#h]
    h[#h] = nil
    local size = #h
    if size > 0 then
        local i = 1
        while true do
            local c = i * 2
            if c > size then break end
            if c < size and h[c + 1][1] < h[c][1] then c = c + 1 end
            if h[c][1] >= last[1] then break end
            h[i] = h[c]; i = c
        end
        h[i] = last
    end
    return top
end


local function extra(n) return n.kind and (n.e[11] or 0) or 0 end
local function walk(from, b)                                   -- from where `from` lands you to the way out `b`
    if b.z >= 1000 then return 0 end
    local d = from.e[8] and from.e[8][b.i] or -1
    if d < 0 and G.guess then d = G.far(from.e[5], from.e[6], b.e[2], b.e[3]) * 1.5 + 3000 end
    if d < 0 and b.loose then d = G.far(from.e[5], from.e[6], b.e[2], b.e[3]) * 1.5 + 300 end
    return d
end
local function round_dungeon(zone, goal)                       -- (round a dungeon, unless it's that or nothing)
    return (data.dungeon or {})[zone] and zone ~= goal and 2500 or 0
end

-- The ways into a zone that don't lead to a place in it, by "from:number" (cdata/ways_in.lua, tools/build_ways_in.lua); nil: nothing is known against any
local ways
function G.not_in(zone, x, y, h)
    if ways == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'ways_in.lua')
        ways = ok and type(d) == 'table' and d or {}
    end
    local best, at = 4, nil
    for _, p in ipairs(x and ways[zone] or {}) do
        local d = far(p[1], p[2], x, y) + math.abs(p[3] - (h or p[3])) * 0.3
        if d < best then best, at = d, p end
    end
    if at == nil then return nil end
    local no = {}
    for k in ways[zone].no[at[4]]:gmatch('%S+') do no[k] = true end
    return no
end
function G.into(zone) G.data(); return into[zone] or {} end
function G.id(n) return n.z .. ':' .. n.i end

-- { [node] = { d, hops } } to a place: only what's needed, as a list per zone
-- `no`: the ways in that don't lead there (not_in). Then the way may also leave the zone itself and come back in elsewhere
function G.back(zone, x, y, ctx, no)
    G.data()
    mark_usable(ctx)
    local h = {}
    for _, n in ipairs(into[zone] or {}) do
        if n.ok and not (no and no[G.id(n)]) then
            n.d, n.hops = LINE + extra(n) + (x and far(n.e[5], n.e[6], x, y) or 0), 1
            push(h, n, n.d)
        end
    end
    while #h > 0 do
        local t = pop(h)
        local b = t[2]
        if not b.done then
            b.done = true
            for _, n in ipairs(into[b.z] or {}) do
                if n.ok and not n.done and (no or n.z ~= zone) then
                    local w = walk(n, b)
                    if w >= 0 then
                        local d = b.d + w + LINE + extra(n) + round_dungeon(b.z, zone)
                        if n.d == nil or d < n.d then
                            n.d, n.hops, n.next = d, b.hops + (b.z < 1000 and 1 or 0), b
                            push(h, n, d)
                        end
                    end
                end
            end
        end
    end
    return by_zone
end

-- the ways out of `here` that lead to a place, best first: { exit, hops, d, kind, name, then_to }
-- (when the walking maps know no way at all, one with a guess in it is still better than none)
function G.exits_to(here, x0, y0, zone, x, y, ctx, no)
    local l = G.sure_exits(here, x0, y0, zone, x, y, ctx, no)
    if #l == 0 and not no then
        G.guess = true
        local ok, r = pcall(G.sure_exits, here, x0, y0, zone, x, y, ctx)
        G.guess = nil
        if ok then l = r end
    end
    return l
end
function G.sure_exits(here, x0, y0, zone, x, y, ctx, no)
    G.back(zone, x, y, ctx, no)
    local out = {}
    for _, n in ipairs(by_zone[here] or {}) do
        if n.d then
            local after = n
            while after and after.to >= 1000 do after = after.next end      -- (into the crystals: where you come out)
            out[#out + 1] = { exit = n.e, kind = n.kind, name = n.e[10], hops = n.hops, d = n.d + far(x0, y0, n.e[2], n.e[3]),
                              node = n, to = after and after.to or n.to, out = (n.to >= 1000 and n.next) and n.next.e[10] or nil }
        end
    end
    for _, n in ipairs(by_zone[G.SPELL] or {}) do              -- (cast where you stand)
        if n.d then out[#out + 1] = { exit = n.e, kind = 'spell', name = n.e[10], hops = n.hops, d = n.d, to = n.to, node = n } end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- the zones a way goes through after `here`: { zone, kind, name } each
function G.chain(n)
    local out = {}
    while n and #out < 30 do
        if n.to < 1000 then out[#out + 1] = { n.to, n.kind, n.e[10] } end
        n = n.next
    end
    return out
end

-- the cost from a place to any other: returns cost(zone, x, y) -> yalms or nil
function G.from(here, x0, y0, ctx)
    G.data()
    mark_usable(ctx)
    local h, best = {}, {}
    local function reach(n, d)
        if n.ok and (n.d == nil or d < n.d) then n.d = d; push(h, n, d) end
    end
    for _, n in ipairs(by_zone[here] or {}) do reach(n, (x0 and far(x0, y0, n.e[2], n.e[3]) or 200) + LINE + extra(n)) end
    for _, n in ipairs(by_zone[G.SPELL] or {}) do reach(n, LINE + extra(n)) end
    while #h > 0 do                                            -- (n.d: the cost of having gone through n)
        local b = pop(h)[2]
        if not b.done then
            b.done = true
            if b.to < 1000 then
                best[b.to] = best[b.to] or {}
                table.insert(best[b.to], { b.d, b.e[5], b.e[6] })
            end
            for _, n in ipairs(by_zone[b.to] or {}) do
                local w = walk(b, n)
                if w >= 0 and not n.done then reach(n, b.d + w + LINE + extra(n) + round_dungeon(b.to, here)) end
            end
        end
    end
    return function(zone, x, y)
        if zone == here then return (x and x0) and far(x0, y0, x, y) or 0 end
        local c
        for _, a in ipairs(best[zone] or {}) do
            local d = a[1] + (x and far(a[2], a[3], x, y) or 0)
            if c == nil or d < c then c = d end
        end
        return c
    end
end

-- you're on one of the ships
function G.aboard(zone_name)
    local n = tostring(zone_name or '')
    return n:find('[Aa]irship') ~= nil or n:find('^Ship bound') ~= nil or n:find('sea route', 1, true) ~= nil
end

return G
