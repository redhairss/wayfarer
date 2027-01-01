--[[
Wayfarer - core/guide.lua
The quest arrow: where the guided quest wants you to go, and which way that is on the screen.

  Target:  a quest not started yet -> the NPC who gives it.
           in progress -> the NPC named in the step you're on (the first one that is in this zone, else the first
           named), else a zone named in the step ("head to ..."), else the NPC who gave it.
  Place:   the NPC's live position when the NPC is loaded near you, else where LandSandBoat puts them (npc_positions).
  Facing:  VanaCore's camera (vana.world.camera: the game's own view, Direct3D axes, the height second), else your
           character's facing.
  Marker:  VanaCore's ring and column of light on the ground (vana.world.marks) and a name tag over the NPC
           (vana.world.to_screen).

`vana` is VanaCore's API, a global in every addon. It is only named in this file: VanaCore treats an addon whose main
file says "vana." as a VanaCore addon (docs/addons/13-ashita-and-windower.md).
]]

local db = require('core.db')

local G = {}

G.target = nil           -- { key, label, npc, zone_id, zone, x, y, z, live, kind = 'npc' | 'zone' }
G.dist = nil
G.angle = nil            -- radians, 0 = straight ahead on the screen, clockwise
G.facing_from = 'none'   -- 'camera', 'character' or 'none' (for /way guide debug)
G.why = ''

local V = rawget(_G, 'vana')

-----------------------------------
-- names in a step's text
-----------------------------------
local function words(s)
    s = tostring(s or ''):lower():gsub("[%'%.]", ''):gsub('[^%w]+', ' ')
    return ' ' .. s .. ' '
end

local npc_index = nil    -- { { w = ' name ', name = 'Name' }, ... } longest first
local zone_index = nil   -- { { w = ' zone name ', id = n }, ... }

