--[[
Wayfarer - core/needs.lua
What a step asks for, read from its words:

  items  "Obtain Honey x5. It drops from..."            what to have, checked against your bags (core/bag.lua)
  kills  "Defeat 3 Goblin Smithies in..."               what to defeat, counted from the game's "defeats" messages

A step ticks itself only when nothing else is left in it: "Obtain a Puffball and trade it to Rycharde" shows the Puffball,
and waits for the talk with Rycharde.
]]
local bag = require('core.bag')
local N = {}

local GET = { obtain = 1, collect = 1, get = 1, buy = 1, gather = 1, purchase = 1, farm = 1, acquire = 1, ['until'] = 1 }
local GIVE = { trade = 1, bring = 1, deliver = 1, give = 1, hand = 1 }
local GIFT = { receive = 1, receives = 1, gives = 1, drops = 1, drop = 1 }
local STOP = { from = 1, by = 1, which = 1, that = 1, at = 1, ['in'] = 1, on = 1, to = 1, ['for'] = 1, using = 1, near = 1, who = 1,
               drops = 1, drop = 1, dropped = 1, ['then'] = 1, when = 1, ['if'] = 1, ['while'] = 1, before = 1, after = 1 }
local NUM = { a = 1, an = 1, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10, twelve = 12 }
local PEOPLE = { 'trade', 'return', 'speak', 'talk', 'bring', 'deliver', 'give', 'head off', 'hand it', 'hand them' }

