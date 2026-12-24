--[[
Chronicle - core/skin.lua
The Mistglass look: its glass, metal frames and lettering, read from the mistglass addon's folder beside this one.
Without that folder (or with /chron look classic) Chronicle keeps its own look.
]]

local imgui = require('imgui')
local ffi = require('ffi')
local d3d = require('d3d8')

local K = {}

function K.installed(addon_path)
    local f = io.open(addon_path:gsub('[\\/]+$', ''):gsub('[^\\/]+$', '') .. 'mistglass\\art\\glass\\frame_dark.png', 'rb')
    if f then f:close() end
    return f ~= nil
end

function K.apply(S, addon_path)
    local art = addon_path:gsub('[\\/]+$', ''):gsub('[^\\/]+$', '') .. 'mistglass\\'
    local probe = io.open(art .. 'art\\glass\\frame_dark.png', 'rb')
    if probe == nil then
        return false
    end
    probe:close()

    for k, c in pairs({
        bg = { 0.020, 0.075, 0.145, 0.94 }, bg2 = { 0.040, 0.150, 0.240, 0.94 }, row = { 0.55, 0.85, 1.0, 0.06 }, row_hot = { 0.55, 0.85, 1.0, 0.14 },
        row_sel = { 0.20, 0.66, 0.84, 0.34 }, line = { 0.55, 0.85, 1.0, 0.24 }, text = { 0.95, 0.98, 1.0, 1 }, dim = { 0.70, 0.84, 0.94, 1 },
        faint = { 0.50, 0.66, 0.78, 1 }, accent = { 1.0, 0.82, 0.42, 1 }, accent2 = { 0.45, 0.88, 1.0, 1 }, gold = { 1.0, 0.82, 0.42, 1 },
        done = { 0.55, 0.96, 0.66, 1 }, active = { 1.0, 0.82, 0.42, 1 }, open = { 0.45, 0.88, 1.0, 1 }, locked = { 0.50, 0.60, 0.70, 1 }, unknown = { 0.50, 0.60, 0.70, 1 },
    }) do S.C[k] = c end
    S.skinned, S.inset, S.MARK, S.ACCENT_DARK = true, 8, '#FFD16B', { 0.86, 0.58, 0.20, 1 }

    -- lettering: a little bigger than the classic font's sizes, for the same height of letters
    local SIZE = { body = 19, small = 16, title = 26, big = 35 }
    function S.load_fonts()
        for which, px in pairs(SIZE) do
            local file = art .. 'fonts\\MistglassSans-' .. ((which == 'title' or which == 'big') and 'Bold' or 'Medium') .. '.ttf'
            local ok, f = pcall(imgui.AddFontFromFileTTF, file, px)
            S.fonts[which] = ok and f or nil
        end
    end
    local NEW = nil
    function S.font(which)
        local f = S.fonts[which]
        if f == nil then return false end
        if NEW == nil then
            local ok, ls = pcall(function() return f.LegacySize end)
            NEW = ok and ls ~= nil
        end
        if NEW then return (pcall(imgui.PushFont, f, SIZE[which])) end
        return (pcall(imgui.PushFont, f))
    end

    local texs = {}
    local function tex(name)
        if texs[name] ~= nil then return texs[name] or nil end
        texs[name] = false
        pcall(function()
            local f = io.open(art .. 'art\\glass\\' .. name .. '.png', 'rb')
            if f == nil then return end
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
    local release = S.release
    function S.release() texs = {}; release() end

    local function image(dl, name, x, y, w, h, a)
        local t = tex(name)
        if t then dl:AddImage(t.ptr, { x, y }, { x + w, y + h }, { 0, 0 }, { 1, 1 }, S.col({ 1, 1, 1, a or 1 })) end
        return t ~= nil
    end
    -- a picture with its corners kept: u, v of the picture; cx, cy pixels here
    local function nine(dl, name, x1, y1, x2, y2, u, v, cx, cy, a)
        local t = tex(name)
        if not t then return false end
        cx, cy = math.min(cx, (x2 - x1) / 2), math.min(cy, (y2 - y1) / 2)
        local X, U = { x1, x1 + cx, x2 - cx, x2 }, { 0, u, 1 - u, 1 }
        local Y, V = { y1, y1 + cy, y2 - cy, y2 }, { 0, v, 1 - v, 1 }
        local col = S.col({ 1, 1, 1, a or 1 })
        for i = 1, 3 do for j = 1, 3 do
            if X[i + 1] > X[i] and Y[j + 1] > Y[j] then
                dl:AddImage(t.ptr, { X[i], Y[j] }, { X[i + 1], Y[j + 1] }, { U[i], V[j] }, { U[i + 1], V[j + 1] }, col)
            end
        end end
        return true
    end
    local glass = S.glass
    function S.glass(dl, x1, y1, x2, y2, r, a)
        if not nine(dl, 'frame_dark', x1, y1, x2, y2, 0.126, 0.183, 28, 28, a) then glass(dl, x1, y1, x2, y2, r) end
    end
    function S.emblem(dl, cx, cy, r, a) image(dl, 'gem_ally', cx - r * 1.3, cy - r * 1.5, r * 2.6, r * 3, a) end
    function S.bar(dl, x, y, w, h, frac, c)
        c = c or S.C.accent
        dl:AddRectFilled({ x - 1, y - 1 }, { x + w + 1, y + h + 1 }, S.col({ 0.55, 0.85, 1, 0.35 }), 2)
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col({ 0.01, 0.04, 0.09, 0.95 }), 1)
        if frac > 0 then
            local top = S.col({ math.min(1, c[1] + 0.25), math.min(1, c[2] + 0.2), math.min(1, c[3] + 0.25), 1 })
            local low = S.col({ c[1] * 0.8, c[2] * 0.72, c[3] * 0.7, 1 })
            dl:AddRectFilledMultiColor({ x, y }, { x + math.max(2, w * math.min(1, frac)), y + h }, top, top, low, low)
        end
    end
    function S.tab(id, text, active, x, y, w, h)
        local dl = imgui.GetWindowDrawList()
        imgui.SetCursorScreenPos({ x, y })
        local clicked = imgui.InvisibleButton(id, { w, h })
        local hot = imgui.IsItemHovered()
        nine(dl, active and 'tab_on' or 'tab_off', x, y, x + w - 4, y + h, 0.08, 0.3, 11, 9, hot and not active and 1 or 0.95)
        local tw = imgui.CalcTextSize(text)
        dl:AddText({ x + (w - 4 - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(active and S.C.text or (hot and S.C.accent or S.C.dim)), text)
        return clicked
    end
    function S.button(id, text, x, y, c, w)
        local dl = imgui.GetWindowDrawList()
        local tw = imgui.CalcTextSize(text)
        w = w or (tw + 28)
        local h = 28
        imgui.SetCursorScreenPos({ x, y })
        local clicked = imgui.InvisibleButton(id, { w, h })
        local hot = imgui.IsItemHovered()
        nine(dl, hot and 'tab_on' or 'input', x, y, x + w, y + h, hot and 0.08 or 0.03, hot and 0.3 or 0.4, 11, 10)
        dl:AddText({ x + (w - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(hot and S.C.text or (c or S.C.accent)), text)
        return clicked, w
    end
    -- Mistglass's equipment screen asks for room while it's open (again every moment: a word that stops coming ends it)
    pcall(function () vana.on('addon_message', function (e) if e.from == 'mistglass' and e.topic == 'quiet' then S.quiet = os.clock() + (tonumber(e.data) or 1) end end) end)
    return true
end

return K
