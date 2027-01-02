--[[
Wayfarer - ui/menu.lua
Right-click a quest or mission, in the lists or the tracker: pin it, be guided to it, open it, write a note, hide it, or move it to the top.
M.choose shows any other list the same way (/way go, /way where).
]]

local pad = require('core.pad')
local imgui = pad.imgui
local S = require('core.style')
local db = require('core.db')

local M = { on = nil }
local turn = 0

-- what can be done with it now: { text, what happens }
function M.rows(win, key)
    local cfg, e = win.cfg, db.by_key[key]
    local rows, at = {}, win.pinned(key)
    rows[1] = { at and 'Unpin' or 'Pin to tracker', function() win.toggle_pin(key) end }
    if db.status(e, win.ctx.level) ~= db.DONE then
        local guiding = cfg.guide_on and cfg.guide_key == key and not cfg.run_on
        rows[#rows + 1] = { guiding and 'Stop guiding' or 'Guide me', function() win.guide(not guiding and key or nil) end }
    end
    rows[#rows + 1] = { 'Open it', function() win.search[1] = ''; win.select(key) end }
    rows[#rows + 1] = { cfg.notes[key] and 'Edit your note' or 'Write a note', function() win.search[1] = ''; win.write_note(key) end }
    rows[#rows + 1] = { 'Report a wrong step', function() require('core.report').copy(win, key) end }
    if at and at > 1 then
        rows[#rows + 1] = { 'Move to the top', function() win.pin_first(key) end }
    end
    local hid = cfg.hidden[key]
    rows[#rows + 1] = { hid and 'Show it again' or 'Hide it', function() win.hide(key, not hid) end }
    return rows
end

-- a list of its own: rows = { { text, what a click does (nil: nothing), small words under it, what a click is called (Guide) }, ... }
function M.choose(title, rows)
    M.show(nil)
    M.on.title, M.on.rows = title, rows
end

function M.show(key)
    local x, y = pad.point()                                   -- (with the controller: by the one in focus)
    if x == nil then x, y = imgui.GetMousePos() end
    pad.reset('menu')
    turn = turn + 1                                            -- (a new window each time: it comes to the front)
    M.on = { key = key, x = x or 0, y = y or 0, at = os.clock(), id = turn % 8 }
end

function M.close() M.on = nil end

function M.draw(win)
    local o = M.on
    local e = o and o.key and db.by_key[o.key]
    if o == nil or (e == nil and o.rows == nil) then
        M.on = nil
        return
    end
    local rows, d = o.rows or M.rows(win, o.key), imgui.GetIO().DisplaySize
    local rh = o.rows and 40 or 26
    local ins = S.inset or 0
    local w, h = (o.rows and 380 or 220) + ins * 2, 44 + #rows * rh + ins * 2
    local x = math.max(0, math.min(o.x + 4, (d.x or 1920) - w))
    local y = math.max(0, math.min(o.y + 4, (d.y or 1080) - h))
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always)
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
    local pushed = S.font('body')
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,
        ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings)
    local pick, over = nil, false
    if imgui.Begin('##wayfarer_menu_' .. o.id, { true }, flags) then
        local dl = imgui.GetWindowDrawList()
        for _ = 1, 3 do S.glass(dl, x, y, x + w, y + h, 8) end   -- (nothing under it shines through)
        local ps = S.font('small')
        dl:AddText({ x + 14 + ins, y + 11 + ins }, S.col(S.C.accent), S.fit(o.title or e.name, w - 28 - ins * 2))
        S.unfont(ps)
        for i, r in ipairs(rows) do
            local ry = y + 34 + ins + (i - 1) * rh
            imgui.SetCursorScreenPos({ x + 6 + ins, ry })
            if imgui.InvisibleButton('##way_menu_' .. i, { w - 12 - ins * 2, rh - 1 }) and r[2] then pick = r end
            local hot = imgui.IsItemHovered()
            if hot and r[2] then dl:AddRectFilled({ x + 6 + ins, ry }, { x + w - 6 - ins, ry + rh - 1 }, S.col(S.C.row_sel), 5) end
            dl:AddText({ x + 14 + ins, ry + 4 }, S.col(S.C.text), S.fit(r[1], w - 28 - ins * 2 - (o.rows and r[2] and 60 or 0)))
            if r[3] then
                local p3 = S.font('small')
                dl:AddText({ x + 14 + ins, ry + 22 }, S.col(S.C.dim), S.fit(r[3], w - 28 - ins * 2))
                if hot and r[2] then dl:AddText({ x + w - 62 - ins, ry + 6 }, S.col(S.C.accent), r[4] or 'Guide') end
                S.unfont(p3)
            end
        end
        local mx, my = imgui.GetMousePos()                     -- (not IsWindowHovered: false while a button is held, so the press closed the menu before its click)
        over = mx ~= nil and mx >= x and mx < x + w and my >= y and my < y + h
    end
    imgui.End()
    S.unfont(pushed)
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(2)
    if pick then
        M.on = nil
        pick[2]()
    elseif not over and os.clock() - o.at > 0.15 and (imgui.IsMouseClicked(0) or imgui.IsMouseClicked(1)) then
        M.on = nil
    end
end

return M