local name_of = nil               -- zone id -> name
local function build_index(zone_name_of)
    name_of = zone_name_of
    npc_index = {}
    for _, n in ipairs(db.npc_names or {}) do
        local w = words(n)
        if #w >= 6 then                                         -- (4 letters at least: no "Ana" inside every step)
            npc_index[#npc_index + 1] = { w = w, name = n }
        end
    end
    table.sort(npc_index, function(a, b) return #a.w > #b.w end)
    zone_index = {}
    for id = 0, 300 do
        local name = zone_name_of(id)
        if name and #name >= 5 then
            zone_index[#zone_index + 1] = { w = words(name), id = id, name = name }
        end
    end
    table.sort(zone_index, function(a, b) return #a.w > #b.w end)
end

function G.reset_index()
    npc_index, zone_index = nil, nil
end

-- the NPCs a text names, in the order they're named
local function npcs_in(text)
    local t = words(text)
    local found = {}
    for _, n in ipairs(npc_index) do
        local at = t:find(n.w, 1, true)
        if at then
            found[#found + 1] = { name = n.name, at = at }
            t = t:sub(1, at) .. string.rep('#', #n.w - 2) .. t:sub(at + #n.w - 1)   -- (a shorter name inside it can't match too)
        end
    end
    table.sort(found, function(a, b) return a.at < b.at end)
    return found
end

-- a step of our own that leads to a spot without a name (a ???, a door): cdata/walkthroughs.lua
local function spot_target(e, step, zone_name_of)
    local p = db.step_spot and db.step_spot[step] or (db.auto_spot and db.auto_spot[e.key] or {})[step]
    return p and p[2] and { key = e.key, label = e.name, npc = p[5] or step:find('???', 1, true) and '???' or 'this spot', zone_id = p[1], zone = zone_name_of(p[1]) or '?',
                   x = p[2], y = p[3], z = p[4], kind = 'npc', why = 'step', fixed = true } or nil
end

-- a step that only says what to do: the area the quest goes on in (cdata/spots.lua)
local function area_target(e, step, zone_name_of)
    local p = (db.auto_spot and db.auto_spot[e.key] or {})[step]
    return p and not p[2] and { key = e.key, label = e.name, zone_id = p[1], zone = zone_name_of(p[1]) or '?', kind = 'zone', why = 'step' } or nil
end

local function zone_in(text)
    local t = words(text)
    for _, z in ipairs(zone_index) do
        if t:find(z.w, 1, true) then
            return z
        end
    end
    return nil
end

-- where an NPC stands: in this zone if they're here, else in the zone the quest or step names, else their only place
-- (an NPC in many zones with no zone named is no help)
local function spots_for(name)
    local spots = db.npc_pos[db.norm(name)]
    if spots == nil then                                       -- "Gentle Tiger (S)", "Waoud/Raubahn", "Joulet or Gallijaux"
        local bare = tostring(name):gsub('%s*%b()', '')
        spots = db.npc_pos[db.norm(bare)]
        if spots == nil then
            for part in (bare .. '/'):gsub('%s+or%s+', '/'):gsub('%s*[,&]%s*', '/'):gmatch('([^/]+)/') do
                spots = db.npc_pos[db.norm(part:match('^%s*(.-)%s*$'))]
                if spots then
                    return spots, part:match('^%s*(.-)%s*$')
                end
            end
        end
    end
    return spots, name
end

local function spot_of(name, here, prefer)
    local spots, real = spots_for(name)
    if spots == nil then
        return nil
    end
    for _, want in ipairs({ here or false, prefer or false }) do      -- (false: a nil would end the list)
        for _, p in ipairs(spots) do
            if want and p[1] == want then
                return p, real
            end
        end
    end
    local now = {}                                             -- (the same person in the past or in Abyssea comes last)
    for _, p in ipairs(spots) do
        local z = name_of and name_of(p[1]) or ''
        if not z:find('Abyssea', 1, true) and not z:find('[S]', 1, true) then now[#now + 1] = p end
    end
    if #now == 0 then now = spots end
    return (#now <= 2) and now[1] or nil, real
end

-----------------------------------
-- the target
-----------------------------------
function G.resolve(e, status, ticks, ctx, zone_name_of)
    if npc_index == nil then
        build_index(zone_name_of)
    end
    local here = ctx.zone_id
    local home = e.zone and db.zone_ids[db.znorm(e.zone)] or nil     -- (the zone the quest starts in)
    local function npc_target(name, why, prefer, meant)        -- (meant: the area this step is about, core/where.lua)
        local p, real = spot_of(name, meant or here, meant or prefer or home)
        if p == nil then
            return nil
        end
        return { key = e.key, label = e.name, npc = real, zone_id = p[1], zone = zone_name_of(p[1]) or '?',
                 x = p[2], y = p[3], z = p[4], kind = 'npc', why = why }
    end

    if status == db.DONE then
        return nil, 'completed'
    end
    if status ~= db.ACTIVE then
        if e.npc and e.npc ~= '' then
            local t = npc_target(e.npc, 'start')
            if t then
                return t
            end
        end
        if e.kind == 'quest' then
            return nil, 'no place known for ' .. tostring(e.npc or 'its NPC')
        end
    end
    local _, step = db.current_step(e, ticks)
    if step then
        local spot = spot_target(e, step, zone_name_of)
        if spot then return spot end
        local named = npcs_in(step)
        local z, who = zone_in(step), db.step_who and db.step_who[step] or {}
        for _, n in ipairs(named) do                           -- someone named here, in this zone
            local p, meant = spot_of(n.name, here, nil), who[db.norm(n.name)]
            if p and p[1] == here and (meant == nil or meant == here) then
                return npc_target(n.name, 'step', here)
            end
        end
        for _, n in ipairs(named) do
            local t = npc_target(n.name, 'step', z and z.id or home, who[db.norm(n.name)])
            if t then
                return t
            end
        end
        if z and z.id ~= here then
            return { key = e.key, label = e.name, zone_id = z.id, zone = z.name, kind = 'zone', why = 'step' }
        end
        local area = z == nil and area_target(e, step, zone_name_of) or nil      -- (not back to whoever gave the quest)
        if area and area.zone_id ~= here then return area elseif area then return nil, 'this step names no place' end
    end
    if e.npc and e.npc ~= '' then
        local t = npc_target(e.npc, 'start')
        if t then
            return t
        end
    end
    return nil, step and 'this step names no place' or 'no steps or place known'
end

-- the place of a step (nil: the NPC who gives the quest), wherever you are now: for the run (core/plan.lua)
function G.place_of(e, step, zone_name_of)
    G.ensure(zone_name_of)
    local home = e.zone and db.zone_ids[db.znorm(e.zone)] or nil
    local function npc(name, prefer)
        local p, real = spot_of(name, nil, prefer or home)
        if p == nil then return nil end
        return { key = e.key, label = e.name, npc = real, zone_id = p[1], zone = zone_name_of(p[1]) or '?',
                 x = p[2], y = p[3], z = p[4], kind = 'npc', why = step and 'step' or 'start' }
    end
    if step == nil then
        local t = e.npc and e.npc ~= '' and npc(e.npc) or nil
        if t == nil and e.own then                             -- (it starts at a door or on entering a zone: where the first steps lead)
            for i = 1, math.min(2, #e.steps) do
                t = t or G.place_of(e, e.steps[i], zone_name_of)
            end
            if t then t.why = 'start' end
        end
        return t
    end
    local spot = spot_target(e, step, zone_name_of)
    if spot then return spot end
    local z, who = zone_in(step), db.step_who and db.step_who[step] or {}
    for _, n in ipairs(npcs_in(step)) do
        local t = npc(n.name, who[db.norm(n.name)] or z and z.id)
        if t then return t end
    end
    return z and { key = e.key, label = e.name, zone_id = z.id, zone = z.name, kind = 'zone', why = 'step' } or area_target(e, step, zone_name_of)
end

-- for the auto-tick: the names and the zone a step names
function G.ensure(zone_name_of)
    if npc_index == nil then
        build_index(zone_name_of)
    end
end

function G.npcs_in(text)
    return npcs_in(text)
end

function G.zone_in(text)
    return zone_in(text)
end

-----------------------------------
-- the game
-----------------------------------
local live_cache = { name = nil, t = 0, x = nil }

-- the NPC's own position when the game has them loaded near you (checked once a second)
local function live_pos(name)
    local now = os.clock()
    if live_cache.name == name and now - live_cache.t < 1 then
        return live_cache.x, live_cache.y, live_cache.z
    end
    live_cache = { name = name, t = now }
    pcall(function()
        local ent = AshitaCore:GetMemoryManager():GetEntity()
        for i = 0, 1023 do
            if ent:GetRawEntity(i) ~= nil and ent:GetName(i) == name then
                live_cache.x, live_cache.y, live_cache.z = ent:GetLocalPositionX(i), ent:GetLocalPositionY(i), ent:GetLocalPositionZ(i)
                return
            end
        end
    end)
    return live_cache.x, live_cache.y, live_cache.z
end

-- camera space: the view in Direct3D order and axes (x, height, y), rows of 4, flat
local function eye_space(view, x, y, z)
    local wx, wy, wz = x, z, y
    local ex = wx * view[1] + wy * view[5] + wz * view[9] + view[13]
    local ez = wx * view[3] + wy * view[7] + wz * view[11] + view[15]
    return ex, ez
end

local function camera()
    if V == nil or type(V.world) ~= 'table' or type(V.world.camera) ~= 'function' then
        return nil
    end
    local ok, c = pcall(V.world.camera)
    if ok and type(c) == 'table' and c.valid ~= false and type(c.view) == 'table' and #c.view >= 16 then
        return c
    end
    return nil
end

-- each frame: distance and the arrow's turn
function G.update(t, ctx, aim)
    G.target, G.dist, G.angle = t, nil, nil
    if t == nil or t.kind ~= 'npc' or t.zone_id ~= ctx.zone_id or ctx.x == nil then
        return
    end
    local lx, ly, lz
    if not t.fixed then lx, ly, lz = live_pos(t.npc) end        -- (an exit isn't anybody)
    if lx then
        t.x, t.y, t.z, t.live = lx, ly, lz, true
    end
    local dx, dy = t.x - ctx.x, t.y - ctx.y
    G.dist = math.sqrt(dx * dx + dy * dy)
    local ax, ay, az = t.x, t.y, t.z
    if aim and G.dist > 6 then                                  -- the arrow turns the way the line on the ground goes
        ax, ay, az = aim.x, aim.y, aim.h
        dx, dy = ax - ctx.x, ay - ctx.y
    end

    local c = camera()
    if c then
        local ex, ez = eye_space(c.view, ax, ay, az or ctx.z or 0)
        local px, pz = eye_space(c.view, ctx.x, ctx.y, ctx.z or 0)
        local ahead = (pz < 0) and -1 or 1                     -- (you are in front of the camera: that says which way is ahead)
        G.angle = math.atan2(ex - px, (ez - pz) * ahead)
        G.facing_from = 'camera'
        return
    end
    if ctx.yaw then                                            -- the game's yaw: 0 east, clockwise seen from above (facing a
        G.angle = -(math.atan2(dy, dx) + ctx.yaw)              --  point is yaw = -atan2(dy, dx)); the arrow turns clockwise
        G.facing_from = 'character'
        return
    end
    G.facing_from = 'none'
end

-----------------------------------
-- the marker in the world
-----------------------------------
local mark_key = nil

function G.mark(t, show, color)
    local key = (show and t and t.kind == 'npc') and string.format('%s|%.1f|%.1f', t.npc, t.x, t.y) or nil
    if key == mark_key then
        return
    end
    mark_key = key
    if V == nil or type(V.world) ~= 'table' or type(V.world.marks) ~= 'function' then
        return
    end
    pcall(function()
        if key == nil then
            V.world.marks(nil)
        else
            V.world.marks({ { x = t.x, y = t.y, z = t.z or 0, radius = 1.4, color = color, strength = 1.0,
                              shape = 'round', height = 7 } })
        end
    end)
end

-- the point over the NPC's head on the screen, or nil
function G.to_screen(t)
    if V == nil or type(V.world) ~= 'table' or type(V.world.to_screen) ~= 'function' then
        return nil
    end
    local ok, sx, sy = pcall(V.world.to_screen, t.x, t.y, (t.z or 0) - 2.6)   -- (the height grows downward: up is minus)
    if ok and tonumber(sx) and tonumber(sy) then
        return sx, sy
    end
    return nil
end

function G.has_vana()
    return V ~= nil
end

return G
