--[[
Wayfarer - core/style.lua
The look: YunaUI's dark glass panels, white type in TeX Gyre Adventor (the font YunaUI's chat uses, GUST Font
License, assets/fonts), a magenta accent, and the painted banners in assets/banners.
]]

local imgui = require('core.pad').imgui                       -- (ImGui, and the controller walks over it)
local ffi = require('ffi')
local d3d = require('d3d8')

local S = {}

-- colours, 0-1
S.C = {
    bg       = { 0.035, 0.047, 0.078, 0.90 },
    bg2      = { 0.070, 0.086, 0.130, 0.92 },
    row      = { 1.0, 1.0, 1.0, 0.035 },
    row_hot  = { 1.0, 1.0, 1.0, 0.075 },
    row_sel  = { 0.890, 0.267, 0.498, 0.20 },
    line     = { 1.0, 1.0, 1.0, 0.085 },
    text     = { 0.925, 0.937, 0.960, 1.0 },
    dim      = { 0.560, 0.600, 0.680, 1.0 },
    faint    = { 0.380, 0.420, 0.500, 1.0 },
    accent   = { 0.890, 0.267, 0.498, 1.0 },     -- YunaUI's target band magenta
    accent2  = { 0.360, 0.780, 1.000, 1.0 },     -- cyan
    gold     = { 0.910, 0.760, 0.416, 1.0 },
    done     = { 0.373, 0.827, 0.553, 1.0 },
    active   = { 0.949, 0.757, 0.306, 1.0 },
    open     = { 0.360, 0.780, 1.000, 1.0 },
    locked   = { 0.420, 0.450, 0.530, 1.0 },
    unknown  = { 0.420, 0.450, 0.530, 1.0 },
}

S.STATUS_NAME = { done = 'Completed', active = 'In progress', open = 'Available', locked = 'Locked', unknown = 'Untracked' }

-- a colour for words on a picture (light ones, also where the rest is ink on paper)
function S.over(k)
    return S.on_picture and S.on_picture[k] or S.C[k]
end

function S.col(c, a)
    return imgui.GetColorU32({ c[1], c[2], c[3], a or c[4] or 1 })
end

-----------------------------------
-- fonts
-----------------------------------
S.fonts = {}
local NEW = nil

local function newfont(f)
    if NEW == nil and f ~= nil then
        local ok, ls = pcall(function() return f.LegacySize end)
        NEW = ok and ls ~= nil
    end
    return NEW
end

function S.load_fonts(addon_path)
    local file = addon_path .. 'assets\\fonts\\texgyreadventor-regular.otf'
    local function add(px)
        local ok, f = pcall(imgui.AddFontFromFileTTF, file, px)
        return ok and f or nil
    end
    S.fonts.body = add(16)
    S.fonts.small = add(13)
    S.fonts.title = add(22)
    S.fonts.big = add(30)
end

-- push a font (nil = the default); returns whether to pop
function S.font(which)
    local f = S.fonts[which]
    if f == nil then
        return false
    end
    if newfont(f) then
        local size = ({ body = 16, small = 13, title = 22, big = 30 })[which]
        return (pcall(imgui.PushFont, f, size))
    end
    return (pcall(imgui.PushFont, f))
end

function S.unfont(pushed)
    if pushed then
        imgui.PopFont()
    end
end

-- A part of a window that scrolls by itself, without a border. Ashita 4.3 (Dear ImGui 1.9x) wants a number for that and stops at
-- `false`; older ones want `false`. Its own list of names tells which one this is. (VanaCore takes both.)
function S.child(id, size)
    local none = rawget(_G, 'ImGuiChildFlags_None')
    if none == nil then
        none = false
    end
    return imgui.BeginChild(id, size, none)
end

-----------------------------------
-- pictures
-----------------------------------
local texs = {}
S.addon_path = ''

