--[[
Wayfarer - core/pad.lua
The controller. P.imgui is ImGui as the rest of Wayfarer uses it: every button, box and slider drawn through it is noted with its
place, so the D-pad can walk from one to the next, and a press on the one in focus counts as a click. Nothing else in the
add-on has to know about it.

The buttons are kept from the game only while a window of ours has the controller (P.on). The sticks always stay the game's, and
so does everything while L2 or R2 is held (macros, Mistglass's cross hotbar).
]]

local imgui = require('imgui')

local P = { on = false, by = false, kind = 'ps', page = '', at = {}, memory = {} }
P.cfg = {}
P.hooks = {}                -- what the window does: toggle(), tab(by), back(layer, kid), find(), type(buf, size, id), key(what)

local LAYER = { ['Wayfarer##wayfarer_main'] = 'main', ['##wayfarer_update'] = 'update' }
local RANK = { main = 1, update = 2, menu = 3, keys = 4 }
local layers, before = {}, {}                                  -- what is drawn now, and what was in the last frame
for name in pairs(RANK) do layers[name], before[name] = { n = 0, kids = {} }, { n = 0, kids = {} } end
local cur, top = nil, nil                                      -- the window being drawn; the one in front that has the controller
local stack, widths = {}, {}
local mark = nil                                               -- where the frame round the one in focus goes
local last = false                                             -- the item drawn last is the one in focus

-----------------------------------
-- the buttons
-----------------------------------
local D = { [48] = 'left_face', [49] = 'bottom', [50] = 'right_face', [51] = 'top', [52] = 'l1', [53] = 'r1', [54] = 'l2', [55] = 'r2', [57] = 'start', [58] = 'l3', [59] = 'r3' }
local X = { [0] = 'up', [1] = 'down', [2] = 'left', [3] = 'right', [4] = 'start', [6] = 'l3', [7] = 'r3', [8] = 'l1', [9] = 'r1',
    [12] = 'bottom', [13] = 'right_face', [14] = 'left_face', [15] = 'top', [16] = 'l2', [17] = 'r2' }
local POV = { [0] = 'up', [9000] = 'right', [18000] = 'down', [27000] = 'left' }
local REPEATS = { up = true, down = true, left = true, right = true }
P.OPEN = { { 'l2r3', 'l2', 'r3' }, { 'r2l3', 'r2', 'l3' }, { 'l3r3', 'l3', 'r3' }, { 'off' } }

local down, took, heard, queue, held = {}, {}, {}, {}, nil     -- by where they came from: held now; ours until let go; when last

local function swapped()                                       -- the game's own Confirm on the right button?
    local right = false
    pcall(function()
        local b = vana.gamepad.bindings()
        right = b.confirm == (b.xinput and 13 or 2)
    end)
    return right ~= (P.cfg.pad_swap == true)
end
P.swapped = swapped

local function role(name)
    if name == 'bottom' then return swapped() and 'back' or 'ok' end
    if name == 'right_face' then return swapped() and 'ok' or 'back' end
    return ({ left_face = 'find', top = 'more', l1 = 'tab_l', r1 = 'tab_r', start = 'start', up = 'up', down = 'down', left = 'left', right = 'right' })[name]
end

local function is_down(name) return down['d' .. name] or down['x' .. name] or false end
local function live() return P.on and os.clock() - (P.drawn or -9) < 0.4 end
P.live = live

local function opens(name)                                     -- the second button of the pair that opens the window
    for _, o in ipairs(P.OPEN) do
        if o[1] == P.cfg.pad_open and o[2] then
            return name == o[3] and is_down(o[2]) or (o[2] == 'l3' and name == 'l3' and is_down('r3'))
        end
    end
    return false
end

-- one button; true: it's ours and the game doesn't get it
local function button(e, name, on, from)
    local key, now = from .. name, os.clock()
    if not on then
        down[key] = nil
        if held and held.key == key then held = nil end
        local was = took[key]
        took[key] = nil
        return was
    end
    if down[key] then return took[key] end
    down[key] = true
    P.seen, P.seen_at = true, now
    local what
    if opens(name) then what = 'toggle'
    elseif is_down('l2') or is_down('r2') or e.blocked or not live() then return end
    what = what or role(name)
    if what == nil or (what == 'start' and top ~= 'keys') then return end
    took[key] = true
    if heard[what] and now - heard[what] < (what == 'toggle' and 0.3 or 0.09) then return true end      -- (one press can come both ways)
    heard[what] = now
    if REPEATS[what] then held = { key = key, what = what, next = now + 0.36 } end
    queue[#queue + 1] = what
    return true
end

function P.dinput(e)
    local b, s = tonumber(e.button) or -1, tonumber(e.state) or 0
    if b == 32 then                                            -- the D-pad: an angle
        local want = POV[s]
        if want == nil and s >= 0 and s < 36000 then return took.dup or took.ddown or took.dleft or took.dright end      -- (between two: as it was)
        local ours
        for _, n in pairs(POV) do if n ~= want and down['d' .. n] and button(e, n, false, 'd') then ours = true end end
        if want then P.kind = 'ps'; return button(e, want, true, 'd') end
        return ours
    end
    local name = D[b]
    if name == nil then return end
    if s >= 128 then P.kind, P.ps = 'ps', true end
    return button(e, name, s >= 128, 'd')
end

function P.xinput(e)
    local b, s = tonumber(e.button) or -1, tonumber(e.state) or 0
    local name = X[b]
    if name == nil then return end
    local on = s ~= 0
    if b >= 16 then on = s > (down['x' .. name] and 20 or 50) end                   -- (a trigger says how far)
    if on and not P.ps then P.kind = 'xbox' end
    return button(e, name, on, 'x')
end

-- a button was pressed a moment ago: what opens now was opened with the controller (a macro with /way)
function P.recent() return P.seen_at ~= nil and os.clock() - P.seen_at < 2 end
function P.take() P.on, P.by, P.drawn = true, true, os.clock(); P.mouse = nil end
function P.release() P.on, P.by, held, queue, mark = false, false, nil, {}, nil end

-----------------------------------
-- walking from one to the next
-----------------------------------
local function focus_key(layer) return layer == 'main' and 'main:' .. P.page or layer end
local function find(l, id) for i = 1, l.n do if l[i].id == id then return l[i] end end return nil end
local function match(l, pattern) for i = 1, l.n do if l[i].id:find(pattern) then return l[i] end end return nil end
local function shown(l, it)
    local k = it.kid and l.kids[it.kid]
    if k == nil then return true end
    local m = it.y + math.min(it.h, k.h) / 2
    return m > k.y and m < k.y + k.h
end

local function look_at(l, it)                                  -- scroll its column until it shows
    local k = it.kid and l.kids[it.kid]
    if k == nil or it.region then return end
    local first = true
    for i = 1, l.n do if l[i].kid == it.kid and l[i].y < it.y then first = false break end end
    local by = 0
    if first and it.y - k.y + (k.scroll or 0) < k.h - it.h then by = -(k.scroll or 0)
    elseif it.y < k.y + 10 or it.h > k.h then by = it.y - k.y - 12
    elseif it.y + it.h > k.y + k.h - 10 then by = it.y + it.h - k.y - k.h + 12 end
    if by ~= 0 then P.scroll = { id = it.kid, by = by } end
end

local function set(layer, it)
    local l = before[layer]
    P.at[focus_key(layer)] = { id = it.id, x = it.x, y = it.y, w = it.w, h = it.h, kid = it.kid }
    if it.kid then P.memory[focus_key(layer) .. it.kid] = it.id end
    look_at(l, it)
end

P.prefer = {}                                                  -- by page or window: where to start (a pattern)
local function start(layer)
    local l = before[layer]
    local p = P.prefer[layer == 'main' and P.page or layer]
    local it = p and match(l, p)
    for i = 1, it and 0 or l.n do if l[i].kid then it = l[i] break end end
    return it or match(l, '^##way_tab_' .. P.page .. '$') or l[1]
end

-- the one in focus; when it's gone, the nearest to where it was
local function focused(layer)
    local l, f = before[layer], P.at[focus_key(layer)]
    if l.n == 0 then return nil end
    if f == nil then
        local it = start(layer)
        if it then set(layer, it) end
        return it
    end
    local it = find(l, f.id)
    if it then return it end
    local best, far
    for i = 1, l.n do
        local o = l[i]
        local d = math.abs(o.x - f.x) + math.abs(o.y - f.y) + (o.kid ~= f.kid and 2000 or 0)
        if far == nil or d < far then best, far = o, d end
    end
    set(layer, best)
    return best
end

local function gap(a1, a2, b1, b2) return math.max(0, b1 - a2, a1 - b2) end

local function move(layer, dir)
    local l, f = before[layer], focused(layer)
    if f == nil then return end
    local k = f.kid and l.kids[f.kid]
    local upright = dir == 'up' or dir == 'down'
    local sign = (dir == 'down' or dir == 'right') and 1 or -1
    if f.slide and not upright then P.slide = { id = f.id, by = sign } return end
    local function room() return k and (sign > 0 and (k.scroll or 0) < (k.max or 0) - 1 or sign < 0 and (k.scroll or 0) > 1) end
    if f.region and upright and room() then P.scroll = { id = f.kid, by = sign * 70 } return end
    local function best(same)
        local pick, cost
        for i = 1, l.n do
            local o = l[i]
            if o ~= f and (o.kid == f.kid) == same and (same and upright or shown(l, o)) then
                local ahead, side
                if upright then
                    ahead = sign > 0 and o.y - (f.y + f.h) or f.y - (o.y + o.h)
                    side = gap(f.x, f.x + f.w, o.x, o.x + o.w)
                else
                    ahead = sign > 0 and o.x - (f.x + f.w) or f.x - (o.x + o.w)
                    side = gap(f.y, f.y + f.h, o.y, o.y + o.h)
                end
                local ok = ahead > -6 and not (upright and side > 0 and not same and sign > 0 and f.kid ~= nil)
                if ok then
                    local c = math.max(0, ahead) + side * (upright and 3 or 4) + (upright and math.abs(o.x - f.x) or math.abs(o.y - f.y)) * 0.02
                    if cost == nil or c < cost then pick, cost = o, c end
                end
            end
        end
        return pick, cost
    end
    if upright then
        local it = best(true)
        if it and k then
            local over = sign > 0 and it.y + math.min(it.h, 40) - (k.y + k.h) or k.y - it.y
            if over > k.h * 0.6 and room() then P.scroll = { id = f.kid, by = sign * k.h * 0.6 } return end      -- (long words between: a page at a time)
        elseif it == nil then
            if room() then P.scroll = { id = f.kid, by = sign * 80 } return end
            it = best(false)
        end
        if it then set(layer, it) end
        return
    end
    local a, ca = best(true)
    local b, cb = best(false)
    local it = a and (cb == nil or ca <= cb) and a or b
    if it == nil then return end
    if it.kid ~= f.kid and it.kid and sign < 0 then            -- (back to the row you came from)
        local was = find(l, P.memory[focus_key(layer) .. it.kid] or '')
        if was and was.kid == it.kid then it = was end
    end
    set(layer, it)
end

-- to the first of these patterns that is there, as soon as it is drawn
function P.jump(...) if P.on and P.by then P.want = { tries = 6, ... } end end
-- to a column: the row it was on, or else this one
function P.go(kid, id)
    local l = top and before[top]
    local it = l and (find(l, P.memory[focus_key(top) .. kid] or '') or find(l, id or ''))
    for i = 1, (l and not it) and l.n or 0 do if l[i].kid == kid and shown(l, l[i]) then it = l[i] break end end
    if it then set(top, it) end
    return it ~= nil
end
function P.reset(layer) P.at[layer] = nil end
function P.focus() local f = top and P.at[focus_key(top)]; return f and f.id, f and f.kid end
-- where a menu for the one in focus goes (nil: at the mouse)
function P.point()
    local f = P.on and P.by and top and P.at[focus_key(top)]
    if f then return f.x + math.min(f.w * 0.5, 180), f.y + math.min(f.h, 40) end
end

-- the start of each frame: what was pressed since the last one
function P.frame()
    local now = os.clock()
    before, layers = layers, before
    top = nil
    for name, l in pairs(before) do
        if l.n > 0 and (top == nil or RANK[name] > RANK[top]) then top = name end
    end
    for _, l in pairs(layers) do
        l.n = 0
        for k in pairs(l.kids) do l.kids[k] = nil end
    end
    cur, mark, last, stack, widths = nil, nil, false, {}, {}
    P.press, P.more, P.slide = nil, nil, nil
    P.top = top
    if top ~= P.was_top then P.was_top, P.top_at = top, now end
    if P.on and P.by then                                      -- the mouse moved: it's the mouse's turn
        local mx, my = imgui.GetMousePos()
        if P.mouse == nil then P.mouse = { mx or 0, my or 0 }
        elseif math.abs((mx or 0) - (P.mouse[1] or 0)) + math.abs((my or 0) - (P.mouse[2] or 0)) > 6 then P.by = false end
    end
    if held then
        if not live() then held = nil
        elseif now >= held.next then held.next = now + 0.075; queue[#queue + 1] = held.what end
    end
    local todo = queue
    queue = {}
    for _, what in ipairs(todo) do
        if what == 'toggle' then P.hooks.toggle()
        elseif P.on and top then
            local was = P.by
            P.by, P.mouse = true, { imgui.GetMousePos() }
            if REPEATS[what] then
                if was then move(top, what) else focused(top) end       -- (after the mouse: first show where it is)
            elseif top == 'keys' and (what == 'find' or what == 'more' or what == 'start' or what == 'tab_l' or what == 'tab_r') then P.hooks.key(what)
            elseif what == 'ok' then
                local f = focused(top)
                if f and (top ~= 'update' or now - (P.top_at or -9) > 0.6) then P.press = f.id end      -- (that card can come up under your thumb)
            elseif what == 'more' then local f = focused(top); P.more = f and f.id
            elseif what == 'back' then local f = focused(top); P.hooks.back(top, f and f.kid)
            elseif what == 'find' then if top == 'main' then P.hooks.find() end
            elseif top == 'main' then P.hooks.tab(what == 'tab_l' and -1 or 1) end
        end
    end
    if P.want and top then
        for _, p in ipairs(P.want) do
            local it = match(before[top], p)
            if it then set(top, it); P.want = nil break end
        end
        if P.want then P.want.tries = P.want.tries - 1; if P.want.tries <= 0 then P.want = nil end end
    end
    if P.on and P.by and top then focused(top) end
    if P.on and top == nil and now - (P.drawn or -9) > 0.4 then P.release() end      -- (nothing of ours is left on the screen)
end

-----------------------------------
-- ImGui, with an eye on what is drawn
-----------------------------------
local I = setmetatable({}, { __index = function(_, k) return imgui[k] end })
P.imgui = I

-- an item at x, y: true when it was pressed with the controller
local function item(id, x, y, w, h, slide, region)
    last = false
    if not P.on or cur == nil then return false end
    local l = layers[cur]
    local n = l.n + 1
    local it = l[n] or {}
    l[n], l.n = it, n
    local kid = stack[#stack]
    it.id, it.x, it.y, it.w, it.h, it.kid, it.slide, it.region = id, x, y, w, h, kid, slide, region
    if kid and l.kids[kid] then l.kids[kid].items = l.kids[kid].items + 1 end
    P.drawn = os.clock()
    if not P.by or cur ~= top then return false end
    local f = P.at[focus_key(cur)]
    if f == nil or f.id ~= id then return false end
    f.x, f.y, f.w, f.h, f.kid = x, y, w, h, kid
    last = true
    mark = { x = x, y = y, w = w, h = h, deep = #stack, it = it, f = f }
    if P.press == id then P.press = nil return true end
    return false
end
P.item = item

-- the item just drawn is bigger than its button (a step: its box and its words)
function P.grow(x, y, w, h)
    if not P.on or cur == nil then return end
    local it = layers[cur][layers[cur].n]
    if it == nil then return end
    it.x, it.y, it.w, it.h = x, y, w, h
    if mark and mark.it == it then
        mark.x, mark.y, mark.w, mark.h = x, y, w, h
        mark.f.x, mark.f.y, mark.f.w, mark.f.h = x, y, w, h
    end
end

local function frame_it()
    if mark == nil or mark.deep ~= #stack then return end
    local S = require('core.style')
    local dl, beat = imgui.GetWindowDrawList(), 0.8 + 0.2 * math.sin(os.clock() * 5)
    local a, b = { mark.x, mark.y }, { mark.x + mark.w, mark.y + mark.h }
    dl:AddRectFilled(a, b, S.col(S.C.accent, 0.10 * beat), 6)
    dl:AddRect(a, b, S.col(S.C.accent, beat), 6, 0, 2)
    mark = nil
end

function I.Begin(id, ...)
    cur = LAYER[id] or (id:find('^##wayfarer_menu_') and 'menu') or (id:find('^##wayfarer_keys_') and 'keys') or nil
    stack = {}
    return imgui.Begin(id, ...)
end
function I.End()
    if cur then frame_it() end
    cur, last = nil, false
    return imgui.End()
end
function I.BeginChild(id, ...)
    local r = imgui.BeginChild(id, ...)
    stack[#stack + 1] = id
    if P.on and cur then
        local x, y = imgui.GetWindowPos()
        local w, h = imgui.GetWindowSize()
        layers[cur].kids[id] = { x = x, y = y, w = w, h = h, items = 0, scroll = imgui.GetScrollY() }
        if P.scroll and P.scroll.id == id then
            pcall(imgui.SetScrollY, math.max(0, imgui.GetScrollY() + P.scroll.by))
            P.scroll = nil
        end
    end
    return r
end
function I.EndChild()
    local id = stack[#stack]
    local k = P.on and cur and layers[cur].kids[id]
    if k then
        k.max = imgui.GetScrollMaxY()
        if k.items == 0 and k.max > 4 then item('#' .. id, k.x, k.y, k.w - 10, k.h, nil, true) end      -- (only words: the whole column, to scroll it)
        frame_it()
    end
    stack[#stack] = nil
    last = false
    return imgui.EndChild()
end

function I.InvisibleButton(id, size)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.InvisibleButton(id, size)
    return item(id, x, y, size[1], size[2]) or hit
end
local function words(label) return (label:gsub('##.*', '')) end
function I.Checkbox(label, v)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.Checkbox(label, v)
    if item(label, x - 2, y - 1, math.min(288, imgui.CalcTextSize(words(label)) + 34), 25) then
        v[1] = not v[1]
        return true
    end
    return hit
end
function I.PushItemWidth(w) widths[#widths + 1] = w; return imgui.PushItemWidth(w) end
function I.PopItemWidth() widths[#widths] = nil; return imgui.PopItemWidth() end
function I.SliderInt(label, v, lo, hi, ...)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.SliderInt(label, v, lo, hi, ...)
    item(label, x, y, widths[#widths] or 240, 24, true)
    if last and P.slide and P.slide.id == label then
        v[1] = math.max(lo, math.min(hi, v[1] + P.slide.by * math.max(1, math.floor((hi - lo) / 20))))
        P.slide = nil
        return true
    end
    return hit
end
-- a box to type in: with the controller, our own keyboard comes up (ui/keys.lua)
local function typing(id, x, y, w, h, buf, size, hit)
    local ask = item(id, x, y, w, h)
    if P.type_here then ask, P.type_here = true, nil end
    if ask then P.hooks.type(buf, size, id) end
    if P.typed == buf then P.typed = nil return true end
    return hit
end
function I.InputTextWithHint(id, hint, buf, size, ...)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.InputTextWithHint(id, hint, buf, size, ...)
    return typing(id, x, y, widths[#widths] or 240, 26, buf, size, hit)
end
function I.InputText(id, buf, size, ...)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.InputText(id, buf, size, ...)
    return typing(id, x, y, widths[#widths] or 240, 26, buf, size, hit)
end
function I.InputTextMultiline(id, buf, size, box, ...)
    local x, y = imgui.GetCursorScreenPos()
    local hit = imgui.InputTextMultiline(id, buf, size, box, ...)
    return typing(id, x, y, box[1], box[2], buf, size, hit)
end
function I.SetKeyboardFocusHere(...)
    if P.on and P.by then P.type_here = true return end
    return imgui.SetKeyboardFocusHere(...)
end
function I.TextUnformatted(...) last = false; return imgui.TextUnformatted(...) end
function I.Text(...) last = false; return imgui.Text(...) end

function I.IsItemHovered(...)
    if last then return true end
    if P.on and P.by and cur then return false end             -- (the mouse lies still: it points at nothing)
    return imgui.IsItemHovered(...)
end
function I.IsItemClicked(b)
    if b == 1 and last and P.more and P.more == P.at[focus_key(cur)].id then P.more = nil return true end
    return imgui.IsItemClicked(b)
end
-- the card of the one in focus: under it, or above it low on the screen
function I.BeginTooltip()
    if last and mark then
        local d = imgui.GetIO().DisplaySize
        local low = mark.y > (d.y or 1080) * 0.58
        local x = math.max(0, math.min(mark.x + 24, (d.x or 1920) - 420))
        if not pcall(imgui.SetNextWindowPos, { x, low and mark.y - 6 or mark.y + mark.h + 6 }, ImGuiCond_Always, { 0, low and 1 or 0 }) then
            imgui.SetNextWindowPos({ x, low and math.max(0, mark.y - 170) or mark.y + mark.h + 6 }, ImGuiCond_Always)
        end
    end
    return imgui.BeginTooltip()
end
function I.SetTooltip(s)
    if not last then return imgui.SetTooltip(s) end
    I.BeginTooltip()
    imgui.TextUnformatted(s)
    imgui.EndTooltip()
end

-----------------------------------
-- the buttons, drawn
-----------------------------------
local NAMES = {
    ps = { bottom = 'Cross', right_face = 'Circle', left_face = 'Square', top = 'Triangle', l1 = 'L1', r1 = 'R1', l2 = 'L2', r2 = 'R2', l3 = 'L3', r3 = 'R3', start = 'Options' },
    xbox = { bottom = 'A', right_face = 'B', left_face = 'X', top = 'Y', l1 = 'LB', r1 = 'RB', l2 = 'LT', r2 = 'RT', l3 = 'LS', r3 = 'RS', start = 'Menu' },
    switch = { bottom = 'B', right_face = 'A', left_face = 'Y', top = 'X', l1 = 'L', r1 = 'R', l2 = 'ZL', r2 = 'ZR', l3 = 'LS', r3 = 'RS', start = '+' },
}
local TINT = {
    ps = { bottom = { 0.50, 0.70, 1 }, right_face = { 1, 0.45, 0.42 }, left_face = { 0.95, 0.55, 0.80 }, top = { 0.40, 0.88, 0.72 } },
    xbox = { bottom = { 0.48, 0.90, 0.44 }, right_face = { 1, 0.42, 0.38 }, left_face = { 0.40, 0.66, 1 }, top = { 1, 0.84, 0.32 } },
}
local function look() local l = P.cfg.pad_look; return NAMES[l] and l or P.kind end
function P.name(b) return NAMES[look()][b] end
function P.open_name(which)
    for _, o in ipairs(P.OPEN) do
        if o[1] == (which or P.cfg.pad_open) and o[2] then return P.name(o[2]) .. ' + ' .. P.name(o[3]) end
    end
    return 'Nothing'
end
function P.button_for(what)
    if what == 'ok' then return swapped() and 'right_face' or 'bottom' end
    if what == 'back' then return swapped() and 'bottom' or 'right_face' end
    return ({ find = 'left_face', more = 'top', tab_l = 'l1', tab_r = 'r1', start = 'start' })[what]
end
-- a button's sign with its middle at y; returns how wide it is
function P.glyph(dl, b, x, y)
    local S, kind = require('core.style'), look()
    local r = 9
    local function word(t, c, w)
        dl:AddRectFilled({ x, y - r }, { x + w, y + r }, S.col({ 0.02, 0.04, 0.09, 0.9 }), r)
        dl:AddText({ x + (w - imgui.CalcTextSize(t)) / 2, y - imgui.GetTextLineHeight() / 2 }, S.col(c), t)
        return w
    end
    local tint = (TINT[kind] or {})[b] or { 0.93, 0.95, 1 }
    if kind ~= 'ps' or tint[1] == 0.93 then
        local t = NAMES[kind][b]
        return word(t, { tint[1], tint[2], tint[3], 1 }, math.max(r * 2, imgui.CalcTextSize(t) + 12))
    end
    local cx, c = x + r, S.col({ tint[1], tint[2], tint[3], 1 })
    dl:AddCircleFilled({ cx, y }, r, S.col({ 0.02, 0.04, 0.09, 0.9 }), 20)
    local function line(a, d, e, f) dl:AddLine({ cx + a, y + d }, { cx + e, y + f }, c, 1.8) end
    if b == 'bottom' then line(-4, -4, 4, 4); line(4, -4, -4, 4)
    elseif b == 'right_face' then dl:AddCircle({ cx, y }, 5, c, 16, 1.8)
    elseif b == 'left_face' then line(-4, -4, 4, -4); line(4, -4, 4, 4); line(4, 4, -4, 4); line(-4, 4, -4, -4)
    else line(0, -5, 5, 4); line(5, 4, -5, 4); line(-5, 4, 0, -5) end
    return r * 2
end
-- what the buttons do, in a row: { { 'ok', 'Choose' }, ... }; a pair of buttons: { 'tab_l', 'Pages', 'tab_r' }
function P.hints(dl, x, y, list)
    local S = require('core.style')
    local p = S.font('small')
    for _, h in ipairs(list) do
        x = x + P.glyph(dl, P.button_for(h[1]) or h[1], x, y) + 3
        if h[3] then x = x + P.glyph(dl, P.button_for(h[3]) or h[3], x, y) + 3 end
        dl:AddText({ x + 3, y - imgui.GetTextLineHeight() / 2 }, S.col(S.C.dim), h[2])
        x = x + imgui.CalcTextSize(h[2]) + 20
    end
    S.unfont(p)
    return x
end

return P
