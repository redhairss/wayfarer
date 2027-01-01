--[[
Wayfarer - core/db.lua
Every quest and mission Wayfarer knows, with its status for your character.

Where the details come from:
  1. The Journal addon's data files (Kxteel's Journal, quests and missions with NPCs, places, rewards and
     walkthrough steps), read where Journal is installed (addons\journal\data). Nothing is copied: without
     Journal installed this part is simply empty.
  2. cdata/server_quests.lua: every quest id the XI Forever server has, with the start zone and NPCs its script
     names (tools/build_server_quests.py). It fills in quests the Journal data has no entry for.
  3. cdata/walkthroughs.lua: Wayfarer's own walkthroughs, only for quests that have none in the Journal data.
     cdata/fuller.lua: its own steps in place of the Journal's, for those that leave something out.
]]

local state = require('core.state')
local SEP = package.config:sub(1, 1)

local DB = {}

DB.entries = {}          -- every entry, in list order
DB.by_key = {}           -- 'q:bastok:2' / 'm:cop:118' -> entry
DB.npc_pos = {}          -- lower-case NPC name -> { { zone, x, y, height }, ... }
DB.regions = {}          -- zone id -> region name
DB.zone_ids = {}         -- lower-case zone name -> zone id
DB.journal_found = false
DB.problems = {}

-- The lists in the left column. `era` = in the XI Forever era (base game, Zilart, Promathia, Aht Urhgan).
DB.MISSION_AREAS = {
    { key = 'sandoria', name = "San d'Oria",            banner = 'q_sandoria',    era = true, nation = 0 },
    { key = 'bastok',   name = 'Bastok',                banner = 'q_bastok',      era = true, nation = 1 },
    { key = 'windurst', name = 'Windurst',              banner = 'q_windurst',    era = true, nation = 2 },
    { key = 'zilart',   name = 'Rise of the Zilart',    banner = 'm_zilart',      era = true },
    { key = 'cop',      name = 'Chains of Promathia',   banner = 'm_cop',         era = true, linear = true },
    { key = 'toau',     name = 'Treasures of Aht Urhgan', banner = 'q_whitegate', era = true },
    { key = 'assault',  name = 'Assault',               banner = 'm_assault',     era = true },
    { key = 'wotg',     name = 'Wings of the Goddess',  banner = 'q_crystal_war' },
    { key = 'campaign', name = 'Campaign',              banner = 'q_crystal_war', linear = true },
}

DB.QUEST_AREAS = {
    { key = 'sandoria', cat = 'sandoria',    name = "San d'Oria",   banner = 'q_sandoria',    era = true },
    { key = 'bastok',   cat = 'bastok',      name = 'Bastok',       banner = 'q_bastok',      era = true },
    { key = 'windurst', cat = 'windurst',    name = 'Windurst',     banner = 'q_windurst',    era = true },
    { key = 'jeuno',    cat = 'jeuno',       name = 'Jeuno',        banner = 'q_jeuno',       era = true },
    { key = 'other',    cat = 'other',       name = 'Other Areas',  banner = 'q_other',       era = true },
    { key = 'outlands', cat = 'outlands',    name = 'Outlands',     banner = 'q_outlands',    era = true },
    { key = 'toau',     cat = 'whitegate',   name = 'Aht Urhgan',   banner = 'q_whitegate',   era = true },
    { key = 'wotg',     cat = 'crystal_war', name = 'Crystal War',  banner = 'q_crystal_war' },
}

local AREA_BY_KEY = { q = {}, m = {} }
for _, a in ipairs(DB.QUEST_AREAS) do AREA_BY_KEY.q[a.key] = a end
for _, a in ipairs(DB.MISSION_AREAS) do AREA_BY_KEY.m[a.key] = a end
function DB.area(kind, key)
    return AREA_BY_KEY[kind == 'mission' and 'm' or 'q'][key]
end

-----------------------------------
-- loading
-----------------------------------
local function norm(s)
    return (tostring(s or ''):lower():gsub("[%s'%.%-%[%]%(%)_]", ''))
end
DB.norm = norm

local function znorm(s)                                      -- (a zone: "The Sanctuary of Zi'Tah" and "Sanctuary of Zi'Tah" are one)
    return (norm(s):gsub('^the', ''))
end
DB.znorm = znorm

