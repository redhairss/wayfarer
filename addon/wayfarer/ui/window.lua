--[[
Wayfarer - ui/window.lua
The main window: a header with the tabs and a search box, then three columns: the areas, the quests or missions of
the one picked, and the sheet of the one picked (banner, status, details, steps you can tick, notes, pin to the tracker).
The full-width pages (RUN, HUNTS, UNLOCKS, PROGRESS, CURRENCY, STATS) are in ui/pages.lua, CRAFTS in ui/craft.lua.
]]

local imgui = require('core.pad').imgui                       -- (ImGui, and the controller walks over it)
local S = require('core.style')
local db = require('core.db')
local state = require('core.state')
local bag = require('core.bag')
local needs = require('core.needs')
local fame = require('core.fame')
local suggest = require('core.suggest')
local pages = require('ui.pages')
local menu = require('ui.menu')
local pad = require('core.pad')
local keys = require('ui.keys')
local quick = require('core.quick')
local hunts = require('core.hunts')
local go = require('core.go')
local sources = require('core.sources')
local wait = require('core.wait')
local ready = require('core.ready')
local report = require('core.report')
local crafts = require('ui.craft')

local W = {}

W.open = { false }
W.cfg = nil              -- the settings (wayfarer.lua)
W.ctx = {}               -- { level, zone_name, zone_id } from the game, each frame
W.on_change = nil        -- called when a setting changed (wayfarer.lua saves)
W.search = { '' }
W.scope = 'all'          -- where the search looks (SCOPES)
W.version = 0            -- bumped when a setting, tick or pin changes
W.zone_name = nil        -- zone id -> name (wayfarer.lua)

local TABS = {
    { key = 'overview', text = 'OVERVIEW' },
    { key = 'missions', text = 'MISSIONS' },
    { key = 'quests', text = 'QUESTS' },
    { key = 'here', text = 'THIS ZONE' },
    { key = 'run', text = 'RUN' },
    { key = 'hunts', text = 'HUNTS' },
    { key = 'crafts', text = 'CRAFTS' },
    { key = 'unlocks', text = 'UNLOCKS' },
    { key = 'progress', text = 'PROGRESS' },
    { key = 'currency', text = 'CURRENCY', server = true },
    { key = 'stats', text = 'STATS', server = true },
    { key = 'settings', text = 'SETTINGS' },
}

local FILTERS = {
    { key = 'all', text = 'All' },
    { key = 'active', text = 'In progress' },
    { key = 'open', text = 'Available' },
    { key = 'done', text = 'Done' },
    { key = 'locked', text = 'Locked' },
    { key = 'hidden', text = 'Hidden' },                       -- (only while something is hidden)
}

local SCOPES = {
    { key = 'all', text = 'Everything' },
    { key = 'reward', text = 'Rewards' },
    { key = 'items', text = 'Items needed' },
}

local ORDER = { active = 1, open = 2, locked = 3, unknown = 4, done = 5 }

local cache = { version = -1, key = nil, list = {} }
local settings_page                                            -- (further down)

local function changed()
    cache.version = -1
    W.version = W.version + 1
    if W.on_change then
        W.on_change()
    end
end

W.changed = changed

-----------------------------------
-- small helpers
-----------------------------------
function W.ticks(key)
    local set = {}
    for n in tostring(W.cfg.ticks[key] or ''):gmatch('%d+') do
        set[tonumber(n)] = true
    end
    return set
end

