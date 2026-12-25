--[[
Wayfarer - ui/pages.lua
The window's full-width pages: RUN (your pinned quests as one trip, and the shopping list), UNLOCKS and PROGRESS.
]]
local imgui = require('imgui')
local S = require('core.style')
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local needs = require('core.needs')
local plan = require('core.plan')
local fame = require('core.fame')
local unlocks = require('core.unlocks')

local P = {}

local function text(c, s) imgui.PushStyleColor(ImGuiCol_Text, c); imgui.TextUnformatted(s); imgui.PopStyleColor(1) end
local function small(c, s) local p = S.font('small'); text(c, s); S.unfont(p) end
local function title(s) small(S.C.accent, s:upper()) end
local function wrapped(c, s) imgui.PushTextWrapPos(0); small(c, s); imgui.PopTextWrapPos() end

-- a row the width of the column that can be clicked; draws its background. Returns x, y, w, clicked, hot
local function row(dl, id, h, selected)
    local x, y = imgui.GetCursorScreenPos()
    local w = math.max(40, (imgui.GetContentRegionAvail()))
    local clicked = imgui.InvisibleButton(id, { w, h })
    local hot = imgui.IsItemHovered()
    if selected then dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_sel), 6)
    elseif hot then dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_hot), 6) end
    return x, y, w, clicked, hot
end

local function put(dl, x, y, c, s, font)
    local p = S.font(font or 'body')
    dl:AddText({ x, y }, S.col(c), s)
    S.unfont(p)
end
local function fit(s, w, font)
    local p = S.font(font or 'body')
    local r = S.fit(s, w)
    S.unfont(p)
    return r
end

-----------------------------------
-- the shopping list
-----------------------------------
local shop = { sig = nil, list = {} }

