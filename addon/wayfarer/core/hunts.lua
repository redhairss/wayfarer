--[[
Wayfarer - core/hunts.lua
The notorious monsters you call with an item (cdata/hunts.lua): what each one takes, what it drops and where its ???
is. One of them can be the arrow's target; it goes before the quests until you stop it.
]]
local bag = require('core.bag')

local H = { groups = {}, by_name = {}, by_norm = {} }
local ok, data = pcall(require, 'cdata.hunts')
for _, g in ipairs(ok and type(data) == 'table' and data or {}) do
    local group = { title = g.title, tag = g.tag, list = {} }
    for _, m in ipairs(g) do
        local h = { name = m[1], zone_id = m[2], gear = m[3], items = m.items, spots = m.spots, drops = m.drops or {}, group = g.title, tag = g.tag }
        group.list[#group.list + 1], H.by_name[h.name] = h, h
        H.by_norm[require('core.db').norm(h.name)] = h
    end
    H.groups[#H.groups + 1] = group
end

-- a drop's name as the game writes it ("lock of siren's hair"), or the one in our list
local long, SMALL = {}, { of = true, the = true, ['in'] = true, de = true }
function H.drop_name(d)
    if long[d[2]] == nil then
        local ok2, s = pcall(function() return AshitaCore:GetResourceManager():GetItemById(d[2]).LogNameSingular[1] end)
        if not ok2 or type(s) ~= 'string' or #s < 3 or s:find('[^\32-\126]') then s = d[1] end
        s = s:gsub("[%a'][%w'%-]*", function(w) return SMALL[w] and w or w:gsub('^%l', string.upper) end)
        long[d[2]] = (s:gsub('^%l', string.upper))
    end
    return long[d[2]]
end

-- 100 -> "Always", 33.14 -> "33%", 0.1 -> "0.1%"
function H.chance(d)
    if d[3] >= 99.95 then return 'Always' end
    return d[3] < 1 and string.format('%.1f%%', d[3]) or string.format('%d%%', math.floor(d[3] + 0.5))
end

-- the groups to show: those that hold every word searched for (monster, gear, item or zone)
function H.rows(search, all_eras, zone_name_of)
    local out, by_title = {}, {}
    search = bag.plain(search)
    for _, g in ipairs(H.groups) do
        if all_eras or g.tag ~= 'WOTG' then
            for _, h in ipairs(g.list) do
                local fits = true
                if search ~= '' then
                    local all = { h.name, h.gear, h.group, zone_name_of(h.zone_id) or '' }
                    for _, i in ipairs(h.items) do all[#all + 1] = i[1] end
                    for _, d in ipairs(h.drops) do all[#all + 1] = H.drop_name(d) end
                    local text = bag.plain(table.concat(all, ' '))
                    for w in search:gmatch('%S+') do fits = fits and text:find(w, 1, true) ~= nil end
                end
                if fits then
                    local into = by_title[g.title]
                    if into == nil then
                        into = { title = g.title, list = {} }
                        by_title[g.title], out[#out + 1] = into, into
                    end
                    into.list[#into.list + 1] = h
                end
            end
        end
    end
    return out
end

-- do you carry everything it takes?
function H.ready(h)
    for _, i in ipairs(h.items) do if bag.have_id(i[2]) < i[3] then return false end end
    return true
end

function H.current(cfg)
    return cfg.guide_on and H.by_name[cfg.hunt or ''] or nil
end

function H.spot(cfg, h)
    return math.max(1, math.min(#h.spots, tonumber(cfg.hunt_spot) or 1))
end

-- what the arrow and the line go to (as core/guide.lua makes them)
function H.target(cfg, h, zone_name_of)
    local p = h.spots[H.spot(cfg, h)]
    return { key = 'hunt:' .. h.name, label = h.name, npc = h.name == 'Bugbear Matman' and 'Moblin Showman' or '???', zone_id = h.zone_id,
             zone = zone_name_of(h.zone_id) or '?', x = p[1], y = p[2], z = p[3], kind = 'npc', why = 'hunt', fixed = true }
end

function H.follow(cfg, name)
    cfg.hunt, cfg.hunt_spot, cfg.guide_on, cfg.run_on = name, 1, true, false
end

function H.stop(cfg)
    cfg.hunt, cfg.hunt_spot = '', 1
end

function H.next_spot(cfg)
    local h = H.by_name[cfg.hunt or '']
    if h then cfg.hunt_spot = H.spot(cfg, h) % #h.spots + 1 end
end

return H
