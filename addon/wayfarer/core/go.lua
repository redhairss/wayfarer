--[[
Wayfarer - core/go.lua
/way go: the arrow to anyone, any zone or any monster's area, with or without a quest. It goes before the hunt and the quests, and
ends by itself when you are there.
]]
local db = require('core.db')
local guide = require('core.guide')
local sources = require('core.sources')

local G = { on = nil }                                         -- on: the target, as core/guide.lua makes them
local there = nil

function G.start(cfg, p, zone_name_of)
    G.on = { key = 'go', label = p.name, npc = p.name, zone_id = p.zone_id, zone = zone_name_of(p.zone_id) or '?', x = p.x, y = p.y, z = p.z,
             kind = p.x and 'npc' or 'zone', why = 'go', fixed = p.kind == 'monster' or p.kind == 'place', quest = p.quest, area = p.kind == 'monster' }
    G.was_on = cfg.guide_on                                    -- (the arrow may be off for quests: off again afterwards)
    cfg.guide_on, there = true, nil
    G.version = (G.version or 0) + 1
end

function G.stop(cfg)
    if G.on == nil then return end
    if G.was_on == false then cfg.guide_on = false end
    G.on, there = nil, nil
end

-- each frame while it leads: true once you have arrived
function G.arrived(ctx, dist)
    local t = G.on
    if t == nil or ctx.zone_id ~= t.zone_id then there = nil; return false end
    if t.kind == 'zone' then return true end
    if dist == nil or dist > (t.area and 25 or 5) then there = nil; return false end
    there = there or os.clock()
    return os.clock() - there > 3
end

-- who and what fits these words, the best first: { { name, zone_id, x, y, z, kind = 'person' | 'zone' | 'monster' }, ... }
function G.find(text, here, zone_name_of, most)
    local want = db.norm(text)
    if #want < 2 then return {} end
    guide.ensure(zone_name_of)
    local out, seen = {}, {}
    local KIND = { person = 0, zone = 1, monster = 2 }
    local function take(p)
        local n = db.norm(p.name)
        local at = n:find(want, 1, true)
        if at == nil then return end
        local id = n .. '|' .. tostring(p.zone_id)
        if seen[id] then return end
        seen[id] = true
        p.rank = (n == want and 0 or at == 1 and 10 or 20) + KIND[p.kind] * 2 + (p.zone_id == here and 0 or 1)
        out[#out + 1] = p
    end
    for _, name in ipairs(db.npc_names or {}) do
        for _, s in ipairs(db.norm(name):find(want, 1, true) and db.npc_pos[db.norm(name)] or {}) do
            local z = zone_name_of(s[1]) or ''
            if sources.cfg.all_eras or not (z:find('[S]', 1, true) or z:find('Abyssea', 1, true)) then
                take({ name = name, zone_id = s[1], x = s[2], y = s[3], z = s[4], kind = 'person' })
            end
        end
    end
    for id = 1, 300 do
        local z = zone_name_of(id)
        local no = z and (z:find(' bound ', 1, true) or z:find('Airship', 1, true) or z:find('[D]', 1, true) or z:find('Abyssea', 1, true)
            or (z:find('[S]', 1, true) and not sources.cfg.all_eras))
        if z and #z > 2 and not no then take({ name = z, zone_id = id, kind = 'zone' }) end
    end
    sources.everyone(take)
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if #a.name ~= #b.name then return #a.name < #b.name end
        if a.name ~= b.name then return a.name < b.name end
        return a.zone_id < b.zone_id
    end)
    while #out > (most or 8) do table.remove(out) end
    return out
end

return G
