--[[
Wayfarer - ui/alerts.lua
Small cards that slide in under the top of the screen:
  - "In progress here": when you enter a zone where a quest of yours is in progress.
  - "Quest nearby": when you come within range of an NPC who starts a quest you can take now (once per visit).
  - "Quest complete": with its reward.
  - "Milestone": a round number passed (core/miles.lua); a click opens the STATS tab.
Click a card to open the quest. NPC places come from the Journal's npc_positions (LandSandBoat's NPC data).
]]

local imgui = require('imgui')
local S = require('core.style')
local db = require('core.db')
local state = require('core.state')

local A = {}

local cards = {}                 -- { title, lines, keys, born }
local seen = {}                  -- quests already announced on this visit of the zone
local last_zone = nil
local zone_since = 0
local next_scan = 0
local LIFE = 9

local function push(title, color, items)
    if #items == 0 then
        return
    end
    table.insert(cards, 1, { title = title, color = color, items = items, born = os.clock() })
    while #cards > 3 do
        table.remove(cards)
    end
end

-- any other card: items = { { text, key = a quest, tab = a tab, hunt = a monster of the HUNTS tab }, ... }
function A.card(title, color, items)
    if A.on then push(title, color, items) end
end

-- a quest or mission was finished (core/autotick.lua says so)
function A.finished(win, e)
    if win.cfg.alerts_on and win.cfg.alert_done ~= false then
        local items = { { key = e.key, text = e.name } }
        if e.reward and e.reward ~= '' then items[2] = { key = e.key, text = 'Reward: ' .. e.reward } end
        push(e.kind == 'mission' and 'MISSION COMPLETE' or 'QUEST COMPLETE', S.C.done, items)
    end
end

function A.milestone(win, texts)
    if win.cfg.alerts_on and win.cfg.alert_miles ~= false then
        local items = {}
        for i, text in ipairs(texts) do items[i] = { tab = 'stats', text = text } end
        push(#items > 1 and 'MILESTONES' or 'MILESTONE', S.C.gold, items)
    end
end

function A.update(win)
    local cfg, ctx = win.cfg, win.ctx
    A.on = cfg.alerts_on
    if not cfg.alerts_on or not state.loaded or ctx.zone_id == nil or ctx.zone_name == nil then
        return
    end
    local now = os.clock()
    if ctx.zone_id ~= last_zone then
        last_zone, zone_since, seen = ctx.zone_id, now, {}
        return
    end
    if now < next_scan or now - zone_since < 4 then              -- (let the zone's packets and the log arrive first)
        return
    end
    next_scan = now + 1.0

    if not seen['@zone'] then
        seen['@zone'] = true
        local items = {}
        for _, e in ipairs(db.list({ kind = 'quest', zone = ctx.zone_name }, ctx.level)) do
            if db.status(e, ctx.level) == db.ACTIVE and not cfg.hidden[e.key] then
                items[#items + 1] = { key = e.key, text = e.name }
                seen[e.key] = true
            end
        end
        push('IN PROGRESS HERE', S.C.active, items)
    end

    if ctx.x == nil then
        return
    end
    local range = cfg.alert_range or 25
    local items = {}
    for _, p in ipairs(db.starts_in(ctx.zone_id)) do
        local e = p.e
        if not seen[e.key] then
            local dx, dy = p.x - ctx.x, p.y - ctx.y
            if dx * dx + dy * dy <= range * range then
                seen[e.key] = true
                if e.scripted ~= false and not cfg.hidden[e.key] and db.status(e, ctx.level) == db.OPEN then
                    items[#items + 1] = { key = e.key, text = e.name .. '  -  ' .. e.npc }
                end
            end
        end
    end
    push('QUEST NEARBY', S.C.open, items)
end

function A.count()
    return #cards, cards[1] and cards[1].title or nil, cards[1] and #cards[1].items or 0
end

-- the cards stay as new as they were while nothing is drawn (a cutscene)
local waiting = nil
function A.wait(on)
    local now = os.clock()
    if on and waiting then
        for _, c in ipairs(cards) do c.born = math.min(now, c.born + now - waiting) end
    end
    waiting = on and now or nil
end

function A.draw(win)
    if #cards == 0 then
        return
    end
    local io = imgui.GetIO()
    local sw = io.DisplaySize.x or 1920
    local now = os.clock()
    local y = win.cfg.alert_y or 150
    local pushed = S.font('body')
    for n = #cards, 1, -1 do
        if now - cards[n].born > LIFE then
            table.remove(cards, n)
        end
    end
    for n, c in ipairs(cards) do
        local age = now - c.born
        local a = math.min(1, age * 4) * math.min(1, (LIFE - age) * 1.5)
        local slide = (1 - math.min(1, age * 4)) * 18
        local shown = math.min(#c.items, 4)
        local w = 420
        local h = 34 + shown * 22 + ((#c.items > shown) and 18 or 0) + (S.skinned and 14 or 0)
        local x = (sw - w) / 2
        imgui.SetNextWindowPos({ x, y + slide }, ImGuiCond_Always)
        imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
        imgui.SetNextWindowBgAlpha(0)
        imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
        imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
        local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,
            ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing)
        if imgui.Begin('##wayfarer_alert_' .. n, { true }, flags) then
            local dl = imgui.GetWindowDrawList()
            if S.skinned then
                S.glass(dl, x, y + slide, x + w, y + slide + h, 8, a)
                slide = slide + 6                               -- (the words, inside the frame)
                S.emblem(dl, x + 24, y + slide + 17, 6, a)
            else
                dl:AddRectFilled({ x, y + slide }, { x + w, y + slide + h }, S.col(S.C.bg, 0.90 * a), 8)
                dl:AddRect({ x, y + slide }, { x + w, y + slide + h }, S.col(S.C.line, 0.1 * a), 8, 0, 1)
                dl:AddRectFilled({ x, y + slide + 8 }, { x + 3, y + slide + h - 8 }, S.col(c.color, a), 2)
                S.emblem(dl, x + 20, y + slide + 17, 6)
            end
            local ps = S.font('small')
            dl:AddText({ x + 34, y + slide + 9 }, S.col(c.color, a), c.title)
            S.unfont(ps)
            for i = 1, shown do
                local it = c.items[i]
                local ly = y + slide + 30 + (i - 1) * 22
                imgui.SetCursorScreenPos({ x + 30, ly })
                if imgui.InvisibleButton('##way_al_' .. n .. '_' .. i, { w - 40, 20 }) then
                    if it.hunt then
                        win.cfg.tab, win.cfg.hunt_sel, win.search[1], win.open[1] = 'hunts', it.hunt, '', true
                        win.changed()
                    elseif it.tab then
                        win.cfg.tab, win.search[1], win.open[1] = it.tab, '', true
                        win.changed()
                    else
                        win.select(it.key)
                    end
                end
                local hot = imgui.IsItemHovered()
                dl:AddText({ x + 34, ly + 1 }, S.col(hot and S.C.accent or S.C.text, a), S.fit(it.text, w - 54))
            end
            if #c.items > shown then
                dl:AddText({ x + 34, y + slide + h - 20 - (S.skinned and 14 or 0) }, S.col(S.C.dim, a), string.format((c.title == 'IN PROGRESS HERE' or c.title == 'QUEST NEARBY') and 'and %d more (THIS ZONE tab)' or 'and %d more', #c.items - shown))
            end
        end
        imgui.End()
        imgui.PopStyleVar(1)
        imgui.PopStyleColor(1)
        y = y + h + 8
    end
    S.unfont(pushed)
end

return A