-- requires the Journal's own data modules with its folder first on the search path, then puts the path back
local function journal_require(dir, names)
    local saved_path, saved_cpath = package.path, package.cpath
    package.path = dir .. '?.lua;' .. dir .. '?' .. SEP .. 'init.lua;' .. saved_path
    local out = {}
    for _, name in ipairs(names) do
        local ok, mod = pcall(require, name)
        if ok then
            out[name] = mod
        else
            DB.problems[#DB.problems + 1] = name .. ': ' .. tostring(mod)
        end
    end
    package.path, package.cpath = saved_path, saved_cpath
    for k in pairs(package.loaded) do                     -- (the Journal's 'data.*' names stay out of our way)
        if type(k) == 'string' and k:sub(1, 5) == 'data.' then
            package.loaded[k] = nil
        end
    end
    return out
end

local function level_of(req)
    local n = tostring(req or ''):match('[Ll][Vv]%.?%s*(%d+)')
    return n and tonumber(n) or nil
end

local function index(e)                                      -- (worked out once: the lists and alerts compare them often)
    e.search = (e.name .. ' ' .. (e.npc or '') .. ' ' .. (e.zone or '') .. ' ' .. (e.reward or '')):lower()
    e.level = e.level or level_of(e.req)
    e.nzone, e.nnpc = znorm(e.zone), norm(e.npc)
    e.nprereq = (e.prereq and e.prereq ~= '') and norm(e.prereq) or nil
end

local function add(e)
    local key = (e.kind == 'mission' and 'm:' or 'q:') .. e.area .. ':' .. tostring(e.id)
    if e.id ~= nil and DB.by_key[key] then
        return DB.by_key[key]
    end
    e.key = e.id ~= nil and key or ((e.kind == 'mission' and 'm:' or 'q:') .. e.area .. ':' .. (e.jid or e.name))
    index(e)
    DB.entries[#DB.entries + 1] = e
    DB.by_key[e.key] = e
    return e
end

local function steps_of(v)
    local out = {}
    if type(v) == 'table' then
        for _, s in ipairs(v) do
            if type(s) == 'string' then
                out[#out + 1] = s
            elseif type(s) == 'table' and (s.text or s[1]) then
                out[#out + 1] = tostring(s.text or s[1])
            end
        end
    end
    return out
end

function DB.load(addon_path, install_path)
    DB.entries, DB.by_key, DB.problems = {}, {}, {}
    DB.npc_names, DB.npc_pos, DB.counted, DB.starts = {}, {}, nil, nil

    -- Journal sits beside Wayfarer (VanaCore keeps Ashita addons in addons\\ashita, plain Ashita in addons)
    local jdir, jf = nil, nil
    for _, d in ipairs({ addon_path .. '..' .. SEP .. 'journal' .. SEP,
                         install_path .. 'addons' .. SEP .. 'journal' .. SEP,
                         install_path .. 'addons' .. SEP .. 'ashita' .. SEP .. 'journal' .. SEP }) do
        jf = io.open(d .. 'data' .. SEP .. 'quests.lua', 'r')
        if jf then
            jdir = d
            break
        end
    end
    DB.journal_found = jf ~= nil
    if jf then
        jf:close()
        local mods = journal_require(jdir, { 'data.quests', 'data.missions', 'data.npc_positions', 'data.zone_regions' })

        local q = mods['data.quests'] and mods['data.quests'].QUESTS or {}
        for _, area in ipairs(DB.QUEST_AREAS) do
            for _, v in ipairs(q[area.cat] or {}) do
                add({
                    kind = 'quest', area = v.tracker_area or area.key, id = v.tracker_id, jid = v.id, name = v.name,
                    zone = v.zone, loc = v.loc, npc = v.npc, req = v.req, prereq = v.prereq, reward = v.reward,
                    items = v.items, steps = steps_of(v.steps), repeatable = v.repeatable, src = 'journal',
                })
            end
        end

        local m = mods['data.missions'] and mods['data.missions'].MISSIONS or {}
        for _, area in ipairs(DB.MISSION_AREAS) do
            local ids = {}
            for id in pairs(m[area.key] or {}) do
                if type(id) == 'number' then
                    ids[#ids + 1] = id
                end
            end
            table.sort(ids)
            for _, id in ipairs(ids) do
                local v = m[area.key][id]
                if type(v) == 'string' then
                    v = { name = v }
                end
                add({
                    kind = 'mission', area = area.key, id = id, name = v.name or ('Mission ' .. id), number = v.number,
                    rank = v.rank, mtype = v.mission_type, reward = v.reward, steps = steps_of(v.steps), src = 'journal',
                })
            end
        end

        for name, list in pairs(mods['data.npc_positions'] or {}) do
            DB.npc_pos[norm(name)] = list
            DB.npc_names[#DB.npc_names + 1] = name
        end
        for _, r in ipairs(mods['data.zone_regions'] or {}) do
            for _, z in ipairs(r.zones or {}) do
                DB.regions[z] = r.name
            end
        end
    end

    local ok, server = pcall(dofile, addon_path .. 'cdata' .. SEP .. 'server_quests.lua')
    if ok and type(server) == 'table' then
        for _, v in ipairs(server) do
            local known = DB.by_key['q:' .. v.area .. ':' .. v.id]
            if known then
                known.scripted, known.fame, known.gain = v.scripted, v.fame, v.gain
                known.level = known.level or v.level
            else
                add({
                    kind = 'quest', area = v.area, id = v.id, name = v.name, zone = v.zone, npc = v.npc,
                    level = v.level, req = '', fame = v.fame, gain = v.gain, steps = {}, src = 'server',
                    scripted = v.scripted,
                })
            end
        end
    else
        DB.problems[#DB.problems + 1] = 'server_quests.lua: ' .. tostring(server)
    end

    -- our own walkthroughs: where there is none, and fuller ones where the Journal's leave something out
    DB.step_spot = {}                                          -- a step's text -> the spot it leads to, when that has no name
    DB.fuller = {}                                             -- the keys whose Journal steps were replaced
    DB.same = {}                                               -- of those: how many of the first steps stayed as they were
    for _, file in ipairs({ 'walkthroughs.lua', 'fuller.lua', 'checked.lua' }) do
        local ok4, own = pcall(dofile, addon_path .. 'cdata' .. SEP .. file)
        if ok4 and type(own) == 'table' then
            for key, o in pairs(own.quests) do
                local e = DB.by_key[key]
                local none = e and (#(e.steps or {}) == 0 or (#e.steps == 1 and e.steps[1]:find('not added yet', 1, true)))
                for k, v in pairs(e and o.fields or {}) do     -- (the quest's own line was wrong)
                    e[k] = v
                    if k == 'req' then e.level = nil end
                end
                if e and o.closed then e.scripted = false end  -- (the server has it switched off for now: nobody can take it)
                if e and o.fields and o.steps == nil then index(e) end
                if e and o.steps and (none or own.replace) then
                    if own.replace then DB.fuller[key], DB.same[key] = true, file == 'checked.lua' and o.same or nil end
                    e.steps, e.own = steps_of(o.steps), true
                    for i, s in ipairs(o.steps) do if type(s) == 'table' then DB.step_spot[e.steps[i]] = s.at end end
                    if e.src == 'server' then                  -- (the server's names have no apostrophes, its NPC may be another one)
                        e.name, e.npc, e.zone = o.name or e.name, o.npc or e.npc, o.zone or e.zone
                    end
                    if own.replace and not o.npc and e.kind == 'quest' and (e.src == 'server' or not e.npc or e.npc == '') then
                        local first = o.steps[1]               -- (nobody known to start it, or only a guess: the one its first step names)
                        local text, at = type(first) == 'table' and first[1] or first, type(first) == 'table' and first.at or nil
                        local who = at and at[5] or nil
                        for _, n in ipairs(who and {} or own.names) do if text:find(n, 1, true) and #n > #(who or '') then who = n end end
                        e.npc = who or e.npc
                    elseif own.replace and o.npc then
                        e.npc = o.npc
                    end
                    for _, k in ipairs({ 'loc', 'req', 'prereq', 'items', 'reward', 'fame' }) do
                        if e[k] == nil or e[k] == '' then e[k] = o[k] end
                    end
                    if none then e.level = nil end
                    index(e)
                end
            end
            for name, list in pairs(own.npcs) do
                local n = norm(name)
                if DB.npc_pos[n] == nil then DB.npc_pos[n] = list; DB.npc_names[#DB.npc_names + 1] = name end
            end
            local seen = {}                                    -- (people named in these steps that npcs.lua places)
            for _, n in ipairs(DB.npc_names) do seen[norm(n)] = true end
            for _, n in ipairs(own.names) do if not seen[norm(n)] then DB.npc_names[#DB.npc_names + 1] = n end end
        else
            DB.problems[#DB.problems + 1] = file .. ': ' .. tostring(own)
        end
    end

    local ok3, levels = pcall(dofile, addon_path .. 'cdata' .. SEP .. 'zone_levels.lua')
    DB.zone_levels = (ok3 and type(levels) == 'table') and levels or {}

    local ok2, places = pcall(dofile, addon_path .. 'cdata' .. SEP .. 'npcs.lua')     -- places the Journal data lacks
    if ok2 and type(places) == 'table' then
        for name, list in pairs(places) do
            DB.npc_pos[name] = DB.npc_pos[name] or list
        end
    end
end

-- zone names as the game spells them (filled once the game is running)
function DB.learn_zones(get_name)
    for id = 0, 300 do
        local ok, n = pcall(get_name, id)
        if ok and n and n ~= '' then
            DB.zone_ids[znorm(n)] = id
        end
    end
end

function DB.region_of(zone_name)
    local id = DB.zone_ids[znorm(zone_name)]
    return id and DB.regions[id] or nil
end

-----------------------------------
-- status
-----------------------------------
DB.DONE, DB.ACTIVE, DB.OPEN, DB.LOCKED, DB.UNKNOWN = 'done', 'active', 'open', 'locked', 'unknown'

local function quest_status(e, lvl)
    if e.id == nil then
        return DB.UNKNOWN
    end
    if (state.quest.current[e.area] or {})[e.id] then       -- (first: a repeatable quest taken again is also in the done list)
        return DB.ACTIVE
    end
    if (state.quest.completed[e.area] or {})[e.id] then
        return DB.DONE
    end
    if e.scripted == false then                            -- (the server has no script for it: nobody can take it)
        return DB.UNKNOWN
    end
    if e.level and lvl and lvl < e.level then
        return DB.LOCKED
    end
    if e.fame and DB.fame and DB.fame(e) == 'no' then          -- (core/fame.lua: your fame is known and too low)
        return DB.LOCKED
    end
    if e.nprereq then
        local p = DB.by_name and DB.by_name[e.nprereq]
        if p and p ~= e and p.id ~= nil and not (state.quest.completed[p.area] or {})[p.id] then
            return DB.LOCKED
        end
    end
    return DB.OPEN
end

-- how far a story or a nation's missions are open: the highest id (story) or rank (nation) you could take now
local reach, reach_version = {}, -1
local function open_up_to(area)
    if reach_version ~= state.version then
        reach, reach_version = {}, state.version
    end
    if reach[area.key] == nil then
        local done, cur = state.mission.completed[area.key] or {}, state.mission.current[area.key]
        local first, top = nil, 0
        for _, e in ipairs(DB.entries) do                      -- (in id order)
            if e.kind == 'mission' and e.area == area.key then
                local at = area.nation and (tonumber(e.rank) or 1) or e.id
                if done[e.id] or e.id == cur then
                    top = math.max(top, at)
                elseif first == nil then
                    first = at
                end
            end
        end
        reach[area.key] = area.nation and math.max(first or 0, top) or (first or top)
    end
    return reach[area.key]
end

local STORY = { zilart = true, cop = true, toau = true, wotg = true }

local function mission_status(e)
    local area = DB.area('mission', e.area)
    if (state.mission.completed[e.area] or {})[e.id] then
        return DB.DONE
    end
    local cur = state.mission.current[e.area]
    if cur ~= nil and cur >= 0 and cur < 65535 then
        if cur == e.id then
            return DB.ACTIVE
        end
        if area and area.linear and e.id < cur then
            return DB.DONE
        end
        if STORY[e.area] then                                  -- one after the other: behind you or still to come
            return e.id < cur and DB.DONE or DB.LOCKED
        end
    end
    if e.scripted == false then                            -- (switched off on the server: nobody can take it)
        return DB.UNKNOWN
    end
    if area and area.nation ~= nil and state.nation ~= nil and area.nation ~= state.nation then
        return DB.LOCKED
    end
    if area and state.loaded then
        if area.nation ~= nil and (tonumber(e.rank) or 1) > open_up_to(area) then
            return DB.LOCKED
        end
        if STORY[e.area] and e.id > open_up_to(area) then
            return DB.LOCKED
        end
    end
    return DB.OPEN
end

function DB.status(e, lvl)
    if e.kind == 'mission' then
        return mission_status(e)
    end
    return quest_status(e, lvl)
end

function DB.index_names()
    DB.by_name = {}
    for _, e in ipairs(DB.entries) do
        if e.kind == 'quest' then
            DB.by_name[norm(e.name)] = DB.by_name[norm(e.name)] or e
            -- a zone's id from where the quest's NPC stands (the game's own names fill the rest: learn_zones)
            local spots = e.zone and e.npc and DB.npc_pos[norm(e.npc)]
            if spots and #spots == 1 and DB.zone_ids[e.nzone] == nil then
                DB.zone_ids[e.nzone] = spots[1][1]
            end
        end
    end
end

-- does an entry have these words: anywhere, in its reward, or in what it needs
function DB.matches(e, text, scope)
    local note = DB.notes and DB.notes[e.key]
    if scope == 'reward' then return (e.reward or ''):lower():find(text, 1, true) ~= nil end
    if scope == 'items' then
        if e.words == nil then e.words = ((e.items or '') .. ' ' .. table.concat(e.steps or {}, ' ')):lower() end
        return e.words:find(text, 1, true) ~= nil
    end
    return e.search:find(text, 1, true) ~= nil or (type(note) == 'string' and note:lower():find(text, 1, true) ~= nil)
end

-- entries of one list, filtered: { kind, area, text, scope = 'all' | 'reward' | 'items', show = { done, active, open, locked } }
function DB.list(f, lvl)
    local out = {}
    local zone = f.zone and znorm(f.zone)
    local text = f.text and f.text ~= '' and f.text:lower() or nil
    for _, e in ipairs(DB.entries) do
        if (f.kind == nil or e.kind == f.kind) and (f.area == nil or e.area == f.area)
                and (zone == nil or e.nzone == zone)
                and (text == nil or DB.matches(e, text, f.scope)) then
            local s = DB.status(e, lvl)
            if f.show == nil or f.show[s] ~= false then
                out[#out + 1] = e
            end
        end
    end
    return out
end

-- the quests that start in a zone: { { e = entry, x, y }, ... } (built on the first call)
function DB.starts_in(zone_id)
    if DB.starts == nil then
        DB.starts = {}
        for _, e in ipairs(DB.entries) do
            if e.kind == 'quest' and e.nnpc ~= '' then
                local had = {}
                for _, p in ipairs(DB.npc_pos[e.nnpc] or {}) do
                    if not had[p[1]] then
                        had[p[1]] = true
                        DB.starts[p[1]] = DB.starts[p[1]] or {}
                        table.insert(DB.starts[p[1]], { e = e, x = p[2], y = p[3] })
                    end
                end
            end
        end
    end
    return DB.starts[zone_id] or {}
end

-- a chapter title has no steps of its own: the next mission of that story that does
function DB.next_with_steps(e)
    local after = false
    for _, n in ipairs(DB.entries) do
        if after and n.kind == e.kind and n.area == e.area and n.steps and #n.steps > 0 then
            return n
        end
        after = after or n == e
    end
    return nil
end

function DB.counts(kind, area, lvl)
    if DB.counted == nil or DB.counted.version ~= state.version then     -- (kept until the quest log changes)
        DB.counted = { version = state.version }
    end
    local c = DB.counted[kind .. area]
    if c then
        return c
    end
    c = { total = 0, done = 0, active = 0 }
    DB.counted[kind .. area] = c
    for _, e in ipairs(DB.entries) do
        if e.kind == kind and e.area == area and e.id ~= nil then
            local s = DB.status(e, lvl)
            if s ~= DB.UNKNOWN then
                c.total = c.total + 1
            end
            if s == DB.DONE then
                c.done = c.done + 1
            elseif s == DB.ACTIVE then
                c.active = c.active + 1
            end
        end
    end
    return c
end

-- the step you are likely on: the first one not ticked by hand
function DB.current_step(e, ticks)
    local t = ticks and ticks[e.key] or {}
    if type(t) == 'string' then                                -- (kept in the settings as "1,3")
        local set = {}
        for n in t:gmatch('%d+') do
            set[tonumber(n)] = true
        end
        t = set
    end
    for i, s in ipairs(e.steps or {}) do
        if not t[i] then
            return i, s
        end
    end
    return nil
end

return DB
