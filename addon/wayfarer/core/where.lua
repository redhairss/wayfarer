--[[
Wayfarer - core/where.lua
Says in which area somebody in a step stands, where the step names another area or none:
  "enter Windurst Waters and speak with A at (J-9), then speak with Yoran-Oran (E-5) at (E-5)"
  -> "..., then speak with Yoran-Oran in Windurst Walls (E-5)"
The area comes from the quest's own script on the server (cdata/step_zones.lua), else from where that person stands when
they stand in one area only. Nobody is guessed: no clear answer, no change. db.step_who keeps it for the arrow.
]]

local W = {}
local SPELLED = { ['Tosuka-Poruka'] = 'Tosuka-Porika' }        -- (the Journal's slips: with these nobody is found)

local function plain(s) return (s:lower():gsub("[%s'%.%-%[%]%(%)_]", '')) end
local function past(name) return name:find('[S]', 1, true) or name:find('Abyssea', 1, true) end

-- every name of the list that stands in the text as whole words: { from, to, name = .. }, longer names first.
-- Looked for without apostrophes (San d'Oria, San dOria), the places are those in the full text
local function named(full, by_first)
    local out, from, at, text = {}, 1, {}, full
    if full:find("'", 1, true) then
        text = full:gsub("'", '')
        for i = 1, #full do if full:byte(i) ~= 39 then at[#at + 1] = i end end
    end
    while true do
        local a, b = text:find("[%a][%w'%-%.]*", from)
        if not a then return out end
        local hit
        for _, n in ipairs(by_first[text:sub(a, b):match("^%w+")] or {}) do
            local e = a + #n.text - 1
            if text:sub(a, e) == n.text and not text:sub(e + 1, e + 1):find("[%w]") and not text:sub(e + 1, e + 2):find("^%-%w") then hit = { a, e, name = n.name, id = n.id }; break end
        end
        if hit then from = hit[2] + 1; hit[1], hit[2] = at[hit[1]] or hit[1], at[hit[2]] or hit[2]; out[#out + 1] = hit else from = a + #text:sub(a, b):match("^%w+"); if from > b + 1 then from = b + 1 end end
    end
end
local function list(t, text, more)
    text = text:gsub("'", '')
    local first = text:match('^%w+')
    if not first then return end
    more.text = text; t[first] = t[first] or {}
    table.insert(t[first], more)
end
local function longest(t) for _, l in pairs(t) do table.sort(l, function (a, b) return #a.text > #b.text end) end end

local function among(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

-- does the text before a name send you to that person ("speak with", "return to", "trade it to")? Not "Excenmille assists"
local function sent(before, was)
    local w, last = before:lower():match('([%a\']*)[^%a]*(%a+)%s+$')
    if not last then return false end
    if last == 'with' then return w:find('^sp[eo]') ~= nil or w:find('^talk') ~= nil or w == 'again' end
    if last == 'to' or last == 'from' then return not ({ letter = 1, letters = 1, note = 1, message = 1, present = 1, gift = 1, book = 1, next = 1, belongs = 1, similar = 1 })[w] end
    if last == 'and' or last == 'or' or last == 'then' then return was end
    return last == 'visit' or last == 'see' or last == 'trade' or last == 'bring' or last == 'find'
end

-- one step; who(name) = the areas this person may be meant in. Returns the new text, { name = area } and what stayed unclear
function W.step(text, people, areas, who, name_of)
    for bad, good in pairs(SPELLED) do text = text:gsub(bad:gsub('%-', '%%-'), good) end
    text = text:gsub('(%(%u%-%d+%)) at (%b())', function (a, b) return a == b and a or nil end)
    text = text:gsub(' at (%(%u%-%d+%)) at %1', ' at %1')
    local zones, spots, unclear = named(text, areas), {}, nil
    local out, last, here = {}, 1, nil
    local folk, was = named(text, people), false
    for n, p in ipairs(folk) do
        local ids = who(p.name)
        local after = text:sub(p[2] + 1)
        was = sent(text:sub(1, p[1] - 1), was)
        for _, z in ipairs(zones) do if z[2] < p[1] and z[1] > (n > 1 and folk[n - 1][2] or 0) and not text:sub(1, z[1] - 1):find('from $') then here = z.id end end
        if ids and #ids > 0 then
            local nexts                                        -- "X (H-8) in Lower Jeuno"
            local lead = after:match("^%s*%b()%s*") or after:match('^%s*at %b()%s*') or after:match('^%s*')
            lead = lead .. (after:sub(#lead + 1):match('^,?%s*[inat]+ t?h?e?%s*') or '\0')
            for _, z in ipairs(zones) do if z[1] == p[2] + 1 + #lead then nexts = z.id end end
            if nexts then
                local z
                for _, i in ipairs(ids) do if name_of(i) == name_of(nexts) .. ' [S]' then z = i end end
                if among(ids, nexts) then spots[plain(p.name)] = nexts
                elseif z then                                  -- (the past, not said)
                    local e for _, x in ipairs(zones) do if x[1] == p[2] + 1 + #lead then e = x[2] end end
                    out[#out + 1] = text:sub(last, e) .. ' [S]'; last, nexts = e + 1, z
                    spots[plain(p.name)] = z
                else unclear = (unclear or '') .. p.name .. ' said ' .. name_of(nexts) .. ', script ' .. name_of(ids[1]) .. '; ' end
                here = nexts
            elseif among(ids, here) then spots[plain(p.name)] = here
            elseif here and #ids == 1 and name_of(here) == name_of(ids[1]) .. ' [S]' then unclear = (unclear or '') .. p.name .. ' in the past?; '
            elseif #ids > 1 then unclear = (unclear or '') .. p.name .. ' in ' .. #ids .. ' areas; '
            else
                spots[plain(p.name)], here = ids[1], ids[1]
                local stop, said = (folk[n + 1] or { #text + 1 })[1], false
                stop = math.min(stop, p[2] + (after:find('[%.;] ') or #after + 1))
                for _, z in ipairs(zones) do if z.id == here and z[1] > p[2] and z[1] < stop then said = true end end   -- ("behind the warehouse in Port Windurst")
                if was and not said and not after:find("^['/]") then    -- ("Yoran-Oran's house")
                    out[#out + 1] = text:sub(last, p[2]) .. ' in ' .. name_of(ids[1]); last = p[2] + 1
                end
            end
        end
    end
    out[#out + 1] = text:sub(last)
    return table.concat(out), spots, unclear
end

function W.place(db, folder, zone_name)
    db.step_who = {}
    local ok, map = pcall(dofile, folder .. 'cdata/step_zones.lua')
    if not ok or type(map) ~= 'table' then map = {} end
    local ok2, places = pcall(dofile, folder .. 'cdata/npcs.lua')
    if not ok2 or type(places) ~= 'table' then places = {} end
    local people, areas, known = {}, {}, {}
    for _, n in ipairs(db.npc_names) do if #n >= 4 and not n:find('[%(/?]') then list(people, n, { name = n }) end end
    for id = 1, 300 do
        local n = zone_name(id)
        if n and #n >= 4 then
            known[id] = n; list(areas, n, { id = id })
            local now = n:gsub('%[S%]', '(S)')
            if now ~= n then list(areas, now, { id = id }) end
            if n:find('^The ') then list(areas, n:sub(5), { id = id }); if now ~= n then list(areas, now:sub(5), { id = id }) end end
        end
    end
    longest(people); longest(areas)
    local alone = {}                                           -- the one area a person is in, in our own time
    local function only(n)
        if alone[n] == nil then
            local z
            for _, l in ipairs({ db.npc_pos[n] or {}, places[n] or {} }) do
                for _, p in ipairs(l) do if known[p[1]] and not past(known[p[1]]) and p[1] ~= z and z ~= false then z = z == nil and p[1] end end
            end
            alone[n] = z and { z } or false
        end
        return alone[n]
    end
    local changed, unclear = 0, {}
    for _, e in ipairs(db.entries) do
        local own = map[e.key] or {}
        for i, s in ipairs(e.steps or {}) do
            local new, spots, odd = W.step(s, people, areas, function (name)
                local n = plain(name)
                if own[n] then local t = {} for _, z in ipairs(own[n]) do if known[z] then t[#t + 1] = z end end if #t > 0 then return t end end
                return only(n)
            end, zone_name)
            if odd then unclear[#unclear + 1] = { e.key, i, odd, s } end
            if new ~= s then
                changed, e.steps[i], e.words = changed + 1, new, nil
                if db.step_spot[s] and not db.step_spot[new] then db.step_spot[new] = db.step_spot[s] end
            end
            if next(spots) then db.step_who[new] = spots end
        end
    end
    -- where a step that names nobody leads, from the server's scripts: a spot, or only the area it goes on in
    db.auto_spot = {}
    local ok3, auto = pcall(dofile, folder .. 'cdata/spots.lua')
    for key, l in pairs(ok3 and type(auto) == 'table' and auto or {}) do
        local e = db.by_key[key]
        if e and #(e.steps or {}) == l.n then
            local t = {}
            for i, at in pairs(l) do if i ~= 'n' and not db.step_spot[e.steps[i]] then t[e.steps[i]] = at end end
            db.auto_spot[key] = t
        end
    end
    return changed, unclear
end

return W