function S.tex(name)
    if texs[name] ~= nil then
        return texs[name] or nil
    end
    texs[name] = false
    pcall(function()
        local f = io.open(S.addon_path .. 'assets\\banners\\' .. name .. '.jpg', 'rb') or
                  io.open(S.addon_path .. 'assets\\banners\\' .. name .. '.png', 'rb')
        if f == nil then
            return
        end
        local data = f:read('*a')
        f:close()
        local ptr = ffi.new('IDirect3DTexture8*[1]')
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0, nil, nil, ptr) == ffi.C.S_OK then
            local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]))
            texs[name] = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) }
        end
    end)
    return texs[name] or nil
end

function S.release()
    texs = {}
end

-----------------------------------
-- drawing
-----------------------------------
function S.glass(dl, x1, y1, x2, y2, r)
    r = r or 8
    dl:AddRectFilled({ x1, y1 }, { x2, y2 }, S.col(S.C.bg), r)
    dl:AddRectFilledMultiColor({ x1 + 1, y1 + 1 }, { x2 - 1, y1 + math.min(60, (y2 - y1) * 0.35) },
        S.col({ 1, 1, 1, 0.045 }), S.col({ 1, 1, 1, 0.045 }), S.col({ 1, 1, 1, 0 }), S.col({ 1, 1, 1, 0 }))
    dl:AddRect({ x1, y1 }, { x2, y2 }, S.col(S.C.line), r, 0, 1)
end

-- a picture cropped to fill the box (centre crop), fading into the panel at the bottom
function S.banner(dl, name, x1, y1, x2, y2, r)
    local t = S.tex(name)
    local w, h = x2 - x1, y2 - y1
    if t then
        local iw, ih = 1568, 672                                   -- (the banners are 2.35:1)
        local want = w / h
        local u0, v0, u1, v1 = 0, 0, 1, 1
        if want > iw / ih then
            local vh = (iw / want) / ih
            v0 = (1 - vh) * 0.45
            v1 = v0 + vh
        else
            local uw = (ih * want) / iw
            u0 = (1 - uw) / 2
            u1 = u0 + uw
        end
        if dl.AddImageRounded then
            pcall(dl.AddImageRounded, dl, t.ptr, { x1, y1 }, { x2, y2 }, { u0, v0 }, { u1, v1 }, S.col({ 1, 1, 1, 1 }), r or 6)
        else
            dl:AddImage(t.ptr, { x1, y1 }, { x2, y2 }, { u0, v0 }, { u1, v1 })
        end
    else
        dl:AddRectFilledMultiColor({ x1, y1 }, { x2, y2 }, S.col({ 0.16, 0.10, 0.22, 1 }), S.col({ 0.10, 0.12, 0.24, 1 }),
            S.col(S.C.bg2), S.col(S.C.bg2))
    end
    local mid = y1 + h * 0.35
    dl:AddRectFilledMultiColor({ x1, mid }, { x2, y2 + 1 }, S.col(S.over('bg'), 0), S.col(S.over('bg'), 0), S.col(S.over('bg'), 0.97), S.col(S.over('bg'), 0.97))
end

function S.dot(dl, x, y, status, r)
    local c = S.C[status] or S.C.unknown
    r = r or 4
    if status == 'active' then
        dl:AddCircleFilled({ x, y }, r + 3, S.col(c, 0.25))
    end
    if status == 'done' then
        dl:AddCircleFilled({ x, y }, r, S.col(c))
    elseif status == 'locked' or status == 'unknown' then
        dl:AddCircle({ x, y }, r, S.col(c), 12, 1.5)
    else
        dl:AddCircleFilled({ x, y }, r, S.col(c))
    end
end

function S.bar(dl, x, y, w, h, frac, c)
    dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col({ 1, 1, 1, 0.08 }), h / 2)
    if frac > 0 then
        dl:AddRectFilled({ x, y }, { x + math.max(h, w * math.min(1, frac)), y + h }, S.col(c or S.C.accent), h / 2)
    end
end

