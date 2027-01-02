--[[
Wayfarer - ui/pages.lua
The window's full-width pages: RUN (your pinned quests as one trip, and the shopping list), HUNTS, UNLOCKS, PROGRESS,
CURRENCY and STATS. CRAFTS is in ui/craft.lua, the page of one job in ui/jobs.lua.
]]
local imgui = require('core.pad').imgui                       -- (ImGui, and the controller walks over it)
local S = require('core.style')
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local needs = require('core.needs')
local plan = require('core.plan')
local fame = require('core.fame')
local unlocks = require('core.unlocks')
local wallet = require('core.wallet')
local stats = require('core.stats')
local miles = require('core.miles')
local hunts = require('core.hunts')
local gear = require('core.gear')
local sources = require('core.sources')
local keep = require('core.keep')
local news = require('core.news')
local pad = require('core.pad')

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

-- a star, for the drops you want
local function star(dl, x, y, r, c)
    local p = {}
    for i = 0, 9 do
        local a, d = -math.pi / 2 + i * math.pi / 5, i % 2 == 0 and r or r * 0.45
        p[i] = { x + math.cos(a) * d, y + math.sin(a) * d }
    end
    for i = 0, 9 do dl:AddTriangleFilled({ x, y }, p[i], p[(i + 1) % 10], c) end
end

P.H = { text = text, small = small, title = title, wrapped = wrapped, row = row, put = put, fit = fit }      -- (ui/craft.lua and ui/jobs.lua draw the same way)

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

