--[[
Wayfarer - core/skin.lua
The Mistglass look: its glass, metal frames and lettering, read from the mistglass addon's folder beside this one.
It follows the skin picked in Mistglass (/mist skin): that skin's pictures, and colours that go with them.
Without that folder (or with /way look classic) Wayfarer keeps its own look.
]]

local imgui = require('core.pad').imgui                       -- (ImGui, and the controller walks over it)
local ffi = require('ffi')
local d3d = require('d3d8')

local K = {}

function K.installed(addon_path)
    local f = io.open(addon_path:gsub('[\\/]+$', ''):gsub('[^\\/]+$', '') .. 'mistglass\\art\\glass\\frame_dark.png', 'rb')
    if f then f:close() end
    return f ~= nil
end

-- what goes with each skin: the inside of its panels (bg), words, and tints. A skin that isn't here has the blue glass's colours.
local LOOK = {
    glass     = { bg = { 0.020, 0.075, 0.145, 0.94 }, bg2 = { 0.040, 0.150, 0.240, 0.94 }, tint = { 0.55, 0.85, 1.0 }, sel = { 0.20, 0.66, 0.84, 0.34 },
                  text = { 0.95, 0.98, 1.0, 1 }, dim = { 0.70, 0.84, 0.94, 1 }, faint = { 0.50, 0.66, 0.78, 1 }, accent = { 1.0, 0.82, 0.42, 1 }, accent2 = { 0.45, 0.88, 1.0, 1 } },
    dynamis   = { bg = { 0.050, 0.035, 0.110, 0.94 }, bg2 = { 0.120, 0.070, 0.230, 0.94 }, tint = { 0.76, 0.66, 1.0 }, sel = { 0.42, 0.26, 0.76 },
                  text = { 0.97, 0.95, 1.0, 1 }, dim = { 0.82, 0.78, 0.95, 1 }, faint = { 0.62, 0.57, 0.77, 1 }, accent = { 1.0, 0.86, 0.50, 1 }, accent2 = { 0.78, 0.68, 1.0, 1 } },
    bastok    = { bg = { 0.075, 0.055, 0.040, 0.94 }, bg2 = { 0.170, 0.110, 0.060, 0.94 }, tint = { 1.0, 0.82, 0.60 }, sel = { 0.66, 0.32, 0.10 },
                  text = { 1.0, 0.97, 0.92, 1 }, dim = { 0.91, 0.83, 0.72, 1 }, faint = { 0.70, 0.61, 0.50, 1 }, accent = { 1.0, 0.82, 0.42, 1 }, accent2 = { 1.0, 0.68, 0.38, 1 } },
    shadow    = { bg = { 0.045, 0.030, 0.038, 0.94 }, bg2 = { 0.150, 0.045, 0.050, 0.94 }, tint = { 1.0, 0.72, 0.70 }, sel = { 0.60, 0.11, 0.10 },
                  text = { 0.97, 0.96, 0.96, 1 }, dim = { 0.83, 0.80, 0.81, 1 }, faint = { 0.64, 0.58, 0.60, 1 }, accent = { 1.0, 0.83, 0.46, 1 }, accent2 = { 1.0, 0.56, 0.50, 1 } },
    -- paper: the words are ink
    parchment = { bg = { 0.820, 0.710, 0.530, 0.96 }, bg2 = { 0.740, 0.610, 0.420, 0.96 }, tint = { 0.30, 0.17, 0.07 }, sel = { 0.62, 0.38, 0.14, 0.40 },
                  text = { 0.20, 0.11, 0.05, 1 }, dim = { 0.34, 0.23, 0.13, 1 }, faint = { 0.45, 0.33, 0.21, 1 }, accent = { 0.55, 0.22, 0.04, 1 }, accent2 = { 0.10, 0.30, 0.42, 1 },
                  done = { 0.10, 0.36, 0.14, 1 }, locked = { 0.44, 0.36, 0.28, 1 }, on = { 1.0, 0.95, 0.84, 1 }, mark = { 1.0, 0.82, 0.42 } },
    wyrm      = { bg = { 0.055, 0.052, 0.070, 0.94 }, bg2 = { 0.180, 0.085, 0.040, 0.94 }, tint = { 1.0, 0.80, 0.62 }, sel = { 0.68, 0.27, 0.07 },
                  text = { 1.0, 0.97, 0.93, 1 }, dim = { 0.87, 0.81, 0.75, 1 }, faint = { 0.67, 0.60, 0.54, 1 }, accent = { 1.0, 0.80, 0.42, 1 }, accent2 = { 1.0, 0.62, 0.32, 1 } },
    sky       = { bg = { 0.030, 0.100, 0.150, 0.94 }, bg2 = { 0.050, 0.200, 0.260, 0.94 }, tint = { 0.80, 0.96, 1.0 }, sel = { 0.12, 0.54, 0.62 },
                  text = { 1.0, 0.99, 0.95, 1 }, dim = { 0.84, 0.90, 0.92, 1 }, faint = { 0.62, 0.72, 0.76, 1 }, accent = { 1.0, 0.87, 0.52, 1 }, accent2 = { 0.48, 0.92, 0.96, 1 } },
    cathedral = { bg = { 0.055, 0.052, 0.075, 0.94 }, bg2 = { 0.090, 0.095, 0.210, 0.94 }, tint = { 0.82, 0.84, 1.0 }, sel = { 0.20, 0.32, 0.76 },
                  text = { 0.98, 0.97, 1.0, 1 }, dim = { 0.83, 0.82, 0.88, 1 }, faint = { 0.62, 0.61, 0.70, 1 }, accent = { 1.0, 0.84, 0.48, 1 }, accent2 = { 0.58, 0.72, 1.0, 1 } },
    startree  = { bg = { 0.040, 0.095, 0.072, 0.94 }, bg2 = { 0.060, 0.190, 0.130, 0.94 }, tint = { 0.78, 1.0, 0.84 }, sel = { 0.14, 0.52, 0.36 },
                  text = { 0.98, 1.0, 0.94, 1 }, dim = { 0.80, 0.90, 0.78, 1 }, faint = { 0.60, 0.72, 0.59, 1 }, accent = { 1.0, 0.88, 0.48, 1 }, accent2 = { 0.55, 0.86, 1.0, 1 } },
}