-- a small rounded label
function S.pill(dl, x, y, text, c, filled)
    local tw = imgui.CalcTextSize(text)
    local w, h = tw + 16, 20
    if filled then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(c, 0.22), 10)
    end
    dl:AddRect({ x, y }, { x + w, y + h }, S.col(c, 0.75), 10, 0, 1)
    dl:AddText({ x + 8, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(c), text)
    return w
end

-- a slanted tab in YunaUI's way: returns true when clicked
function S.tab(id, text, active, x, y, w, h)
    local dl = imgui.GetWindowDrawList()
    imgui.SetCursorScreenPos({ x, y })
    local clicked = imgui.InvisibleButton(id, { w, h })
    local hot = imgui.IsItemHovered()
    local k = 8
    local fill = active and S.col(S.C.accent, 0.85) or (hot and S.col({ 1, 1, 1, 0.10 }) or S.col({ 1, 1, 1, 0.04 }))
    dl:AddQuadFilled({ x + k, y }, { x + w, y }, { x + w - k, y + h }, { x, y + h }, fill)
    if active then
        dl:AddLine({ x, y + h + 2 }, { x + w - k, y + h + 2 }, S.col(S.C.accent), 2)
    end
    local tw = imgui.CalcTextSize(text)
    dl:AddText({ x + (w - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(active and { 1, 1, 1, 1 } or S.C.dim), text)
    return clicked
end

-- a flat button: returns true when clicked
function S.button(id, text, x, y, c, w)
    local dl = imgui.GetWindowDrawList()
    local tw = imgui.CalcTextSize(text)
    w = w or (tw + 24)
    local h = 26
    imgui.SetCursorScreenPos({ x, y })
    local clicked = imgui.InvisibleButton(id, { w, h })
    local hot = imgui.IsItemHovered()
    c = c or S.C.accent
    dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(c, hot and 0.45 or 0.22), 5)
    dl:AddRect({ x, y }, { x + w, y + h }, S.col(c, 0.8), 5, 0, 1)
    dl:AddText({ x + (w - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(S.C.text), text)
    return clicked, w
end

-- text cut to fit `w` pixels in the font in use, "..." at the end where it was cut
function S.fit(text, w)
    text = tostring(text or '')
    if imgui.CalcTextSize(text) <= w then
        return text
    end
    local lo, hi = 0, #text
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        if imgui.CalcTextSize(text:sub(1, mid) .. '...') <= w then lo = mid else hi = mid - 1 end
    end
    return (text:sub(1, lo):gsub('%s+$', '')) .. '...'
end

-- puts the next window at its saved place the first time it's drawn, moved onto the screen when it would be off it
S.placed = {}
function S.place(id, x, y, w, h)
    if S.placed[id] then
        return
    end
    local d = imgui.GetIO().DisplaySize
    if (d.x or 0) < 100 or (d.y or 0) < 100 then
        return
    end
    S.placed[id] = true
    imgui.SetNextWindowPos({ math.floor(math.max(0, math.min(x or (d.x - w) / 2, d.x - w))),
                             math.floor(math.max(0, math.min(y or (d.y - h) / 2, d.y - h))) }, ImGuiCond_Always)
end

-- wraps text into lines that fit `w` pixels
function S.wrap(text, w)
    local lines, line = {}, ''
    for word in tostring(text or ''):gmatch('%S+') do
        local try = (line == '') and word or (line .. ' ' .. word)
        if imgui.CalcTextSize(try) > w and line ~= '' then
            lines[#lines + 1] = line
            line = word
        else
            line = try
        end
    end
    if line ~= '' then
        lines[#lines + 1] = line
    end
    return lines
end

-- the diamond emblem of the header (drawn, so it is sharp at any size)
function S.emblem(dl, cx, cy, r, a)
    a = a or 1
    dl:AddQuadFilled({ cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy }, S.col(S.C.accent, 0.25 * a))
    dl:AddQuad({ cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy }, S.col(S.C.accent, a), 1.5)
    local q = r * 0.45
    dl:AddQuadFilled({ cx, cy - q }, { cx + q, cy }, { cx, cy + q }, { cx - q, cy }, S.col({ 1, 1, 1, 0.9 * a }))
end

return S
