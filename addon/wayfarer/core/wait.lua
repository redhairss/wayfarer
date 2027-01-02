--[[
Wayfarer - core/wait.lua
The clock behind "wait until the next game day": when a step that starts a wait is done, the time it ends is worked out and kept with
your settings (real time, so it runs on while you are logged out). The tracker and the quest's page count down, and a card says when
you can go back. Also the steps that must be done within a time.
]]
local db = require('core.db')
local S = require('core.style')
local W = { cfg = nil }
local SEP = package.config:sub(1, 1)
local DAY, VANA, JST = 3456, 1009810800, 32400                  -- a game day in seconds, a moment one began, Japan's hours ahead
local data, was = nil, nil

local function waits()
    if data == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'waits.lua')
        data = ok and type(d) == 'table' and d or {}
    end
    return data
end
W.all = waits

-- the launcher's Short quest waits: true, false, or nil when the server isn't on this computer
function W.short()
    if was ~= nil and os.time() - was.at < 30 then return was.on end
    was = { at = os.time() }
    local up, tries = '..' .. SEP, {}
    for _, n in ipairs({ 3, 4 }) do tries[#tries + 1] = tostring(S.addon_path) .. up:rep(n) .. 'server' end
    pcall(function() tries[#tries + 1] = AshitaCore:GetInstallPath() .. up .. 'server' end)
    for _, d in ipairs(tries) do
        local f = io.open(table.concat({ d, 'modules', 'custom', 'lua', 'quest_waits_config.lua' }, SEP), 'r')
        if f then
            local text = f:read('*a') or ''
            f:close()
            local v = text:match('short%s*=%s*(%a+)')
            if v == 'true' or v == 'false' then was.on = v == 'true' end
            break
        end
    end
    return was.on
end

-- when a wait that starts at `t` is over: the time, and true when it may be sooner (we can't see the launcher's switch)
function W.ends(w, t, short)
    local kind, n = w[3], w[4] or 1
    local long
    if kind == 'day' then long = t - (t - VANA) % DAY + n * DAY
    elseif kind == 'jst' then long = t - (t + JST) % 86400 + 86400
    elseif kind == 'tally' then                                 -- (Sunday to Monday, Japanese time; the first of January 1970 was a Thursday)
        local days = math.floor((t + JST) / 86400)
        long = (days + 7 - (days + 3) % 7) * 86400 - JST
    else long = t + n end
    if w[5] == nil then return long, false end
    if short then return math.min(long, t + w[5]), false end
    return long, short == nil
end

local function put(key, i, w, now)
    local ready, sooner = W.ends(w, now, W.short())
    if ready <= now then return end
    W.cfg.waits[key] = table.concat({ 'w' .. i, now, ready, sooner and 1 or 0, 0 }, '|')      -- (plain text: the settings keep it as it is)
end

-- a step was ticked, or a tick taken away
function W.ticked(key, step, on)
    if W.cfg == nil then return end
    for i, w in ipairs(waits()[key] or {}) do
        if w[1] == step and step > 0 then
            if on then put(key, i, w, os.time()) elseif tostring(W.cfg.waits[key]):find('^w' .. i .. '|') then W.cfg.waits[key] = nil end
        elseif on and step >= w[2] and tostring(W.cfg.waits[key]):find('^w' .. i .. '|') then W.cfg.waits[key] = nil end
    end
end

-- a quest or mission was finished: the one after it may ask for a wait
function W.finished(e)
    if W.cfg == nil then return end
    W.cfg.waits[e.key] = nil
    for key, list in pairs(waits()) do
        for i, w in ipairs(list) do
            if w[1] == 0 then
                local o = db.by_key[key]
                local before = o and (o.kind == 'quest' and o.nprereq == db.norm(e.name) and e.kind == 'quest'
                    or o.kind == 'mission' and e.kind == 'mission' and o.area == e.area and W.before(o) == e)
                if before then put(key, i, w, os.time()) end
            end
        end
    end
end

-- the mission of the same story before this one
function W.before(o)
    local last
    for _, e in ipairs(db.entries) do
        if e == o then return last end
        if e.kind == 'mission' and e.area == o.area then last = e end
    end
end

-- the running wait of a quest: { left = seconds, limit = it is a time to do it in, sooner = may be over already, last = seconds until it is too late }
function W.of(e)
    local text = W.cfg and W.cfg.waits[e.key]
    if type(text) ~= 'string' then return nil end
    local i, from, ready, sooner = text:match('^w(%d+)|(%d+)|(%d+)|(%d)|')
    local w = i and (waits()[e.key] or {})[tonumber(i)]
    if w == nil then W.cfg.waits[e.key] = nil return nil end
    local step = db.current_step(e, W.cfg.ticks)
    if step == nil or step > w[2] then return nil end
    local now = os.time()
    return { left = tonumber(ready) - now, limit = w[3] == 'limit', sooner = sooner == '1', last = w.limit and tonumber(from) + w.limit - now or nil, step = w[2] }
end

function W.clock(s)
    s = math.max(0, math.floor(s))
    if s >= 86400 then return string.format('%d d %d h', math.floor(s / 86400), math.floor(s % 86400 / 3600)) end
    if s >= 3600 then return string.format('%d:%02d h', math.floor(s / 3600), math.floor(s % 3600 / 60)) end
    return string.format('%d:%02d min', math.floor(s / 60), s % 60)
end

-- in words: text and its colour, or nil
function W.line(e)
    local r = W.of(e)
    if r == nil then return nil end
    if r.limit then
        if r.left > 0 then return 'Time left: ' .. W.clock(r.left), r.left < 120 and S.C.active or S.C.accent end
        return 'Time is up: you may have to do the step before it again', S.C.active
    end
    if r.left > 0 then
        return 'Ready in ' .. W.clock(r.left) .. ' (' .. os.date('%H:%M', os.time() + r.left) .. ')' .. (r.sooner and ', or sooner with Short quest waits on' or ''), S.C.accent
    end
    if r.last then
        if r.last > 0 then return 'Go back now: ' .. W.clock(r.last) .. ' left', S.C.done end
        return 'Too late this time', S.C.active
    end
    return 'The wait is over', S.C.done
end

-- an early talk with the same person doesn't tick the step that says to wait first (core/autotick.lua)
function W.holds(e, step)
    local r = W.of(e)
    return r ~= nil and not r.limit and not r.sooner and r.left > 0 and step == r.step
end

-- "Wait for the next Vana'diel day.": nothing else to do in that step
local function only_wait(step)
    return step:find('^Wait ') ~= nil and not step:find('%. %u') and not step:find(' then ') and not step:find(' and ')
end

-- once a second: a card for each wait that is over, and a step that was nothing but the wait is ticked
local next_look = 0
function W.update(win, card)
    local cfg, now = W.cfg, os.clock()
    if cfg == nil or not require('core.state').loaded or (now < next_look and next_look - now < 10) then return end
    next_look = now + 1
    local items, drop, tick, told = {}, {}, {}, false
    for key, text in pairs(cfg.waits) do
        local e = db.by_key[key]
        local r = e and type(text) == 'string' and W.of(e)
        if e == nil or type(text) ~= 'string' or db.status(e, win.ctx.level) == db.DONE then drop[#drop + 1] = key
        elseif r and r.left <= 0 and text:sub(-2) == '|0' then
            cfg.waits[key] = text:sub(1, -2) .. '1'             -- (told)
            told = true
            if not r.limit and not cfg.hidden[key] then
                if cfg.alert_wait ~= false then items[#items + 1] = { key = key, text = e.name } end
                local i, step = db.current_step(e, cfg.ticks)
                if i == r.step and cfg.autotick and only_wait(step) then tick[#tick + 1] = { key, i } end
            end
        end
    end
    for _, key in ipairs(drop) do cfg.waits[key] = nil end
    for _, t in ipairs(tick) do win.set_tick(t[1], t[2], true) end
    if told or #drop > 0 then win.on_change() end
    table.sort(items, function(a, b) return a.text < b.text end)
    if #items > 0 then card('THE WAIT IS OVER', S.C.done, items) end
end

function W.reset() next_look, was = 0, nil end

return W
