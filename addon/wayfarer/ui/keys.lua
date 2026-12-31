--[[
Wayfarer - ui/keys.lua
A keyboard on the screen, for the search box and your notes with a controller. It writes straight into the box's own text.
]]
local S = require('core.style')
local pad = require('core.pad')
local imgui = pad.imgui

local K = { on = nil }
local turn = 0
local ROWS = { '1234567890', 'qwertyuiop', "asdfghjkl'", 'zxcvbnm,.-' }

function K.open(title, buf, size, done)
    turn = turn + 1
    K.on = { title = title, buf = buf, size = size or 64, done = done, id = turn % 8, upper = false }
    pad.reset('keys')
end
function K.close()
    local o = K.on
    K.on = nil
    if o and o.done then o.done() end
end

local function put(text)
    local o = K.on
    if #text < o.size then
        o.buf[1] = text
        pad.typed = o.buf
    end
end
local function add(c) put((K.on.buf[1] or '') .. c); K.on.upper = false end
local function delete() put((K.on.buf[1] or ''):gsub('[%z\1-\127\194-\244][\128-\191]*$', '') .. '') end

function K.key(what)                                           -- the quick buttons (core/pad.lua)
    if K.on == nil then return end
    if what == 'find' then delete() elseif what == 'more' then add(' ') elseif what == 'start' then K.close() else K.on.upper = not K.on.upper end
end

function K.draw()
    local o = K.on
    if o == nil then return end
    local d, ins = imgui.GetIO().DisplaySize, S.inset or 0
    local kw, kh, gap = 50, 38, 5
    local inner = 10 * kw + 9 * gap
    local w, h = inner + 36 + ins * 2, 96 + 5 * (kh + gap) + 32 + ins * 2
    local x, y = math.floor(((d.x or 1920) - w) / 2), math.floor((d.y or 1080) - h - 40)
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always)
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
    local pushed = S.font('body')
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,
        ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings)
    local over = false
    if imgui.Begin('##wayfarer_keys_' .. o.id, { true }, flags) then
        local dl = imgui.GetWindowDrawList()
        for _ = 1, 3 do S.glass(dl, x, y, x + w, y + h, 8) end
        local lx, ty = x + 18 + ins, y + 12 + ins
        local ps = S.font('small')
        dl:AddText({ lx, ty }, S.col(S.C.accent), o.title)
        S.unfont(ps)
        dl:AddRectFilled({ lx, ty + 22 }, { lx + inner, ty + 54 }, S.col(S.C.row_hot), 6)
        local t = (o.buf[1] or ''):gsub('%s', ' ')
        while #t > 1 and imgui.CalcTextSize(t) > inner - 30 do t = t:sub(2) end      -- (the end of a long one)
        dl:AddText({ lx + 10, ty + 28 }, S.col(S.C.text), t)
        if os.clock() % 1 < 0.6 then
            local cx = lx + 12 + imgui.CalcTextSize(t)
            dl:AddLine({ cx, ty + 27 }, { cx, ty + 49 }, S.col(S.C.accent), 2)
        end
        local ky = ty + 66
        local function key(id, text, kx, wide)
            imgui.SetCursorScreenPos({ kx, ky })
            local hit = imgui.InvisibleButton('##way_kb_' .. id, { wide, kh })
            local hot = imgui.IsItemHovered()
            dl:AddRectFilled({ kx, ky }, { kx + wide, ky + kh }, S.col(hot and S.C.row_sel or S.C.row_hot), 6)
            dl:AddText({ kx + (wide - imgui.CalcTextSize(text)) / 2, ky + (kh - imgui.GetTextLineHeight()) / 2 }, S.col(S.C.text), text)
            return hit
        end
        for r, row in ipairs(ROWS) do
            for i = 1, #row do
                local c = row:sub(i, i)
                if o.upper then c = c:upper() end
                if key('k' .. r .. '_' .. i, c, lx + (i - 1) * (kw + gap), kw) then add(c) end
            end
            ky = ky + kh + gap
        end
        local kx = lx
        for _, b in ipairs({ { 'shift', 'ABC', 95, function() o.upper = not o.upper end }, { 'space', 'Space', 150, function() add(' ') end },
            { 'del', 'Delete', 95, delete }, { 'clear', 'Clear', 85, function() put('') end }, { 'done', 'Done', 100, K.close } }) do
            if key(b[1], b[2], kx, b[3]) then b[4]() end
            kx = kx + b[3] + gap
        end
        if pad.on then pad.hints(dl, lx, ky + kh + 20, { { 'ok', 'Type' }, { 'find', 'Delete' }, { 'more', 'Space' }, { 'tab_l', 'ABC', 'tab_r' }, { 'back', 'Close' } }) end
        local mx, my = imgui.GetMousePos()
        over = mx ~= nil and mx >= x and mx < x + w and my >= y and my < y + h
    end
    imgui.End()
    S.unfont(pushed)
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(2)
    if K.on == o and not over and imgui.IsMouseClicked(0) then K.close() end
end

return K