function P.shopping(win)
    local sig = table.concat({ state.version, bag.version, win.version, #win.cfg.pins }, '|')
    if sig == shop.sig then return shop.list end
    local out, by = {}, {}
    for _, key in ipairs(win.cfg.pins) do
        local e = db.by_key[key]
        if e and db.status(e, win.ctx.level) ~= db.DONE then
            local groups = needs.remaining(e, 1, win.ticks(key))
            if #groups == 0 and #(e.steps or {}) == 0 then groups = needs.list(e.items) end
            for _, g in ipairs(groups) do
                local id = {}
                for _, it in ipairs(g) do id[#id + 1] = it.plain end
                id = table.concat(id, '|')
                local r = by[id]
                if r == nil then
                    r = { g = g, n = 0, quests = {} }
                    by[id] = r
                    out[#out + 1] = r
                end
                r.n = r.n + g[1].n
                r.quests[#r.quests + 1] = e.name
            end
        end
    end
    for _, r in ipairs(out) do
        local s = needs.group(r.g)
        local names = {}
        for _, it in ipairs(r.g) do names[#names + 1] = it.name end
        r.name, r.have, r.stored = table.concat(names, ' or '), s.carried, s.stored
        if #r.g > 1 then r.n = s.n end
        r.full = r.have >= r.n
    end
    table.sort(out, function(a, b) if a.full ~= b.full then return b.full end return a.name < b.name end)
    shop.sig, shop.list = sig, out
    return out
end

-----------------------------------
-- RUN
-----------------------------------
local function yalms(d)                                        -- (5 yalms a second on foot)
    local m = math.floor(d / 300 + 0.5)
    return m < 1 and 'close by' or ('about ' .. m .. ' min')
end

function P.run(win, w, h)
    local cfg, ctx = win.cfg, win.ctx
    local x, y = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    if #cfg.pins == 0 then
        text(S.C.text, 'Pin the quests you want to do together, then plan them as one trip.')
        wrapped(S.C.dim, 'Right-click a quest in the QUESTS tab to pin it (up to 8). This page then puts all their stops in a short order and lists the items they need.')
        return
    end
    local cur = plan.current(cfg, ctx.level)
    local clicked, bw = S.button('##way_plan', plan.state == 'ready' and 'Plan again' or 'Plan my run', x, y, S.C.accent)
    if clicked then plan.start(win, win.zone_name) end
    if plan.state == 'ready' and #plan.stops > 0 then
        local hit, fw = S.button('##way_follow', cfg.run_on and 'Stop following' or 'Follow this run', x + bw + 10, y, cfg.run_on and S.C.dim or S.C.accent2)
        bw = bw + 10 + fw
        if hit then
            cfg.run_on = not cfg.run_on
            if cfg.run_on then cfg.guide_on = true end
            win.changed()
        end
    end
    local note = plan.state == 'working' and 'Working out the way...'
        or plan.stale(cfg) and 'Your pins have changed since: plan again.'
        or plan.state == 'ready' and string.format('%d stops, %s of walking and rides.', #plan.stops, (yalms(plan.total % 60000):gsub('close by', 'a few steps')))
        or string.format('%d pinned.', #cfg.pins)
    put(dl, x + bw + 16, y + 6, S.C.dim, note, 'small')
    local lw = math.floor(w * 0.60)
    imgui.SetCursorScreenPos({ x, y + 38 })
    imgui.BeginChild('##way_run_stops', { lw, h - 38 }, false)
    local d1 = imgui.GetWindowDrawList()
    if plan.state ~= 'ready' then
        for _, key in ipairs(cfg.pins) do
            local e = db.by_key[key]
            if e then
                local rx, ry, rw, hit = row(d1, '##way_run_pin_' .. key, 30)
                S.dot(d1, rx + 12, ry + 15, db.status(e, ctx.level))
                put(d1, rx + 28, ry + 6, S.C.text, fit(e.name, rw - 40))
                if hit then win.select(key) end
            end
        end
    end
    for _, s in ipairs(plan.state == 'ready' and plan.stops or {}) do
        local done = plan.done(s, cfg, ctx.level)
        local lines = {}
        local p = S.font('small')
        for _, st in ipairs(s.steps) do
            for i, l in ipairs(S.wrap(st.text, lw - 76)) do
                if i <= 2 then lines[#lines + 1] = i == 2 and S.fit(l .. ' ...', lw - 76) or l end
            end
        end
        S.unfont(p)
        if #lines == 0 then lines[1] = 'Take the quest.' end
        while #lines > 6 do table.remove(lines) end
        local rh = 46 + #lines * 16
        local rx, ry, rw, hit = row(d1, '##way_stop_' .. s.n, rh, cfg.run_on and cur == s)
        if hit then win.select(s.e.key) end
        local c = done and S.C.done or (cur == s and S.C.accent or S.C.dim)
        d1:AddCircleFilled({ rx + 18, ry + 20 }, 12, S.col(c, 0.22), 20)
        local num = tostring(s.n)
        put(d1, rx + 18 - #num * 3.5, ry + 13, c, num, 'small')
        local where = s.t.kind == 'npc' and (s.t.npc .. ', ' .. s.t.zone) or s.t.zone
        put(d1, rx + 40, ry + 5, done and S.C.faint or S.C.text, fit(where, rw - 170))
        local far = s.no_way and 'no way known' or yalms(s.walk or 0)
        put(d1, rx + rw - 100, ry + 8, S.C.faint, far, 'small')
        put(d1, rx + 40, ry + 25, done and S.C.faint or S.C.accent, fit(s.e.name, rw - 60, 'small'), 'small')
        for i, l in ipairs(lines) do put(d1, rx + 40, ry + 26 + i * 16, done and S.C.faint or S.C.dim, l, 'small') end
    end
    for _, e in ipairs(plan.state == 'ready' and plan.skipped or {}) do
        wrapped(S.C.faint, e.name .. ': left out, its steps name no place I know.')
    end
    imgui.EndChild()

    dl:AddLine({ x + lw + 10, y + 38 }, { x + lw + 10, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + lw + 22, y + 38 })
    imgui.BeginChild('##way_run_shop', { w - lw - 22, h - 38 }, false)
    local d2 = imgui.GetWindowDrawList()
    title('Shopping list')
    local list = P.shopping(win)
    if not bag.ready then
        small(S.C.dim, 'Reading the item names...')
    elseif #list == 0 then
        wrapped(S.C.dim, db.journal_found and 'Your pinned quests need no items that I can read from their steps.' or 'This list comes from the walkthroughs: install the Journal add-on to see it.')
    end
    for i, r in ipairs(list) do
        local rx, ry, rw, _, hot = row(d2, '##way_shop_' .. i, 40)
        local c = r.full and S.C.done or S.C.dim
        d2:AddRect({ rx + 4, ry + 5 }, { rx + 20, ry + 21 }, S.col(c), 4, 0, 1.5)
        if r.full then
            d2:AddLine({ rx + 7, ry + 13 }, { rx + 11, ry + 17 }, S.col(c), 2)
            d2:AddLine({ rx + 11, ry + 17 }, { rx + 17, ry + 9 }, S.col(c), 2)
        end
        put(d2, rx + 28, ry + 4, r.full and S.C.faint or S.C.text, fit(r.name, rw - 90))
        put(d2, rx + rw - 52, ry + 6, c, string.format('%d/%d', math.min(r.have, 999), r.n), 'small')
        local sub = (not r.full and r.stored > 0) and string.format('%d more in storage  -  %s', r.stored, table.concat(r.quests, ', ')) or table.concat(r.quests, ', ')
        put(d2, rx + 28, ry + 22, (not r.full and r.stored > 0) and S.C.active or S.C.faint, fit(sub, rw - 36, 'small'), 'small')
        if hot then imgui.SetTooltip(r.name .. '\nFor: ' .. table.concat(r.quests, ', ')) end
    end
    imgui.EndChild()
end

-----------------------------------
-- UNLOCKS
-----------------------------------
local seen = { sig = nil, pages = {} }

function P.unlock_pages(win)
    local cfg, ctx = win.cfg, win.ctx
    local sig = table.concat({ state.version, bag.version, tostring(ctx.level), tostring(cfg.jobs), tostring(cfg.all_eras), tostring(bag.ready) }, '|')
    if sig == seen.sig then return seen.pages end
    local out = {}
    for _, page in ipairs(unlocks.PAGES) do
        local p = { key = page.key, name = page.name, items = {}, done = 0 }
        for _, it in ipairs(page.items) do
            if not it.later or cfg.all_eras or (it.job and unlocks.has_job(it.job)) then
                local r = unlocks.look(it, ctx.level)
                p.items[#p.items + 1] = r
                if r.done then p.done = p.done + 1 end
            end
        end
        p.total = #p.items
        out[#out + 1] = p
    end
    local af = { key = 'af', name = 'Artifact armor', rows = {}, done = 0, total = 0 }
    for _, a in ipairs(unlocks.AF) do
        local r = { name = a[1], job = a[2], quests = {}, done = 0, has = a[2] <= 6 or unlocks.has_job(a[2]) }
        for i = 3, #a do
            local e = unlocks.quest(a[i])
            if e then
                local s = db.status(e, ctx.level)
                r.quests[#r.quests + 1] = { e = e, s = s }
                af.total = af.total + 1
                if s == db.DONE then r.done, af.done = r.done + 1, af.done + 1 end
            end
        end
        af.rows[#af.rows + 1] = r
    end
    table.sort(af.rows, function(a, b)                         -- your job, then the jobs you have
        local x = (a.job == ctx.job and 0) or (a.has and 1 or 2)
        local z = (b.job == ctx.job and 0) or (b.has and 1 or 2)
        if x ~= z then return x < z end
        return a.job < b.job
    end)
    out[#out + 1] = af
    seen.sig, seen.pages = sig, out
    return out
end

function P.unlocks(win, w, h)
    local cfg = win.cfg
    local x, y = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    local pages = P.unlock_pages(win)
    imgui.BeginChild('##way_unl_left', { 236, h }, false)
    local d1 = imgui.GetWindowDrawList()
    title(win.ctx.name and (win.ctx.name .. "'s unlocks") or 'Unlocks')
    local shown = pages[1]
    for _, p in ipairs(pages) do
        if p.key == cfg.unlock_page then shown = p end
    end
    for _, p in ipairs(pages) do
        local rx, ry, rw, hit = row(d1, '##way_unl_' .. p.key, 48, shown == p)
        if hit then cfg.unlock_page = p.key; win.changed() end
        put(d1, rx + 12, ry + 6, S.C.text, p.name)
        S.bar(d1, rx + 12, ry + 32, rw - 80, 5, p.total > 0 and p.done / p.total or 0, S.C.done)
        put(d1, rx + rw - 58, ry + 26, S.C.dim, string.format('%d/%d', p.done, p.total), 'small')
    end
    imgui.Dummy({ 1, 6 })
    wrapped(S.C.faint, 'Every character has a page of their own.')
    imgui.EndChild()
    dl:AddLine({ x + 244, y }, { x + 244, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + 256, y })
    imgui.BeginChild('##way_unl_right', { w - 256, h }, false)
    local d2 = imgui.GetWindowDrawList()
    for i, r in ipairs(shown.items or {}) do
        local rx, ry, rw, hit = row(d2, '##way_unl_i' .. i, 44)
        S.dot(d2, rx + 14, ry + 15, r.status)
        put(d2, rx + 30, ry + 5, r.done and S.C.dim or S.C.text, fit(r.name, 200))
        local tag = r.done and 'Unlocked' or S.STATUS_NAME[r.status]
        if r.status == db.UNKNOWN then tag = 'Not yet' end
        put(d2, rx + rw - 90, ry + 8, S.C[r.status] or S.C.dim, tag, 'small')
        local sub
        if r.done then sub = r.without and 'You have it already.' or (r.e and r.e.name) or ''
        elseif r.first then sub = r.e.name .. '  -  first: ' .. r.first.name
        elseif r.e then
            sub = r.e.name .. ((r.e.npc and r.e.npc ~= '') and ('  -  ' .. r.e.npc) or '') .. (r.e.zone and (', ' .. r.e.zone) or '')
        else sub = r.note or '' end
        if not r.done and r.level then sub = 'Lv.' .. r.level .. '  -  ' .. sub end
        put(d2, rx + 30, ry + 24, S.C.faint, fit(sub, rw - 130, 'small'), 'small')
        if hit and (r.first or r.e) then win.select((r.first or r.e).key) end
    end
    for _, r in ipairs(shown.rows or {}) do
        local rx, ry = imgui.GetCursorScreenPos()
        local rw = imgui.GetContentRegionAvail()
        put(d2, rx + 8, ry + 6, r.has and S.C.text or S.C.faint, r.name)
        put(d2, rx + 8, ry + 26, r.done == #r.quests and S.C.done or S.C.faint, string.format('%d of %d', r.done, #r.quests), 'small')
        local cw = math.floor((rw - 136) / 4)
        for i, q in ipairs(r.quests) do
            local cx = rx + 130 + (i - 1) * cw
            imgui.SetCursorScreenPos({ cx, ry + 2 })
            if imgui.InvisibleButton('##way_af_' .. q.e.key, { cw - 6, 42 }) then win.select(q.e.key) end
            local hot = imgui.IsItemHovered()
            d2:AddRectFilled({ cx, ry + 2 }, { cx + cw - 6, ry + 44 }, S.col(S.C[q.s] or S.C.dim, hot and 0.30 or (q.s == 'done' and 0.18 or 0.08)), 5)
            put(d2, cx + 8, ry + 6, q.s == 'locked' and S.C.dim or S.C.text, fit(q.e.name, cw - 22, 'small'), 'small')
            put(d2, cx + 8, ry + 24, S.C[q.s] or S.C.dim, S.STATUS_NAME[q.s], 'small')
            if hot then imgui.SetTooltip(q.e.name .. ((q.e.reward and q.e.reward ~= '') and ('\nReward: ' .. q.e.reward) or '')) end
        end
        imgui.SetCursorScreenPos({ rx, ry + 50 })
    end
    imgui.EndChild()
end

-----------------------------------
-- PROGRESS
-----------------------------------
local function ago(t)
    local d = os.time() - t
    if d < 3600 then return math.max(1, math.floor(d / 60)) .. ' min ago' end
    if d < 86400 then return math.floor(d / 3600) .. ' h ago' end
    return math.floor(d / 86400) .. ' d ago'
end

function P.progress(win, w, h)
    local cfg, ctx = win.cfg, win.ctx
    local x, y = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    local cw = math.floor((w - 40) / 3)
    local function areas(kind, list)
        local d = imgui.GetWindowDrawList()
        local done, total = 0, 0
        for _, a in ipairs(list) do
            if a.era or cfg.all_eras then local c = db.counts(kind, a.key, ctx.level); done, total = done + c.done, total + c.total end
        end
        local px, py = imgui.GetCursorScreenPos()
        put(d, px, py, S.C.accent, kind == 'quest' and 'QUESTS' or 'MISSIONS', 'small')
        put(d, px, py + 16, S.C.text, string.format('%d%%', total > 0 and math.floor(done * 100 / total) or 0), 'big')
        put(d, px + 90, py + 28, S.C.dim, string.format('%d of %d', done, total), 'small')
        imgui.Dummy({ 1, 58 })
        for _, a in ipairs(list) do
            if a.era or cfg.all_eras then
                local c = db.counts(kind, a.key, ctx.level)
                local rx, ry, rw, hit = row(d, '##way_prog_' .. kind .. a.key, 38)
                if hit then
                    cfg.tab = kind == 'quest' and 'quests' or 'missions'
                    cfg['area_' .. cfg.tab] = a.key
                    win.changed()
                end
                local pct = c.total > 0 and c.done / c.total or 0
                put(d, rx + 4, ry + 4, pct >= 1 and S.C.done or S.C.text, fit(a.name, rw - 100))
                put(d, rx + rw - 88, ry + 6, S.C.dim, string.format('%d/%d  %d%%', c.done, c.total, math.floor(pct * 100)), 'small')
                S.bar(d, rx + 4, ry + 27, rw - 12, 5, pct, pct >= 1 and S.C.gold or S.C.done)
            end
        end
    end
    imgui.BeginChild('##way_prog_q', { cw, h }, false); areas('quest', db.QUEST_AREAS); imgui.EndChild()
    dl:AddLine({ x + cw + 10, y }, { x + cw + 10, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + cw + 20, y })
    imgui.BeginChild('##way_prog_m', { cw, h }, false); areas('mission', db.MISSION_AREAS); imgui.EndChild()
    dl:AddLine({ x + cw * 2 + 30, y }, { x + cw * 2 + 30, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + cw * 2 + 40, y })
    imgui.BeginChild('##way_prog_r', { cw, h }, false)
    local d = imgui.GetWindowDrawList()
    title('Fame')
    for _, a in ipairs(fame.AREAS) do
        local lo, hi = fame.level(a.key)
        local rx, ry = imgui.GetCursorScreenPos()
        put(d, rx + 4, ry + 2, S.C.text, a.name)
        if lo then
            put(d, rx + cw - 70, ry + 2, S.C.gold, lo == hi and tostring(lo) or (lo .. ' to ' .. hi))
        else
            put(d, rx + 4, ry + 21, S.C.faint, fit('Ask ' .. a.who .. ' in ' .. a.where, cw - 12, 'small'), 'small')
        end
        imgui.Dummy({ 1, lo and 22 or 38 })
    end
    imgui.Dummy({ 1, 10 })
    title('Finished lately')
    local any = false
    for i = #cfg.history, math.max(1, #cfg.history - 11), -1 do
        local key, t = tostring(cfg.history[i]):match('^(.*)|(%d+)$')
        local e = key and db.by_key[key]
        if e then
            any = true
            local rx, ry, rw, hit = row(d, '##way_hist_' .. i, 26)
            if hit then win.select(key) end
            put(d, rx + 4, ry + 4, S.C.text, fit(e.name, rw - 90))
            put(d, rx + rw - 74, ry + 6, S.C.faint, ago(tonumber(t)), 'small')
        end
    end
    if not any then wrapped(S.C.faint, 'What you finish from now on shows here.') end
    imgui.EndChild()
end

return P
