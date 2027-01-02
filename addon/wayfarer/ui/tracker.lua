--[[
Wayfarer - ui/tracker.lua
The pinned quests and missions on screen, as a YunaUI-style piece: name, status and the step you are on.
Above them, the Camp Training task (core/camp.lua): kills in this leveling area, with a bar.
Drag it by its header. Click a name to open it in the window; click the box beside a step to tick it.
Drag a name up or down to move it. Right-click a name for more (ui/menu.lua); the small arrow at the top folds the steps away.
]]

local imgui = require('imgui')
local S = require('core.style')
local db = require('core.db')
local menu = require('ui.menu')
local wait = require('core.wait')

-- point at a name: the step you are on and the next few
local function peek(win, e, s)
    local i = db.current_step(e, win.cfg.ticks)
    local bg = S.C.bg
    imgui.PushStyleColor(ImGuiCol_PopupBg, { bg[1], bg[2], bg[3], 0.97 })
    imgui.BeginTooltip()
    imgui.PushTextWrapPos(400)
    local function line(c, t) imgui.PushStyleColor(ImGuiCol_Text, c); imgui.TextUnformatted(t); imgui.PopStyleColor(1) end
    line(S.C.text, e.name)
    local ticks, n = win.ticks(e.key), 0
    for k = i or 1, s ~= 'done' and #(e.steps or {}) or 0 do
        if not ticks[k] then
            n = n + 1
            if n > 4 then line(S.C.faint, string.format('... %d steps in all', #e.steps)) break end
            local t = e.steps[k]
            if k ~= i and #t > 130 then t = t:sub(1, 125):gsub('%s+%S*$', '') .. ' ...' end
            line(k == i and S.C.accent or S.C.dim, k .. '.  ' .. t)
        end
    end
    if s ~= 'done' and (e.reward or '') ~= '' then line(S.C.gold, 'Reward: ' .. e.reward) end
    line(S.C.faint, 'Click: open.  Drag: move.  Right-click: more.')
    imgui.PopTextWrapPos()
    imgui.EndTooltip()
    imgui.PopStyleColor(1)
end

local T = { drag = nil }                                      -- drag: { key, y = where the mouse went down, on = moved far enough }

-- the camp page: "Camp  Valkurm Dunes  Lv.15-19", then a bar per group of monsters
function T.camp(dl, win, w)
    local c = win.cfg.camp
    local here = win.ctx.zone_name == nil or win.ctx.zone_name == c.zone
    local rx, ry = imgui.GetCursorScreenPos()
    dl:AddQuadFilled({ rx + 5, ry + 4 }, { rx + 10, ry + 9 }, { rx + 5, ry + 14 }, { rx, ry + 9 }, S.col(S.C.gold, here and 1 or 0.5))
    imgui.SetCursorScreenPos({ rx + 16, ry })
    imgui.PushStyleColor(ImGuiCol_Text, here and S.C.text or S.C.dim)
    imgui.Text('Camp: ' .. c.zone)
    imgui.PopStyleColor(1)
    if imgui.IsItemHovered() then
        imgui.SetTooltip('Camp task: defeat monsters that give exp in this area (repeats). !camp for details, !camp new to restart the count, !camp off to stop.')
    end
    local sp = S.font('small')
    local cleared = win.cfg.camp_cleared and os.time() - win.cfg.camp_cleared < 8
    local tag = cleared and 'Cleared!' or 'Repeats'
    local tw = imgui.CalcTextSize(tag)
    dl:AddText({ rx + w - 28 - tw, ry + 2 }, S.col(cleared and S.C.done or S.C.faint), tag)
    for _, it in ipairs(c.items or {}) do
        local bx, by = imgui.GetCursorScreenPos()
        local full = it[3] > 0 and it[2] >= it[3]
        imgui.SetCursorScreenPos({ rx + 16, by })
        imgui.PushStyleColor(ImGuiCol_Text, full and S.C.done or S.C.dim)
        imgui.Text(string.format('%s  %d/%d', it[1], it[2], it[3]))
        imgui.PopStyleColor(1)
        local _, ny = imgui.GetCursorScreenPos()
        S.bar(dl, rx + 16, ny, w - 52, 4, it[3] > 0 and it[2] / it[3] or 0, full and S.C.done or S.C.gold)
        imgui.Dummy({ 1, 6 })
    end
    S.unfont(sp)
    if not here then
        local sp2 = S.font('small')
        imgui.SetCursorScreenPos({ rx + 16, select(2, imgui.GetCursorScreenPos()) })
        imgui.PushStyleColor(ImGuiCol_Text, S.C.faint)
        imgui.Text('Counts in ' .. c.zone)
        imgui.PopStyleColor(1)
        S.unfont(sp2)
    end
    imgui.Dummy({ 1, 8 })
end

-- where the held name would go: a line there, and there it goes when the button is let go
function T.drop(dl, win, rows, x1, x2)
    local d = T.drag
    if d == nil then return end
    local from = win.pinned(d.key)
    if d.on and from and #rows > 1 then
        local _, mouse = imgui.GetMousePos()
        local _, bottom = imgui.GetCursorScreenPos()
        local to = 1                                           -- (in front of this one)
        for n, r in ipairs(rows) do
            local below = rows[n + 1] and rows[n + 1].y or bottom
            if mouse > (r.y + below) / 2 then to = n + 1 end
        end
        local ly = (rows[to] and rows[to].y or bottom) - 3
        dl:AddLine({ x1, ly }, { x2, ly }, S.col(S.C.accent), 2)
        if not imgui.IsMouseDown(0) then
            if to > from then to = to - 1 end
            if to ~= from then
                table.insert(win.cfg.pins, to, table.remove(win.cfg.pins, from))
                win.changed()
            end
        end
    end
    if not imgui.IsMouseDown(0) then T.drag = nil end
end

function T.draw(win)
    local cfg = win.cfg
    if not cfg.tracker_on or (#cfg.pins == 0 and cfg.camp == nil) then
        return
    end
    local small = cfg.tracker_small or (cfg.tracker_fight ~= false and win.ctx.fight == true)
    local w = (cfg.tracker_w or 320) + (S.inset or 0) * 2
    S.place('tracker', cfg.tracker_x or 100000, cfg.tracker_y or 120, w, 90)       -- (no place yet: the right edge)
    imgui.SetNextWindowSize({ w, 0 }, ImGuiCond_Always)
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 12 + (S.inset or 0), 10 + (S.inset or 0) })
    local pushed = S.font('body')
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoScrollbar,
        ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoBringToFrontOnFocus)
    if imgui.Begin('Wayfarer Tracker##wayfarer_tracker', { true }, flags) then
        local x, y = imgui.GetWindowPos()
        if math.abs(x - (cfg.tracker_x or 0)) > 1 or math.abs(y - (cfg.tracker_y or 0)) > 1 then
            cfg.tracker_x, cfg.tracker_y = math.floor(x), math.floor(y)
            win.size_changed = os.clock()
        end
        local dl = imgui.GetWindowDrawList()
        local _, h = imgui.GetWindowSize()
        S.glass(dl, x, y, x + w, y + h, 8)
        if not S.skinned then dl:AddLine({ x + 12, y }, { x + 90, y }, S.col(S.C.accent), 2) end
        local ins = (S.inset or 0) * 2                          -- (the metal frame's thickness, both sides)

        local ps = S.font('small')
        local cx, cy = imgui.GetCursorScreenPos()
        S.emblem(dl, cx + 6, cy + 8, 5)
        dl:AddText({ cx + 18, cy + 1 }, S.col(S.C.dim), 'WAYFARER  -  TRACKER')
        S.unfont(ps)
        local fx, fy = x + w - 34 - ins / 2, cy - 1             -- fold and unfold
        imgui.SetCursorScreenPos({ fx, fy })
        if imgui.InvisibleButton('##way_tr_fold', { 22, 18 }) then
            cfg.tracker_small = not cfg.tracker_small
            win.changed()
        end
        local fhot = imgui.IsItemHovered()
        if fhot then imgui.SetTooltip(cfg.tracker_small and 'Show the steps' or 'Only the names') end
        local fc, mx, my = S.col(fhot and S.C.text or S.C.dim), fx + 11, fy + 9
        if cfg.tracker_small then dl:AddTriangleFilled({ mx - 5, my - 3 }, { mx + 5, my - 3 }, { mx, my + 4 }, fc)
        else dl:AddTriangleFilled({ mx - 5, my + 3 }, { mx + 5, my + 3 }, { mx, my - 4 }, fc) end
        imgui.SetCursorScreenPos({ cx, cy })
        imgui.Dummy({ w - 24 - ins, 20 })

        if cfg.camp then
            T.camp(dl, win, w - ins)
        end

        local remove, rows = nil, {}
        local guided = require('ui.arrow').guided(cfg, win.ctx.level)
        for n, key in ipairs(cfg.pins) do
            local e = db.by_key[key]
            if e == nil then
                remove = n
            else
                local s = db.status(e, win.ctx.level)
                local rx, ry = imgui.GetCursorScreenPos()
                S.dot(dl, rx + 5, ry + 9, s, 4)
                rows[n] = { key = key, y = ry }
                local d = T.drag
                local held = d and d.on and d.key == key
                if held then dl:AddRectFilled({ rx - 3, ry - 2 }, { x + w - 14 - ins / 2, ry + 20 }, S.col(S.C.row_sel), 4) end
                -- (a button, not a text: holding it moves the name, not the whole tracker)
                local clicked = imgui.InvisibleButton('##way_tr_name_' .. key, { math.max(20, x + w - 38 - ins / 2 - rx), imgui.GetTextLineHeight() })
                dl:AddText({ rx + 16, ry }, S.col(s == 'done' and S.C.done or S.C.text), S.fit(e.name, w - 74 - ins))
                if imgui.IsItemActive() and imgui.IsMouseDown(0) then
                    local _, mouse = imgui.GetMousePos()
                    if d == nil or d.key ~= key then
                        T.drag = { key = key, y = mouse }
                    elseif #cfg.pins > 1 and math.abs(mouse - d.y) > 6 then
                        d.on = true
                    end
                elseif clicked and not held then
                    win.select(key)
                end
                if imgui.IsItemClicked(1) then
                    menu.show(key)
                end
                if imgui.IsItemHovered() and not held then
                    peek(win, e, s)
                end
                if s ~= 'done' then                            -- the arrow's button: guide me to this one
                    local after_x, after_y = imgui.GetCursorScreenPos()
                    local gx, gy = x + w - 34 - ins / 2, ry - 1
                    imgui.SetCursorScreenPos({ gx, gy })
                    local on = guided and guided.key == key
                    if imgui.InvisibleButton('##way_tr_guide_' .. n, { 22, 20 }) then
                        if on then win.guide(nil) else win.guide(key) end
                    end
                    local hot = imgui.IsItemHovered()
                    if hot then
                        imgui.SetTooltip(on and 'Guiding you here.  Click to stop.' or 'Point the quest arrow here')
                    end
                    local c = on and S.C.accent or (hot and S.C.text or S.C.faint)
                    local ax, ay = gx + 11, gy + 10
                    dl:AddTriangleFilled({ ax, ay - 7 }, { ax - 5, ay + 6 }, { ax, ay + 3 }, S.col(c))
                    dl:AddTriangleFilled({ ax, ay - 7 }, { ax, ay + 3 }, { ax + 5, ay + 6 }, S.col(c, on and 0.75 or 1))
                    imgui.SetCursorScreenPos({ after_x, after_y })
                end
                local i, step = db.current_step(e, cfg.ticks)
                local sp = S.font('small')
                if small then                                  -- (names only)
                elseif s == 'done' then
                    imgui.SetCursorScreenPos({ rx + 16, select(2, imgui.GetCursorScreenPos()) })
                    imgui.PushStyleColor(ImGuiCol_Text, S.C.done)
                    imgui.Text('Completed')
                    imgui.PopStyleColor(1)
                elseif step then
                    local bx, by = imgui.GetCursorScreenPos()
                    imgui.SetCursorScreenPos({ rx + 16, by + 1 })
                    if imgui.InvisibleButton('##way_tr_tick_' .. n, { 12, 12 }) then
                        win.set_tick(key, i, true)
                    end
                    local hot = imgui.IsItemHovered()
                    dl:AddRect({ rx + 16, by + 1 }, { rx + 28, by + 13 }, S.col(S.C.accent, hot and 1 or 0.7), 3, 0, 1.2)
                    if hot then
                        imgui.SetTooltip('Tick this step')
                    end
                    imgui.SetCursorScreenPos({ rx + 34, by - 1 })
                    imgui.PushTextWrapPos(imgui.GetCursorPosX() + w - 70 - ins)
                    imgui.PushStyleColor(ImGuiCol_Text, S.C.dim)
                    imgui.TextUnformatted(string.format('%d/%d  %s', i, #e.steps, step))
                    imgui.PopStyleColor(1)
                    imgui.PopTextWrapPos()
                    local line = win.count_line(step, key, i)
                    if line then
                        imgui.SetCursorScreenPos({ rx + 34, select(2, imgui.GetCursorScreenPos()) })
                        imgui.PushStyleColor(ImGuiCol_Text, line.full and S.C.done or S.C.active)
                        imgui.TextUnformatted(S.fit(line.text, w - 70 - ins))
                        imgui.PopStyleColor(1)
                    end
                else
                    imgui.SetCursorScreenPos({ rx + 16, select(2, imgui.GetCursorScreenPos()) })
                    imgui.PushStyleColor(ImGuiCol_Text, S.C.faint)
                    local nxt = e.kind == 'mission' and #(e.steps or {}) == 0 and db.next_with_steps(e)
                    imgui.TextUnformatted(nxt and S.fit('Leads to: ' .. nxt.name, w - 50 - ins) or (e.steps and #e.steps > 0) and 'Every step ticked' or (e.zone and e.zone ~= '') and (e.npc and (e.npc .. ', ' .. e.zone) or e.zone) or 'No steps listed')
                    imgui.PopStyleColor(1)
                end
                local wl, wc = nil, nil
                if s ~= 'done' then wl, wc = wait.line(e) end
                if wl then                                     -- (also while only the names show: it is a clock)
                    imgui.SetCursorScreenPos({ rx + 16, select(2, imgui.GetCursorScreenPos()) })
                    imgui.PushStyleColor(ImGuiCol_Text, wc)
                    imgui.TextUnformatted(S.fit(wl, w - 50 - ins))
                    imgui.PopStyleColor(1)
                end
                if cfg.notes[key] and s ~= 'done' and not small then
                    imgui.SetCursorScreenPos({ rx + 16, select(2, imgui.GetCursorScreenPos()) })
                    imgui.PushStyleColor(ImGuiCol_Text, S.C.gold)
                    imgui.TextUnformatted(S.fit('Note: ' .. (cfg.notes[key]:gsub('%s+', ' ')), w - 50 - ins))
                    imgui.PopStyleColor(1)
                end
                S.unfont(sp)
                imgui.Dummy({ 1, small and 1 or 6 })
            end
        end
        if remove then
            table.remove(cfg.pins, remove)
            T.drag = nil
        end
        T.drop(dl, win, rows, x + 12, x + w - 14 - ins / 2)
    end
    imgui.End()
    S.unfont(pushed)
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(2)
end

return T