-- a text in sentences of plain words; "," becomes a word of its own
local function sentences(text)
    local out = {}
    text = tostring(text or ''):gsub('%b()', ' '):gsub('NM ', ' '):gsub('I%.D%.', 'ID'):gsub('(%d),(%d%d%d)', '%1%2')
    for s in (text .. '. '):gmatch('(.-)[%.:;!%?]+%s') do
        local l = {}
        for w in s:gsub(',', ' , '):gmatch('%S+') do
            local p = w == ',' and ',' or bag.plain(w)
            for part in p:gmatch('%S+') do l[#l + 1] = { p = part, raw = w } end
        end
        if #l > 0 then out[#out + 1] = l end
    end
    return out
end

-- the longest item name that starts at word i: the name's record and how many words it takes ("Parana Shields" too)
local function name_at(l, i)
    local w = l[i].p
    for _, first in ipairs({ w, w:gsub('s$', '') }) do
        for _, p in ipairs(bag.by_word[first] or {}) do
            local k, ok = 0, true
            for part in p:gmatch('%S+') do
                local have = l[i + k] and l[i + k].p
                if have ~= part and have ~= part .. 's' and have ~= part .. 'es' then ok = false break end
                k = k + 1
            end
            if ok then return bag.names[p], k end
        end
    end
    return nil, 0
end

local function number(w)
    return tonumber(w) or tonumber(w:match('^x(%d+)$') or w:match('^(%d+)x$')) or NUM[w]
end

local function capital(w) return w ~= nil and w.raw:find('^%W*%u') ~= nil and not w.p:match('^x%d+$') end

-- the items after a verb: a list of groups, each group a list of choices { name, plain, n }; and whether something in it with
-- a name of its own wasn't recognised (then the step is never ticked by itself)
local function items_after(l, i)
    local groups, n, either, unsure = {}, nil, false, false
    while l[i] do
        local w = l[i].p
        if STOP[w] or GET[w] or GIVE[w] then break end
        local rec, k = name_at(l, i)
        if rec and not (capital(l[i]) or l[i].raw:find('^%W*%d') or rec.keys) then rec = nil end      -- (item names are written with capitals)
        if rec and capital(l[i + k]) then rec = nil end        -- ("Chest" in "Chest Pass": part of a longer name)
        if rec then
            local it = { name = rec.name, plain = rec.plain, n = n or 1, key = rec.ids == nil }
            i = i + k
            local after = l[i] and (l[i].p:match('^x(%d+)$') or (l[i].p == 'x' and l[i + 1] and l[i + 1].p:match('^%d+$')))
            if after then it.n = tonumber(after); i = i + (l[i].p == 'x' and 2 or 1) end
            if either and #groups > 0 then table.insert(groups[#groups], it) else groups[#groups + 1] = { it } end
            n, either = nil, false
        elseif capital(l[i]) then                              -- a name we don't know: skip all of it
            unsure, n = true, nil
            while l[i] and (capital(l[i]) or l[i].p == 'of') do i = i + 1 end
        else
            if w == 'or' then either = true end
            local num = number(w)
            if num then n = num elseif w == ',' or w == 'and' then n = nil end
            i = i + 1
        end
    end
    return groups, unsure
end

-- "Defeat 3 Goblin Smithies and Black Dragon in ...": { { name, n }, ... }
local function kills_after(l, i)
    local out, n, name, last = {}, nil, {}, nil
    local function close()
        if #name > 0 then
            last = { name = table.concat(name, ' '), n = n }
            out[#out + 1] = last
        end
        name, n = {}, nil
    end
    while l[i] do
        local w, raw = l[i].p, l[i].raw
        if w == ',' or w == 'and' then close()
        elseif w == 'or' then close(); out.any = true
        elseif w == 'twice' and (#name > 0 or last) then
            if #name > 0 then n = 2; close() else last.n = 2 end
        elseif w == 'of' or (w == 'the' and #name > 0) then
            if #name == 0 or not (l[i + 1] and l[i + 1].raw:find('^%u')) then break end
            name[#name + 1] = w
        elseif raw:find('^%u') then name[#name + 1] = w
        elseif #name == 0 and number(w) then n = number(w)
        elseif #name > 0 and w:match('^x%d+$') then n = number(w)
        elseif #name == 0 and (w == 'the' or w == 'nm' or w == 'nms' or w == 'notorious' or w == 'monster' or w == 'all') then   -- go on
        else
            if (w == 'enemies' or w == 'type' or w == 'until') and n == nil then return {} end    -- (no number: farming, not a count)
            break
        end
        i = i + 1
    end
    close()
    for _, k in ipairs(out) do k.n = k.n or 1 end
    return out
end

local memo, memo_version = {}, -1
local NONE = { get = {}, give = {}, gift = {}, kills = {}, people = false }

-- { get = groups to have, give = groups to hand over, gift = what the step gives you, kills, people = someone to see too }
function N.read(step)
    if not bag.ready then return NONE end
    if memo_version ~= 1 then memo, memo_version = {}, 1 end
    local r = memo[step]
    if r then return r end
    r = { get = {}, give = {}, gift = {}, kills = {}, people = false }
    memo[step] = r
    local low = ' ' .. bag.plain(step) .. ' '
    for _, w in ipairs(PEOPLE) do
        if low:find(' ' .. w .. ' ', 1, true) then r.people = true end
    end
    for si, l in ipairs(sentences(step)) do
        for i, w in ipairs(l) do
            local list = (GET[w.p] and r.get) or (GIVE[w.p] and r.give) or (GIFT[w.p] and r.gift) or nil
            -- "can be bought", "buy one at": only the sentence's own order counts, the rest is advice on where to find it
            if list == r.get and i > 1 and not (w.p == 'until' or l[i - 1].p == 'to' or l[i - 1].p == 'and' or l[i - 1].p == ','
                    or l[i - 1].p == 'then') then list = nil end
            if w.p == 'drops' and i > 2 and l[i - 1].p == 'one' and l[i - 2].p == 'until' then list = r.get end    -- ("until one drops a Meteorite")
            if list == r.get and si > 1 and #r.get > 0 then list = nil end
            if list then
                local groups, unsure = items_after(l, i + 1)
                for _, g in ipairs(groups) do list[#list + 1] = g end
                if unsure and list == r.get then r.unsure = true end
            elseif (w.p == 'defeat' or w.p == 'kill' or w.p == 'slay') and #r.kills == 0
                    and (i == 1 or l[i - 1].p == 'and' or l[i - 1].p == 'then' or l[i - 1].p == ',') then
                r.kills = kills_after(l, i + 1)
                for j = i + 1, #l do                           -- ("defeat Miser Murphy for an Antique Coin")
                    if l[j].p == 'for' then
                        for _, g in ipairs((items_after(l, j + 1))) do r.gift[#r.gift + 1] = g end
                        break
                    end
                end
            end
        end
    end
    return r
end

function N.forget() memo = {} end

-- how a group stands: have, need, name, and whether it's complete (any one of its choices will do)
function N.group(g, stored_too)
    local best
    for _, it in ipairs(g) do
        local a, b = bag.have(it.plain)
        local have = a + (stored_too and b or 0)
        local full = have >= it.n
        if best == nil or (full and not best.full) or (not best.full and have / it.n > best.have / best.n) then
            best = { name = it.name, plain = it.plain, have = have, carried = a, stored = b, n = it.n, full = full, key = it.key }
        end
    end
    return best
end

-- the step's items are all in your bags and nothing else is asked
function N.have_all(step)
    local r = N.read(step)
    if r.people or r.unsure or not bag.loaded then return false end
    local want = r.get
    if #want == 0 then                                         -- "Examine the ??? to receive the key item ..."
        want = {}
        for _, g in ipairs(r.gift) do
            if g[1].key then want[#want + 1] = g end
        end
    end
    if #want == 0 then return false end
    local names = {}
    for _, g in ipairs(want) do
        local s = N.group(g)
        if not s.full then return false end
        names[#names + 1] = s.name
    end
    return true, table.concat(names, ', ')
end

-----------------------------------
-- kills: kept in the settings as "name=2,other=1" for each step
-----------------------------------
local function read_counts(text)
    local t = {}
    for k, v in tostring(text or ''):gmatch('([^=,]+)=(%d+)') do t[k] = tonumber(v) end
    return t
end

local function same_mob(want, mob)
    return want == mob or want == mob .. 's' or want == mob .. 'es' or (mob:gsub('y$', 'ies')) == want or (mob:gsub('f$', 'ves')) == want
end

-- a monster was defeated: returns the new counts, or nil when this step doesn't ask for it
function N.count_kill(step, text, mob)
    local r = N.read(step)
    local p = bag.plain(mob)
    for _, k in ipairs(r.kills) do
        if same_mob(k.name, p) then
            local t = read_counts(text)
            if (t[k.name] or 0) >= k.n then return nil end
            t[k.name] = (t[k.name] or 0) + 1
            local out = {}
            for name, n in pairs(t) do out[#out + 1] = name .. '=' .. n end
            table.sort(out)
            return table.concat(out, ',')
        end
    end
    return nil
end

function N.killed_all(step, text)
    local r = N.read(step)
    if #r.kills == 0 or r.people or #r.get > 0 or #r.gift > 0 then return false end
    local t = read_counts(text)
    for _, k in ipairs(r.kills) do
        local full = (t[k.name] or 0) >= k.n
        if full and r.kills.any then return true end
        if not full and not r.kills.any then return false end
    end
    return not r.kills.any
end

-- the counts to show beside a step: { { text, have, n, full }, ... }
function N.counts(step, kills_text)
    local r, out = N.read(step), {}
    local list = #r.get > 0 and r.get or r.give
    if bag.loaded then
        for _, g in ipairs(list) do
            local s = N.group(g)
            out[#out + 1] = { text = s.name, have = s.have, n = s.n, full = s.full, stored = s.stored, key = s.key }
        end
    end
    local t = read_counts(kills_text)
    for _, k in ipairs(r.kills) do
        local have = t[k.name] or 0
        if k.n > 1 or #r.kills > 1 then
            local name = k.name:gsub('(%a)([%a]*)', function(a, b) return a:upper() .. b end)
            out[#out + 1] = { text = name, have = have, n = k.n, full = have >= k.n }
        end
    end
    return out
end

-- what a quest still needs: groups from the steps from `from` on, leaving out what the quest itself gives you on the way
function N.remaining(e, from, ticks)
    local out, given, had = {}, {}, {}
    for i, step in ipairs(e.steps or {}) do
        local r = N.read(step)
        if i >= (from or 1) and not (ticks and ticks[i]) then
            for _, list in ipairs({ r.get, r.give }) do
                for _, g in ipairs(list) do
                    local key = g[1].plain
                    if not given[key] and not g[1].key then
                        if had[key] then had[key][1].n = math.max(had[key][1].n, g[1].n)
                        else
                            local copy = {}
                            for k, it in ipairs(g) do copy[k] = { name = it.name, plain = it.plain, n = it.n, key = it.key } end
                            had[key] = copy
                            out[#out + 1] = copy
                        end
                    end
                end
            end
        end
        for _, g in ipairs(r.gift) do
            if not had[g[1].plain] then given[g[1].plain] = true end
        end
    end
    return out
end

-- the quest data's own "You need" list ("5x Eastern Gem, Silk Thread")
function N.list(text)
    local out = {}
    if not bag.ready then return out end
    for part in (tostring(text or '') .. ','):gmatch('(.-),') do
        local l = {}
        for w in bag.plain(part):gmatch('%S+') do l[#l + 1] = { p = w, raw = 'X' } end
        for _, g in ipairs(#l > 0 and (items_after(l, 1)) or {}) do out[#out + 1] = g end
    end
    return out
end

-- the words of every quest, for core/bag.lua to pick the item names by
function N.learn(entries)
    local set = {}
    local function add(text)
        for w in bag.plain(text):gmatch('%S+') do
            set[w] = true
            set[(w:gsub('s$', ''))] = true
            set[(w:gsub('es$', ''))] = true
        end
    end
    for _, e in ipairs(entries) do
        for _, s in ipairs(e.steps or {}) do add(s) end
        add(e.items); add(e.reward)
    end
    add('Airship pass for Kazham. Boarding permit. Chocobo license. Holla Dem Mea Yhoator Altepa Vahzl gate crystal')
    memo = {}
    bag.want(set)
end

return N
