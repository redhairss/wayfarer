--[[
Wayfarer - core/stats.lua
Your character's lifetime numbers, for the STATS tab. Two sources:
  * the server: "!lifestats" (XI: Forever Offline with its lifetime_stats.lua) answers with "[WF:S]..." lines, and
    "!lifestats nm" with the notorious monsters; read here and kept out of the chat. Asked only while the tab is open.
  * the battle packet (0x028): your own biggest hits, kept in Wayfarer's settings for each character.
]]
local bit = require('bit')

local T = { have = nil, nms = nil, asked = -99, tries = 0, quiet = 0 }
T.EVERY = 10             -- seconds between two looks while the tab is open
T.QUIET = 30             -- and while it is closed, for the milestones

T.JOBS = { 'Warrior', 'Monk', 'White Mage', 'Black Mage', 'Red Mage', 'Thief', 'Paladin', 'Dark Knight', 'Beastmaster', 'Bard', 'Ranger',
    'Samurai', 'Ninja', 'Dragoon', 'Summoner', 'Blue Mage', 'Corsair', 'Puppetmaster', 'Dancer', 'Scholar', 'Geomancer', 'Rune Fencer' }

-- { word, name, new = counted only since the server file was put in }
T.COMBAT = { { 'kills', 'Monsters defeated' }, { 'battles', 'Battles fought' }, { 'ko', 'Times knocked out' }, { 'ws', 'Weapon skills' },
    { 'ja', 'Job abilities' }, { 'spells', 'Spells cast' }, { 'bfwins', 'Battlefield wins', new = true }, { 'dyna', 'Dynamis runs', new = true } }
T.LIFE = { { 'dist', 'Yalms travelled' }, { 'npcs', 'Times you talked to NPCs' }, { 'items', 'Items used' }, { 'mh', 'Mog House visits' }, { 'parties', 'Parties joined' } }
T.MARKS = { { 'bm', 'Battle Marks', new = true }, { 'rm', 'Relic Marks', new = true } }
T.RUSH = { { 'brclears', 'Full clears' }, { 'brruns', 'Runs started', new = true }, { 'brhard', 'Hard Mode clears', new = true } }
T.BEST = { { 'ws', 'Weapon skill' }, { 'hit', 'Normal hit' }, { 'shot', 'Ranged attack' }, { 'spell', 'Spell' } }

function T.reset()
    T.have, T.nms, T.nm_for, T.coming, T.bosses, T.asked, T.tries = nil, nil, nil, nil, nil, -99, 0
    T.typed, T.quiet, T.fresh = false, 0, false
end

-- called while the tab is on the screen; send(text, typed) says it to the server
function T.look(cfg, send)
    if not cfg.wallet_on then return end
    local now = os.clock()
    if T.have == nil and T.tries >= 3 then return end
    if now - T.asked < (T.have and T.EVERY or 5) then return end
    T.asked, T.tries = now, T.tries + 1
    if T.have == nil then T.typed = T.tries >= 3 end        -- (a server that only answers typed words keeps getting them)
    send('!lifestats', T.typed)
    T.send = send
end

-- the same while the tab is closed. Never typed: nothing may show in the chat while you aren't looking at the tab.
function T.background(cfg, send)
    if not cfg.wallet_on or T.typed or (T.have == nil and T.quiet >= 5) then return end
    local now = os.clock()
    if now - T.asked < T.QUIET then return end
    T.asked, T.quiet = now, T.quiet + 1
    send('!lifestats')
end

function T.none() return T.have == nil and T.tries >= 3 and os.clock() - T.asked > 5 end