-- words on the painted banners, in a skin whose other words are ink
local PICTURE = { bg = { 0.110, 0.065, 0.030, 0.96 }, text = { 1.0, 0.96, 0.88, 1 }, dim = { 0.90, 0.82, 0.70, 1 }, faint = { 0.76, 0.67, 0.55, 1 }, accent = { 1.0, 0.82, 0.42, 1 },
    active = { 1.0, 0.82, 0.42, 1 }, accent2 = { 0.60, 0.86, 0.98, 1 }, open = { 0.60, 0.86, 0.98, 1 }, done = { 0.60, 0.94, 0.66, 1 }, locked = { 0.74, 0.67, 0.58, 1 }, unknown = { 0.74, 0.67, 0.58, 1 } }

-- the skin picked in Mistglass, from its settings (nil: can't tell now, so nothing changes)
-- VanaCore loads Ashita addons from VanaCore\addons\ashita, plain Ashita from Ashita\addons: look up from here until it's found
local found = nil
function K.picked(addon_path)
    local f = found and io.open(found, 'rb')
    local up = addon_path:gsub('[\\/]+$', '')
    while not f do
        up = up:match('^(.*[^\\/])[\\/]+[^\\/]+$')
        if not up then return nil end
        found = up .. '\\VanaCore\\settings\\addons\\mistglass\\settings.json'
        f = io.open(found, 'rb')
    end
    local s = f:read('*a')
    f:close()
    return s and s:match('"skin"%s*:%s*"(%w+)"')
end

-- the shapes of the painted skins' pictures (Mistglass 0.17 and later)
local function fancy(art)
    local ok, t = pcall(function()
        local f = assert(io.open(art .. 'mist\\fancy.lua', 'rb'))
        local s = f:read('*a')
        f:close()
        return assert(loadstring(s))()
    end)
    return ok and type(t) == 'table' and t or {}
end

-- A painted picture: parts of it stand out past the place it's drawn at. q.box = where in it that place is; q.x, q.y = the bands that
-- repeat (every other one turned round); q.mid = what is between two bands is left out where it doesn't fit. As in Mistglass's lib.lua.
local function spans(at, long, p0, p1, bands, s, less, last)
    local out, fixed = {}, p1 - p0 - (less or 0)
    for _, b in ipairs(bands) do fixed = fixed - (b[2] - b[1]) end
    local each = (long - fixed * s) / #bands
    local pos, from = at - p0 * s, 0
    for nth, b in ipairs(bands) do
        local e = pos + (nth > 1 and less and 0 or b[1] - from) * s
        if e > pos then out[#out + 1] = { pos, e, from, b[1] } end
        local n = math.max(1, math.min(7, math.floor(each / ((b[2] - b[1]) * s) + 0.5)))
        if n % 2 == 0 then n = n - 1 end
        for i = 1, n do
            local a, z = b[1], b[2]
            if i % 2 == 0 then a, z = z, a end
            out[#out + 1] = { e + each * (i - 1) / n, e + each * i / n, a, z }
        end
        pos, from = e + each, b[2]
    end
    out[#out + 1] = { pos, pos + (last - from) * s, from, last }
    return out
end
local function painted(dl, t, q, x, y, w, h, s, col)
    local B = q.box
    local function fixed(p0, p1, bands) local f = p1 - p0; for _, c in ipairs(bands) do f = f - (c[2] - c[1]) end return f end
    local fx, fy = fixed(B[1], B[3], q.x), fixed(B[2], B[4], q.y)
    local less = q.mid and #q.x == 2 and w * 0.96 < fx * s and q.x[2][1] - q.x[1][2] or nil
    s = math.min(s, w * 0.96 / (fx - (less or 0)), h * 0.96 / fy)
    local X, Y = spans(x, w, B[1], B[3], q.x, s, less, q.w), spans(y, h, B[2], B[4], q.y, s, nil, q.h)
    local c, f = (B[1] + B[3]) / 2, q.y[1]                       -- the panel itself, in one piece
    dl:AddImage(t.ptr, { X[2][1], Y[2][1] }, { X[#X - 1][2], Y[#Y - 1][2] }, { (c - 2) / q.w, f[1] / q.h }, { (c + 2) / q.w, f[2] / q.h }, col)
    for i, u in ipairs(X) do for j, v in ipairs(Y) do
        if u[2] - u[1] > 0.01 and v[2] - v[1] > 0.01 and not (i > 1 and i < #X and j > 1 and j < #Y) then
            dl:AddImage(t.ptr, { u[1], v[1] }, { u[2], v[2] }, { u[3] / q.w, v[3] / q.h }, { u[4] / q.w, v[4] / q.h }, col)
        end
    end end
end

function K.apply(S, addon_path)
    local art = addon_path:gsub('[\\/]+$', ''):gsub('[^\\/]+$', '') .. 'mistglass\\'
    local probe = io.open(art .. 'art\\glass\\frame_dark.png', 'rb')
    if probe == nil then
        return false
    end
    probe:close()

    S.skinned, S.inset = true, 8
    local texs, before = {}, nil
    local skin, shapes, look = 'glass', nil, nil
    local function use(id)
        local l = LOOK[id] or LOOK.glass
        skin, look = id, l
        before, texs = texs, {}                                  -- (kept until the next change: they may still be on the screen)
        shapes = id ~= 'glass' and fancy(art)[id] or nil
        local t, c = l.tint, {}
        c.bg, c.bg2, c.text, c.dim, c.faint = l.bg, l.bg2, l.text, l.dim, l.faint
        c.accent, c.gold, c.active, c.accent2, c.open = l.accent, l.accent, l.accent, l.accent2, l.on and l.accent2 or LOOK.glass.accent2   -- (a quest you can take is blue in every skin)
        c.row, c.row_hot, c.line = { t[1], t[2], t[3], 0.06 }, { t[1], t[2], t[3], 0.14 }, { t[1], t[2], t[3], 0.24 }
        c.row_sel = { l.sel[1], l.sel[2], l.sel[3], l.sel[4] or 0.38 }
        c.done, c.locked, c.unknown = l.done or { 0.55, 0.96, 0.66, 1 }, l.locked or { 0.55, 0.60, 0.66, 1 }, l.locked or { 0.55, 0.60, 0.66, 1 }
        for k, v in pairs(c) do S.C[k] = v end
        S.paper = l.on ~= nil
        S.on_picture = S.paper and PICTURE or nil
        local a = l.mark or l.accent
        S.MARK = string.format('#%02X%02X%02X', a[1] * 255, a[2] * 255, a[3] * 255)
        S.ACCENT_DARK = { l.accent[1] * 0.84, l.accent[2] * 0.70, l.accent[3] * 0.48, 1 }
    end
    use(K.picked(addon_path) or 'glass')
    -- once a second: another skin picked in Mistglass?
    local next_look = 0
    function S.follow()
        local now = os.clock()
        if now < next_look then return end
        next_look = now + 1
        local id = K.picked(addon_path)
        if id and id ~= skin then use(id) end
    end
    function S.skin() return skin end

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

    local function tex(name)
        if texs[name] ~= nil then return texs[name] or nil end
        texs[name] = false
        pcall(function()
            local f = skin ~= 'glass' and io.open(art .. 'art\\skins\\' .. skin .. '\\' .. name .. '.png', 'rb') or io.open(art .. 'art\\glass\\' .. name .. '.png', 'rb')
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
    function S.release() texs, before = {}, nil; release() end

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
        local q = shapes and shapes.frame
        local t = q and q.x and q.y and tex('frame')
        if t then                                                -- (horns and wings: past the window's own edge)
            local d = imgui.GetIO().DisplaySize
            local free = pcall(function() dl:PushClipRect({ 0, 0 }, { d.x, d.y }, false) end)
            painted(dl, t, q, x1, y1, x2 - x1, y2 - y1, q.u * 34, S.col({ 1, 1, 1, a or 1 }))
            if free then dl:PopClipRect() end
            return
        end
        if not nine(dl, 'frame_dark', x1, y1, x2, y2, 0.126, 0.183, 28, 28, a) then glass(dl, x1, y1, x2, y2, r) end
    end
    local diamond = S.emblem
    function S.emblem(dl, cx, cy, r, a)
        if skin ~= 'glass' then return diamond(dl, cx, cy, r, a) end
        image(dl, 'gem_ally', cx - r * 1.3, cy - r * 1.5, r * 2.6, r * 3, a)
    end
    function S.bar(dl, x, y, w, h, frac, c)
        c = c or S.C.accent
        dl:AddRectFilled({ x - 1, y - 1 }, { x + w + 1, y + h + 1 }, S.col(look.tint, 0.35), 2)
        dl:AddRectFilled({ x, y }, { x + w, y + h }, S.col(look.on and { 0.36, 0.24, 0.13, 0.9 } or { look.bg[1] * 0.5, look.bg[2] * 0.5, look.bg[3] * 0.6, 0.95 }), 1)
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
        dl:AddText({ x + (w - 4 - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(look.on and { look.on[1], look.on[2], look.on[3], (active or hot) and 1 or 0.78 } or active and S.C.text or (hot and S.C.accent or S.C.dim)), text)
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
        dl:AddText({ x + (w - tw) / 2, y + (h - imgui.GetTextLineHeight()) / 2 }, S.col(hot and (look.on or S.C.text) or (c or S.C.accent)), text)
        return clicked, w
    end
    -- Mistglass's equipment screen asks for room while it's open (again every moment: a word that stops coming ends it)
    pcall(function () vana.on('addon_message', function (e) if e.from == 'mistglass' and e.topic == 'quiet' then S.quiet = os.clock() + (tonumber(e.data) or 1) end end) end)
    return true
end

return K