function W.set_tick(key, i, on)
    local set = W.ticks(key)
    set[i] = on or nil
    local out = {}
    for n in pairs(set) do
        out[#out + 1] = n
    end
    table.sort(out)
    W.cfg.ticks[key] = (#out > 0) and table.concat(out, ',') or nil
    wait.ticked(key, i, on and true or false)
    changed()
end

function W.pinned(key)
    for i, k in ipairs(W.cfg.pins) do
        if k == key then
            return i
        end
    end
    return nil
end

function W.toggle_pin(key)
    local i = W.pinned(key)
    if i then
        table.remove(W.cfg.pins, i)
    elseif #W.cfg.pins < 8 then
        table.insert(W.cfg.pins, key)
    elseif W.say then
        W.say('The tracker is full: 8 pinned. Unpin one first (right-click it).')
    end
    changed()
end

-- a quest you just accepted (core/autotick.lua)
function W.accepted(e)
    W.cfg.hidden[e.key] = nil
    if W.cfg.pin_new == false or quick.on(W.cfg) or W.pinned(e.key) then return end
    if #W.cfg.pins < 8 then table.insert(W.cfg.pins, e.key) elseif W.say then W.say(e.name .. ' is not on the tracker: it is full (8).') end
    changed()
end

-- one you will never do: out of the lists, the suggestions and the cards
function W.hide(key, on)
    W.cfg.hidden[key] = on and true or nil
    if on then
        local i = W.pinned(key)
        if i then table.remove(W.cfg.pins, i) end
        if W.cfg.guide_key == key then W.cfg.guide_key = '' end
    elseif next(W.cfg.hidden) == nil and W.cfg.filter == 'hidden' then
        W.cfg.filter = 'all'
    end
    suggest.reset()
    changed()
end

-- the game's number of an item known by its plain name, one we know a source of if there is one
function W.item_id(plain)
    local ids = (bag.names[plain] or {}).ids or {}
    for _, id in ipairs(ids) do if sources.knows(id) then return id end end
    return ids[1]
end

-- a card with every way to get an item; a click leads there
function W.where(id, name)
    local rows = {}
    for i, r in ipairs(sources.of(id, W.ctx.zone_id, W.zone_name)) do
        rows[i] = { r.text, r.to and function() W.go(r.to) end or r.craft and function() crafts.open(W, r.craft) end or nil, r.sub, r.craft and 'Open' or nil }
    end
    if #rows == 0 then rows[1] = { 'No shop, monster or craft that I know', nil, 'A quest, a chest or an event may give it' } end
    menu.choose('Where to get ' .. (name or sources.name(id) or 'it'), rows)
end

-- the arrow to a person, zone or monster, whatever the quests say (nil: stop)
function W.go(p)
    go.stop(W.cfg)
    if p then
        go.start(W.cfg, p, W.zone_name)
        if W.say then W.say('Leading you to ' .. p.name .. (p.kind ~= 'zone' and ', ' .. (W.zone_name(p.zone_id) or '?') or '') .. '. /way go stops it.') end
    end
    changed()
end

-- to the top of the tracker (the arrow follows the first one when you picked none)
function W.pin_first(key)
    local i = W.pinned(key)
    if i then
        table.insert(W.cfg.pins, 1, table.remove(W.cfg.pins, i))
        changed()
    end
end

-- the quest the arrow follows (nil: stop)
function W.guide(key)
    go.stop(W.cfg)
    hunts.stop(W.cfg)
    if key then
        W.cfg.guide_key, W.cfg.guide_on, W.cfg.run_on = key, true, false
    else
        W.cfg.guide_key, W.cfg.guide_on = '', false
    end
    changed()
end

-- a notorious monster's place, before any quest (nil: stop, and back to the quests)
function W.hunt(name)
    go.stop(W.cfg)
    if name then hunts.follow(W.cfg, name) else hunts.stop(W.cfg) end
    changed()
end

function W.hunt_next()
    hunts.next_spot(W.cfg)
    changed()
end

-- a quest or mission was finished (core/autotick.lua)
function W.finished(e)
    fame.earned(e)
    wait.finished(e)
    table.insert(W.cfg.history, e.key .. '|' .. os.time())
    while #W.cfg.history > 40 do table.remove(W.cfg.history, 1) end
    for k in pairs(W.cfg.kills) do
        if k:sub(1, #e.key + 1) == e.key .. '#' then W.cfg.kills[k] = nil end
    end
    require('ui.alerts').finished(W, e)
    local at = W.cfg.unpin_done ~= false and W.pinned(e.key)
    if at then                                                  -- off the tracker; a mission makes room for the next one
        table.remove(W.cfg.pins, at)
        local n = e.kind == 'mission' and db.next_with_steps(e)
        local s = n and db.status(n, W.ctx.level)
        if n and (s == db.ACTIVE or s == db.OPEN) then
            if not W.pinned(n.key) then table.insert(W.cfg.pins, at, n.key) end
            if W.cfg.guide_key == e.key then W.cfg.guide_key = n.key end
        end
    end
    changed()
end

function W.set_note(key, text)
    text = tostring(text or '')
    W.cfg.notes[key] = text:find('%S') and text or nil
    changed()
end

function W.select(key)
    local e = db.by_key[key]
    if e == nil then
        return
    end
    W.cfg.selected = key
    W.cfg.tab = e.kind == 'mission' and 'missions' or 'quests'
    W.cfg['area_' .. W.cfg.tab] = e.area
    W.open[1] = true
    pad.jump('^##way_guide$', '^##way_pin$')
    changed()
end

-- open it with the cursor in its notes
function W.write_note(key)
    W.select(key)
    W.note_focus = key
end

local function areas_for(tab)
    local src = tab == 'missions' and db.MISSION_AREAS or db.QUEST_AREAS
    local out = {}
    for _, a in ipairs(src) do
        if a.era or W.cfg.all_eras then
            out[#out + 1] = a
        end
    end
    return out
end

local function sub_line(e)
    local parts = {}
    if e.number then
        parts[#parts + 1] = e.number
    end
    if e.npc and e.npc ~= '' then
        parts[#parts + 1] = e.npc
    end
    if e.zone and e.zone ~= '' then
        parts[#parts + 1] = e.zone
    end
    if e.level then
        parts[#parts + 1] = 'Lv.' .. e.level
    end
    return table.concat(parts, '  -  ')
end

-- the entries the middle column shows, rebuilt only when something changed
local function current_list()
    local tab = W.cfg.tab
    local key = table.concat({ tab, tostring(W.cfg['area_' .. tab]), W.cfg.filter, W.search[1], tostring(W.ctx.zone_name),
        tostring(W.ctx.level), tostring(W.cfg.all_eras), W.scope, fame.version or 0 }, '|')
    if cache.version == state.version and cache.key == key then
        return cache.list
    end
    local f = { text = W.search[1], scope = W.scope }
    if tab == 'missions' or tab == 'quests' then
        f.kind = tab == 'missions' and 'mission' or 'quest'
        if f.text == '' then
            f.area = W.cfg['area_' .. tab]
        end
    elseif tab == 'here' then
        f.kind = 'quest'
        f.zone = W.ctx.zone_name or '?'
    end
    local list = db.list(f, W.ctx.level)
    local out = {}
    local only = W.cfg.filter == 'hidden'
    for _, e in ipairs(list) do
        local s = db.status(e, W.ctx.level)
        local area = db.area(e.kind, e.area)
        local in_era = (area == nil) or area.era or W.cfg.all_eras
        local hid = W.cfg.hidden[e.key] == true                 -- (a search still finds it)
        if in_era and (only and hid or not only and (not hid or f.text ~= '') and (W.cfg.filter == 'all' or W.cfg.filter == s))
                and (only or tab ~= 'overview' or f.text ~= '' or s == db.ACTIVE or W.pinned(e.key)) then
            out[#out + 1] = { e = e, s = s, n = #out }
        end
    end
    if tab ~= 'missions' then                                   -- missions stay in story order
        table.sort(out, function(a, b)
            if ORDER[a.s] ~= ORDER[b.s] then
                return ORDER[a.s] < ORDER[b.s]
            end
            return a.n < b.n
        end)
    end
    cache.version, cache.key, cache.list = state.version, key, out
    return out
end

-----------------------------------
-- header
-----------------------------------
local function tabs()                                           -- (CURRENCY and STATS: only for who turned them on)
    local shown = {}
    for _, t in ipairs(TABS) do
        if not t.server or W.cfg.wallet_on then shown[#shown + 1] = t elseif W.cfg.tab == t.key then W.cfg.tab = 'overview' end
    end
    return shown
end

local function header(dl, x, y, w)
    S.emblem(dl, x + 26 + (S.inset or 0), y + 28, 11)
    local p = S.font('title')
    dl:AddText({ x + 46 + (S.inset or 0), y + 15 }, S.col(S.C.text), "WAYFARER")
    S.unfont(p)
    local tx = x + 14 + (S.inset or 0)
    local shown = tabs()
    local tw = math.min(120, math.floor((w - 28 - 2 * (S.inset or 0)) / #shown) - 4)
    local tp = S.font(tw < 92 and 'small' or 'body')          -- (many tabs in a narrow window)
    for _, t in ipairs(shown) do
        if S.tab('##way_tab_' .. t.key, t.text, W.cfg.tab == t.key, tx, y + 52, tw, 26) then
            W.cfg.tab = t.key
            W.search[1] = ''
            changed()
        end
        tx = tx + tw + 4
    end
    S.unfont(tp)
    -- search
    local sw = W.search[1] ~= '' and 268 or 300
    imgui.SetCursorScreenPos({ x + w - 354, y + 17 })
    imgui.PushItemWidth(sw)
    imgui.PushStyleColor(ImGuiCol_FrameBg, S.paper and { 0.30, 0.17, 0.07, 0.14 } or { 1, 1, 1, 0.06 })
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 12)
    imgui.PushStyleVar(ImGuiStyleVar_FramePadding, { 12, 4 })
    if imgui.InputTextWithHint then
        imgui.InputTextWithHint('##way_search', W.cfg.tab == 'hunts' and 'Search monsters, gear, zones...' or W.cfg.tab == 'crafts' and 'Search recipes, fish, materials...' or 'Search quests, NPCs, rewards...', W.search, 64)
    else
        imgui.InputText('##way_search', W.search, 64)
    end
    imgui.PopStyleVar(2)
    imgui.PopStyleColor(1)
    imgui.PopItemWidth()
    if W.search[1] ~= '' then                                  -- empty the search
        if S.button('##way_search_clear', 'x', x + w - 82, y + 15, S.C.dim, 26) then
            W.search[1] = ''
            changed()
        end
    end
    -- close
    local cx, cy = x + w - 30, y + 28
    imgui.SetCursorScreenPos({ cx - 11, cy - 11 })
    if imgui.InvisibleButton('##way_close', { 22, 22 }) then
        W.open[1] = false
    end
    local hot = imgui.IsItemHovered()
    local c = S.col(hot and S.C.accent or S.C.dim)
    dl:AddLine({ cx - 6, cy - 6 }, { cx + 6, cy + 6 }, c, 2)
    dl:AddLine({ cx + 6, cy - 6 }, { cx - 6, cy + 6 }, c, 2)
    dl:AddLine({ x + 14, y + 86 }, { x + w - 14, y + 86 }, S.col(S.C.line), 1)
end

-----------------------------------
-- left column
-----------------------------------
local function area_row(dl, a, kind, selected)
    local x, y = imgui.GetCursorScreenPos()
    local w = imgui.GetContentRegionAvail()
    local h = 52
    local clicked = imgui.InvisibleButton('##way_area_' .. kind .. a.key, { w, h })
    local hot = imgui.IsItemHovered()
    if selected then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_sel), 6)
        dl:AddRectFilled({ x, y + 8 }, { x + 3, y + h - 8 }, S.col(S.C.accent), 2)
    elseif hot then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_hot), 6)
    end
    local c = db.counts(kind, a.key, W.ctx.level)
    dl:AddText({ x + 12, y + 7 }, S.col(selected and S.C.text or S.C.text), a.name)
    local frac = c.total > 0 and c.done / c.total or 0
    S.bar(dl, x + 12, y + 31, w - 80, 5, frac, S.C.done)
    local ps = S.font('small')
    dl:AddText({ x + w - 60, y + 25 }, S.col(S.C.dim), string.format('%d/%d', c.done, c.total))
    if c.active > 0 then
        local t = tostring(c.active)
        local tw = imgui.CalcTextSize(t)
        dl:AddRectFilled({ x + w - tw - 22, y + 6 }, { x + w - 8, y + 22 }, S.col(S.C.active, 0.25), 8)
        dl:AddText({ x + w - tw - 15, y + 7 }, S.col(S.C.active), t)
    end
    S.unfont(ps)
    return clicked
end

local function stat_card(dl, title, a, b, c)
    local x, y = imgui.GetCursorScreenPos()
    local w = imgui.GetContentRegionAvail()
    local h = 64
    imgui.Dummy({ w, h })
    dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row), 6)
    local ps = S.font('small')
    dl:AddText({ x + 12, y + 8 }, S.col(S.C.dim), title)
    S.unfont(ps)
    local pb = S.font('title')
    dl:AddText({ x + 12, y + 24 }, S.col(S.C.text), string.format('%d', a))
    local nw = imgui.CalcTextSize(string.format('%d', a))
    S.unfont(pb)
    dl:AddText({ x + 18 + nw, y + 31 }, S.col(S.C.dim), string.format('of %d', b))
    S.bar(dl, x + 12, y + h - 10, w - 24, 4, b > 0 and a / b or 0, c)
    imgui.Dummy({ w, 6 })
end

local function left_column(dl)
    local tab = W.cfg.tab
    if tab == 'missions' or tab == 'quests' then
        local kind = tab == 'missions' and 'mission' or 'quest'
        local list = areas_for(tab)
        if W.cfg['area_' .. tab] == nil and list[1] then
            W.cfg['area_' .. tab] = list[1].key
        end
        for _, a in ipairs(list) do
            if area_row(dl, a, kind, W.cfg['area_' .. tab] == a.key and W.search[1] == '') then
                W.cfg['area_' .. tab] = a.key
                W.search[1] = ''
                changed()
            end
        end
        imgui.Dummy({ 1, 8 })
        imgui.SetCursorPosX(imgui.GetCursorPosX() + 8)
        local all = { W.cfg.all_eras }
        if imgui.Checkbox('Later expansions##way_eras', all) then
            W.cfg.all_eras = all[1]
            changed()
        end
    else
        local qd, qt, md, mt, act = 0, 0, 0, 0, 0
        for _, a in ipairs(areas_for('quests')) do
            local c = db.counts('quest', a.key, W.ctx.level)
            qd, qt, act = qd + c.done, qt + c.total, act + c.active
        end
        for _, a in ipairs(areas_for('missions')) do
            local c = db.counts('mission', a.key, W.ctx.level)
            md, mt = md + c.done, mt + c.total
        end
        stat_card(dl, 'QUESTS COMPLETED', qd, qt, S.C.done)
        stat_card(dl, 'MISSIONS COMPLETED', md, mt, S.C.accent)
        stat_card(dl, 'QUESTS IN PROGRESS', act, math.max(act, 1), S.C.active)
        local x, y = imgui.GetCursorScreenPos()
        local ps = S.font('small')
        local note = not state.loaded and 'Waiting for your quest log: change zones once.'
            or (W.ctx.zone_name and ('You are in ' .. W.ctx.zone_name .. '.') or '')
        for i, l in ipairs(S.wrap(note, imgui.GetContentRegionAvail() - 8)) do
            dl:AddText({ x + 4, y + 4 + (i - 1) * 16 }, S.col(S.C.dim), l)
        end
        if not db.journal_found then
            dl:AddText({ x + 4, y + 40 }, S.col(S.C.active), 'Journal data not found:')
            dl:AddText({ x + 4, y + 56 }, S.col(S.C.dim), 'server names only.')
        end
        S.unfont(ps)
    end
end

-----------------------------------
-- middle column
-----------------------------------
local function scopes(dl)
    local x, y = imgui.GetCursorScreenPos()
    local cx = x
    local ps = S.font('small')
    for _, f in ipairs(SCOPES) do
        local w = imgui.CalcTextSize(f.text) + 18
        imgui.SetCursorScreenPos({ cx, y })
        if imgui.InvisibleButton('##way_scope_' .. f.key, { w, 22 }) then
            W.scope = f.key
            changed()
        end
        local on, hot = W.scope == f.key, imgui.IsItemHovered()
        dl:AddRectFilled({ cx, y }, { cx + w, y + 22 }, S.col(S.C.gold, on and 0.30 or (hot and 0.14 or 0.05)), 11)
        dl:AddText({ cx + 9, y + 4 }, S.col(on and S.C.text or S.C.dim), f.text)
        cx = cx + w + 5
    end
    S.unfont(ps)
    imgui.SetCursorScreenPos({ x, y + 28 })
end

local function filters(dl)
    local FILTERS = FILTERS
    if next(W.cfg.hidden) == nil then                          -- (nothing hidden: no pill for it)
        FILTERS = { unpack(FILTERS, 1, #FILTERS - 1) }
        if W.cfg.filter == 'hidden' then W.cfg.filter = 'all'; changed() end
    end
    local x, y = imgui.GetCursorScreenPos()
    local cx = x
    local ps = S.font('small')
    local wide = 0
    for _, f in ipairs(FILTERS) do wide = wide + imgui.CalcTextSize(f.text) end
    local room = imgui.GetContentRegionAvail()
    local pad = math.max(3, math.min(9, math.floor((room - wide - 5 * (#FILTERS - 1)) / (#FILTERS * 2))))      -- (all of them fit)
    local gap = pad < 9 and 3 or 5
    for _, f in ipairs(FILTERS) do
        local tw = imgui.CalcTextSize(f.text)
        local w = tw + pad * 2
        imgui.SetCursorScreenPos({ cx, y })
        if imgui.InvisibleButton('##way_f_' .. f.key, { w, 22 }) then
            W.cfg.filter = f.key
            changed()
        end
        local on = W.cfg.filter == f.key
        local hot = imgui.IsItemHovered()
        local c = (f.key == 'all') and S.C.accent or S.C[f.key] or S.C.dim
        dl:AddRectFilled({ cx, y }, { cx + w, y + 22 }, S.col(c, on and 0.30 or (hot and 0.14 or 0.05)), 11)
        if on then
            dl:AddRect({ cx, y }, { cx + w, y + 22 }, S.col(c, 0.9), 11, 0, 1)
        end
        dl:AddText({ cx + pad, y + 4 }, S.col(on and S.C.text or S.C.dim), f.text)
        cx = cx + w + gap
    end
    S.unfont(ps)
    imgui.SetCursorScreenPos({ x, y + 30 })
end

local function entry_row(dl, item)
    local e, s = item.e, item.s
    local x, y = imgui.GetCursorScreenPos()
    local w = imgui.GetContentRegionAvail()
    local h = 46
    if imgui.InvisibleButton('##way_e_' .. e.key, { w, h }) then
        W.cfg.selected = e.key
        pad.jump('^##way_guide$', '^##way_pin$')
        changed()
    end
    local hot = imgui.IsItemHovered()
    local sel = W.cfg.selected == e.key
    if imgui.IsItemClicked(1) then                         -- right click: pin, guide me, ...
        menu.show(e.key)
    end
    if sel then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_sel), 6)
    elseif hot then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(S.C.row_hot), 6)
    end
    S.dot(dl, x + 14, y + 16, s)
    local name = S.fit(e.name, w - 60)
    dl:AddText({ x + 28, y + 6 }, S.col(s == 'done' and S.C.dim or S.C.text), name)
    local ps = S.font('small')
    local words, c = sub_line(e), S.C.faint
    if W.search[1] ~= '' and e.reward and e.reward:lower():find(W.search[1]:lower(), 1, true) then
        words, c = 'Reward: ' .. e.reward, S.C.gold
    end
    dl:AddText({ x + 28, y + 26 }, S.col(c), S.fit(words, w - 40))
    S.unfont(ps)
    if W.pinned(e.key) then
        local px, py = x + w - 16, y + 15
        dl:AddQuadFilled({ px, py - 6 }, { px + 5, py }, { px, py + 6 }, { px - 5, py }, S.col(S.C.accent))
    end
    if W.cfg.notes[e.key] then                             -- a small page: it has a note of yours
        local px, py = x + w - 36, y + 9
        dl:AddRect({ px, py }, { px + 10, py + 12 }, S.col(S.C.gold), 1, 0, 1)
        dl:AddLine({ px + 3, py + 4 }, { px + 7, py + 4 }, S.col(S.C.gold), 1)
        dl:AddLine({ px + 3, py + 7 }, { px + 7, py + 7 }, S.col(S.C.gold), 1)
    end
end

-- "what should I do next?", on top of the overview
local function suggestions(dl)
    local list = suggest.update(W, W.zone_name)
    if #list == 0 then return end
    local function head(text)
        local x, y = imgui.GetCursorScreenPos()
        local ps = S.font('small')
        dl:AddText({ x + 8, y + 2 }, S.col(S.C.accent), text)
        S.unfont(ps)
        imgui.Dummy({ 1, 18 })
    end
    head('TRY NEXT')
    for _, it in ipairs(list) do
        local x, y = imgui.GetCursorScreenPos()
        local w, h = imgui.GetContentRegionAvail(), 44
        if imgui.InvisibleButton('##way_next_' .. it.e.key, { w, h }) then
            W.cfg.selected = it.e.key
            pad.jump('^##way_guide$', '^##way_pin$')
            changed()
        end
        local hot, sel = imgui.IsItemHovered(), W.cfg.selected == it.e.key
        if imgui.IsItemClicked(1) then menu.show(it.e.key) end
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(sel and S.C.row_sel or (hot and S.C.row_hot or S.C.row)), 6)
        S.dot(dl, x + 14, y + 15, 'open')
        dl:AddText({ x + 28, y + 4 }, S.col(S.C.text), S.fit(it.e.name, w - 40))
        local ps = S.font('small')
        local why = #it.why > 0 and table.concat(it.why, ', ') or sub_line(it.e)
        dl:AddText({ x + 28, y + 24 }, S.col(S.C.accent2), S.fit(why:sub(1, 1):upper() .. why:sub(2), w - 40))
        S.unfont(ps)
        if hot then imgui.SetTooltip(it.e.name .. '\n' .. sub_line(it.e) .. (pad.on and '' or '\nRight-click: pin it, or be guided there.')) end
    end
    if db.journal_found and not quick.on(W.cfg) then
        local x, y = imgui.GetCursorScreenPos()
        if S.button('##way_quick_15', 'Got 15 minutes? Plan a quick trip', x, y + 2, S.C.accent) then
            W.cfg.tab = 'run'
            quick.start(W, 15, W.zone_name)
            changed()
        end
        imgui.SetCursorScreenPos({ x, y + 32 })
        imgui.Dummy({ 1, 2 })
    end
    imgui.Dummy({ 1, 4 })
    head('IN PROGRESS AND PINNED')
end

local function middle_column(dl)
    if W.search[1] ~= '' then scopes(dl) end
    filters(dl)
    local list = current_list()
    S.child('##way_list_scroll', { 0, 0 })
    local ldl = imgui.GetWindowDrawList()
    if W.cfg.tab == 'overview' and W.search[1] == '' and W.cfg.filter == 'all' then suggestions(ldl) end
    if #list == 0 then
        local x, y = imgui.GetCursorScreenPos()
        local t = W.cfg.tab == 'overview' and 'Nothing in progress or pinned yet.' or 'Nothing here with this filter.'
        ldl:AddText({ x + 8, y + 10 }, S.col(S.C.dim), t)
        imgui.Dummy({ 10, 40 })
    end
    local clipper_ok = false
    for _, item in ipairs(list) do
        entry_row(ldl, item)
        clipper_ok = true
    end
    imgui.EndChild()
    return clipper_ok
end

-----------------------------------
-- right column: the sheet
-----------------------------------
local function info_row(label, value)
    if value == nil or value == '' then
        return
    end
    imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
    local ps = S.font('small')
    imgui.Text(label)
    S.unfont(ps)
    imgui.PopStyleColor(1)
    imgui.SameLine(110)
    imgui.PushStyleColor(ImGuiCol_Text, S.C.text)
    imgui.TextUnformatted(tostring(value))
    imgui.PopStyleColor(1)
end

local function banner_for(e)
    local area = db.area(e.kind, e.area)
    if e.kind == 'quest' and e.zone then
        local region = db.region_of(e.zone)
        if region then
            local name = ('r_' .. region:lower():gsub("[^%w]+", '_')):gsub('_+$', ''):gsub('_front$', '')
            if S.tex(name) then
                return name
            end
        end
    end
    return area and area.banner or 'q_other'
end

-- "Bee Pollen 2/3, Honey 5/5" for a step: { text, full } or nil
function W.count_line(step, key, i)
    local out, full = {}, true
    for _, c in ipairs(needs.counts(step, W.cfg.kills[key .. '#' .. i])) do
        if c.key then
            out[#out + 1] = c.text .. (c.full and ': you have it' or ': not yet')
        else
            out[#out + 1] = string.format('%s %d/%d', c.text, math.min(c.have, 999), c.n)
                .. ((not c.full and (c.stored or 0) > 0) and string.format(' (%d in storage)', c.stored) or '')
        end
        full = full and c.full
    end
    return #out > 0 and { text = table.concat(out, ',  '), full = full } or nil
end

local note_for, note_buf = nil, { '' }

-- a battlefield on the way: its rules, what it takes, who is too low
local function fight_block(e, s)
    local list = s ~= 'done' and ready.of(e, W.ctx.job) or {}
    if #list == 0 then return end
    local function line(c, text, small)
        local p = small and S.font('small')
        imgui.PushStyleColor(ImGuiCol_Text, c)
        imgui.TextUnformatted(text)
        imgui.PopStyleColor(1)
        if small then S.unfont(p) end
    end
    imgui.Dummy({ 1, 8 })
    line(S.C.accent, #list > 1 and 'THE FIGHTS' or 'THE FIGHT', true)
    for i, f in ipairs(list) do
        if i > 5 then line(S.C.dim, 'and ' .. #list - 5 .. ' more') break end
        line(S.C.text, (W.zone_name(f.zone) or '?') .. ':  ' .. ready.rules(f))
        for _, n in ipairs(ready.needs(f)) do
            line(n.have and S.C.done or S.C.active, (n.key and 'Key item: ' or 'Trade: ') .. n.name .. (n.have and ', you have it' or n.stored > 0 and ', in storage' or ', not yet') .. (f.first and ' (only who opens it)' or ''), true)
        end
        local p = s == 'active' and ready.party_line(f, W.ctx.level)
        if p then line(S.C.active, p, true) end
    end
end

local function detail(dl)
    local e = db.by_key[W.cfg.selected or '']
    local x, y = imgui.GetCursorScreenPos()
    local w = imgui.GetContentRegionAvail()
    if e == nil then
        local tab = W.cfg.tab
        local a = (tab == 'missions' or tab == 'quests') and db.area(tab == 'missions' and 'mission' or 'quest', W.cfg['area_' .. tab])
        S.banner(dl, a and a.banner or 'q_jeuno', x, y, x + w, y + 220, 8)
        local p = S.font('big')
        dl:AddText({ x + 20, y + 150 }, S.col(S.over('text')), a and a.name or 'Your story so far')
        S.unfont(p)
        dl:AddText({ x + 22, y + 190 }, S.col(S.over('dim')), 'Pick a quest or mission to read it.')
        imgui.Dummy({ w, 230 })
        imgui.PushTextWrapPos(0)
        for _, l in ipairs({
            { 'Go there', 'Pick a quest and press Guide me. An arrow shows the way.' },
            { 'Keep it in view', 'Right-click a quest and pick Pin to tracker. Its next step stays on your screen.' },
            { 'Do several at once', 'Pin a few, then open the RUN tab: it plans one trip and lists what to bring.' },
            { 'With a controller', 'Hold ' .. pad.open_name():gsub(' %+ ', ' and press ') .. ': the D-pad and the buttons are for this window then. The stick still walks.' },
            { 'Open and close', (W.cfg.key or '') ~= '' and (W.key_name(W.cfg.key) .. ' or /way. Change it in SETTINGS.') or 'Type /way. Pick a key in SETTINGS.' },
        }) do
            imgui.PushStyleColor(ImGuiCol_Text, S.C.accent)
            imgui.TextUnformatted(l[1])
            imgui.PopStyleColor(1)
            imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
            imgui.TextUnformatted(l[2])
            imgui.PopStyleColor(1)
            imgui.Dummy({ 1, 6 })
        end
        imgui.PopTextWrapPos()
        return
    end

    local s = db.status(e, W.ctx.level)
    local bh = 180
    S.banner(dl, banner_for(e), x, y, x + w, y + bh, 8)
    local ps = S.font('small')
    local area = db.area(e.kind, e.area)
    local over = (area and area.name or '') .. (e.number and ('  -  ' .. e.number) or '')
    dl:AddText({ x + 20, y + bh - 70 }, S.col(S.over('accent')), over:upper())
    S.unfont(ps)
    local p = S.font('title')
    local title = S.fit(e.name, w - 40)
    dl:AddText({ x + 20, y + bh - 50 }, S.col(S.over('text')), title)
    S.unfont(p)
    local px = x + 20
    local py = y + bh - 18
    if s ~= 'unknown' or e.scripted ~= false then
        px = px + S.pill(dl, px, py, S.STATUS_NAME[s], S.over(s), true) + 6
    end
    if e.repeatable then
        px = px + S.pill(dl, px, py, 'Repeatable', S.over('accent2')) + 6
    end
    if e.scripted == false and s == 'unknown' then
        px = px + S.pill(dl, px, py, 'Not on this server', S.over('locked')) + 6
    elseif e.own then
        px = px + S.pill(dl, px, py, "Wayfarer's steps", S.over('faint')) + 6
    elseif e.src == 'server' then
        px = px + S.pill(dl, px, py, 'Server data', S.over('faint')) + 6
    end
    imgui.Dummy({ w, bh + 14 })

    -- pin button
    local bx, by = imgui.GetCursorScreenPos()
    local pinned = W.pinned(e.key)
    local pin_clicked, pw = S.button('##way_pin', pinned and 'Unpin' or 'Pin to tracker', bx + 4, by, pinned and S.C.dim or S.C.accent)
    if pin_clicked then
        W.toggle_pin(e.key)
    end
    if s ~= 'done' then
        local guiding = W.cfg.guide_on and W.cfg.guide_key == e.key
        local hit, gw = S.button('##way_guide', guiding and 'Stop guiding' or 'Guide me', bx + 14 + pw, by, guiding and S.C.dim or S.C.accent2)
        if hit then
            if guiding then W.guide(nil) else W.guide(e.key) end      -- (not "guiding and nil or key": that is always the key)
        end
        pw = pw + 10 + gw
    end
    if S.button('##way_note_go', 'Note', bx + 14 + pw, by, W.cfg.notes[e.key] and S.C.gold or S.C.dim) then
        W.note_focus = e.key
    end
    imgui.SetCursorScreenPos({ bx, by + 36 })

    S.child('##way_sheet', { 0, 0 })
    imgui.PushTextWrapPos(0)
    if e.kind == 'mission' then
        info_row('Type', e.mtype)
        info_row('Rank', e.rank)
        info_row('Reward', e.reward)
    else
        info_row('Starts with', e.npc)
        info_row('Where', e.loc or e.zone)
        local req = tostring(e.req or '')
        if e.fame then req = req:gsub('Fame %d+%s*%b()', ''):gsub('Fame %d+', ''):gsub('^[%s,]+', ''):gsub('[%s,]+$', '') end
        info_row('Requires', (req ~= '' and req) or (e.level and ('Lv.' .. e.level)))
        info_row('Fame', fame.text(e))
        info_row('After', e.prereq)
        info_row('You need', e.items)
        info_row('Reward', e.reward)
        if s ~= 'done' then
            local lo, where = suggest.danger(e, W.zone_name)
            if lo > (W.ctx.level or 99) + 3 then
                info_row('Careful', string.format('It leads to %s, where most monsters are Lv.%d and up.', where, lo))
            end
        end
    end

    fight_block(e, s)
    local steps = e.steps or {}
    local wl, wc, ws = nil, nil, nil
    if s ~= 'done' then wl, wc = wait.line(e); ws = wl and wait.of(e).step end
    if #steps > 0 then
        imgui.Dummy({ 1, 10 })
        local sx, sy = imgui.GetCursorScreenPos()
        local sdl = imgui.GetWindowDrawList()
        local pt = S.font('small')
        sdl:AddText({ sx, sy }, S.col(S.C.accent), 'WALKTHROUGH')
        S.unfont(pt)
        imgui.Dummy({ 1, 20 })
        local ticks = W.ticks(e.key)
        local cur = db.current_step(e, W.cfg.ticks)
        for i, step in ipairs(steps) do
            local cx, cy = imgui.GetCursorScreenPos()
            imgui.SetCursorScreenPos({ cx, cy + 2 })
            if imgui.InvisibleButton('##way_tick_' .. i, { 18, 18 }) then
                W.set_tick(e.key, i, not ticks[i])
            end
            local hot = imgui.IsItemHovered()
            local on = ticks[i]
            local c = on and S.C.done or (i == cur and S.C.accent or S.C.dim)
            sdl:AddRect({ cx, cy + 2 }, { cx + 16, cy + 18 }, S.col(c, hot and 1 or 0.8), 4, 0, 1.5)
            if on then
                sdl:AddLine({ cx + 3, cy + 10 }, { cx + 7, cy + 14 }, S.col(c), 2)
                sdl:AddLine({ cx + 7, cy + 14 }, { cx + 13, cy + 6 }, S.col(c), 2)
            end
            imgui.SameLine(28)
            imgui.SetCursorScreenPos({ cx + 28, cy })
            imgui.PushStyleColor(ImGuiCol_Text, on and S.C.faint or (i == cur and S.C.text or S.C.dim))
            imgui.TextUnformatted(step)
            imgui.PopStyleColor(1)
            pad.grow(cx - 4, cy - 2, w - 14, math.max(24, select(2, imgui.GetCursorScreenPos()) - cy))
            if not on and s ~= 'done' then
                local line = W.count_line(step, e.key, i)
                if line then
                    local lx, ly = imgui.GetCursorScreenPos()
                    imgui.SetCursorScreenPos({ cx + 28, ly })
                    local pc = S.font('small')
                    imgui.PushStyleColor(ImGuiCol_Text, line.full and S.C.done or S.C.active)
                    imgui.TextUnformatted(line.text)
                    imgui.PopStyleColor(1)
                    S.unfont(pc)
                end
            end
            if i == ws then                                    -- the clock of a wait
                local lx, ly = imgui.GetCursorScreenPos()
                imgui.SetCursorScreenPos({ cx + 28, ly })
                imgui.PushStyleColor(ImGuiCol_Text, wc)
                imgui.TextUnformatted(wl)
                imgui.PopStyleColor(1)
            end
            imgui.Dummy({ 1, 4 })
        end
        local rx, ry = imgui.GetCursorScreenPos()
        if S.button('##way_wrong', 'A step is wrong? Copy it for a report', rx, ry + 4, S.C.dim) then report.copy(W, e.key) end
        imgui.SetCursorScreenPos({ rx, ry + 36 })
        imgui.Dummy({ 1, 1 })
    elseif e.kind == 'mission' and db.next_with_steps(e) then
        local nxt = db.next_with_steps(e)
        imgui.Dummy({ 1, 10 })
        imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
        imgui.TextUnformatted('A chapter of the story with no steps of its own. The walkthrough goes on with:')
        imgui.PopStyleColor(1)
        imgui.Dummy({ 1, 4 })
        local nx, ny = imgui.GetCursorScreenPos()
        if S.button('##way_next', nxt.name, nx, ny, S.C.accent2) then
            W.select(nxt.key)
        end
    elseif e.src == 'server' then
        imgui.Dummy({ 1, 10 })
        imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
        imgui.TextWrapped(e.scripted and 'No walkthrough for this one yet: the start NPC and zone come from the server\'s own quest script.'
            or 'This quest is in the server\'s list but has no script: it may not be finished on this server.')
        imgui.PopStyleColor(1)
    end
    imgui.PopTextWrapPos()

    -- your notes
    imgui.Dummy({ 1, 10 })
    local pn = S.font('small')
    imgui.PushStyleColor(ImGuiCol_Text, S.C.accent)
    imgui.TextUnformatted('YOUR NOTES')
    imgui.PopStyleColor(1)
    S.unfont(pn)
    if note_for ~= e.key then
        note_for, note_buf[1] = e.key, W.cfg.notes[e.key] or ''
    end
    imgui.PushStyleColor(ImGuiCol_FrameBg, S.paper and { 0.30, 0.17, 0.07, 0.14 } or { 1, 1, 1, 0.05 })
    local typed
    if W.note_focus == e.key then                              -- (asked for: scroll here and start typing)
        if imgui.SetScrollHereY then imgui.SetScrollHereY(0.3) end
        if imgui.SetKeyboardFocusHere then pcall(imgui.SetKeyboardFocusHere) end
    end
    W.note_focus = nil
    if imgui.InputTextMultiline then
        typed = imgui.InputTextMultiline('##way_note', note_buf, 1000, { w - 16, 70 })
    else
        typed = imgui.InputText('##way_note', note_buf, 1000)
    end
    imgui.PopStyleColor(1)
    if typed then W.set_note(e.key, note_buf[1]) end
    imgui.Dummy({ 1, 16 })
    imgui.EndChild()
end

-----------------------------------
-- the settings page
-----------------------------------
local OPTIONS = {
    { 'On screen' },
    { 'tracker_on', 'Tracker', 'Your pinned quests and missions, with the step you are on.' },
    { 'tracker_small', 'Tracker: names only', 'Folds the steps away. The small arrow on the tracker does the same.', off = true },
    { 'tracker_fight', 'Tracker: names only in a fight', 'The steps fold away while you fight and come back after.' },
    { 'pin_new', 'Pin new quests', 'A quest you accept goes on the tracker by itself, while there is room.' },
    { 'unpin_done', 'Unpin what is finished', 'A finished mission makes room for the next one.' },
    { 'alerts_on', 'Alerts', 'A card when a quest is in progress in this zone, or one you can take is near.' },
    { 'alert_done', 'Quest complete card', 'A card with the reward when you finish something. Needs Alerts on.' },
    { 'alert_level', 'New level card', 'The quests your new level opens, the ones for a job first. Needs Alerts on.' },
    { 'alert_take', 'Mog House card', 'What your pinned quests need that is still in storage. Needs Alerts on.' },
    { 'alert_wait', 'Wait is over card', 'When a step told you to wait (the next game day, midnight in Japan) and you can go back. Needs Alerts on.' },
    { 'alert_ready', 'Before a fight card', 'Level limit, time, what it takes and who is too low, as you enter the area. Needs Alerts on.' },
    { 'alert_miles', 'Milestone cards', 'A card for round numbers, like 1,000 monsters defeated. Needs Alerts and the STATS tab.' },
    { 'hide_scenes', 'Hide during cutscenes', 'Everything of Wayfarer. It also hides while you talk to an NPC.', off = true },
    { 'wallet_on', 'CURRENCY and STATS tabs', 'Only for servers that have the !wallet and !lifestats commands. Most do not.', off = true },
    { 'Guide' },
    { 'guide_on', 'Quest arrow', 'Points to the next place of the quest you picked with "Guide me", or your top pinned one.' },
    { 'guide_mark', 'Marker over the NPC', 'A name tag and a light where the arrow leads. Needs VanaCore.' },
    { 'guide_line', 'Line on the ground', 'The way to walk, across zones too. Needs VanaCore and the server on this PC.' },
    { 'go_ships', 'Use boats and airships', 'Airships only when you have the pass.' },
    { 'go_crystals', 'Use Home Points and Survival Guides', 'Only ones you have. Use one of each once, so Wayfarer learns which.' },
    { 'go_spells', 'Use Teleport spells', 'When you are a White Mage (or have it as support job) and know the spell.' },
    { 'Steps' },
    { 'autotick', 'Tick steps by themselves', 'Talking to its NPC, reaching its zone, having its items, defeating its monsters.' },
    { 'autotick_say', 'Say so in chat', 'A line in chat for each step ticked that way.' },
    { 'Controller' },
    { 'pad_swap', 'Swap choose and back', 'The other way round than the game has them.', off = true },
    { 'Updates' },
    { 'update_check', 'Look for new versions', 'Once after you log in. You are asked before anything is installed. Needs VanaCore.' },
}

local KEYS = { { '^j', 'Ctrl+J' }, { '!j', 'Alt+J' }, { '^q', 'Ctrl+Q' }, { 'f9', 'F9' }, { '', 'No key' } }
function W.key_name(key)
    for _, k in ipairs(KEYS) do if k[1] == key then return k[2] end end
    return (key:gsub('%^', 'Ctrl+'):gsub('!', 'Alt+'):gsub('@', 'Win+'):gsub('#', 'Menu+'):gsub('(%w)$', string.upper))
end

local function first_settings(cfg)
    local x, y = imgui.GetCursorScreenPos()
    local p = S.font('body')
    imgui.GetWindowDrawList():AddText({ x, y + 5 }, S.col(S.C.text), 'Open the window with')
    local kx, mine = x + imgui.CalcTextSize('Open the window with') + 14, false
    for i, k in ipairs(KEYS) do
        local on = (cfg.key or '') == k[1]
        mine = mine or on
        local hit, kw = S.button('##way_key_' .. i, k[2], kx, y, on and S.C.accent or S.C.dim)
        if hit and W.set_key then W.set_key(k[1]) end
        if on then imgui.GetWindowDrawList():AddLine({ kx + 6, y + 30 }, { kx + kw - 6, y + 30 }, S.col(S.C.accent), 2) end
        kx = kx + kw + 6
    end
    if not mine then imgui.GetWindowDrawList():AddText({ kx + 6, y + 5 }, S.col(S.C.accent), 'Now: ' .. W.key_name(cfg.key)) end
    S.unfont(p)
    local function pick(label, y, list, now, id, set)          -- a row of choices
        local p = S.font('body')
        imgui.GetWindowDrawList():AddText({ x, y + 5 }, S.col(S.C.text), label)
        local kx = x + imgui.CalcTextSize(label) + 14
        for i, k in ipairs(list) do
            local on = now == k[1]
            local hit, kw = S.button(id .. i, k[2], kx, y, on and S.C.accent or S.C.dim)
            if hit then set(k[1]); changed() end
            if on then imgui.GetWindowDrawList():AddLine({ kx + 6, y + 30 }, { kx + kw - 6, y + 30 }, S.col(S.C.accent), 2) end
            kx = kx + kw + 6
        end
        S.unfont(p)
    end
    local combos = {}
    for i, o in ipairs(pad.OPEN) do combos[i] = { o[1], pad.open_name(o[1]) } end
    pick('With a controller', y + 36, combos, cfg.pad_open, '##way_pad_open_', function(v) cfg.pad_open = v end)
    pick('Buttons shown as', y + 72, { { 'auto', 'Automatic' }, { 'ps', 'PlayStation' }, { 'xbox', 'Xbox' }, { 'switch', 'Nintendo' } }, cfg.pad_look or 'auto', '##way_pad_look_', function(v) cfg.pad_look = v end)
    imgui.SetCursorScreenPos({ x, y + 108 })
    imgui.Dummy({ 1, 2 })
    imgui.PushItemWidth(240)
    local wide = { cfg.tracker_w or 320 }
    if imgui.SliderInt('Tracker width##way_track_w', wide, 240, 560) then
        cfg.tracker_w = math.max(240, math.min(560, wide[1]))
        changed()
    end
    imgui.PopItemWidth()
    imgui.Dummy({ 1, 8 })
end

function settings_page()
    local cfg = W.cfg
    first_settings(cfg)
    for _, o in ipairs(OPTIONS) do
        if o[2] == nil then
            imgui.Dummy({ 1, 6 })
            local ps = S.font('small')
            imgui.PushStyleColor(ImGuiCol_Text, S.C.accent)
            imgui.TextUnformatted(o[1]:upper())
            imgui.PopStyleColor(1)
            S.unfont(ps)
        else
            local v = { cfg[o[1]] == true or (not o.off and cfg[o[1]] ~= false) }
            if imgui.Checkbox(o[2] .. '##way_set_' .. o[1], v) then
                cfg[o[1]] = v[1]
                if o[1] == 'wallet_on' then require('core.wallet').reset(); require('core.stats').reset() end
                changed()
            end
            imgui.SameLine(300)
            imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
            imgui.TextUnformatted(o[3])
            imgui.PopStyleColor(1)
        end
    end
    imgui.Dummy({ 1, 10 })
    local range = { cfg.alert_range or 25 }
    imgui.PushItemWidth(240)
    if imgui.SliderInt('Alert distance (yalms)##way_range', range, 5, 50) then
        cfg.alert_range = range[1]
        changed()
    end
    imgui.PopItemWidth()
    imgui.Dummy({ 1, 12 })
    local x, y = imgui.GetCursorScreenPos()
    local clicked, bw = S.button('##way_places', 'Put the windows back', x, y, S.C.accent2)
    if clicked then
        W.reset_places()
    end
    local hit, uw = S.button('##way_check_update', 'Check for updates', x + bw + 10, y, S.C.accent2)
    if hit and W.check_update then
        W.check_update()
    end
    bw = bw + 10 + uw
    if S.has_skin then
        if S.button('##way_look', cfg.look == 'classic' and 'Use the Mistglass look' or 'Use the classic look', x + bw + 10, y, S.C.accent2) then
            cfg.look = cfg.look == 'classic' and 'mistglass' or 'classic'
            changed()
            if W.restart then W.restart() end                  -- (the look is read as it starts)
        end
    end
end

function W.reset_places()
    for _, k in ipairs({ 'win_x', 'win_y', 'win_w', 'win_h', 'tracker_x', 'tracker_y', 'guide_x', 'guide_y', 'tracker_w' }) do
        W.cfg[k] = nil
    end
    S.placed = {}
    changed()
end

-----------------------------------
-- the window
-----------------------------------
-- what the controller does here (core/pad.lua)
pad.prefer = { overview = '^##way_[ne][_e]', here = '^##way_e_', update = '^##way_up_later$', hunts = '^##way_hunt_[%u]', crafts = '^##way_cr_[%u]' }
local BACK = { ['##way_right'] = '##way_list_scroll', ['##way_sheet'] = '##way_list_scroll', ['##way_hunt_sheet'] = '##way_hunt_list', ['##way_unl_right'] = '##way_unl_left', ['##way_cr_sheet'] = '##way_cr_mid', ['##way_cr_mid'] = '##way_cr_left' }
function pad.hooks.toggle()
    if pad.live() then
        keys.on, menu.on, W.open[1] = nil, nil, false
        pad.release()
        return
    end
    local U = require('core.update')
    if not (W.open[1] or menu.on or U.shown and U.found) then W.open[1] = true end
    pad.take()
end
function pad.hooks.tab(by)
    local shown, at = tabs(), 1
    for i, t in ipairs(shown) do if t.key == W.cfg.tab then at = i end end
    W.cfg.tab = shown[(at - 1 + by) % #shown + 1].key
    W.search[1] = ''
    changed()
end
function pad.hooks.back(layer, kid)
    if layer == 'keys' then keys.close()
    elseif layer == 'menu' then menu.close()
    elseif layer == 'update' then
        local U = require('core.update')
        if U.state == 'found' or U.state == 'failed' then U.later() end
    elseif BACK[kid or ''] and pad.go(BACK[kid], kid == '##way_hunt_sheet' and '##way_hunt_' .. tostring(W.cfg.hunt_sel) or '##way_e_' .. tostring(W.cfg.selected)) then
    elseif W.search[1] ~= '' then W.search[1] = ''; changed()
    else W.open[1] = false; pad.release() end
end
function pad.hooks.type(buf, size, id)
    if id == '##way_search' then pad.hooks.find() else keys.open('Your note', buf, size) end
end
function pad.hooks.find()
    local hunting, making = W.cfg.tab == 'hunts', W.cfg.tab == 'crafts'
    keys.open(hunting and 'Search monsters, gear, zones' or making and 'Search recipes, fish, materials' or 'Search quests, NPCs, rewards', W.search, 64, function()
        if W.search[1] ~= '' then pad.jump(hunting and '^##way_hunt_[%u]' or making and '^##way_cr_r_' or '^##way_e_') end
    end)
end
pad.hooks.key = keys.key

local function footer(dl, x, y)                                -- what the buttons do now
    if not pad.on then
        if (W.cfg.pad_open or 'off') == 'off' then return end
        local ps = S.font('small')
        dl:AddText({ x, y - imgui.GetTextLineHeight() / 2 }, S.col(S.C.faint), (pad.open_name():gsub('^(.-) %+ (.*)$', 'Hold %1 and press %2 to use the controller here')))
        S.unfont(ps)
        return
    end
    local id, kid = pad.focus()
    local list = { { 'ok', 'Choose' }, { 'back', (BACK[kid or ''] or W.search[1] ~= '') and 'Back' or 'Close' } }
    if (id or ''):find('^##way_e_') or (id or ''):find('^##way_next_') then list[#list + 1] = { 'more', 'Pin, hide, more' } end
    list[#list + 1] = { 'find', 'Search' }
    list[#list + 1] = { 'tab_l', 'Pages', 'tab_r' }
    pad.hints(dl, x, y, list)
end

function W.draw()
    if not W.open[1] then
        return
    end
    local cfg = W.cfg
    pad.page = cfg.tab
    if not S.placed.main then                                  -- (fits a small screen too)
        local d = imgui.GetIO().DisplaySize
        local w = math.max(1000, math.min(cfg.win_w or 1080, (d.x or 1920) - 20))
        local h = math.max(480, math.min(cfg.win_h or 660, (d.y or 1080) - 20))
        imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
        S.place('main', cfg.win_x, cfg.win_y, w, h)
    end
    imgui.SetNextWindowSizeConstraints({ 1000, 480 }, { 2400, 1600 })
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_ChildBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_ScrollbarBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_ScrollbarGrab, S.paper and { 0.30, 0.17, 0.07, 0.40 } or { 1, 1, 1, 0.12 })
    imgui.PushStyleColor(ImGuiCol_CheckMark, S.C.accent)
    local paper = S.paper                                      -- (ink for ImGui's own words, on paper)
    if paper then
        imgui.PushStyleColor(ImGuiCol_Text, S.C.text)
        imgui.PushStyleColor(ImGuiCol_TextDisabled, S.C.faint)
        imgui.PushStyleColor(ImGuiCol_PopupBg, S.C.bg)
        imgui.PushStyleColor(ImGuiCol_FrameBg, { 0.30, 0.17, 0.07, 0.18 })
    end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_ScrollbarSize, 8)
    local pushed = S.font('body')
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoScrollbar,
        ImGuiWindowFlags_NoScrollWithMouse)
    if imgui.Begin('Wayfarer##wayfarer_main', W.open, flags) then
        local x, y = imgui.GetWindowPos()
        local w, h = imgui.GetWindowSize()
        if math.abs(w - (cfg.win_w or 0)) > 2 or math.abs(h - (cfg.win_h or 0)) > 2 then
            cfg.win_w, cfg.win_h = math.floor(w), math.floor(h)
            W.size_changed = os.clock()
        end
        if math.abs(x - (cfg.win_x or -9)) > 1 or math.abs(y - (cfg.win_y or -9)) > 1 then
            cfg.win_x, cfg.win_y = math.floor(x), math.floor(y)
            W.size_changed = os.clock()
        end
        local dl = imgui.GetWindowDrawList()
        S.glass(dl, x, y, x + w, y + h, 10)
        if not S.skinned then dl:AddLine({ x + 24, y }, { x + 180, y }, S.col(S.C.accent), 2) end

        header(dl, x, y, w)

        local top = 98
        local ch = h - top - 14 - ((pad.seen or pad.on) and 28 or 0)          -- (room for the buttons' line, once a controller was used)
        if pad.seen or pad.on then footer(dl, x + 24, y + h - 26 - (S.inset or 0) / 2) end
        local full = (cfg.tab == 'hunts' or cfg.tab == 'crafts') and pages[cfg.tab] or W.search[1] == '' and (cfg.tab == 'settings' and settings_page or pages[cfg.tab])
        if full then
            imgui.SetCursorScreenPos({ x + 24, y + top })
            S.child('##way_page_' .. cfg.tab, { w - 48, ch })
            full(W, w - 48, ch)
            imgui.EndChild()
        else
        local lw, mw = 236, 340
        imgui.SetCursorScreenPos({ x + 14, y + top })
        S.child('##way_left', { lw, ch })
        left_column(imgui.GetWindowDrawList())
        imgui.EndChild()

        dl:AddLine({ x + 14 + lw + 8, y + top }, { x + 14 + lw + 8, y + top + ch }, S.col(S.C.line), 1)
        imgui.SetCursorScreenPos({ x + 14 + lw + 16, y + top })
        S.child('##way_mid', { mw, ch })
        middle_column(imgui.GetWindowDrawList())
        imgui.EndChild()

        local rx = x + 14 + lw + 16 + mw + 8
        dl:AddLine({ rx, y + top }, { rx, y + top + ch }, S.col(S.C.line), 1)
        imgui.SetCursorScreenPos({ rx + 14, y + top })
        S.child('##way_right', { x + w - rx - 28, ch })
        detail(imgui.GetWindowDrawList())
        imgui.EndChild()
        end
    end
    imgui.End()
    S.unfont(pushed)
    imgui.PopStyleVar(2)
    imgui.PopStyleColor(paper and 10 or 6)
end

return W