-- the card at the mouse: the first ways to get it
local function source_card(win, id, head, foot)
    local bg = S.C.bg
    imgui.PushStyleColor(ImGuiCol_PopupBg, { bg[1], bg[2], bg[3], 0.97 })
    imgui.BeginTooltip()
    imgui.PushTextWrapPos(360)
    text(S.C.text, head)
    small(S.C.dim, foot)
    local l = id and sources.of(id, win.ctx.zone_id, win.zone_name) or {}
    for i = 1, math.min(4, #l) do small(S.C.accent, l[i].text .. '  -  ' .. l[i].sub) end
    small(S.C.faint, #l > 0 and (#l > 4 and 'Click: all ' .. #l .. ' places, and Guide me' or 'Click: Guide me') or 'No shop or monster that I know gives it')
    imgui.PopTextWrapPos()
    imgui.EndTooltip()
    imgui.PopStyleColor(1)
end

-- under the shopping list: what you carry that a quest still wants
local function keep_list(win, dl)
    imgui.Dummy({ 1, 12 })
    title("Don't sell these")
    local list = keep.list
    if #list == 0 then
        wrapped(S.C.dim, 'Nothing you carry is asked for by a quest you have left to do.')
        return
    end
    wrapped(S.C.faint, 'You carry them, and a quest you have not finished asks for them.')
    for i, r in ipairs(list) do
        local rx, ry, rw, hit, hot = row(dl, '##way_keep_' .. i, 40)
        put(dl, rx + 6, ry + 4, S.C.text, fit(r.name, rw - 60))
        put(dl, rx + rw - 40, ry + 6, S.C.dim, 'x' .. r.have, 'small')
        local names = {}
        for k, q in ipairs(r.quests) do names[k] = q.name end
        put(dl, rx + 6, ry + 22, S.C.faint, fit(table.concat(names, ', '), rw - 14, 'small'), 'small')
        if hot then imgui.SetTooltip(r.name .. '\nFor: ' .. table.concat(names, '\n     ', 1, math.min(8, #names)) .. (#names > 8 and '\n     and ' .. #names - 8 .. ' more' or '') .. '\nClick: open the first quest') end
        if hit then win.search[1] = ''; win.select(r.quests[1].key) end
    end
end

-----------------------------------
-- RUN
-----------------------------------
-- the quick trip: what is offered (core/quick.lua). Returns true while it has the page
local quick = require('core.quick')
local function offer(win, w, h)
    local st = quick.state
    if st == 'none' or quick.on(win.cfg) then return false end
    local x, y = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    local n = #quick.list
    local head = st == 'working' and 'Looking for short quests near you...'
        or st == 'wait' and 'Still reading your quests and bags. Try again in a moment.'
        or st == 'no steps' and 'This needs the walkthroughs of the Journal add-on.'
        or n == 0 and string.format('Nothing near you fits in %d minutes.', quick.asked)
        or string.format('%s, about %d minutes', n == 1 and '1 quest' or n .. ' quests', math.max(1, math.ceil(quick.minutes)))
    put(dl, x, y, S.C.text, head, 'title')
    imgui.SetCursorScreenPos({ x, y + 34 })
    if st == 'ready' then
        wrapped(S.C.dim, n == 0 and 'Try a longer trip, or another city. Only quests you can take now, with the items you carry and at your level, are counted.'
            or 'You can take these now and carry what they need. The time is a guess: walking, talking and a few fights. Your own pins are kept and come back afterwards.')
        imgui.Dummy({ 1, 6 })
    end
    for _, c in ipairs(quick.list) do
        local rx, ry, rw, hit = row(dl, '##way_quick_' .. c.e.key, 44)
        S.dot(dl, rx + 12, ry + 14, db.status(c.e, win.ctx.level))
        put(dl, rx + 28, ry + 4, S.C.text, fit(c.e.name, rw - 180))
        put(dl, rx + 28, ry + 24, S.C.dim, fit((c.e.npc or '') .. ((c.e.zone or '') ~= '' and ', ' .. c.e.zone or '') .. ((c.e.reward or '') ~= '' and '  -  ' .. c.e.reward or ''), rw - 180, 'small'), 'small')
        put(dl, rx + rw - 140, ry + 14, S.C.faint, string.format('alone %d min', math.max(1, math.ceil(c.alone))), 'small')
        if hit then win.select(c.e.key) end
    end
    imgui.Dummy({ 1, 8 })
    local bx, by = imgui.GetCursorScreenPos()
    if n > 0 then
        local go, gw = S.button('##way_quick_go', 'Start this trip', bx, by, S.C.accent)
        bx = bx + gw + 10
        if go then quick.go(win, win.zone_name) return true end
    end
    if st ~= 'working' then
        for _, m in ipairs({ 15, 30, 60 }) do
            local hit, mw = S.button('##way_quick_m' .. m, m .. ' minutes', bx, by, m == quick.asked and S.C.accent2 or S.C.dim)
            bx = bx + mw + 6
            if hit then quick.start(win, m, win.zone_name) end
        end
    end
    if S.button('##way_quick_no', 'Not now', bx + 4, by, S.C.dim) then quick.reset() end
    return true
end

local function yalms(d)                                        -- (5 yalms a second on foot)
    local m = math.floor(d / 300 + 0.5)
    return m < 1 and 'close by' or ('about ' .. m .. ' min')
end

function P.run(win, w, h)
    local cfg, ctx = win.cfg, win.ctx
    local x, y = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    if offer(win, w, h) then return end
    if quick.on(cfg) then
        if S.button('##way_quick_end', 'End the quick trip', x + w - 176, y, S.C.accent2, 170) then quick.stop(win) return end
    elseif S.button('##way_quick', 'Plan a quick trip', x + w - 176, y, S.C.accent2, 170) then
        quick.start(win, 15, win.zone_name)
        return
    end
    imgui.SetCursorScreenPos({ x, y })
    if #cfg.pins == 0 then
        imgui.Dummy({ 1, 34 })
        text(S.C.text, 'Pin the quests you want to do together, then plan them as one trip.')
        wrapped(S.C.dim, 'Right-click a quest in the QUESTS tab and pick Pin to tracker (up to 8). This page then puts all their stops in a short order and lists the items they need.')
        S.child('##way_run_keep', { math.floor(w * 0.6), h - 110 })
        keep_list(win, imgui.GetWindowDrawList())
        imgui.EndChild()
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
            if cfg.run_on then cfg.guide_on, cfg.hunt = true, '' end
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
    S.child('##way_run_stops', { lw, h - 38 })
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
    S.child('##way_run_shop', { w - lw - 22, h - 38 })
    local d2 = imgui.GetWindowDrawList()
    title('Shopping list')
    local list = P.shopping(win)
    if not bag.ready then
        small(S.C.dim, 'Reading the item names...')
    elseif #list == 0 then
        wrapped(S.C.dim, db.journal_found and 'Your pinned quests need no items that I can read from their steps.' or 'This list comes from the walkthroughs: install the Journal add-on to see it.')
    end
    for i, r in ipairs(list) do
        local rx, ry, rw, hit, hot = row(d2, '##way_shop_' .. i, 40)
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
        if hot or hit then
            local pick = r.g[1]                                -- (one of several will do: the first we know a source of)
            for _, it in ipairs(r.g) do if sources.knows(win.item_id(it.plain) or 0) then pick = it break end end
            local id = win.item_id(pick.plain)
            if hit and id then win.where(id, pick.name) elseif hot then source_card(win, id, r.name, 'For: ' .. table.concat(r.quests, ', ')) end
        end
    end
    keep_list(win, d2)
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
        local show = not a.later or cfg.all_eras or r.has
        for i = 3, show and #a or 0 do
            local e = unlocks.quest(a[i])
            if e then
                local s = db.status(e, ctx.level)
                r.quests[#r.quests + 1] = { e = e, s = s }
                af.total = af.total + 1
                if s == db.DONE then r.done, af.done = r.done + 1, af.done + 1 end
            end
        end
        if show then af.rows[#af.rows + 1] = r end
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
    local pages, jobs = {}, require('ui.jobs')
    local one = jobs.look(win)
    pages[1] = { key = 'job', name = 'One job, step by step', done = one.done, total = one.all, draw = jobs.draw }
    for _, p in ipairs(P.unlock_pages(win)) do pages[#pages + 1] = p end
    S.child('##way_unl_left', { 236, h })
    local d1 = imgui.GetWindowDrawList()
    title(win.ctx.name and (win.ctx.name .. "'s unlocks") or 'Unlocks')
    local shown = pages[2]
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
    S.child('##way_unl_right', { w - 256, h })
    local d2 = imgui.GetWindowDrawList()
    if shown.draw then shown.draw(win, d2) end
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
        imgui.SetCursorScreenPos({ rx, ry + 46 })
        imgui.Dummy({ 1, 0 })                                 -- (the page ends with an item, or ImGui can't tell how long it is)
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
    S.child('##way_prog_q', { cw, h }); areas('quest', db.QUEST_AREAS); imgui.EndChild()
    dl:AddLine({ x + cw + 10, y }, { x + cw + 10, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + cw + 20, y })
    S.child('##way_prog_m', { cw, h }); areas('mission', db.MISSION_AREAS); imgui.EndChild()
    dl:AddLine({ x + cw * 2 + 30, y }, { x + cw * 2 + 30, y + h }, S.col(S.C.line), 1)
    imgui.SetCursorScreenPos({ x + cw * 2 + 40, y })
    S.child('##way_prog_r', { cw, h })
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

-----------------------------------
-- HUNTS
-----------------------------------
-- the card at the mouse: what an item is
local function item_card(id, name)
    local i = gear.info(id)
    if i == nil then return end
    local bg = S.C.bg
    imgui.PushStyleColor(ImGuiCol_PopupBg, { bg[1], bg[2], bg[3], 0.97 })
    imgui.BeginTooltip()
    imgui.PushTextWrapPos(330)
    text(S.C.text, name)
    if i.who ~= '' or i.marks ~= '' then small(S.C.accent, i.who .. (i.who ~= '' and i.marks ~= '' and '   ' or '') .. i.marks) end
    if i.about ~= '' then text(S.C.dim, i.about) end
    imgui.PopTextWrapPos()
    imgui.EndTooltip()
    imgui.PopStyleColor(1)
end

function P.hunts(win, w, h)
    local cfg = win.cfg
    local zone_of = win.zone_name or function() return nil end
    local x, y = imgui.GetCursorScreenPos()
    local lw = math.floor(w * 0.46)
    local groups = hunts.rows(win.search[1], cfg.all_eras, zone_of)
    if win.search[1] == '' and next(cfg.wanted) then           -- the ones with a drop you starred, on top
        local mine = { title = 'What you want', list = {} }
        for _, g in ipairs(groups) do for _, m in ipairs(g.list) do if #news.wanted(cfg, m) > 0 then mine.list[#mine.list + 1] = m end end end
        if #mine.list > 0 then
            local all = { mine }
            for _, g in ipairs(groups) do all[#all + 1] = g end
            groups = all
        end
    end
    S.child('##way_hunt_list', { lw, h })
    local dl = imgui.GetWindowDrawList()
    if #groups == 0 then wrapped(S.C.dim, 'No monster, gear or zone with those words. The x empties the search.') end
    for gi, g in ipairs(groups) do
        title(g.title)
        for _, m in ipairs(g.list) do
            local rx, ry, rw, clicked = row(dl, '##way_hunt_' .. (gi == 1 and g.title == 'What you want' and 'mine_' or '') .. m.name, 42, cfg.hunt_sel == m.name)
            local ready, on = hunts.ready(m), cfg.hunt == m.name
            local tag = on and 'Guiding' or ready and 'You have it' or ''
            local n, lacks = tonumber(cfg.beaten[m.name]) or 0, next(cfg.wanted) and news.wanted(cfg, m) or {}
            local name = fit(m.name, rw - 150)
            put(dl, rx + 10, ry + 3, S.C.text, name)
            if n > 0 then                                      -- beaten: a check mark, and how often
                local p = S.font('body')
                local nx = rx + 18 + imgui.CalcTextSize(name)
                S.unfont(p)
                dl:AddLine({ nx, ry + 12 }, { nx + 4, ry + 16 }, S.col(S.C.done), 2)
                dl:AddLine({ nx + 4, ry + 16 }, { nx + 11, ry + 7 }, S.col(S.C.done), 2)
                if n > 1 then put(dl, nx + 15, ry + 5, S.C.done, 'x' .. n, 'small') end
            end
            if #lacks > 0 then star(dl, rx + 16, ry + 31, 6, S.col(S.C.gold)) end
            put(dl, rx + (#lacks > 0 and 27 or 10), ry + 23, #lacks > 0 and S.C.gold or S.C.dim, fit(#lacks > 0 and table.concat(lacks, ', ') or m.gear, rw - 40, 'small'), 'small')
            if tag ~= '' then
                local p = S.font('small')
                local tw = imgui.CalcTextSize(tag)
                S.unfont(p)
                put(dl, rx + rw - tw - 12, ry + 5, on and S.C.accent or S.C.done, tag, 'small')
            end
            if clicked then cfg.hunt_sel = m.name; pad.jump('^##way_hunt_go$'); win.changed() end
        end
        imgui.Dummy({ 1, 6 })
    end
    imgui.EndChild()
    imgui.GetWindowDrawList():AddLine({ x + lw + 10, y }, { x + lw + 10, y + h }, S.col(S.C.line), 1)

    imgui.SetCursorScreenPos({ x + lw + 24, y })
    S.child('##way_hunt_sheet', { w - lw - 24, h })
    local m = hunts.by_name[cfg.hunt_sel or '']
    if m == nil then
        text(S.C.text, 'Monsters you call with an item')
        wrapped(S.C.dim, 'Pick one to see what it drops, what it takes and where to trade it. Guide me leads you there.')
        wrapped(S.C.dim, 'Looking for one piece of gear? Type its name in the search box.')
    else
        local p = S.font('title')
        text(S.C.text, m.name)
        S.unfont(p)
        small(S.C.dim, m.group .. '  -  ' .. (zone_of(m.zone_id) or '?'))
        local won = tonumber(cfg.beaten[m.name]) or 0
        if won > 0 then small(S.C.done, won == 1 and 'You beat it once' or 'You beat it ' .. won .. ' times') end
        imgui.Dummy({ 1, 6 })
        title('Trade it')
        for _, i in ipairs(m.items) do
            local n, kept = bag.have_id(i[2])
            local tx, ty = imgui.GetCursorScreenPos()
            text(n >= i[3] and S.C.done or S.C.text, string.format('%s  %d/%d', i[1], math.min(n, i[3]), i[3]))
            local over = imgui.IsItemHovered()
            pad.item('##way_hunt_take_' .. i[2], tx - 4, ty, w - lw - 40, 22)
            if over or imgui.IsItemHovered() then item_card(i[2], i[1]) end
            if n < i[3] and sources.knows(i[2]) then
                local wx, wy = imgui.GetCursorScreenPos()
                if S.button('##way_hunt_src_' .. i[2], 'Where do I get this?', wx, wy, S.C.accent2) then win.where(i[2], i[1]) end
                imgui.SetCursorScreenPos({ wx, wy + 32 })
                imgui.Dummy({ 1, 2 })
            end
            if n < i[3] and kept > 0 then small(S.C.gold, kept .. ' in storage') end
        end
        small(S.C.faint, 'Servers with the Dungeons mod: the Dungeon Guide sells it for coins.')
        imgui.Dummy({ 1, 6 })
        title('Where')
        wrapped(S.C.text, #m.spots > 1 and string.format('A ??? in %s, in one of %d places. It moves after each fight.', zone_of(m.zone_id) or '?', #m.spots)
            or string.format('%s in %s.', m.name == 'Bugbear Matman' and 'The Moblin Showman' or 'A ???', zone_of(m.zone_id) or '?'))
        imgui.Dummy({ 1, 6 })
        local bx, by = imgui.GetCursorScreenPos()
        local on = cfg.guide_on and cfg.hunt == m.name
        local hit, bw = S.button('##way_hunt_go', on and 'Stop guiding' or 'Guide me', bx, by, S.C.accent)
        if hit then win.hunt(not on and m.name or nil) end
        if on and #m.spots > 1 then
            if S.button('##way_hunt_next', string.format('Next spot (%d of %d)', hunts.spot(cfg, m), #m.spots), bx + bw + 10, by, S.C.accent) then win.hunt_next() end
        end
        imgui.SetCursorScreenPos({ bx, by + 34 })
        imgui.Dummy({ 1, 4 })
        local sdl = imgui.GetWindowDrawList()
        for pass = 1, 2 do     -- gear first, then the rest
            local head = false
            for _, d in ipairs(m.drops) do
                if (d[5] == true) == (pass == 1) then
                    if not head then title(pass == 1 and 'Drops: gear' or 'Drops: other'); head = true end
                    local dx, dy = imgui.GetCursorScreenPos()
                    local dw = math.max(80, (imgui.GetContentRegionAvail()))
                    local n, kept = bag.have_id(d[2])
                    local have, chance = d[5] and n + kept > 0, hunts.chance(d)
                    local fp = S.font('small')
                    local tw = imgui.CalcTextSize(chance)
                    S.unfont(fp)
                    local want = cfg.wanted['i' .. d[2]] == true
                    star(sdl, dx + 6, dy + 9, 6, S.col(want and S.C.gold or S.C.faint, want and 1 or 0.35))
                    put(sdl, dx + 18, dy, have and S.C.done or pass == 1 and S.C.text or S.C.dim, fit(hunts.drop_name(d) .. (d[4] > 1 and ' (up to ' .. d[4] .. ')' or '') .. (have and '  - you have it' or ''), dw - 18 - tw - 24))
                    put(sdl, dx + dw - tw - 8, dy + 2, d[3] >= 99.95 and S.C.done or d[3] < 10 and S.C.gold or S.C.dim, chance, 'small')
                    if imgui.InvisibleButton('##way_drop_' .. d[2], { dw, 20 }) then
                        cfg.wanted['i' .. d[2]] = not want or nil
                        win.changed()
                    end
                    if imgui.IsItemHovered() then sdl:AddRectFilled({ dx - 4, dy - 1 }, { dx + dw, dy + 20 }, S.col(S.C.row_hot), 4); item_card(d[2], hunts.drop_name(d)) end
                end
            end
            if head then imgui.Dummy({ 1, 6 }) end
        end
        wrapped(S.C.faint, 'Click a drop to star it: the monster goes on top of the list, and a card tells you when you carry everything it takes.')
        wrapped(S.C.faint, "The chance to get at least one, at the normal rate. Treasure Hunter and your server's drop rate raise it.")
    end
    imgui.EndChild()
end

-----------------------------------
-- CURRENCY
-----------------------------------
function P.currency(win, w, h)
    local cfg = win.cfg
    local x, y = imgui.GetCursorScreenPos()
    wallet.look(cfg, win.send)
    if wallet.have == nil then
        if wallet.none() then
            text(S.C.text, 'This server did not answer.')
            wrapped(S.C.dim, 'This tab needs an XI: Forever Offline server that has the !wallet command.')
            local _, by = imgui.GetCursorScreenPos()
            if S.button('##way_wallet_again', 'Ask again', x, by + 8, S.C.accent) then wallet.reset() end
        else
            text(S.C.dim, 'Asking the server...')
        end
        return
    end
    -- three columns, each next group in the shortest one
    local cw = math.floor((w - 40) / 3)
    local cols = { {}, {}, {} }
    local high = { 0, 0, 0 }
    local timers = wallet.timers()
    if timers then
        cols[1][1], high[1] = { 'Dynamis timers', rows = timers }, 34
        for _, r in ipairs(timers) do high[1] = high[1] + (r.note and 46 or 28) end
    end
    for i, g in ipairs(wallet.rows()) do
        local c = i <= 3 and i or 1
        if i > 3 then for k = 2, 3 do if high[k] < high[c] then c = k end end end
        cols[c][#cols[c] + 1] = g
        high[c] = high[c] + 34
        for _, r in ipairs(g.rows) do high[c] = high[c] + ((r.note or r.bag > 0) and 46 or 28) end
    end
    local dl = imgui.GetWindowDrawList()
    for c = 1, 3 do
        local px = x + (c - 1) * (cw + 20)
        if c > 1 then dl:AddLine({ px - 10, y }, { px - 10, y + h }, S.col(S.C.line), 1) end
        imgui.SetCursorScreenPos({ px, y })
        S.child('##way_cur_' .. c, { cw, h })
        local d = imgui.GetWindowDrawList()
        for _, g in ipairs(cols[c]) do
            title(g[1])
            for _, r in ipairs(g.rows) do
                local rx, ry = imgui.GetCursorScreenPos()
                local amount = r.value or wallet.comma(r.n)
                local some = r.value ~= nil or r.n + r.bag > 0
                local p = S.font('body')
                local aw = imgui.CalcTextSize(amount)
                S.unfont(p)
                put(d, rx + 4, ry + 2, some and S.C.text or S.C.faint, fit(r.name, cw - 28 - aw))
                put(d, rx + cw - 14 - aw, ry + 2, r.ready and S.C.done or some and S.C.gold or S.C.faint, amount)
                if (r.gained or 0) ~= 0 then
                    local s = (r.gained > 0 and '+' or '') .. wallet.comma(r.gained)
                    local p2 = S.font('small')
                    local sw = imgui.CalcTextSize(s)
                    S.unfont(p2)
                    put(d, rx + cw - 24 - aw - sw, ry + 4, r.gained > 0 and S.C.done or S.C.dim, s, 'small')
                end
                local under = (r.bag or 0) > 0 and ('and ' .. wallet.comma(r.bag) .. ' in your bag') or r.note
                if under then put(d, rx + 4, ry + 21, S.C.dim, fit(under, cw - 20, 'small'), 'small') end
                imgui.Dummy({ 1, under and 40 or 22 })
            end
            imgui.Dummy({ 1, 8 })
        end
        if c == 1 then wrapped(S.C.faint, 'Green: earned since you first opened this tab after starting the game.') end
        imgui.EndChild()
    end
end

-----------------------------------
-- STATS
-----------------------------------
local function width(s, font)
    local p = S.font(font or 'body')
    local n = imgui.CalcTextSize(s)
    S.unfont(p)
    return n
end

-- a name, its number at the right, and what this session added in green before it
local function number_row(d, cw, name, n, gained, star)
    local x, y = imgui.GetCursorScreenPos()
    local amount = type(n) == 'string' and n or wallet.comma(n)
    local some = type(n) == 'string' or n > 0
    local aw = width(amount)
    put(d, x + 4, y + 2, some and S.C.text or S.C.faint, name)
    if star then put(d, x + 8 + width(name), y + 1, S.C.faint, '*', 'small') end
    put(d, x + cw - 14 - aw, y + 2, some and S.C.gold or S.C.faint, amount)
    if (gained or 0) > 0 then
        local s = '+' .. wallet.comma(gained)
        put(d, x + cw - 24 - aw - width(s, 'small'), y + 4, S.C.done, s, 'small')
    end
    imgui.Dummy({ 1, 22 })
end

function P.stats(win, w, h)
    local cfg = win.cfg
    local x, y = imgui.GetCursorScreenPos()
    stats.look(cfg, win.send)
    local v = stats.have
    if v == nil then
        if stats.none() then
            text(S.C.text, 'This server did not answer.')
            wrapped(S.C.dim, 'This tab needs an XI: Forever Offline server that has the !lifestats command.')
            local _, by = imgui.GetCursorScreenPos()
            if S.button('##way_stats_again', 'Ask again', x, by + 8, S.C.accent) then stats.reset() end
        else
            text(S.C.dim, 'Asking the server...')
        end
        return
    end
    local cw = math.floor((w - 40) / 3)
    local dl = imgui.GetWindowDrawList()
    local function column(c, draw)
        local px = x + (c - 1) * (cw + 20)
        if c > 1 then dl:AddLine({ px - 10, y }, { px - 10, y + h }, S.col(S.C.line), 1) end
        imgui.SetCursorScreenPos({ px, y })
        imgui.PushStyleColor(ImGuiCol_ScrollbarGrab, { S.C.gold[1], S.C.gold[2], S.C.gold[3], 0.45 })
        S.child('##way_stats_' .. c, { cw, h })
        local d = imgui.GetWindowDrawList()
        draw(d)
        if imgui.GetScrollMaxY() - imgui.GetScrollY() > 6 then      -- (an arrow at the bottom while there is more below)
            local mx, my = px + cw / 2, y + h - 5
            d:AddTriangleFilled({ mx - 8, my - 7 }, { mx + 8, my - 7 }, { mx, my + 1 }, S.col(S.C.gold))
        end
        imgui.EndChild()
        imgui.PopStyleColor(1)
    end
    local function group(d, name, list)
        title(name)
        for _, r in ipairs(list) do number_row(d, cw, r[2], v[r[1]] or 0, v['s_' .. r[1]], r.new) end
        imgui.Dummy({ 1, 8 })
    end

    column(1, function(d)
        title('Time played')
        local px, py = imgui.GetCursorScreenPos()
        put(d, px + 4, py + 2, S.C.text, stats.time(v.play or 0), 'big')
        if (v.s_play or 0) >= 60 then
            local s = '+' .. stats.time(v.s_play)
            put(d, px + cw - 14 - width(s, 'small'), py + 14, S.C.done, s, 'small')
        end
        put(d, px + 4, py + 40, S.C.dim, (v.born or 0) > 0 and ('Adventuring since ' .. os.date('%B %d, %Y', v.born):gsub(' 0', ' ')) or '', 'small')
        imgui.Dummy({ 1, 66 })
        local ahead, lately = miles.ahead(3), miles.lately(cfg, 3)
        if #ahead > 0 then title('Next milestones') end
        for _, m in ipairs(ahead) do
            local rx, ry = imgui.GetCursorScreenPos()
            local s = math.floor(m.have * 100 / m.need) .. '%'
            put(d, rx + 4, ry + 2, S.C.text, fit(m.text, cw - 70))
            put(d, rx + cw - 14 - width(s, 'small'), ry + 4, S.C.dim, s, 'small')
            S.bar(d, rx + 4, ry + 23, cw - 18, 5, m.have / m.need, S.C.gold)
            imgui.Dummy({ 1, 34 })
        end
        for _, m in ipairs(lately) do
            local rx, ry = imgui.GetCursorScreenPos()
            local s = ago(m.time)
            put(d, rx + 4, ry + 2, S.C.done, fit(m.text, cw - 100, 'small'), 'small')
            put(d, rx + cw - 14 - width(s, 'small'), ry + 2, S.C.faint, s, 'small')
            imgui.Dummy({ 1, 18 })
        end
        imgui.Dummy({ 1, 8 })
        title('Time on each job *')
        local jobs = stats.jobs()
        for _, j in ipairs(jobs) do
            local rx, ry = imgui.GetCursorScreenPos()
            local s = stats.time(j.s)
            put(d, rx + 4, ry + 2, S.C.text, j.name)
            put(d, rx + cw - 14 - width(s, 'small'), ry + 4, S.C.dim, s, 'small')
            S.bar(d, rx + 4, ry + 23, cw - 18, 5, j.s / jobs[1].s, S.C.accent2)
            imgui.Dummy({ 1, 34 })
        end
        if #jobs == 0 then wrapped(S.C.faint, 'Starts to fill in a minute.') end
        imgui.Dummy({ 1, 8 })
        group(d, 'Along the way', stats.LIFE)
        wrapped(S.C.faint, 'Green: since you logged in.' .. ((v.since or 0) > 0 and ('  * Counted since ' .. os.date('%B %d, %Y', v.since):gsub(' 0', ' ') .. '.') or ''))
    end)

    column(2, function(d)
        group(d, 'Combat', stats.COMBAT)
        title('Your biggest hits *')
        for _, b in ipairs(stats.BEST) do
            local r = cfg.best[b[1]]
            local rx, ry = imgui.GetCursorScreenPos()
            number_row(d, cw, b[2], r and r.n or 0)
            if r then
                local s = ((r.with or '') ~= '' and r.with or '') .. (((r.with or '') ~= '' and (r.on or '') ~= '') and ' on ' or ((r.on or '') ~= '' and 'on ' or '')) .. (r.on or '')
                put(d, rx + 4, ry + 21, S.C.dim, fit(s, cw - 20, 'small'), 'small')
                imgui.Dummy({ 1, 16 })
            end
        end
        imgui.Dummy({ 1, 8 })
        group(d, 'Marks earned in all', stats.MARKS)
    end)

    column(3, function(d)
        title('Boss Rush')
        for _, r in ipairs(stats.RUSH) do number_row(d, cw, r[2], v[r[1]] or 0, v['s_' .. r[1]], r.new) end
        if (v.brfast or 0) > 0 then number_row(d, cw, 'Fastest clear', stats.clock(v.brfast), 0, true) end
        if (v.brfasth or 0) > 0 then number_row(d, cw, 'Fastest Hard Mode clear', stats.clock(v.brfasth), 0, true) end
        for _, b in ipairs(stats.bosses or {}) do number_row(d, cw, b.name, b.n, 0, true) end
        imgui.Dummy({ 1, 8 })
        title('Notorious monsters *')
        number_row(d, cw, 'Defeated', v.nms or 0, v.s_nms)
        for _, m in ipairs(stats.nms or {}) do
            local rx, ry = imgui.GetCursorScreenPos()
            number_row(d, cw, fit(m.name, cw - 70), m.n)
            put(d, rx + 4, ry + 21, S.C.dim, fit(win.zone_name(m.zone) or '', cw - 20, 'small'), 'small')
            imgui.Dummy({ 1, 16 })
        end
        if (v.nms or 0) == 0 then wrapped(S.C.faint, 'Every one you defeat from now on is listed here.') end
    end)
end

return P