-- one line of the server's, without its "[WF:S]"
function T.line(body)
    if body:match('^nmend') then
        T.nms, T.nm_coming = T.nm_coming or {}, nil
    elseif body:match('^nm=') then
        local n, zone, name = body:match('^nm=(%d+)=(%d+)=(.+)$')
        if n then
            T.nm_coming = T.nm_coming or {}
            T.nm_coming[#T.nm_coming + 1] = { n = tonumber(n), zone = tonumber(zone), name = (name:gsub('_', ' ')) }
        end
    elseif body:match('^boss=') then
        local n, name = body:match('^boss=(%d+)=(.+)$')
        T.boss_coming = T.boss_coming or {}
        if n then T.boss_coming[#T.boss_coming + 1] = { n = tonumber(n), name = name } end
    elseif body:match('^end') then
        if T.coming then
            T.have, T.coming, T.tries, T.fresh = T.coming, nil, 0, true
            T.bosses, T.boss_coming = T.boss_coming or {}, nil
            table.sort(T.bosses, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
            if T.send and (T.have.nms or 0) > 0 and T.nm_for ~= T.have.nms then     -- (the list only when it has changed)
                T.nm_for = T.have.nms
                T.send('!lifestats nm', T.typed)
            end
        end
    else
        T.coming = T.coming or {}
        for word, n in body:gmatch('([%w_]+):(%d+)') do T.coming[word] = tonumber(n) end
    end
end

-- the same for a line that came as text; true when it is ours and has to stay out of the chat
function T.text_in(message)
    local text = (message or ''):gsub('[\30\31].', ''):gsub('[\r\n\127]', '')
    if os.clock() - T.asked < 5 and text:match('!lifestats[ nm]*$') and not text:match('!lifestats.*!') and #text < 40 then return true end
    local body = text:match('^[^%w%[]*%[WF:S%](.*)$')
    if body == nil then return false end
    T.line(body)
    return true
end

-- the jobs you have played, most time first: { name, seconds }
function T.jobs()
    local out = {}
    for i, name in ipairs(T.JOBS) do
        local s = T.have and T.have['job' .. i] or 0
        if s > 0 then out[#out + 1] = { name = name, s = s } end
    end
    table.sort(out, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.name < b.name end)
    return out
end

function T.time(s)
    local d, h, m = math.floor(s / 86400), math.floor(s / 3600) % 24, math.floor(s / 60) % 60
    if d > 0 then return string.format('%dd %dh', d, h) end
    if h > 0 then return string.format('%dh %dm', h, m) end
    return m .. 'm'
end
function T.clock(s) return string.format('%d:%02d', math.floor(s / 60), s % 60) end

-----------------------------------
-- your biggest hits
-----------------------------------
-- the battle packet: { kind, id, targets = { { id, { n, msg }, ... } } } when it is about this actor
local function read(d, actor)
    local pos, last = 40, #d * 8
    local function take(n)
        if pos + n > last then error('short') end
        local v, m = 0, 1
        while n > 0 do                            -- (lowest bit first)
            local o = pos % 8
            local c = math.min(n, 8 - o)
            v = v + bit.band(bit.rshift(d:byte(math.floor(pos / 8) + 1), o), 2 ^ c - 1) * m
            m, pos, n = m * 2 ^ c, pos + c, n - c
        end
        return v
    end
    if take(32) ~= actor then return nil end
    local a, targets = { targets = {} }, take(6)
    pos = pos + 4
    a.kind, a.id = take(4), take(32)
    pos = pos + 32
    for i = 1, targets do
        local t = { id = take(32) }
        for j = 1, take(4) do
            pos = pos + 27
            t[j] = { n = take(17), msg = take(10) }
            pos = pos + 31
            if take(1) == 1 then pos = pos + 37 end
            if take(1) == 1 then pos = pos + 34 end
        end
        a.targets[i] = t
    end
    return a
end

-- what each kind of action says when it hurt: 1 a swing, 2 a shot, 3 a weapon skill, 4 a spell
local HURT = { [1] = { hit = 'hit', [1] = true, [67] = true }, [2] = { hit = 'shot', [352] = true, [353] = true, [576] = true, [577] = true },
    [3] = { hit = 'ws', [185] = true, [187] = true, [264] = true }, [4] = { hit = 'spell', [2] = true, [227] = true, [252] = true, [264] = true, [265] = true, [274] = true } }

-- true when one of your records was beaten. names = { target(id), ws(id), spell(id) }
function T.packet(best, data, me, names)
    if me == nil or me == 0 then return false end
    local ok, a = pcall(read, data, me)
    local h = ok and a and HURT[a.kind]
    if not h then return false end
    local new = false
    for _, t in ipairs(a.targets) do
        if t.id >= 0x1000000 then                                  -- (a monster, not one of us)
            for _, r in ipairs(t) do
                local was = best[h.hit]
                if h[r.msg] and r.n > (was and was.n or 0) then
                    best[h.hit] = { n = r.n, on = names.target(t.id) or '', with = (a.kind == 3 and names.ws(a.id)) or (a.kind == 4 and names.spell(a.id)) or '', at = os.time() }
                    new = true
                end
            end
        end
    end
    return new
end

return T
