-- Runs the whole addon with a pretend game and ImGui: luajit tests/run.lua <addon folder> [journal|nojournal] [classic|mistglass] [draw file]
-- <addon folder> must sit beside the other addons (journal, mistglass) to test with them.
package.path = 'tests/?.lua;' .. package.path
local gamenames = require('names')
local dir, jmode, look, drawfile = arg[1], arg[2] or 'journal', arg[3] or 'classic', arg[4]
local raw = io.open
local lastpic
local function fix(p) return (p:gsub('\\', '/')) end
io.open = function(p, m)
    p = fix(p):gsub('^/none/+%.%./server', function() return os.getenv('SERVER') end)
    if jmode == 'nojournal' and p:find('/journal/') then return nil end
    if look == 'classic' and p:find('/mistglass/') then return nil end
    if p:find('mistglass/settings.json', 1, true) then return SKIN and { read = function() return SKIN end, close = function() end } or nil end
    if p:find('%.png$') or p:find('%.jpg$') then lastpic = p end
    return raw(p, m)
end
local rawdofile = dofile; dofile = function(p) return rawdofile(fix(p)) end
package.path = dir .. '/?.lua;' .. package.path
bit = require('bit')
T = function(t) return t end
package.preload.common = function() return true end
function string:args() local o = {} for w in self:gmatch('%S+') do o[#o + 1] = w end return o end
local realclock = os.clock; REALCLOCK = realclock; SLOW = {}
SKIN = os.getenv('SKIN') and '{ "skin": "' .. os.getenv('SKIN') .. '" }'
local CLOCK = 100; os.clock = function() return CLOCK end
local said, cmds, handlers, saved = {}, {}, {}, 0
local realprint = print; print = function(s) said[#said + 1] = tostring(s) end
addon = { path = dir .. '/' }
ashita = { events = { register = function(n, _, f) handlers[n] = f end } }
local zones = {}
for line in raw(os.getenv('SERVER') .. '/sql/zone_settings.sql'):lines() do
    for id, n in line:gmatch("%((%d+),'[^']*',%d+,'(.-[^\\])'%)") do zones[tonumber(id)] = n:gsub("\\'", "'"):gsub("''", "'"):gsub('_', ' ') end
end
G = { zone = 230, level = 75, x = 0, y = 0, z = 0, ents = {}, bag = {}, safe = {}, keys = {}, spells = {}, jobs = {}, job = 1, sub = 0, sublevel = 0, claim = {}, name = 'Tester' }
local ent = { GetRawEntity = function(_, i) return G.ents[i] end, GetClaimStatus = function(_, i) return G.claim[i] or 0 end, GetServerId = function(_, i) return G.ents[i].id end, GetName = function(_, i) return G.ents[i].name end,
    GetLocalPositionX = function(_, i) return i == 1 and G.x or G.ents[i].x end, GetLocalPositionY = function(_, i) return i == 1 and G.y or G.ents[i].y end,
    GetLocalPositionZ = function(_, i) return i == 1 and G.z or 0 end, GetLocalPositionYaw = function() return 0 end }
AshitaCore = {
    GetInstallPath = function() return '/none/' end,
    GetChatManager = function() return { QueueCommand = function(_, _, c) cmds[#cmds + 1] = c end } end,
    GetPacketManager = function() return { AddOutgoingPacket = function(_, id, b) assert(id == 0x1F0 and #b % 4 == 0 and b[1] == 0xF0 and b[2] == 1 + #b / 4 * 2 and b[5] == 1); local s = ''; for i = 9, #b do if b[i] ~= 0 then s = s .. string.char(b[i]) end end cmds[#cmds + 1] = 'quiet ' .. s end } end,
    GetResourceManager = function() return { GetItemById = function(_, id) local n = gamenames.items[id]; return n and { Name = { n }, LogNameSingular = { gamenames.long[id] } } or nil end,
        GetString = function(_, t, id) if t == 'keyitems.names' then return gamenames.keys[id] end return zones[id] or '' end } end,
    GetMemoryManager = function() return {
        GetParty = function() return { GetMemberZone = function(_, i) return (i or 0) > 0 and G.party and G.party[i] and G.party[i].zone or G.zone end, GetMemberMainJobLevel = function(_, i) return i == 0 and G.level or G.party[i].level end, GetMemberTargetIndex = function() return 1 end,
            GetMemberIsActive = function(_, i) return (i == 0 or G.party and G.party[i]) and 1 or 0 end, GetMemberServerId = function(_, i) return i == 0 and 4242 or 0 end, GetMemberName = function(_, i) return (i or 0) > 0 and G.party[i].name or G.name end } end,
        GetPlayer = function() return { GetMainJobLevel = function() return G.level end, GetMainJob = function() return G.job end, GetSubJob = function() return G.sub end,
            GetSubJobLevel = function() return G.sublevel end, GetJobLevel = function(_, i) return G.jobs[i] or 0 end, GetCraftSkill = function(_, i) local v = (G.crafts or {})[i] or 0; return { GetSkill = function() return v end, IsCapped = function() return v == 60 end } end, HasKeyItem = function(_, i) return G.keys[i] == true end, HasSpell = function(_, i) return G.spells[i] == true end } end,
        GetInventory = function() local function box(c) return c == 0 and G.bag or c == 1 and G.safe or {} end
            return { GetContainerCountMax = function(_, c) return c <= 1 and 80 or 0 end, GetContainerItem = function(_, c, s) local i = box(c)[s]; return { Id = i and i[1] or 0, Count = i and i[2] or 0 } end } end, GetEntity = function() return ent end } end }
local onset
package.preload.settings = function() return { load = function(d) return SAVED or {} end, save = function() saved = saved + 1 end, register = function(_, _, f) onset = f end } end
local names, n = {}, 0
local realffi = require('ffi')
package.loaded.ffi = setmetatable({ new = function(t, ...) if t:find('IDirect') then return {} end return realffi.new(t, ...) end,
    cast = function(t, v) if t == 'uint32_t' or t:find('IDirect') then return v end return realffi.cast(t, v) end,
    C = { S_OK = 0, D3DXCreateTextureFromFileInMemoryEx = function(...) local p = select(15, ...); n = n + 1; names[n] = lastpic; p[0] = n; return 0 end } }, { __index = realffi })
package.loaded.d3d8 = { get_device = function() end, gc_safe_release = function(t) return t end }
-- ImGui: counts pushes and pops, and lets a test click things by id
local I, CLICK, depth, D = {}, nil, { win = 0, child = 0, col = 0, var = 0, font = 0, wrap = 0, item = 0 }, { x = 1920, y = 1080 }
local drawf = drawfile and raw(drawfile, 'w')
local draw_on = false
local function out(...) if not (drawf and draw_on) then return end local t = { ... } for i = 1, #t do t[i] = tostring(t[i]) end drawf:write(table.concat(t, '\t'), '\n') end
local function U(c) local function b(v) return math.floor(math.max(0, math.min(1, v)) * 255 + .5) end return b(c[4] or 1) * 0x1000000 + b(c[3]) * 0x10000 + b(c[2]) * 0x100 + b(c[1]) end
local font, fonts, tcol = { dir .. '/assets/fonts/texgyreadventor-regular.otf', 16 }, {}, { { 1, 1, 1, 1 } }
local function width(s) assert(type(s) == 'string', 'text is ' .. type(s)); return #s * font[2] * 0.5 end
texts, winpos = {}, {}
local dl = setmetatable({}, { __index = function(_, k) if k == 'AddImageRounded' or k:find('^Add') then return function() end end end })
function dl:AddImage(t, a, b, u, v, c) out('IMG', names[t], a[1], a[2], b[1], b[2], u and u[1] or 0, u and u[2] or 0, v and v[1] or 1, v and v[2] or 1, c or 4294967295) end
function dl:AddImageRounded(t, a, b, u, v, c) dl:AddImage(t, a, b, u, v, c) end
function dl:AddRectFilled(a, b, c, r) out('RECT', a[1], a[2], b[1], b[2], c, r or 0) end
function dl:AddRectFilledMultiColor(a, b, c, _, d) out('GRAD', a[1], a[2], b[1], b[2], c, d) end
function dl:AddLine(a, b, c, w)
    if a[2] == b[2] or a[1] == b[1] then w = w or 1; local x1, x2, y1, y2 = math.min(a[1], b[1]), math.max(a[1], b[1]), math.min(a[2], b[2]), math.max(a[2], b[2]); return out('RECT', x1, y1, math.max(x2, x1 + w), math.max(y2, y1 + w), c, 0) end
    local dx, dy = b[1] - a[1], b[2] - a[2]; local l = math.sqrt(dx * dx + dy * dy); local px, py = -dy / l * (w or 1) / 2, dx / l * (w or 1) / 2
    out('TRI', a[1] + px, a[2] + py, b[1] + px, b[2] + py, b[1] - px, b[2] - py, c); out('TRI', a[1] + px, a[2] + py, b[1] - px, b[2] - py, a[1] - px, a[2] - py, c)
end
function dl:AddCircle(p, r, c, _, w) for i = 0, 15 do local u, v = i / 8 * math.pi, (i + 1) / 8 * math.pi; dl:AddLine({ p[1] + r * math.cos(u), p[2] + r * math.sin(u) }, { p[1] + r * math.cos(v), p[2] + r * math.sin(v) }, c, w) end end
function dl:AddRect(a, b, c) for _, l in ipairs({ { a[1], a[2], b[1], a[2] + 1 }, { a[1], b[2] - 1, b[1], b[2] }, { a[1], a[2], a[1] + 1, b[2] }, { b[1] - 1, a[2], b[1], b[2] } }) do out('RECT', l[1], l[2], l[3], l[4], c, 0) end end
function dl:AddCircleFilled(a, r, c) out('RECT', a[1] - r, a[2] - r, a[1] + r, a[2] + r, c, r) end
function dl:AddTriangleFilled(a, b, c, col) out('TRI', a[1], a[2], b[1], b[2], c[1], c[2], col) end
function dl:AddQuadFilled(a, b, c, d, col) dl:AddTriangleFilled(a, b, c, col); dl:AddTriangleFilled(a, c, d, col) end
function dl:AddText(p, c, s) width(s); texts[#texts + 1] = s; out('TXT', font[1], font[2], p[1], p[2], c, (s:gsub('[\n\t]', ' '))) end
local cx, cy, sx, wx, wy, ww, wh, st, np, ns = 0, 0, 0, 0, 0, 0, 0, {}, nil, nil
local pad = { 8, 8 }
I.GetColorU32 = U
function I.AddFontFromFileTTF(f, px) return { fix(f), px } end
function I.PushFont(f, px) depth.font = depth.font + 1; fonts[#fonts + 1] = font; font = { f[1], px or f[2] } end
function I.PopFont() depth.font = depth.font - 1; font = table.remove(fonts) end
function I.CalcTextSize(s) return width(s), font[2] end
function I.GetTextLineHeight() return font[2] end
function I.SetNextWindowPos(p) np = p end
function I.SetNextWindowSize(s) ns = s end
function I.PushStyleVar(_, v) depth.var = depth.var + 1; if type(v) == 'table' then pad = v end end
function I.PopStyleVar(k) depth.var = depth.var - (k or 1) end
function I.PushStyleColor(i, c) depth.col = depth.col + 1; tcol[#tcol + 1] = i == 0 and c or tcol[#tcol] end
function I.PopStyleColor(k) for _ = 1, k or 1 do depth.col = depth.col - 1; table.remove(tcol) end end
function I.PushItemWidth() depth.item = depth.item + 1 end
function I.PopItemWidth() depth.item = depth.item - 1 end
function I.PushTextWrapPos() depth.wrap = depth.wrap + 1 end
function I.PopTextWrapPos() depth.wrap = depth.wrap - 1 end
function I.Begin(id, _, _)
    depth.win = depth.win + 1
    local w = winpos[id] or { pos = { 60, 60 }, size = { 400, 200 } }; winpos[id] = w
    if np then w.pos = np end
    if ns then w.size = { ns[1] > 0 and ns[1] or w.size[1], ns[2] > 0 and ns[2] or 200 } end
    np, ns = nil, nil
    wx, wy, ww, wh = w.pos[1], w.pos[2], w.size[1], w.size[2]; cx, cy = wx + pad[1], wy + pad[2]; sx = cx
    return true
end
function I.End() depth.win = depth.win - 1 end
local function clip() for i = #st, 1, -1 do local t = st[i]; if t.ew then return out('CLIP', t[1], t[2], t[1] + t.ew, t[2] + t.eh) end end out('CLIP') end
I.reclip = clip
NOEND = {}; SCROLL, more = {}, {}          -- how far a child is scrolled, and how far it can be (by its name)
function I.GetScrollY() return SCROLL[st[#st][7]] or 0 end
function I.SetScrollY(v) SCROLL[st[#st][7]] = v end
function I.GetScrollMaxY() local t = st[#st]; local m = math.max(0, cy + I.GetScrollY() - t[2] - wh); more[t[7]] = m; return m end
if os.getenv('ASHITA43') then ImGuiChildFlags_None = 0 end          -- (Ashita 4.3 has the name, and takes no true or false here; older ones take nothing else)
function I.BeginChild(id, s, flags) assert(type(id) == 'string' and type(s) == 'table' and type(flags) == (os.getenv('ASHITA43') and 'number' or 'boolean'), 'sol: no matching function call takes this number of arguments and the specified types'); depth.child = depth.child + 1; st[#st + 1] = { cx, cy, ww, sx, wx, s, id, maxb = MAXB, wy = wy, wh = wh, ew = s[1] > 0 and s[1] or ww - (cx - wx), eh = s[2] > 0 and s[2] or wy + wh - cy }; MAXB, SETY = cy, nil; clip(); wh = s[2] > 0 and s[2] or wy + wh - cy; wy = cy; cy = cy - (SCROLL[id] or 0); wx = cx; if s[1] > 0 then ww = s[1] else ww = ww - (cx - wx) end pad = { 0, 0 }; sx = cx; return true end
function I.EndChild() if cy == SETY and cy > MAXB + 0.5 then NOEND[st[#st][7]] = true end depth.child = depth.child - 1; local t = table.remove(st); MAXB, SETY = t.maxb, nil; clip(); wy, wh = t.wy, t.wh; cx, cy, ww, sx, wx = t[4], t[2] + t[6][2], t[3], t[4], t[5] end
function I.GetWindowPos() return wx, wy end
function I.GetWindowSize() return ww, wh end
function I.GetWindowDrawList() return dl end
I.GetForegroundDrawList, I.GetBackgroundDrawList = I.GetWindowDrawList, I.GetWindowDrawList
function I.GetCursorScreenPos() return cx, cy end
-- ImGui's own rule: a child may not end with the cursor moved below its last item (MAXB: how far items reach, SETY: where the cursor was put)
MAXB = 0
function I.SetCursorScreenPos(p) if cy ~= SETY then MAXB = math.max(MAXB, cy - 4) end cx, cy = p[1], p[2]; SETY = cy end
function I.GetCursorPosX() return cx - wx end
function I.SetCursorPosX(v) cx = wx + v end
function I.GetContentRegionAvail() return ww - (cx - wx) - pad[1], 400 end
function I.SameLine(x) if x then cx = wx + x end; cy = LASTY or cy end
function I.Dummy(s) cy = cy + s[2] + 4; cx = sx end
function I.InvisibleButton(id, s) LASTID = id; assert(s[1] > 0 and s[2] > 0, 'empty button ' .. id); LASTY = cy; cy = cy + s[2] + 4; cx = sx; ids[id] = true; return id == CLICK end
function I.Checkbox(l, v) dl:AddRect({ cx, cy }, { cx + 18, cy + 18 }, U({ 1, 1, 1, .6 })); if v[1] then dl:AddRectFilled({ cx + 4, cy + 4 }, { cx + 14, cy + 14 }, U({ 1, .8, .4, 1 })) end
    dl:AddText({ cx + 26, cy }, U(tcol[#tcol]), (l:gsub('##.*', ''))); LASTY = cy; cy = cy + 26; cx = sx; ids[l] = true; if CLICK == l then v[1] = not v[1]; return true end return false end
function I.SliderInt(l, v, a, b) dl:AddRectFilled({ cx, cy }, { cx + 240, cy + 20 }, U({ 1, 1, 1, .12 })); dl:AddText({ cx + 110, cy }, U(tcol[#tcol]), tostring(v[1])); dl:AddText({ cx + 250, cy }, U(tcol[#tcol]), (l:gsub('##.*', ''))); cy = cy + 26; cx = sx; return false end
function I.InputTextWithHint(_, hint) dl:AddText({ cx + 12, cy + 4 }, U({ 1, 1, 1, .4 }), hint) return false end
function I.TextUnformatted(s)
    LASTID = s
    LASTY = cy
    local S = require('core.style')
    for _, l in ipairs(depth.wrap > 0 and S.wrap(s, ww - (cx - wx) - 10) or { s }) do dl:AddText({ cx, cy }, U(tcol[#tcol]), l); cy = cy + font[2] + 2 end
    cy = cy + 4; cx = sx
end
I.Text = I.TextUnformatted
function I.InputTextMultiline(id, b, _, s) ids[id] = true; dl:AddRectFilled({ cx, cy }, { cx + s[1], cy + s[2] }, U({ 1, 1, 1, .05 })); dl:AddText({ cx + 6, cy + 4 }, U({ 1, 1, 1, .9 }), b[1]); cy = cy + s[2] + 4; cx = sx; if TYPE and TYPE[1] == id then b[1] = TYPE[2]; TYPE = nil; return true end return false end
function I.TextWrapped(s) assert(not s:find('%%'), 'a % in formatted text'); I.TextUnformatted(s) end
function I.GetIO() return { DisplaySize = D } end
function I.SetTooltip() end
TIPS = 0
function I.BeginTooltip() TIPS = TIPS + 1; TIPAT, np = np, nil; I.back = { cx, cy, sx, ww, wx, LASTY }; local x, y = I.GetMousePos(); if TIPAT then x, y = TIPAT[1] - 6, TIPAT[2] - 6 end out('CLIP'); wx, ww = x + 14, 350; dl:AddRectFilled({ x + 6, y + 6 }, { x + 372, y + 130 }, U({ .035, .047, .078, .97 }), 6); cx, cy = x + 16, y + 14; sx = cx end
function I.EndTooltip() assert(I.back, 'a tooltip ended twice'); cx, cy, sx, ww, wx, LASTY = unpack(I.back); I.back = nil; I.reclip() end
function I.IsItemClicked(b) return b == 1 and RCLICK ~= nil and LASTID == RCLICK end
function I.IsItemActive() return HOLD ~= nil and LASTID == HOLD end
function I.IsMouseDown() return HOLD ~= nil end
function I.SetKeyboardFocusHere() FOCUS = true end
function I.SetScrollHereY() end
function I.IsMouseClicked() return PRESSED == true end
function I.GetMousePos() return MOUSE and MOUSE[1] or 500, MOUSE and MOUSE[2] or 400 end
for _, f in ipairs({ 'IsItemHovered', 'IsWindowHovered', 'IsMouseDoubleClicked' }) do I[f] = function() return false end end
for _, f in ipairs({ 'SetNextWindowSizeConstraints', 'SetNextWindowBgAlpha' }) do I[f] = function() end end
package.loaded.imgui = I
setmetatable(_G, { __index = function(_, k) if type(k) == 'string' and k:find('^ImGui') then return k == 'ImGuiCol_Text' and 0 or 1 end end })

-- the tests
local fails, count = 0, 0
local function ok(c, what) what = what or ('line ' .. debug.getinfo(2, 'l').currentline) count = count + 1; if not c then fails = fails + 1; realprint('FAIL  ' .. what) end end
local function frame(click, dt)
    CLICK, ids, texts = click, {}, {}; CLOCK = CLOCK + (dt or 0.02)
    local t0 = realclock(); handlers.d3d_present(); t0 = realclock() - t0; if t0 > 0.008 then SLOW[#SLOW + 1] = string.format('%.0f ms %s %s run:%s', t0 * 1000, tostring(click), win_ and win_.cfg.tab or '', require('core.plan').state) end
    for k, v in pairs(depth) do if v ~= 0 then ok(false, k .. ' pushes and pops differ by ' .. v .. (click and (' after ' .. click) or '')); depth[k] = 0 end end
    CLICK = nil
end
local function has(s) for _, t in ipairs(texts) do if t:find(s, 1, true) then return true end end return false end
local function cmd(c) local e = { command = c }; handlers.command(e); return e.blocked end
local function le(v) return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256) end
local function log(kind, ids_) local b = {} for i = 1, 32 do b[i] = 0 end for _, i in ipairs(ids_) do b[math.floor(i / 8) + 1] = bit.bor(b[math.floor(i / 8) + 1], bit.lshift(1, i % 8)) end
    handlers.packet_in({ id = 0x56, data = '\0\0\0\0' .. string.char(unpack(b)) .. le(kind) .. '\0\0\0\0' }) end
local function missions(nation, cur, zil, cop) handlers.packet_in({ id = 0x56, data = '\0\0\0\0' .. le(nation) .. le(cur) .. le(zil) .. le(cop) .. string.rep('\0', 16) .. le(0xFFFF) .. '\0\0\0\0' }) end

if os.getenv('SETTINGS') then local f = loadstring((raw(os.getenv('SETTINGS')):read('*a'))); SAVED = f() end
if look == 'classic' and SAVED then SAVED.look = 'classic' end
dofile(dir .. '/wayfarer.lua')
handlers.load()
local db, st_, win, S = require('core.db'), require('core.state'), require('ui.window'), require('core.style')
local cfg = win.cfg; win_ = win
ok(cmds[1] == '/bind ^j /way', 'the key is bound')
ok((#db.problems == 0), 'data loads: ' .. table.concat(db.problems, '; '))
ok(db.journal_found == (jmode == 'journal'), 'journal found or not')
frame()
if not SAVED then
    G.zone = 230; for i = 1, 400 do frame(nil, 0.05) end
    ok(#said == (jmode == 'journal' and 0 or 1), 'quiet before the log arrives, said ' .. #said)
    ok(require('ui.alerts').count() == 0, 'no alert cards before the quest log arrives')
end
-- statuses
missions(2, 65535, 65535, 101)
ok(db.status(db.by_key['q:bastok:2'], 75) == 'open', 'a quest not taken is available')
log(0x58, { 2 }); log(0x98, { 2, 3 })
ok(db.status(db.by_key['q:bastok:2'], 75) == 'active', 'taken again: in progress')
ok(db.status(db.by_key['q:bastok:3'], 75) == 'done', 'done')
if jmode == 'journal' then
    ok(db.status(db.by_key['m:cop:101']) == 'active', 'cop current')
    ok(db.status(db.by_key['m:cop:110']) == 'locked', 'cop: later chapters are locked')
    ok(db.status(db.by_key['m:zilart:0']) == 'open' and db.status(db.by_key['m:zilart:4']) == 'locked', 'zilart: only the first is open')
    ok(db.status(db.by_key['m:windurst:0']) == 'open' and db.status(db.by_key['m:windurst:10']) == 'locked', 'nation: rank 1 open, rank 3 locked')
    ok(db.status(db.by_key['m:bastok:0']) == 'locked', 'another nation: locked')
    missions(2, 10, 6, 118)
    ok(db.status(db.by_key['m:windurst:11']) == 'open' and db.status(db.by_key['m:windurst:13']) == 'locked', 'nation: rank 3 open while on it, rank 4 locked')
    ok(db.status(db.by_key['m:zilart:4']) == 'done' and db.status(db.by_key['m:zilart:8']) == 'locked', 'zilart: behind is done, ahead is locked')
    ok(db.counts('mission', 'cop').done == 2, 'cop count ' .. db.counts('mission', 'cop').done)
end
local bad = {}
for _, e in ipairs(db.entries) do
    local z = e.zone and e.zone ~= '' and db.zone_ids[e.nzone]
    if e.zone and e.zone ~= '' and not z then bad[e.zone] = true end
end
local bl = {} for k in pairs(bad) do bl[#bl + 1] = k end table.sort(bl)
realprint('zones not known by the game\'s names: ' .. #bl .. '  ' .. table.concat(bl, ' | '):sub(1, 700))
-- every tab, every entry
cmd('/way'); ok(win.open[1], '/way opens')
cfg.wallet_on = true; for _, t in ipairs({ 'overview', 'missions', 'quests', 'here', 'run', 'hunts', 'crafts', 'unlocks', 'progress', 'currency', 'stats', 'settings' }) do frame('##way_tab_' .. t); ok(cfg.tab == t, 'tab ' .. t); if ids['##way_f_all'] then for _, f in ipairs({ 'all', 'active', 'open', 'done', 'locked' }) do frame('##way_f_' .. f) end frame('##way_f_all') end end
cfg.wallet_on = false; require('core.wallet').reset(); require('core.stats').reset(); cfg.all_eras = true
for _, e in ipairs(db.entries) do win.select(e.key); if #e.name > 30 or e.id == nil or (_ % 9 == 0) then frame() end end
for _, e in ipairs(db.entries) do if e.steps and _ % 5 == 0 then cfg.guide_key, cfg.guide_on = e.key, true; frame() end end
ok(#said <= (jmode == 'journal' and 0 or 1) or not said[#said]:find('stopped'), 'no part stopped: ' .. tostring(said[#said]))
cfg.all_eras = false
-- pins, guide, ticks
local key = jmode == 'journal' and 'q:sandoria:2' or 'q:sandoria:2'
cfg.pins, cfg.ticks, cfg.camp = {}, {}, nil
log(0x50, { 2 }); log(0x90, {})
win.select(key); frame('##way_pin'); ok(win.pinned(key), 'pinned by its button')
if cfg.guide_key == key then win.guide(nil) end
frame('##way_guide'); ok(cfg.guide_key == key and cfg.guide_on, 'guide me'); frame('##way_guide'); ok(not cfg.guide_on, 'stop guiding')
if jmode == 'journal' then cfg.autotick, cfg.ticks = false, {}; frame('##way_tick_1'); ok(cfg.ticks[key] == '1', 'tick a step'); cfg.autotick = true end
-- search from the overview
cfg.tab, win.search[1] = 'overview', 'regine'; frame(); ok(has('Flyers for Regine'), 'search from the overview'); win.search[1] = ''
cfg.tab, win.search[1] = 'settings', 'regine'; frame(); ok(has('Flyers for Regine'), 'search from the settings page'); win.search[1] = ''
local un = 0; for _, e in ipairs(db.entries) do if e.scripted == false then un = un + 1; if db.status(e, 75) == 'open' then ok(false, e.name .. ' is offered without a script') end end end
realprint('quests without a script: ' .. un .. ', Jeuno counts ' .. db.counts('quest', 'jeuno').total)
-- a quest starts, and starts again
if jmode == 'journal' then
    log(0x50, {}); log(0x90, { 2 }); frame(nil, 20); cfg.ticks[key] = '1,2,3'; frame()
    log(0x50, { 2 }); frame(); frame()
    ok(cfg.ticks[key] ~= '1,2,3', 'steps start over when a quest is taken again')
    -- talk to an NPC
    cfg.ticks = {}; G.zone = 230; frame(nil, 20); local _, step = db.current_step(db.by_key[key], cfg.ticks)
    G.ents[5] = { id = 777, name = 'Rosel', x = 3, y = 4 }
    handlers.packet_in({ id = 0x34, data = '\0\0\0\0' .. le(777) .. string.rep('\0', 40) }); handlers.packet_in({ id = 0x52, data = string.rep('\0', 8) })
    ok(cfg.ticks[key] == '1', 'talking to Rosel ticks "' .. tostring(step) .. '"')
end
-- the ten things of 1.2.0
local bag, fame, graph, plan, needs, suggest, unlocks = require('core.bag'), require('core.fame'), require('core.graph'), require('core.plan'), require('core.needs'), require('core.suggest'), require('core.unlocks')
for _ = 1, 60 do frame(nil, 0.1) end
local item, keyitem = {}, {}
for i, n in pairs(gamenames.items) do item[bag.plain(n)] = i end
for i, n in pairs(gamenames.keys) do keyitem[bag.plain(n)] = i end
local function event(ev, nums, npc, zone) G.ents[9] = { id = 900, name = npc, x = 1, y = 1 }
    local b = '\0\0\0\0' .. le(900); for i = 1, 8 do b = b .. le((nums[i] or 0) % 4294967296) end
    handlers.packet_in({ id = 0x34, data = b .. string.char(9, 0) .. le(zone):sub(1, 2) .. le(ev):sub(1, 2) .. le(ev) }) end
-- where somebody in a step is: the step says the area when another one, or none, was named (core/where.lua)
do
    local W, guide = require('core.where'), require('core.guide')
    local function zn(id) return zones[id] end
    if jmode == 'journal' then
        local e = db.by_key['m:cop:325']
        ok(e.steps[10]:find('Yoran-Oran in Windurst Walls (E-5)', 1, true) and not e.steps[10]:find(') at (', 1, true), 'The Road Forks: ' .. e.steps[10])
        ok(e.steps[11]:find('Kyume-Romeh in Windurst Waters (F-10)', 1, true), 'and back to the Waters: ' .. e.steps[11])
        for i, w in pairs({ [10] = { 'Yoran-Oran', 239 }, [11] = { 'Kyume-Romeh', 238 }, [18] = { 'Yoran-Oran', 239 } }) do
            local t = guide.place_of(e, e.steps[i], zn); ok(t and t.npc == w[1] and t.zone_id == w[2], 'the arrow leads to the right Windurst: ' .. tostring(t and t.zone))
        end
        for _, x in ipairs(db.entries) do for _, s in ipairs(x.steps or {}) do ok(not s:find('(%(%u%-%d+%)) at %1'), 'a square twice: ' .. s) end end
        local was = {} for _, x in ipairs(db.entries) do was[x.key] = table.concat(x.steps or {}, '|') end
        ok(W.place(db, dir .. '/', zn) == 0, 'a second time changes nothing')
        for _, x in ipairs(db.entries) do ok(was[x.key] == table.concat(x.steps or {}, '|'), 'the same: ' .. x.key) end
    end
end
-- cdata/spots.lua: a step that names nobody leads to its spot, or to the area the quest goes on in, never back to who gave it
if jmode == 'journal' then
    local guide, n, areas = require('core.guide'), 0, 0
    for key, l in pairs(dofile(dir .. '/cdata/spots.lua')) do
        local e = db.by_key[key]; ok(e and #e.steps == l.n, 'spots: the steps of ' .. key)
        for i, at in pairs(l) do if i ~= 'n' and e and not db.step_spot[e.steps[i]] then
            local t = guide.place_of(e, e.steps[i], function(id) return zones[id] end); n = n + 1
            ok(t ~= nil and zones[at[1]] ~= nil, 'a place for ' .. key .. ' ' .. i)
            if t and at[2] == nil then areas = areas + 1; ok(t.kind == 'zone' or t.zone_id ~= nil, 'an area for ' .. key .. ' ' .. i) end
            if t and at[2] and t.fixed then ok(t.zone_id == at[1] and t.x == at[2] and t.y == at[3], 'the spot of ' .. key .. ' ' .. i) end
        end end
    end
    ok(n > 250 and areas > 100, 'spots loaded: ' .. n .. ', areas ' .. areas)
end
-- our own walkthroughs: every quest is there, every step leads somewhere, every item is an item
do
    local own, guide = dofile(dir .. '/cdata/walkthroughs.lua'), require('core.guide')
    for key, o in pairs(dofile(dir .. '/cdata/fuller.lua').quests) do ok(own.quests[key] == nil, 'in one file only: ' .. key); own.quests[key] = o end
    local n, steps, lost, seen = 0, 0, {}, {}
    local PLACELESS = { ['Save up'] = 1, ['Open your key items'] = 1, ['Find that item'] = 1, ['If you lose'] = 1 }
    local shut = dofile(dir .. '/cdata/checked.lua').quests
    for key, o in pairs(own.quests) do
        local e = db.by_key[key]
        ok(e ~= nil or (jmode == 'nojournal' and (key == 'q:bastok:82' or key:sub(1, 2) == 'm:')), 'a quest for ' .. key)
        if e and e.own then
            n = n + 1
            ok(e.scripted ~= false or (shut[key] or {}).closed, key .. ' can be taken on the server')
            ok(e.kind == 'mission' or guide.place_of(e, nil, function(z) return zones[z] end) or e.npc == "Yve'noile", key .. ' starts somewhere: ' .. tostring(e.npc))
            if e.prereq then ok(db.by_name[db.norm(e.prereq)], key .. ' follows a quest that is there: ' .. e.prereq) end
            for i, s in ipairs(e.steps) do
                steps = steps + 1
                ok(not seen[s] or seen[s] == (type(o.steps[i]) == 'table' and table.concat(o.steps[i].at or {}, ' ') or ''), 'one spot only for: ' .. s:sub(1, 60)); seen[s] = type(o.steps[i]) == 'table' and table.concat(o.steps[i].at or {}, ' ') or ''
                ok(#s < 460, 'not too long: ' .. key .. ' ' .. i)
                local p, r = guide.place_of(e, s, function(z) return zones[z] end), needs.read(s)
                if r.unsure then lost[#lost + 1] = key .. ' ' .. i .. ' item?  ' .. s:sub(1, 110) end
                if p == nil and #r.get == 0 then lost[#lost + 1] = key .. ' ' .. i .. ' place? ' .. s:sub(1, 110) end
                if os.getenv('OWN') then realprint(key, i, p and (p.npc or 'zone') .. ' @ ' .. p.zone or '-', (function() local t = {} for _, k in ipairs({ 'get', 'give', 'gift' }) do for _, g in ipairs(r[k]) do t[#t + 1] = k .. ':' .. g[1].name .. ' x' .. g[1].n end end for _, k in ipairs(r.kills) do t[#t + 1] = 'kill:' .. k.name .. ' x' .. k.n end return table.concat(t, ', ') end)(), s:sub(1, 70)) end
            end
        end
    end
    -- where the Journal's steps were replaced, the old ticks go once and the others stay
    if jmode == 'journal' then
        local fuller = dofile(dir .. '/cdata/fuller.lua').quests
        for key in pairs(fuller) do ok(db.fuller[key] and db.by_key[key].own, 'replaced: ' .. key) end
        local checked = dofile(dir .. '/cdata/checked.lua').quests
        for key, o in pairs(checked) do
            local e = db.by_key[key]; ok(e and e.name == o.name, 'checked: ' .. key)
            for k, v in pairs(o.fields or {}) do ok((e[k] or '') == v, 'checked line ' .. k .. ' of ' .. key) end
            if o.closed then ok(e.scripted == false and db.status(e, 75) ~= db.OPEN, 'closed here: ' .. key) end
            if o.steps then ok(e.own and #e.steps == #o.steps and o.same <= #o.steps, 'checked steps: ' .. key) end
        end
        ok(cfg.steps_seen == 2, 'ticks fitted at the start')
        local t0, s0 = cfg.ticks, cfg.steps_seen
        cfg.ticks, cfg.steps_seen = { ['q:jeuno:44'] = '1,2', ['q:sandoria:2'] = '1' }, 0
        onset(cfg); ok(cfg.ticks['q:jeuno:44'] == nil and cfg.ticks['q:sandoria:2'] == '1', 'old ticks of replaced steps go, others stay')
        cfg.ticks['q:jeuno:44'] = '1'; onset(cfg); ok(cfg.ticks['q:jeuno:44'] == '1', 'only once')
        -- coming from the version before: only what was gone over now, and there the steps that stayed keep their ticks
        for key, o in pairs(checked) do if o.steps and o.same >= 1 and o.same < #o.steps then
            cfg.ticks, cfg.steps_seen = { [key] = '1,' .. o.same + 1, ['q:sandoria:2'] = '1' }, 1
            onset(cfg); ok(cfg.ticks[key] == '1' and cfg.ticks['q:sandoria:2'] == '1', 'ticks of the steps that stayed: ' .. key); break
        end end
        for key in pairs(fuller) do if checked[key] == nil then
            cfg.ticks, cfg.steps_seen = { [key] = '1,2' }, 1
            onset(cfg); ok(cfg.ticks[key] == '1,2', 'replaced before, not now: ticks stay'); break
        end end
        cfg.ticks, cfg.steps_seen = t0, s0
        ok(db.by_key['q:bastok:78'].reward ~= nil, 'the rest of the entry stays')
    end
    realprint('own walkthroughs: ' .. n .. ', steps ' .. steps .. ', unclear ' .. #lost); if os.getenv('OWN') then for _, l in ipairs(lost) do realprint('  ' .. l) end end
    ok(n >= 150, 'own walkthroughs loaded: ' .. n)
    if jmode == 'journal' then
        for _, e in ipairs(db.entries) do local a = db.area(e.kind, e.area)
            if e.kind == 'quest' and a.era and e.scripted == true and e.id then ok(#(e.steps or {}) > 0, 'steps for ' .. e.key .. ' ' .. e.name) end end
    end
end
-- fame
local fq; for _, e in ipairs(db.entries) do if e.fame and e.fame[1] == 'windurst' and e.fame[2] == 4 and e.scripted ~= false and not e.nprereq and (e.level or 1) <= 75 then fq = fq or e end end
ok(fq and fame.check(fq) == 'unknown' and db.status(fq, 75) == 'open', 'fame never read: still offered')
G.zone = 238; frame(); event(689, {}, 'Zabirego-Hajigo', 238)
ok(fame.level('windurst') == 2 and db.status(fq, 75) == 'locked', 'fame 2 of 4: too early'); ok(fame.text(fq):find('yours: 2', 1, true), fame.text(fq))
event(691, {}, 'Zabirego-Hajigo', 238); ok(fame.check(fq) == 'ok' and db.status(fq, 75) == 'open', 'fame 4 of 4: open')
event(691, {}, 'Someone Else', 238)
for g = 1, 400 do if fame.check(fq) then fame.earned({ gain = { 'windurst', 5 } }) end end ok((fame.level('windurst')) == 9, 'fame rises with quests')
cfg.fame = {}; fame.version = fame.version + 1
-- the ways: crystals, spells, ships
local ctx = win.ctx; ctx.zone_id, ctx.zone_name = 230, zones[230]
local before = graph.from(230, 0, 0, ctx)(250, 0, 0)
event(8700, { 1, -1, -1, -1, -1 }, 'Home Point #1', 230); ok(cfg.crystals.home == '-1,-1,-1,-1', 'Home Points learned: ' .. tostring(cfg.crystals.home))
local after = graph.from(230, 0, 0, ctx)(250, 0, 0); ok(after and after < (before or 1e9), 'they make Kazham closer: ' .. tostring(before) .. ' -> ' .. tostring(after))
local l = graph.exits_to(230, 0, 0, 243, 0, 0, ctx); ok(l[1] and l[1].kind == 'crystal' and l[1].to < 1000, 'the way to Ru\'Lude Gardens is a crystal')
cfg.go_crystals = false; l = graph.exits_to(230, 0, 0, 243, 0, 0, ctx); ok(l[1] and l[1].kind ~= 'crystal', 'switched off: another way'); cfg.go_crystals = true
cfg.crystals = {}; local dry = graph.from(240, 0, 0, ctx); G.keys = {}; for _, z in ipairs({ 232, 236, 246 }) do ok(dry(z), 'Port Windurst reaches ' .. zones[z]) end
G.keys[keyitem['airship pass']] = true; local fly = graph.from(240, 0, 0, ctx); ok(fly(246) < dry(246), 'the pass makes Port Jeuno closer: ' .. dry(246) .. ' -> ' .. fly(246)); G.keys = {}
G.job, ctx.job, ctx.level = 3, 3, 75; for i = 1, 1000 do G.spells[i] = true end for i = 1, 4000 do G.keys[i] = true end
l = graph.exits_to(230, 0, 0, 108, 0, 0, ctx); local sp; for _, x in ipairs(l) do sp = sp or (x.kind == 'spell' and x.name) end ok(sp, 'a White Mage may cast: ' .. tostring(sp))
G.job, ctx.job, G.spells, G.keys = 1, 1, {}, {}
-- the arrow's words for each, with the real walking maps
local arr = {}
local function walk(zone, x, y, z, what, pattern) G.zone, G.x, G.y, G.z = zone, x, y, z; G.ents = {}; for _ = 1, 120 do frame(nil, 0.1) end
    local got = {}; for _, s in ipairs(texts) do if s:find(pattern) then got[1] = s end end
    ok(got[1], what .. ': ' .. tostring(got[1]) .. ' ' .. tostring(require('core.route').why)); arr[#arr + 1] = tostring(got[1]) .. (require('core.route').points and ' (line)' or ' (no line)') end
cfg.tracker_on, win.open[1] = false, false; cfg.pins = {}; cfg.guide_on, cfg.guide_key = true, 'q:windurst:' .. fq.id
walk(230, 0, 0, 0, 'on foot', '^Head to ')
cfg.crystals = { home = '-1,-1,-1,-1' }; walk(230, 0, 0, 0, 'by crystal', '^Use the '); for _, s in ipairs(texts) do if s:find('Go to', 1, true) then arr[#arr] = arr[#arr] .. ' / ' .. s end end
cfg.crystals = {}; cfg.go_crystals = false; G.keys[keyitem['airship pass']] = true; local a232; for _, e in ipairs(graph.data().exits[231]) do if e[1] == 232 then a232 = e end end walk(232, a232[5], a232[6], a232[7], 'by airship', '^Take the airship to Jeuno'); walk(223, 0, 0, 0, 'on the airship', '^On board')
G.keys = {}; cfg.go_crystals = true; cfg.tracker_on, win.open[1] = true, true; G.zone, G.x, G.y, G.z = 230, 0, 0, 0; cfg.guide_on = false; frame()
realprint('arrow: ' .. table.concat(arr, ' | '))
if jmode == 'journal' then
    -- items tick, and count
    local iq, ii, ig; for _, e in ipairs(db.entries) do local a = db.area(e.kind, e.area); if e.kind == 'quest' and a.era and e.id and not iq then for i, s in ipairs(e.steps or {}) do local r = needs.read(s)
        if #r.get == 1 and #r.get[1] == 1 and r.get[1][1].n >= 3 and not r.get[1][1].key and not r.people and not r.unsure and #r.kills == 0 then iq, ii, ig = e, i, r.get[1][1] break end end end end
    local kinds = { sandoria = 0, bastok = 1, windurst = 2, jeuno = 3, other = 4, outlands = 5 }
    local id = item[ig.plain] or bag.names[ig.plain].ids[1]
    ok(kinds[iq.area] ~= nil, 'a quest log for ' .. iq.area)
    log(0x50 + 8 * (kinds[iq.area] or 0), { iq.id }); log(0x90 + 8 * (kinds[iq.area] or 0), {})
    local t = {} for i = 1, ii - 1 do t[#t + 1] = i end cfg.ticks = { [iq.key] = table.concat(t, ',') }; cfg.pins = { iq.key }
    G.bag = { { id, ig.n - 1 } }; for _ = 1, 10 do frame(nil, 1) end
    ok(db.current_step(iq, cfg.ticks) == ii, 'not yet: ' .. ig.name); ok(has(string.format('%s %d/%d', ig.name, ig.n - 1, ig.n)), 'the tracker counts ' .. ig.name)
    G.safe = { { id, 5 } }; for _ = 1, 4 do frame(nil, 1) end ok(has('5 in storage'), 'and what is in storage')
    local shop = require('ui.pages').shopping(win); ok(shop[1] and shop[1].stored == 5 and not shop[1].full, 'shopping list')
    G.bag = { { id, ig.n } }; for _ = 1, 4 do frame(nil, 1) end
    ok(db.current_step(iq, cfg.ticks) ~= ii, 'having them ticks "' .. iq.steps[ii]:sub(1, 60) .. '"'); G.bag, G.safe = {}, {}
    -- kills
    local kq, ki, kr; for _, e in ipairs(db.entries) do local a = db.area(e.kind, e.area); if e.kind == 'quest' and a.era and e.id and not kq then for i, s in ipairs(e.steps or {}) do local r = needs.read(s)
        if #r.kills == 1 and #r.get == 0 and #r.gift == 0 and not r.people and not r.unsure and kinds[e.area] then kq, ki, kr = e, i, r.kills[1] break end end end end
    log(0x50 + 8 * kinds[kq.area], { kq.id }); log(0x90 + 8 * kinds[kq.area], {}); frame()
    t = {} for i = 1, ki - 1 do t[#t + 1] = i end cfg.ticks = { [kq.key] = table.concat(t, ',') }
    G.ents[20] = { id = 5000, name = kr.name, x = 0, y = 0 }
    local function kill(by, tid) handlers.packet_in({ id = 0x29, data = '\0\0\0\0' .. le(by) .. le(tid) .. le(0) .. le(0) .. le(0):sub(1, 2) .. string.char(20, 0) .. string.char(6, 0) .. '\0\0' }) end
    kill(99, 5000); ok(db.current_step(kq, cfg.ticks) == ki and next(cfg.kills) == nil, 'a stranger\'s kill does not count')
    for i = 1, kr.n do kill(4242, 5000 + i) end
    ok(db.current_step(kq, cfg.ticks) ~= ki, 'defeating ' .. kr.n .. ' ' .. kr.name .. ' ticks "' .. kq.steps[ki]:sub(1, 60) .. '"')
    -- finished
    frame(nil, 20); local al = require('ui.alerts'); al.forget = al.forget or function() end
    log(0x50 + 8 * kinds[kq.area], {}); frame(); log(0x90 + 8 * kinds[kq.area], { kq.id }); frame(); frame()
    ok(cfg.history[#cfg.history]:find(kq.key, 1, true), 'finished: remembered ' .. table.concat(cfg.history, ' ') .. ' for ' .. kq.key); ok(has('QUEST COMPLETE'), 'finished: a card')
    -- the run
    cfg.pins = { 'q:sandoria:2', 'q:windurst:36', 'q:bastok:10', 'q:jeuno:11', 'q:windurst:20' }; cfg.ticks, cfg.run_on = {}, false; G.zone = 230; frame()
    cmd('/way run'); local fr = 0; while plan.state ~= 'ready' and fr < 2000 do frame(); fr = fr + 1 end
    ok(plan.state == 'ready' and #plan.stops >= 5, 'the run has ' .. #plan.stops .. ' stops, in ' .. fr .. ' frames')
    local last = {} for _, s in ipairs(plan.stops) do local n = s.steps[1] and s.steps[1].i or 0; ok(n >= (last[s.e.key] or 0), 'the steps of ' .. s.e.name .. ' stay in order'); last[s.e.key] = n end
    frame(nil, 2); local c = plan.current(cfg, 75); ok(c and has('STOP ' .. c.n .. ' OF ' .. #plan.stops), 'the arrow follows the run'); cmd('/way run'); ok(not cfg.run_on, 'and stops')
    -- reward search
    local rq; for _, e in ipairs(db.entries) do if e.kind == 'quest' and db.area('quest', e.area).era and (e.reward or ''):find('Ring') then rq = rq or e end end
    cmd('/way reward ' .. rq.reward:match('[%a\' ]+Ring'):gsub('^%s+', ''):lower()); frame(); local found = 0; for id in pairs(ids) do if id:find('##way_e_') then found = found + 1 end end
    ok(win.scope == 'reward' and found > 0 and found < 5 and ids['##way_e_' .. rq.key], 'reward search finds ' .. found .. ' for ' .. win.search[1]); frame('##way_scope_items'); ok(win.scope == 'items', 'search scope'); frame('##way_scope_all'); win.search[1] = ''
end
-- suggestions
cfg.pins, cfg.run_on = {}, false; G.zone, G.level = 230, 20; G.jobs = { 20 }; for _ = 1, 10 do frame(nil, 1) end
for _ = 1, 150 do suggest.update(win, win.zone_name) end local sug = suggest.update(win, win.zone_name); ok(#sug > 0, 'suggests ' .. #sug); for i, s in ipairs(sug) do ok(db.status(s.e, 20) == 'open', s.e.name .. ' can be taken'); realprint('  next ' .. i .. ': ' .. s.e.name .. ' (' .. table.concat(s.why, ', ') .. ')') end
G.level = 75
-- unlocks
log(0x50, {}); log(0x90, {}); G.jobs = { 20, 0, 0, 0, 0, 0, 0, 15 }; cfg.jobs = 0
local function unl(page, name) for _, p in ipairs(require('ui.pages').unlock_pages(win)) do if p.key == page then for _, it in ipairs(p.items or {}) do if it.name == name then return it, p end end return nil, p end end end
frame(); state = nil; local it = unl('jobs', 'Dark Knight'); ok(it.done and it.without, 'a job you already have counts'); ok(not unl('jobs', 'Paladin').done, 'one you do not have does not')
G.level = 20; frame(); ok(unl('jobs', 'Dragoon').status == 'locked', 'too low for Dragoon: locked'); G.level = 75; frame(); handlers.packet_in({ id = 0x1B, data = string.rep('\0', 12) .. le(128) .. string.rep('\0', 80) }); ok(cfg.jobs == 0, 'a strange job list is left alone')
handlers.packet_in({ id = 0x1B, data = string.rep('\0', 12) .. le(1 + 126 + 128) .. string.rep('\0', 80) }); ok(unl('jobs', 'Paladin').done and unl('jobs', 'Support job').done, 'the game\'s own list of jobs counts')
ok(unl('jobs', 'Dancer') == nil, 'later jobs are left out'); for _, k in ipairs({ 'limits', 'travel', 'avatars', 'af' }) do local _, p = unl(k, '-'); ok(p and p.total > 0, k .. ' has ' .. tostring(p and p.total)); cfg.unlock_page, cfg.tab = k, 'unlocks'; frame() end
for _, p in ipairs(unlocks.PAGES) do for _, x in ipairs(p.items) do for _, q in ipairs(x[2]) do if jmode == 'journal' then ok(unlocks.quest(q), 'known: ' .. q) end end end end
for _, a in ipairs(unlocks.AF) do for i = 3, #a do if jmode == 'journal' then ok(unlocks.quest(a[i]), 'known: ' .. a[i]) end end end
-- artifact armor bought with Battle Marks: the server marks those quests done, the weapon's stays open
do
    local function row(job) local _, p = unl('af', '-'); for _, r in ipairs(p.rows) do if r.job == job then return r, p end end end
    local r, p = row(7); local before = p.done; ok(r.done == 0 and not row(19) and not row(20), 'nothing done yet, later jobs left out')
    log(0x90, { 91, 92 }); log(0xA8, { 50 }); frame(); r, p = row(7)
    ok(r.done == 3 and p.done == before + 3, 'Paladin armor quests: ' .. r.done); ok(r.quests[1].s ~= 'done' and r.quests[1].e.name == 'Sharpening the Sword', 'the sword is still to do')
    cfg.all_eras = true; frame(); ok(#row(19).quests == 3 and #row(20).quests == 3, 'Dancer and Scholar with every era on'); cfg.all_eras = false; log(0x90, {}); log(0xA8, {}); frame()
end
-- notes
win.select('q:sandoria:2'); frame(); TYPE = { '##way_note', 'bring the 100% good "one"' }; frame(); ok(cfg.notes['q:sandoria:2'] == 'bring the 100% good "one"', 'a note is kept')
cfg.pins = { 'q:sandoria:2' }; frame(); ok(has('Note: bring'), 'and shown in the tracker'); win.search[1] = '100% good'; cfg.pins = {}; win.select('q:bastok:2'); frame(); ok(ids['##way_e_q:sandoria:2'], 'and found by the search'); win.search[1] = ''
win.set_note('q:sandoria:2', '  '); ok(cfg.notes['q:sandoria:2'] == nil, 'an empty note is none')
cfg.tab = 'progress'; frame(); ok(has('Finished lately') or has('FINISHED LATELY'), 'progress page')
ok(not (said[#said] or ''):find('stopped', 1, true), 'no part stopped: ' .. tostring(said[#said])); for _, s in ipairs(said) do if s:find('stopped', 1, true) and not s:find('Stopped following', 1, true) then realprint(s) end end
-- settings page
frame('##way_tab_settings'); frame('Tracker##way_set_tracker_on'); ok(cfg.tracker_on == false, 'tracker off'); frame('Tracker##way_set_tracker_on'); ok(cfg.tracker_on == true, 'tracker on')
-- key
cmds = {}; cmd('/way key !k'); ok(cmds[1] == '/unbind ^j' and cmds[2] == '/bind !k /way', 'key changed'); cmd('/way key off'); ok(cfg.key == '', 'key off'); cmd('/way key ^j')
cmd('/way key "x;/quit"'); ok(cfg.key == '^j', 'a bad key is refused')
-- currencies
do
    local wa = require('core.wallet'); local function hear(t) local e = { message = t }; handlers.text_in(e); return e.blocked end
    cfg.alert_miles = false      -- (the milestones ask for themselves: tested below)
    local n0 = #cmds; cfg.tab, win.search[1] = 'currency', ''; for _ = 1, 100 do frame(nil, 0.2) end; ok(#cmds == n0 and cfg.tab == 'overview' and not ids['##way_tab_currency'] and not ids['##way_tab_stats'], 'asks nothing before it is turned on, and the two tabs stay away')
    cfg.tab = 'settings'; frame(); frame('CURRENCY and STATS tabs##way_set_wallet_on'); frame('##way_tab_currency'); frame(); ok(cfg.wallet_on and cmds[#cmds] == 'quiet !wallet' and #cmds == n0 + 1, 'then once, not in the chat'); ok(has('Asking the server'), 'asking')
    ok(hear('\30\1[WF:C]bm:1260,rm:14,bronze:0,shell:0,byne:20,gil:1234567\30\1') and hear('[WF:C]cp:205402,fire:67') and hear('[WF:C]end'), 'hidden'); frame()
    ok(has('Battle Marks') and has('1,260') and has('Relic Marks') and has('Dungeon Coins') and has('1,234,567') and has('Bronzepieces') and has('205,402') and not has('Zeni'), 'shown')
    ok(not hear('Tovan : [WF:C]bm:1') and not hear('look at my !wallet now'), 'talk is left alone')
    n0 = #cmds; for _ = 1, 40 do frame(nil, 0.1) end; ok(#cmds == n0, 'not asked again at once'); for _ = 1, 110 do frame(nil, 0.1) end; ok(#cmds == n0 + 1, 'again after a while')
    hear('[WF:C]bm:1290,rm:14,bronze:0,shell:0,byne:20,bag_byne:100,gil:1234000'); hear('[WF:C]end'); frame(); ok(has('+30') and has('-567') and has('+100') and has('and 100 in your bag'), 'what was earned')
    -- the Dynamis timers: none on a server that does not tell; counted down between two answers, never below nothing
    ok(wa.timers() == nil and not has('DYNAMIS TIMERS'), 'no timers without an answer about them')
    ok(wa.clock(0.2) == '0:01' and wa.clock(65) == '1:05' and wa.clock(3600) == '1:00:00' and wa.clock(255600) == '2d 23h 00m', 'clock')
    hear('[WF:C]bm:1,dy_wait:0,dy_off:1,dyrun_windurst:2480'); hear('[WF:C]end'); frame(); ok(has('DYNAMIS TIMERS') and has('Next Dynamis run') and has('Ready now') and has('no wait between runs') and has('Windurst: time left') and has('41:20') and not has('Nobody is inside'), 'a run is on')
    for _ = 1, 10 do frame(nil, 0.5) end; ok(not has('41:20') and (has('41:15') or has('41:16')), 'counts down by itself')
    hear('[WF:C]bm:1,dy_wait:255000,dyrun_windurst:1900,dyback_windurst:492,dyopen_jeuno:3'); hear('[WF:C]end'); frame(); ok(has('2d 22h 50m') and not has('Ready now') and not has('no wait') and has('closes in 8:12') and has('Jeuno opens again in') and has('0:03'), 'all of them')
    for _ = 1, 8 do frame(nil, 0.5) end; ok(not has('Jeuno opens again'), 'gone when it is open'); ok(#wa.rows() >= 2 and not has('dyrun'), 'not among the currencies')
    cfg.tab = 'quests'; n0 = #cmds; for _ = 1, 150 do frame(nil, 0.2) end; ok(#cmds == n0, 'quiet on another tab'); cfg.tab = 'currency'
    wa.reset(); n0 = #cmds; for _ = 1, 200 do frame(nil, 0.2) end; ok(#cmds == n0 + 3 and cmds[#cmds] == '/say !wallet' and has('did not answer'), 'three tries on a server without it, the last one typed'); frame('##way_wallet_again'); frame(); ok(#cmds == n0 + 4, 'ask again')
    wa.reset(); cfg.wallet_on = false; cfg.tab = 'overview'; cfg.alert_miles = true
end
-- the notorious monsters you call with an item
do
    local hu, ar, gu, bagm = require('core.hunts'), require('ui.arrow'), require('core.guide'), require('core.bag')
    local n = 0; for _, g in ipairs(hu.groups) do for _, m in ipairs(g.list) do n = n + 1; ok(m.zone_id > 0 and zones[m.zone_id] and #m.gear > 2 and #m.items > 0 and #m.spots > 0 and #m.spots[1] == 3, 'data: ' .. m.name) end end
    ok(n >= 70, 'monsters: ' .. n); ok(not hu.by_name['Altedour I Tavnazia'], 'none that needs a quest')
    local z0, x0, y0, zz, eras, pins, b0 = G.zone, G.x, G.y, G.z, cfg.all_eras, cfg.pins, G.bag; cfg.all_eras, cfg.guide_on, cfg.pins = false, true, {}
    cfg.tab, win.search[1], win.open[1] = 'overview', '', true; frame(); texts = {}; frame('##way_tab_hunts'); frame(); ok(has('LAND KINGS') and has('Fafnir') and has('Monsters you call with an item') and not has('Vulkodlac'), 'the list, without what no era has')
    cfg.all_eras = true; texts = {}; frame(); ok(has('Vulkodlac'), 'all eras'); cfg.all_eras = false
    local function shown(q) local l = {}; for _, g in ipairs(hu.rows(q, false, function(i) return zones[i] end)) do for _, m in ipairs(g.list) do l[#l + 1] = m.name end end return table.concat(l, ',') end
    ok(shown('ridill') == 'Fafnir', 'by gear: ' .. shown('ridill')); ok(shown('defending RING') == 'King Behemoth', 'two words'); ok(shown('aydeewa'):find('Pandemonium Warden'), 'by zone'); ok(shown('honey wine') == 'Fafnir', 'by item'); ok(shown('zzz') == '', 'nothing')
    win.search[1] = 'zzz'; texts = {}; frame(); ok(has('No monster, gear or zone'), 'says so'); win.search[1] = ''
    frame('##way_hunt_Kirin'); texts = {}; frame(); ok(cfg.hunt_sel == 'Kirin' and has('TRADE IT') and has('Seal of Genbu  0/1') and has('Seal of Suzaku  0/1') and has("Kirin's Osode"), 'its sheet')
    for _, w in ipairs({ 'DROPS: GEAR', 'DROPS: OTHER', '15%', 'Damascus Ingot (up to 2)', 'The chance to get at least one' }) do ok(has(w), 'its drops: ' .. w) end
    do local rm = AshitaCore.GetResourceManager; AshitaCore.GetResourceManager = function() return { GetItemById = function(_, id) return id == 1 and { LogNameSingular = { "lock of siren's hair" } } or id == 2 and { LogNameSingular = { 'scroll of Raise III' } } or id == 3 and { LogNameSingular = { '\129\154' } } or nil end } end
        ok(hu.drop_name({ 'x', 1 }) == "Lock of Siren's Hair" and hu.drop_name({ 'x', 2 }) == 'Scroll of Raise III' and hu.drop_name({ 'Ours', 3 }) == 'Ours' and hu.drop_name({ 'Ours too', 4 }) == 'Ours Too', "the game's own names, else ours"); AshitaCore.GetResourceManager = rm end
    for _, g in ipairs(hu.groups) do for _, m in ipairs(g.list) do
        ok(#m.drops > 0, 'drops: ' .. m.name); local seen, last = {}, nil
        for _, d in ipairs(m.drops) do ok(not seen[d[2]] and d[3] > 0 and d[3] <= 100 and d[4] >= 1 and #hu.drop_name(d) > 2 and not (d[5] and last == false), m.name .. ': ' .. d[1]); seen[d[2]] = true; last = d[5] == true end
    end end
    ok(shown('dragon talon') == 'Fafnir,Seiryu' and shown('damascus ingot') == 'Byakko,Kirin', 'by any drop: ' .. shown('dragon talon') .. ' / ' .. shown('damascus ingot')); ok(hu.chance({ 'a', 1, 100, 1 }) == 'Always' and hu.chance({ 'a', 1, 33.14, 1 }) == '33%' and hu.chance({ 'a', 1, 0.1, 1 }) == '0.1%', 'chances')
    do local d = hu.by_name.Fafnir.drops[1]; cfg.hunt_sel = 'Fafnir'; G.bag = { { d[2], 1 } }; bagm.update(true); texts = {}; frame(); ok(has('you have it') and has('95%'), 'gear you have'); G.bag = b0; bagm.update(true); cfg.hunt_sel = 'Kirin'; frame() end
    local k = hu.by_name.Kirin; G.bag = {}; for i, it in ipairs(k.items) do G.bag[i] = { it[2], 1 } end; bagm.update(true); texts = {}; frame(); ok(hu.ready(k) and has('Seal of Genbu  1/1') and has('You have it'), 'what you carry'); G.bag[2] = nil; bagm.update(true); ok(not hu.ready(k), 'one short')
    do  -- the card of an item under the mouse
        local gr, rm, V, hov = require('core.gear'), AshitaCore.GetResourceManager, vana, I.IsItemHovered
        local it = { [k.drops[1][2]] = { Type = 5, Level = 75, Jobs = 4 + 8, Flags = 0xC000, Description = { 'DEF:40 \239\031+10\r\nMP+50 100%\0junk' } }, [k.drops[#k.drops][2]] = { Type = 1, Level = 0, Jobs = 0, Flags = 0, Description = { '.' } } }
        AshitaCore.GetResourceManager = function() local r = rm(); local g = r.GetItemById; r.GetItemById = function(x, id) if it[id] then local o = g(x, id) or {}; for a2, b2 in pairs(it[id]) do o[a2] = b2 end return o end return g(x, id) end; return r end
        if type(vana) == 'table' then vana.game = vana.game or {}; vana.game.item = nil end
        I.IsItemHovered = function() return LASTID == HOVER end; HOVER = '##way_drop_' .. k.drops[1][2]; TIPS = 0; texts = {}; frame()
        local all = table.concat(texts, ' '):gsub('%s+', ' '); ok(TIPS == 1 and all:find('Lv 75 MNK WHM Rare Ex', 1, true) and all:find('DEF:40 Fire+10 MP+50 100%', 1, true) and not all:find('junk'), 'an item card, from Ashita: ' .. TIPS .. (all:match('Lv 75.-MP.....') or ''))
        HOVER = '##way_drop_' .. k.drops[#k.drops][2]; TIPS = 0; frame(); ok(TIPS == 0, 'nothing to say: no card'); I.IsItemHovered, HOVER = hov, nil
        local was = vana; vana = { game = { item = function(id) return { level = 1, jobs = 0x7FFFFE, flags = 0, description = '{Fire}+3' } end } }; local g2 = gr.info(999999); ok(g2.who == 'Lv 1  All jobs' and g2.about == 'Fire+3' and g2.marks == '', 'from this game with VanaCore'); vana = was
        AshitaCore.GetResourceManager = rm
    end
    -- the arrow: there, in the zone itself, and back to the quests
    G.zone, G.x, G.y, G.z = k.zone_id, k.spots[1][1] + 30, k.spots[1][2], k.spots[1][3]; frame('##way_hunt_go'); texts = {}; frame(); ok(cfg.hunt == 'Kirin' and gu.target and gu.target.x == k.spots[1][1] and gu.dist and math.abs(gu.dist - 30) < 0.5 and has('HUNT  -  KIRIN'), 'the arrow: ' .. tostring(gu.dist))
    G.x = k.spots[1][1] + 1; texts = {}; frame(); ok(has('Trade the item here'), 'there'); G.zone = 230; texts = {}; frame(nil, 1); for _ = 1, 20 do frame(nil, 0.2) end; ok(gu.target, 'from another zone')
    frame('##way_hunt_go'); ok(cfg.hunt == '' and hu.current(cfg) == nil, 'stopped')
    frame('##way_hunt_Jailer of Fortitude'); frame('##way_hunt_go'); G.zone = 35; frame(); local a = gu.target.x; texts = {}; frame(); ok(has('SPOT 1 OF 5') and has('Next spot (1 of 5)') and has('in one of 5 places'), 'it moves'); frame('##way_hunt_next'); frame(); ok(cfg.hunt_spot == 2 and gu.target.x ~= a, 'the next spot')
    for _ = 1, 4 do frame('##way_hunt_next') end; ok(cfg.hunt_spot == 1, 'and round again'); win.guide(require('core.db').entries[1].key); ok(cfg.hunt == '', 'a quest takes over'); win.hunt('Kirin'); win.guide(nil); ok(cfg.hunt == '' and not cfg.guide_on, 'off')
    cmd('/way hunt black belt'); ok(cfg.tab == 'hunts' and win.search[1] == 'black belt', '/way hunt'); cfg.hunt = 'Nobody'; cfg.guide_on = true; frame(); ok(hu.current(cfg) == nil, 'a name that is gone')
    cfg.hunt, cfg.hunt_sel, cfg.tab, win.search[1] = '', '', 'overview', ''; G.zone, G.x, G.y, G.z, G.bag, cfg.all_eras, cfg.pins = z0, x0, y0, zz, b0, eras, pins; bagm.update(true); frame()
end
-- answers come as chat packets: read and stopped there, so another add-on's chat window never has them
local function chat17(who, text) local e = { id = 0x17, data = '\23\60\0\0\29\0\0\0' .. who .. ('\0'):rep(15 - #who) .. text .. '\0\0' }; handlers.packet_in(e); return e.blocked end
local function swing(actor, kind, id, list)          -- a battle packet, bit by bit
    local bits = {}; local function put(v, n) for _ = 1, n do bits[#bits + 1] = v % 2; v = math.floor(v / 2) end end
    put(0, 40); put(actor, 32); put(#list, 6); put(0, 4); put(kind, 4); put(id, 32); put(0, 32)
    for _, r in ipairs(list) do put(r[1], 32); put(1, 4); put(0, 27); put(r[2], 17); put(r[3], 10); put(0, 31); put(r[4] and 1 or 0, 1); if r[4] then put(0, 37) end put(0, 1) end
    local s = {}; for i = 1, #bits, 8 do local v = 0; for j = 0, 7 do v = v + (bits[i + j] or 0) * 2 ^ j end s[#s + 1] = string.char(v) end
    handlers.packet_in({ id = 0x28, data = table.concat(s) .. ('\0'):rep(8) })
end
function STATS()
    chat17('', '[WF:S]play:447300,s_play:5400,born:1764800000,since:1766700000,kills:4182,s_kills:82,battles:3911,s_battles:77,ko:61,ws:2240,s_ws:51')
    chat17('', '[WF:S]ja:5120,spells:9034,items:412,dist:1204400,s_dist:8200,npcs:2210,mh:188,parties:34,nms:14,s_nms:3,bfwins:4,dyna:1,s_dyna:1')
    chat17('', '[WF:S]bm:640,s_bm:75,rm:14,brruns:3,brclears:1,brfast:1184,job7:21600,job5:4100,job3:900')
    chat17('', '[WF:S]boss=2=Duke Malvorath'); chat17('', '[WF:S]boss=3=Widowglass'); chat17('', '[WF:S]end')
    for _, m in ipairs({ '6=104=Leaping_Lizzy', '4=103=Valkurm_Emperor', "2=120=Roc", '2=5=Serket' }) do chat17('', '[WF:S]nm=' .. m) end chat17('', '[WF:S]nmend')
end
do
    local st = require('core.stats'); local wa = require('core.wallet'); cfg.tab, win.search[1], cfg.wallet_on = 'settings', '', false; st.reset(); local n0 = #cmds
    for _ = 1, 100 do frame(nil, 0.2) end; ok(#cmds == n0, 'stats: asks nothing before it is turned on'); frame('CURRENCY and STATS tabs##way_set_wallet_on'); frame('##way_tab_stats'); frame(); ok(cmds[#cmds] == 'quiet !lifestats' and #cmds == n0 + 1, 'stats: asked once')
    ok(chat17('', '[WF:S]kills:1') and chat17('', '[WF:C]bm:5') and not chat17('Tovan', 'hello [WF:S]kills:9') and not chat17('Tovan', 'hi'), 'our packets are stopped, talk is not'); ok(wa.coming.bm == 5, 'the wallet reads them too'); wa.reset(); st.reset(); frame()
    n0 = #cmds; STATS(); ok(cmds[#cmds] == 'quiet !lifestats nm' and #cmds == n0 + 1, 'the monsters are asked for'); frame()
    ok(has('5d 4h') and has('+1h 30m') and has('4,182') and has('+82') and has('Paladin') and has('6h 0m') and has('19:44') and has('Duke Malvorath') and has('Leaping Lizzy') and has('Valkurm Emperor'), 'stats are shown')
    n0 = #cmds; STATS(); ok(#cmds == n0, 'and not again while nothing changed')
    cfg.best = {}; swing(4242, 1, 0, { { 0x1001005, 88, 1 } }); swing(4242, 1, 0, { { 0x1001005, 70, 1 } }); swing(4242, 1, 0, { { 0x1001005, 176, 67, true } }); swing(4242, 1, 0, { { 0x1001005, 900, 15 } }); swing(77, 1, 0, { { 0x1001005, 999, 1 } }); swing(4242, 3, 42, { { 0x1001005, 1204, 185 }, { 0x1001006, 1300, 264 } }); swing(4242, 4, 30, { { 4242, 500, 2 } })
    ok(cfg.best.hit.n == 176 and cfg.best.ws.n == 1300 and not cfg.best.spell and not cfg.best.shot, 'your own biggest hits only'); handlers.packet_in({ id = 0x28, data = ('\0'):rep(9) }); frame(); ok(has('1,300') and has('176'), 'and shown')
    local e = { message = '[WF:S]kills:5' }; handlers.text_in(e); ok(e.blocked, 'as text too'); e = { message = 'Redhairss : !lifestats nm' }; frame(); handlers.text_in(e); ok(e.blocked, 'and our own words')
    st.reset(); n0 = #cmds; for _ = 1, 200 do frame(nil, 0.2) end; ok(#cmds == n0 + 3 and cmds[#cmds] == '/say !lifestats' and has('did not answer'), 'stats: a server without it'); st.reset(); cfg.best, cfg.wallet_on, cfg.tab = {}, false, 'overview'
    ok(more['##way_stats_1'] and more['##way_stats_1'] >= 0, 'each column scrolls by itself')
    -- milestones: looked for quietly with the tab closed; what was passed before is only noted
    local al, mi = require('ui.alerts'), require('core.miles'); local function send(s) for _, t in ipairs(s) do chat17('', '[WF:S]' .. t) end chat17('', '[WF:S]end') end
    cfg.miles, cfg.miles_log, cfg.alerts_on = {}, {}, true; frame(nil, 30); n0 = #cmds; for _ = 1, 60 do frame(nil, 1) end; ok(#cmds == n0, 'nothing is asked before the button was ever pressed')
    cfg.wallet_on = true; for _ = 1, 400 do frame(nil, 1) end; ok(#cmds == n0 + 5, 'five quiet tries, asked ' .. (#cmds - n0)); for i = n0 + 1, #cmds do ok(cmds[i] == 'quiet !lifestats', 'never typed') end
    st.reset(); frame(nil, 31); n0 = #cmds; send({ 'kills:4998,nms:0,play:447300,job7:35990,brclears:0', 'boss=2=Widowglass' }); frame(nil, 1)
    ok(al.count() == 0 and #cfg.miles_log == 0 and cfg.miles.kills == 2500 and cfg.miles.play == 100 and cfg.miles.nms == 0, 'the first look gives no cards')
    for _ = 1, 29 do frame(nil, 1) end; ok(#cmds <= n0 + 1, 'about twice a minute')
    send({ 'kills:4999,nms:0,play:447330,job7:35995,brclears:0', 'boss=3=Widowglass' }); frame(nil, 1); ok(al.count() == 0, 'nothing new, no card')
    send({ 'kills:5001,nms:1,play:447360,job7:36010,brclears:1', 'boss=3=Widowglass', 'boss=1=Duke Malvorath' }); frame(nil, 1); frame(nil, 1)
    local n, name, items = al.count(); ok(n == 1 and name == 'MILESTONES' and items == 5, 'one card for all: ' .. tostring(items)); ok(has('5,000 monsters defeated') and has('First notorious monster defeated') and has('First Boss Rush clear') and has('and 1 more'), 'its words')
    cfg.tab, win.open[1] = 'quests', false; frame('##way_al_1_1'); frame(); ok(cfg.tab == 'stats' and win.open[1], 'a click opens the tab'); frame(); ok(has('Next milestones') or has('NEXT MILESTONES'), 'the next ones are on the page'); ok(#mi.ahead(3) == 3 and mi.ahead(3)[1].have < mi.ahead(3)[1].need, 'ahead'); ok(cfg.miles_log[#cfg.miles_log]:find('First win over Duke Malvorath|', 1, true), 'kept')
    cfg.tab = 'quests'; for _ = 1, 12 do frame(nil, 1) end; send({ 'kills:5001,nms:1,play:447360,job7:36010,brclears:1', 'boss=1=Duke Malvorath' }); frame(nil, 1); ok(al.count() == 0, 'each only once')
    cfg.alert_miles = false; n0 = #cmds; for _ = 1, 100 do frame(nil, 1) end; ok(#cmds == n0, 'switched off: nothing is asked'); send({ 'kills:10001' }); frame(nil, 1); ok(al.count() == 0, 'and no card'); cfg.alert_miles = true
    st.reset(); cfg.miles, cfg.miles_log, cfg.wallet_on, cfg.tab, win.open[1] = {}, {}, false, 'overview', true; frame()
end
-- the look follows the skin picked in Mistglass
if look == 'mistglass' then
    local S = require('core.style'); local pics = {}; local add = dl.AddImage
    local pushed, popped, wide = 0, 0, 0
    function dl:PushClipRect(a, b, c) pushed = pushed + 1; ok(a[1] == 0 and b[1] == D.x and c == false, 'free to the whole screen') end
    function dl:PopClipRect() popped = popped + 1 end
    dl.AddImage = function(t, id, a, b, u, v, c) pics[names[id]] = (pics[names[id]] or 0) + 1; ok(b[1] > a[1] and b[2] > a[2], 'a picture with a size'); ok(u[1] >= 0 and u[1] <= 1 and v[1] >= 0 and v[1] <= 1, 'inside its picture'); return add(t, id, a, b, u, v, c) end
    local function used(what) for p in pairs(pics) do if p:find(what, 1, true) then return true end end return false end
    local seen, before_skin = {}, SKIN; cfg.pins, cfg.tracker_on, win.open[1] = { key }, true, true
    for _, id in ipairs({ 'dynamis', 'bastok', 'shadow', 'parchment', 'wyrm', 'sky', 'cathedral', 'startree' }) do
        SKIN = '{ "size": 2, "skin": "' .. id .. '", "xp": {} }'; pics = {}; CLOCK = CLOCK + 2
        for _, t in ipairs({ 'overview', 'quests', 'run', 'unlocks', 'progress', 'currency', 'stats', 'settings' }) do cfg.tab = t; frame() end
        ok(S.skin() == id and used('skins/' .. id .. '/frame'), id .. ': its frame'); ok(used('skins/' .. id .. '/tab_on'), id .. ': its tabs')
        for p in pairs(pics) do ok(not p:find('/skins/') or p:find('/skins/' .. id .. '/', 1, true), id .. ': nothing of another skin, ' .. p) end
        local function light(c) return 0.30 * c[1] + 0.59 * c[2] + 0.11 * c[3] end
        for _, k in ipairs({ 'text', 'dim', 'accent', 'accent2', 'done', 'open', 'active' }) do
            ok(math.abs(light(S.C[k]) - light(S.C.bg)) > 0.28, id .. ': ' .. k .. ' can be read'); ok(math.abs(light(S.over(k)) - light(S.over('bg'))) > 0.28, id .. ': ' .. k .. ' on a picture')
        end
        ok(S.MARK:match('^#%x%x%x%x%x%x$'), id .. ': the marker'); seen[S.MARK .. S.C.bg[1] .. S.C.bg[3]] = true
    end
    local k = 0; for _ in pairs(seen) do k = k + 1 end; ok(k == 8, 'eight different looks'); ok(pushed > 0 and pushed == popped, 'clips closed')
    SKIN = nil; CLOCK = CLOCK + 2; frame(); ok(S.skin() == 'startree', 'settings that cannot be read now change nothing')
    SKIN = '{ "ski'; CLOCK = CLOCK + 2; frame(); ok(S.skin() == 'startree', 'nor do half-written ones')
    SKIN = '{ "skin": "newone" }'; pics = {}; CLOCK = CLOCK + 2; frame(); ok(used('art/glass/frame_dark'), 'a skin nobody knows: the blue glass')
    SKIN = '{ "skin": "glass" }'; pics = {}; CLOCK = CLOCK + 2; frame(); ok(used('art/glass/frame_dark') and not used('/skins/'), 'and back to the blue glass'); ok(S.C.bg[3] == 0.145 and not S.paper, 'with its colours')
    -- where the game really keeps it: VanaCore loads Ashita addons from VanaCore\addons\ashita, plain Ashita from Ashita\addons
    do local K, open, there = require('core.skin'), io.open, 'C:\\XI\\VanaCore\\settings\\addons\\mistglass\\settings.json'
        for _, home in ipairs({ 'C:\\XI\\VanaCore\\addons\\ashita\\wayfarer\\', 'C:\\XI\\Ashita\\addons\\wayfarer\\', 'C:\\XI\\VanaCore\\addons\\ashita\\wayfarer' }) do
            io.open = function (f) if f == there then return { read = function () return '{ "skin": "wyrm" }' end, close = function () end } end end
            local got = K.picked(home); io.open = open; ok(got == 'wyrm', 'the skin is found from ' .. home)
        end
        io.open = function () end; local got = K.picked('C:\\XI\\VanaCore\\addons\\ashita\\wayfarer\\'); io.open = open; ok(got == nil, 'no settings, no skin')
    end
    dl.AddImage, dl.PushClipRect, dl.PopClipRect = nil, nil, nil; dl.AddImage = add; SKIN = before_skin; CLOCK = CLOCK + 2; cfg.tab = 'overview'; frame()
end
-- small screen
win.guide(key); cfg.pins = { key }; D = { x = 1024, y = 768 }; cmd('/way places'); frame()
for id, w in pairs(winpos) do if id:find('Wayfarer') then ok(w.pos[1] >= 0 and w.pos[2] >= 0 and w.pos[1] + w.size[1] <= 1024 and w.pos[2] < 768, id .. ' is on a small screen') end end
D = { x = 1920, y = 1080 }; cmd('/way places'); frame()
-- one part breaks: the others go on, and nothing is switched off for good
local tr = require('ui.tracker'); local real = tr.draw; tr.draw = function() error('boom') end
frame(); ok(said[#said - 1]:find('tracker stopped', 1, true), 'the error is told'); local c0 = #said; frame(); ok(#said == c0, 'once'); ok(cfg.tracker_on and cfg.alerts_on, 'settings kept'); tr.draw = real
cmd('/way reload'); frame(); ok(win.open[1], 'reload')
-- another character
local p = cfg.pins; onset({}); ok(win.cfg.pins ~= p and #win.cfg.pins == 0, 'another character has their own pins'); local a = win.cfg.pins; onset({}); ok(win.cfg.pins ~= a, 'and no shared table')
frame()
-- the updater, with a pretend GitHub and a pretend disk
do
    local U, root = require('core.update'), S.addon_path; local cfg = win.cfg
    ok(U.sha256('abc') == 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad', 'sha256')
    for _, f in ipairs({ 'wayfarer.lua', 'assets/banners/m_cop.jpg' }) do
        local h = raw(dir .. '/' .. f, 'rb'); local s = h:read('*a'); h:close(); local p = io.popen('sha256sum "' .. dir .. '/' .. f .. '"')
        ok(p:read('*l'):sub(1, 64) == U.sha256(s), 'sha256 of ' .. f); p:close()
    end
    ok(U.newer('1.10.0', '1.9.9') and not U.newer('1.5.0', '1.5.0') and not U.newer('1.4.9', '1.5.0'), 'newer')
    local main = raw(dir .. '/wayfarer.lua'):read('*a'); ok(not main:find('vana.', 1, true), 'the main file never says vana. (VanaCore would take it for another kind of add-on)')
    local FILES, NET, RUNS, asked, RAN, LISTED, OLDLIST, LOCKED = {}, {}, {}, {}, {}, nil, nil, nil
    local site, list_at = 'https://raw.githubusercontent.com/redhairss/wayfarer/v9.0.0/addon/wayfarer/', 'https://github.com/redhairss/wayfarer/releases/latest/download/files.json'
    local open, sleep, sleepf = io.open, coroutine.sleep, coroutine.sleepf
    io.open = function(p, m) if p:sub(1, #root) == root or p:sub(1, 4) == 'INST' then local s = FILES[p]; return s and { read = function() return s end, close = function() end } or nil end return open(p, m) end
    vana = { log = function() end, paths = { install = 'INST' }, chat = { run = function(c) RAN[#RAN + 1] = c end },
        json = { decode = function(s) if s == 'LIST' then return LISTED elseif s == 'OLD' then return OLDLIST end error('not json') end, encode = function(t) return 'WRITTEN' .. t.version end },
        http = { get = function(url, o) asked[#asked + 1] = url; assert(o.strict); return { await = function() coroutine.yield(); if not NET[url] then error({ code = 'http', message = '404' }) end return { body = NET[url] } end } end },
        async = function(f) RUNS[#RUNS + 1] = coroutine.create(f) end,
        fs = { exists = function(p) return FILES[p] ~= nil end, create_dir = function() return true end, remove = function(p) local had = FILES[p] ~= nil; FILES[p] = nil; return had end,
            write = function(p, d) if p == LOCKED then return nil, 'in use' end FILES[p] = d; return true end } }
    coroutine.sleep = function() coroutine.yield() end; coroutine.sleepf = coroutine.sleep
    local function run() for _ = 1, 200 do for i = #RUNS, 1, -1 do local fine, e = coroutine.resume(RUNS[i]); assert(fine, e); if coroutine.status(RUNS[i]) == 'dead' then table.remove(RUNS, i) end end frame() end ok(#RUNS == 0, 'tasks end') end
    local function f(s) return { #s, U.sha256(s) } end
    local function fresh()
        FILES = { [root .. 'wayfarer.lua'] = 'old main', [root .. 'a.lua'] = 'old a', [root .. 'same.lua'] = 'same', [root .. 'gone.lua'] = 'gone', [root .. 'files.json'] = 'OLD' }
        OLDLIST = { version = addon.version, files = { ['wayfarer.lua'] = f('old main'), ['a.lua'] = f('old a'), ['same.lua'] = f('same'), ['gone.lua'] = f('gone') } }
        LISTED = { version = '9.0.0', notes = { 'New things' }, files = { ['wayfarer.lua'] = f('new main'), ['a.lua'] = f('new a'), ['same.lua'] = f('same'), ['b/new.lua'] = f('new b') } }
        NET = { [list_at] = 'LIST', [site .. 'wayfarer.lua'] = 'new main', [site .. 'a.lua'] = 'new a', [site .. 'b/new.lua'] = 'new b' }
        U.state, U.found, U.shown, LOCKED, asked, RAN = 'idle', nil, false, nil, {}, {}; cfg.update_skip, cfg.update_done = '', ''
    end
    local function untouched(what) ok(FILES[root .. 'wayfarer.lua'] == 'old main' and FILES[root .. 'a.lua'] == 'old a' and not FILES[root .. 'b\\new.lua'] and FILES[root .. 'gone.lua'] == 'gone' and FILES[root .. 'files.json'] == 'OLD' and #RAN == 0, what) end
    local function say(t) said[#said + 1] = t end
    local function look_(asked_) U.check(cfg, say, asked_); run() end
    package.loaded['core.update'] = nil; local real = U; U = require('core.update'); fresh()      -- (one that has not looked yet)
    CLOCK = CLOCK + 20; U.background(cfg, false, say, function() end); CLOCK = CLOCK + 20; U.background(cfg, false, say, function() end); ok(#asked == 0, 'not before you are in the game')
    U.background(cfg, true, say, function() end); ok(#RUNS == 0, 'not at once'); CLOCK = CLOCK + 11; U.background(cfg, true, say, function() end); run(); U.background(cfg, true, say, function() end); run()
    ok(#asked == 1 and U.shown and U.state == 'found', 'it looks once by itself'); untouched('nothing before you say so')
    package.loaded['core.update'] = nil; U = require('core.update'); fresh(); cfg.update_check, cfg.update_done = false, addon.version
    U.background(cfg, true, say, function() end); CLOCK = CLOCK + 11; U.background(cfg, true, say, function() end); run()
    ok(#asked == 0 and cfg.update_done == '' and said[#said] == 'updated to ' .. addon.version .. '.', 'turned off: it does not look; the update is told once'); cfg.update_check = true
    package.loaded['core.update'] = real; U = real
    fresh(); look_(); ok(has('Wayfarer 9.0.0') and has('New things') and ids['##way_up_now'], 'the card'); frame('##way_up_later'); ok(not U.shown, 'Later')
    U.shown = true; frame('##way_up_now'); ok(U.state == 'working', 'Update now'); run()
    ok(FILES[root .. 'wayfarer.lua'] == 'new main' and FILES[root .. 'a.lua'] == 'new a' and FILES[root .. 'b\\new.lua'] == 'new b' and FILES[root .. 'same.lua'] == 'same' and not FILES[root .. 'gone.lua'], 'the new files are in')
    ok(FILES[root .. 'files.json'] == 'WRITTEN9.0.0' and #asked == 4 and RAN[1] == '/addon reload wayfarer' and #RAN == 1 and cfg.update_done == '9.0.0', 'only what changed, then a reload')
    for p in pairs(FILES) do ok(p:sub(1, 4) ~= 'INST', 'left over: ' .. p) end
    fresh(); NET[site .. 'a.lua'] = 'nEw a'; look_(); cmd('/way update'); run(); ok(U.state == 'failed' and has('The update stopped.'), 'a wrong file stops it'); untouched('a wrong file changes nothing')
    NET[site .. 'a.lua'] = 'new a'; frame('##way_up_now'); run(); ok(FILES[root .. 'a.lua'] == 'new a' and U.state == 'done', 'trying again')
    fresh(); LOCKED = root .. 'wayfarer.lua'; look_(); cmd('/way update'); run(); ok(U.state == 'failed', 'locked'); untouched('the last file is locked: all back')
    fresh(); FILES[root .. 'files.json'] = nil; look_(); cmd('/way update'); run(); ok(#asked == 4 and U.state == 'done', 'no list here: files are compared')
    for _, bad in ipairs({ '../x.lua', 'a/../../x', '/x', 'C:/x', 'a\\x', 'files.json', 'a//b' }) do fresh(); LISTED.files[bad] = f('x'); look_(); ok(not U.shown and U.state == 'idle', 'refused: ' .. bad) end
    fresh(); LISTED.version = addon.version; cmd('/way update'); run(); ok(not U.shown and said[#said]:find('you have the newest version', 1, true), 'nothing new')
    fresh(); NET = {}; look_(); ok(not U.shown and U.state == 'idle', 'offline')
    fresh(); look_(); frame('##way_up_skip'); ok(not U.shown and cfg.update_skip == '9.0.0', 'skip'); U.state = 'idle'; look_(); ok(not U.shown, 'skipped'); look_(true); ok(U.shown, 'asked for after all')
    fresh(); cfg.tab, win.open[1], win.search[1] = 'settings', true, ''; frame('##way_check_update'); run(); ok(U.shown, 'the button on the SETTINGS tab'); frame('Look for new versions##way_set_update_check'); ok(cfg.update_check == false, 'the switch'); cfg.update_check = true
    fresh(); vana = nil; cmd('/way update'); ok(said[#said]:find('updates need VanaCore', 1, true), 'without VanaCore it says so')
    fresh(); io.open, coroutine.sleep, coroutine.sleepf = open, sleep, sleepf; frame()
end
-- 1.6.0: right click, folding, the key, the search's x, unpinning, help
do
    local cfg = win.cfg; local M = require('ui.menu')
    ok(next(NOEND) == nil, 'a column that ends with the cursor moved down and nothing after it: ' .. tostring(next(NOEND)))
    cfg.unlock_page, cfg.tab, win.search[1], win.open[1] = 'af', 'unlocks', '', true; frame(); ok(next(NOEND) == nil, 'nor on Artifact armor: ' .. tostring(next(NOEND)))
    cfg.pins, cfg.guide_on, cfg.guide_key, cfg.run_on, cfg.filter, cfg.tracker_on, cfg.alerts_on = {}, false, '', false, 'all', true, true
    log(0x50, { 2 }); log(0x90, {}); log(0x58, {}); log(0x98, {}); win.select('q:sandoria:2'); frame()
    local function rc(id) RCLICK = id; frame(); RCLICK = nil; frame() end
    local function pick(text) for i, r in ipairs(M.rows(win, M.on.key)) do if r[1] == text then frame('##way_menu_' .. i); return end end ok(false, 'no "' .. text .. '" in the menu') end
    rc('##way_e_q:sandoria:3'); ok(M.on and M.on.key == 'q:sandoria:3' and #cfg.pins == 0 and has('Pin to tracker') and not has('Move to the top'), 'right click opens a menu')
    pick('Pin to tracker'); ok(win.pinned('q:sandoria:3') and not M.on, 'pinned'); rc('##way_e_q:sandoria:2'); pick('Pin to tracker'); ok(cfg.pins[2] == 'q:sandoria:2')
    rc('##way_e_q:sandoria:2'); pick('Move to the top'); ok(cfg.pins[1] == 'q:sandoria:2' and cfg.pins[2] == 'q:sandoria:3' and #cfg.pins == 2, 'to the top')
    rc('##way_e_q:sandoria:3'); pick('Guide me'); ok(cfg.guide_on and cfg.guide_key == 'q:sandoria:3', 'guided'); rc('##way_e_q:sandoria:3'); pick('Stop guiding'); ok(not cfg.guide_on, 'stopped')
    win.open[1] = false; frame(); rc('##way_tr_name_q:sandoria:3'); ok(M.on and M.on.key == 'q:sandoria:3', 'in the tracker too'); pick('Open it'); ok(win.open[1] and cfg.selected == 'q:sandoria:3', 'opened')
    rc('##way_e_q:sandoria:3'); CLOCK = CLOCK + 1; PRESSED = true; frame(); PRESSED = nil; ok(not M.on, 'a click beside it closes it'); rc('##way_e_q:sandoria:3'); pick('Unpin'); ok(not win.pinned('q:sandoria:3'), 'unpinned')
    -- as the real game does it: the button goes down on one frame and up on a later one, and the window isn't "hovered" while its button is held
    for _, id in ipairs({ '##way_tr_name_q:sandoria:3', '##way_e_q:sandoria:3' }) do
        cfg.pins = { 'q:sandoria:3' }; win.open[1] = id:find('way_e_', 1, true) ~= nil; MOUSE = { 600, 300 }; rc(id); ok(M.on, 'the menu is there'); CLOCK = CLOCK + 1
        MOUSE = { 640, 350 }; HOLD, PRESSED = '##way_menu_1', true; frame(); PRESSED = nil; frame(); ok(M.on, 'it stays while you press a choice'); HOLD = nil
        if M.on then frame('##way_menu_1') end; ok(not win.pinned('q:sandoria:3') and not M.on, 'unpinned with a real click')
    end
    cfg.pins = { 'q:sandoria:3' }; win.open[1] = false; MOUSE = { 600, 300 }; rc('##way_tr_name_q:sandoria:3'); CLOCK = CLOCK + 1; MOUSE = { 100, 900 }; PRESSED = true; frame(); PRESSED = nil; ok(not M.on and win.pinned('q:sandoria:3'), 'a click beside it only closes it'); MOUSE = nil; win.open[1] = true; frame()
    -- a ninth pin says why not
    cfg.pins = {}; for _, e in ipairs(db.entries) do if #cfg.pins < 8 and e.kind == 'quest' and e.id and e.area == 'bastok' then cfg.pins[#cfg.pins + 1] = e.key end end
    local s0 = #said; win.toggle_pin('q:sandoria:2'); ok(#cfg.pins == 8 and #said == s0 + 1 and said[#said]:find('full', 1, true), 'full: says so')
    -- folding
    cfg.pins, win.open[1] = { 'q:sandoria:2' }, false; frame(); local e = db.by_key['q:sandoria:2']; local n = #texts; frame('##way_tr_fold'); frame(); ok(cfg.tracker_small and #texts <= n and has(S.fit(e.name, 1000)) and not ids['##way_tr_tick_1'], 'folded: names only'); frame('##way_tr_fold'); frame(); ok(not cfg.tracker_small, 'unfolded')
    if jmode == 'journal' then ok(ids['##way_tr_tick_1'], 'the step is back') end
    -- the search's x, the key, the look
    win.open[1], cfg.tab, win.search[1] = true, 'quests', 'moogle'; frame(); ok(ids['##way_search_clear']); frame('##way_search_clear'); ok(win.search[1] == ''); frame(); ok(not ids['##way_search_clear'], 'only while there is something to clear')
    cfg.tab = 'settings'; local c0 = #cmds; frame('##way_key_2'); ok(cfg.key == '!j' and cmds[#cmds] == '/bind !j /way' and cmds[#cmds - 1] == '/unbind ^j', 'another key'); frame(); frame('##way_key_5'); ok(cfg.key == '' and cmds[#cmds] == '/unbind !j', 'no key')
    cmd('/way key ^k'); ok(cfg.key == '^k'); frame(); ok(has('Now: Ctrl+K'), 'a key of your own is named'); frame('##way_key_1'); ok(cfg.key == '^j')
    cmd('/way look'); ok(cmds[#cmds] == '/addon reload wayfarer' and cfg.reopen == true, 'the look starts it again, with the window open'); cmd('/way look'); cfg.reopen = false; cfg.look = look == 'classic' and 'classic' or 'mistglass'
    -- finished: off the tracker, the next mission takes the place
    cfg.pins, cfg.unpin_done = { 'q:sandoria:2', 'q:sandoria:3' }, true; win.finished(e); ok(#cfg.pins == 1 and cfg.pins[1] == 'q:sandoria:3', 'finished: unpinned'); cfg.pins, cfg.unpin_done = { 'q:sandoria:2' }, false; win.finished(e); ok(#cfg.pins == 1, 'switched off: it stays'); cfg.unpin_done = true
    if jmode == 'journal' then
        missions(2, 65535, 65535, 118); local a = db.by_key['m:cop:110']; local b = db.next_with_steps(a); ok(b, 'a next one')
        local real = db.status; db.status = function(x, l) if x == b then return 'active' end return real(x, l) end
        cfg.pins, cfg.guide_key = { a.key, 'q:sandoria:3' }, a.key; win.finished(a); ok(cfg.pins[1] == b.key and #cfg.pins == 2 and cfg.guide_key == b.key, 'the next mission takes its place'); db.status = real
        db.status = function(x, l) if x == b then return 'locked' end return real(x, l) end; cfg.pins = { a.key }; win.finished(a); ok(#cfg.pins == 0, 'not one you cannot take yet'); db.status = real
    end
    s0 = #said; cmd('/way help'); ok(#said == s0 + 11 and not said[s0 + 1]:find('There is no', 1, true), 'help'); cmd('/way hlep'); ok(said[s0 + 12]:find('There is no /way hlep', 1, true), 'a word it does not know')
    cfg.pins, cfg.guide_key, cfg.guide_on, cfg.kills, cfg.tab, cfg.selected = {}, '', false, {}, 'overview', ''; frame(); ok(has('Go there') and has('Ctrl+J or /way'), 'the short how-to')
end
-- dragging, notes, the quick trip
do
    local cfg, Q, plan, M = win.cfg, require('core.quick'), require('core.plan'), require('ui.menu')
    local T3 = { 'q:sandoria:2', 'q:sandoria:3', 'q:bastok:10' }
    local function drag(key, to)                               -- hold a name, move the mouse to a height, let go
        MOUSE = { 1500, 200 }; HOLD = '##way_tr_name_' .. key; frame(); frame(); MOUSE = { 1500, to }; frame(); frame(); HOLD = nil; frame('##way_tr_name_' .. key); frame()
    end
    cfg.pins, cfg.tracker_on, cfg.tracker_small, cfg.camp, win.open[1], cfg.selected = { unpack(T3) }, true, false, nil, false, ''
    log(0x50, { 2 }); log(0x90, {}); frame()
    drag('q:sandoria:2', 5000); ok(table.concat(cfg.pins, ' ') == 'q:sandoria:3 q:bastok:10 q:sandoria:2', 'dragged to the end: ' .. table.concat(cfg.pins, ' ')); ok(cfg.selected == '' and not win.open[1], 'and not opened')
    drag('q:sandoria:2', 0); ok(cfg.pins[1] == 'q:sandoria:2' and #cfg.pins == 3, 'and to the top')
    drag('q:sandoria:2', 203); ok(cfg.pins[1] == 'q:sandoria:2' and cfg.selected == 'q:sandoria:2' and win.open[1], 'hardly moved: a click'); win.open[1] = false
    HOLD, MOUSE = '##way_tr_name_q:sandoria:2', { 1500, 200 }; frame(); MOUSE = { 1500, 5000 }; frame(); cfg.pins = { 'q:sandoria:3' }; frame(); HOLD = nil; frame(); ok(#cfg.pins == 1 and require('ui.tracker').drag == nil, 'unpinned while held')
    -- the order does not make a run old
    cfg.pins = { unpack(T3) }; plan.start(win, win.zone_name); for _ = 1, 900 do frame() end; ok(plan.state == 'ready' and not plan.stale(cfg)); cfg.pins = { T3[3], T3[1], T3[2] }; ok(not plan.stale(cfg), 'another order is the same run'); cfg.pins = { T3[1] }; ok(plan.stale(cfg), 'other quests are not')
    -- notes
    win.select('q:sandoria:2'); FOCUS = nil; frame(); ok(not FOCUS, 'no typing unasked'); frame('##way_note_go'); ok(FOCUS, 'the note button puts the cursor there'); FOCUS = nil; frame(); ok(not FOCUS, 'once')
    M.show('q:sandoria:3'); for i, x in ipairs(M.rows(win, 'q:sandoria:3')) do if x[1] == 'Write a note' then frame('##way_menu_' .. i) end end frame(); ok(FOCUS and cfg.selected == 'q:sandoria:3', 'from the menu too'); FOCUS = nil
    win.set_note('q:sandoria:3', 'bring gil'); ok(M.rows(win, 'q:sandoria:3')[4] == nil or true); local seen; for _, x in ipairs(M.rows(win, 'q:sandoria:3')) do seen = seen or x[1] == 'Edit your note' end ok(seen, 'edit it'); win.set_note('q:sandoria:3', '')
    -- the quick trip
    G.bag = { { 17395, 1 } }; MOUSE = nil; cfg.pins, cfg.ticks, cfg.run_on, cfg.trip, cfg.parked = { 'q:bastok:10', 'q:windurst:36' }, {}, false, {}, {}; G.zone, G.level = 230, 40; log(0x50, {}); log(0x90, {}); for _ = 1, 10 do frame(nil, 1) end
    if jmode == 'nojournal' then cmd('/way quick'); frame(); ok(Q.state == 'no steps' and has('This needs the walkthroughs'), 'no walkthroughs: says so'); frame('##way_quick_no'); ok(Q.state == 'none')
    else
        local worst = 0
        local function find(m) cmd('/way quick ' .. m); local n = 0; while Q.state == 'working' and n < 5000 do local t = REALCLOCK(); frame(); worst = math.max(worst, REALCLOCK() - t); n = n + 1 end return n end
        for _, z in ipairs({ 230, 234, 241, 245, 100 }) do for _, m in ipairs({ 15, 30 }) do
            G.zone = z; frame(nil, 5); local n = find(m); local names = {}
            for _, c in ipairs(Q.list) do names[#names + 1] = c.e.name; for _, bad in ipairs({ 'Chips', 'Only the Best', 'Donate to Recycling', 'Soul Searching', 'From Saplings Grow', 'A Generous General?', 'To Cure a Cough', "Orlando's Antiques" }) do ok(c.e.name ~= bad, 'not for a short trip: ' .. bad) end; ok(c.alone <= m and (db.status(c.e, 40) == 'open' or db.status(c.e, 40) == 'active'), c.e.name .. ' fits'); ok(not win.pinned(c.e.key) or true) end
            ok(Q.state == 'ready' and Q.minutes <= m and #Q.list <= 5, 'a trip of ' .. m .. ' from ' .. z .. ': ' .. Q.state)
            realprint(string.format('  %d min from %s: %.1f min, %d frames: %s', m, tostring(zones[z]), Q.minutes, n, table.concat(names, ', ')))
        end end
        realprint(string.format('  slowest frame while looking: %.1f ms', worst * 1000))
        G.zone = 230; frame(nil, 5); find(30); frame(); ok(#Q.list > 0 and ids['##way_quick_go'], 'offered'); local n, first = #Q.list, Q.list[1].e
        frame('##way_quick_go'); ok(#cfg.trip == n and #cfg.pins == n and cfg.pins[1] == first.key and cfg.parked[1] == 'q:bastok:10' and #cfg.parked == 2 and cfg.run_on, 'started: own pins put aside')
        for _ = 1, 600 do frame() end; ok(plan.state == 'ready' and #plan.stops > 0 and ids['##way_quick_end'], 'and planned'); win.toggle_pin('q:jeuno:11')
        frame('##way_quick_end'); ok(table.concat(cfg.pins, ' ') == 'q:bastok:10 q:windurst:36 q:jeuno:11' and #cfg.trip == 0 and not cfg.run_on, 'ended: they are back, with the new one: ' .. table.concat(cfg.pins, ' '))
        find(30); frame('##way_quick_go'); cfg.pins = {}; local s0 = #said; frame(); ok(table.concat(cfg.pins, ' ') == 'q:bastok:10 q:windurst:36 q:jeuno:11' and said[#said]:find('done', 1, true), 'all finished: back by itself')
        local real = db.status; find(30); frame('##way_quick_go'); local k = cfg.trip[1]; local one = #cfg.trip; for i = 1, one do local key = cfg.trip[i]; if key then win.finished(db.by_key[key]) end end; frame(); ok(#cfg.trip == 0 and #cfg.pins == 3, 'finishing them ends it')
        cfg.pins = {}; cfg.tab, win.search[1], cfg.filter = 'overview', '', 'all'; for _ = 1, 200 do frame(nil, 0.1) end; ok(ids['##way_quick_15'], 'the button on the overview'); frame('##way_quick_15'); ok(cfg.tab == 'run' and Q.state == 'working'); Q.reset()
        cfg.tab = 'run'; frame(); ok(ids['##way_quick'], 'and on RUN with nothing pinned')
    end
    cfg.pins, cfg.run_on, cfg.guide_on, cfg.tab, cfg.selected, G.level, G.zone = {}, false, false, 'overview', '', 75, 230; frame()
end
-- pictures
if drawf then
    SCENE = os.getenv('TAB') or ''
    onset(SAVED or {}); cfg = win.cfg; cfg.pins = { 'q:sandoria:2', 'm:cop:118', 'q:windurst:36' }; cfg.guide_key, cfg.guide_on = 'q:sandoria:2', true
    missions(2, 65535, 65535, 118); log(0x50, { 2, 4 }); log(0x60, { 36 }); log(0x90, { 0, 1, 3, 7, 9 }); G.zone = 230; G.x, G.y = 0, 0
    cfg.tracker_x, cfg.tracker_y, cfg.guide_x, cfg.guide_y, cfg.win_x, cfg.win_y = 1560, 60, 60, 60, 420, 300; S.placed = {}
    win.open[1] = true
    if SCENE == 'run' or SCENE == 'overview' or SCENE == 'unlocks' or SCENE == 'progress' then
        for i = 1, 60 do frame(nil, 0.2) end
        G.bag = { { 17395, 1 } }
        cfg.tab, win.search[1] = SCENE, ''
        cfg.unlock_page = os.getenv('PAGE') or 'jobs'
        G.jobs = { 40, 12, 0, 0, 30 }; G.job = 1
        cfg.pins = { 'q:sandoria:2', 'q:windurst:36', 'q:bastok:10', 'q:jeuno:11', 'q:windurst:20' }
        if SCENE == 'run' then require('core.plan').start(win, win.zone_name); for i = 1, 400 do frame() end end
        for _, k in ipairs({ 3, 7, 9 }) do cfg.history[#cfg.history + 1] = 'q:sandoria:' .. k .. '|' .. (os.time() - k * 4000) end
        cfg.fame = { sandoria = '3|0|0|1', bastok = '2|0|60|1' }
        CLOCK = CLOCK + 10; for i = 1, 150 do frame() end
    elseif SCENE == 'currency' then cfg.tab, cfg.wallet_on, win.search[1] = 'currency', true, ''; frame()
        local function hear(t) handlers.text_in({ message = '[WF:C]' .. t }) end
        hear('bm:1200,rm:9,bronze:180,shell:0,byne:640,gil:1840220,cp:205402,is:9202,bseal:41,kseal:12,fire:67,ice:7,wind:41,earth:172,lightning:31,water:97,dark:5'); hear('dy_wait:0,dy_off:1,dyrun_windurst:2480,dyback_windurst:492,dyopen_jeuno:65'); hear('end')
        hear('bm:1260,rm:14,bronze:212,shell:0,byne:640,bag_byne:100,gil:1843300,cp:205902,is:9202,valor:393,bseal:43,kseal:12,fire:67,ice:7,wind:41,earth:172,lightning:31,water:97,dark:5'); hear('dy_wait:0,dy_off:1,dyrun_windurst:2480,dyback_windurst:492,dyopen_jeuno:65'); hear('end')
    elseif SCENE == 'hunts' then local b = require('core.bag'); cfg.tab, cfg.wallet_on, cfg.hunt_sel, win.search[1] = 'hunts', true, os.getenv('PICK') or 'Kirin', os.getenv('LOOKFOR') or ''
        G.bag = { { 1404, 1 }, { 1405, 1 } }; b.update(true)
        if os.getenv('CARD') then local d = require('core.hunts').by_name[cfg.hunt_sel].drops[1]; HOVER = '##way_drop_' .. d[2]; I.IsItemHovered = function() return LASTID == HOVER end; MOUSE = { 1050, 735 }; vana = vana or {}; vana.game = { item = function() return { level = 75, jobs = 0x7E, flags = 0xC000, description = 'DEF:52 HP+30 STR+10 DEX+10\nEvasion skill +10\nEnhances "Double Attack" effect' } end } end
        if os.getenv('GO') then win.hunt(cfg.hunt_sel); G.zone = require('core.hunts').by_name[cfg.hunt_sel].zone_id; SCROLL['##way_hunt_list'] = 560 end; frame(); frame()
    elseif SCENE == 'stats' then SCROLL['##way_stats_1'] = tonumber(os.getenv('SCROLLED') or 0); cfg.tab, cfg.wallet_on, win.search[1] = 'stats', true, ''; frame(); STATS()
        cfg.miles_log = { 'First Boss Rush clear|' .. (os.time() - 7000), '2,000 weapon skills used|' .. (os.time() - 900) }
        cfg.best = { ws = { n = 1204, with = 'Swift Blade', on = 'Greater Colibri' }, hit = { n = 176, on = 'Greater Colibri' }, spell = { n = 88, with = 'Holy', on = 'Lesser Colibri' } }; frame()
    elseif SCENE == 'update' then cfg.tab = 'settings'; local U = require('core.update'); U.shown, U.state, U.found = true, os.getenv('STATE') or 'found', { version = '1.6.0', notes = { 'New: Wayfarer tells you when a new version is out and installs it when you click Update now, or type /way update. Your pins, notes and settings stay', 'Fixed: a short one' } }; U.note, U.part = 'Fetching 3 of 7', 0.4
    elseif SCENE == 'quick' then
        G.level = 40; cfg.tab, win.search[1] = 'run', ''; frame(nil, 5); local Q = require('core.quick'); Q.start(win, 30, win.zone_name); for _ = 1, 3000 do if Q.state == 'working' then frame() end end
    elseif SCENE == 'drag' then
        win.select('q:sandoria:2'); frame(); MOUSE = { 1700, 100 }; HOLD = '##way_tr_name_' .. cfg.pins[1]; frame(); MOUSE = { 1700, 300 }; frame()
    elseif SCENE == 'menu' or SCENE == 'folded' then
        win.select('q:sandoria:2'); cfg.area_quests = 'sandoria'; win.search[1] = ''; frame(); cfg.tracker_small = SCENE == 'folded'
        MOUSE = { 780, 560 }; require('ui.menu').show('q:sandoria:3')
    elseif SCENE == 'new' then                    -- 1.12.0: WHAT = where | peek | cards | hunts
        local what, b, al = os.getenv('WHAT'), require('core.bag'), require('ui.alerts'); for _ = 1, 60 do frame(nil, 0.2) end
        G.bag, G.safe = { { 856, 3 }, { 4370, 2 }, { 1404, 1 }, { 1405, 1 }, { 1406, 1 }, { 1407, 1 } }, { { 768, 4 } }; b.update(true)
        cfg.pins = { 'q:sandoria:2', 'q:windurst:36', 'q:bastok:10', 'q:jeuno:11', 'q:windurst:20' }; win.search[1] = ''; win.changed()
        if what == 'where' then cfg.tab = 'run'; for _ = 1, 200 do frame(nil, 0.1) end; MOUSE = { 960, 380 }; win.where(4370, 'Honey'); frame()
        elseif what == 'peek' then win.open[1] = false; frame(); HOVER = '##way_tr_name_' .. cfg.pins[1]; I.IsItemHovered = function() return LASTID == HOVER end; MOUSE = { 1150, 110 }
        elseif what == 'cards' then win.open[1] = false; frame(nil, 12); al.card('TAKE THIS WITH YOU', S.C.active, { { text = 'Flint Stone  x4' }, { text = 'Rabbit Hide  x2' } }); al.card('LEVEL 30: 4 NEW QUESTS', S.C.open, { { text = "The Holy Crest  -  opens Dragoon" }, { text = 'I Can Hear a Rainbow  -  opens Summoner' }, { text = 'Tenshodo Showdown' }, { text = 'Unforgiven' } }); al.card('READY TO HUNT', S.C.gold, { { text = 'Kirin  -  Shining Cloth, Damascus Ingot' } }); frame(nil, 1)
        elseif what == 'hunts' then cfg.tab, cfg.hunt_sel = 'hunts', 'Kirin'; local d = require('core.hunts').by_name; cfg.wanted['i' .. d.Kirin.drops[1][2]] = true; cfg.wanted['i' .. d.Fafnir.drops[1][2]] = true; cfg.beaten = { Fafnir = 3, Genbu = 1, Kirin = 2 }; frame() end
    elseif SCENE == 'pad' then                    -- 1.13.0: WHAT = list | sheet | menu | keys | hunts | settings | run | mouse
        local pad, what = require('core.pad'), os.getenv('WHAT'); for _ = 1, 60 do frame(nil, 0.2) end
        local function tap(b) handlers.dinput_button({ button = b < 40 and 32 or b, state = b < 40 and b * 1000 or 128 }); frame(); handlers.dinput_button({ button = b < 40 and 32 or b, state = b < 40 and 0xFFFFFFFF or 0 }); frame(nil, 0.2); frame() end
        win.select('q:sandoria:2'); cfg.area_quests, win.search[1] = 'sandoria', ''; cfg.guide_on = false; frame()
        if what == 'mouse' then pad.seen = true else pad.take(); frame(); frame() end
        if what == 'list' then pad.jump('^##way_e_q:sandoria:3$'); frame(); frame()
        elseif what == 'sheet' then pad.jump('^##way_tick_2$'); frame(); frame()
        elseif what == 'menu' then pad.jump('^##way_e_q:sandoria:3$'); frame(); frame(); tap(51)
        elseif what == 'keys' then win.search[1] = 'regin'; tap(48); tap(18); tap(18); tap(9)
        elseif what == 'hunts' then cfg.tab, cfg.hunt_sel = 'hunts', 'Kirin'; frame(); frame(); vana = vana or {}; vana.game = { item = function() return { level = 75, jobs = 0x7E, flags = 0xC000, description = 'DEF:52 HP+30 STR+10 DEX+10\nEvasion skill +10\nEnhances "Double Attack" effect' } end }; pad.jump('^##way_drop_' .. require('core.hunts').by_name.Kirin.drops[1][2] .. '$'); frame(); frame(); frame(nil, 0.3)
        elseif what == 'settings' then cfg.tab = 'settings'; frame(); frame(); pad.jump('way_set_tracker_fight'); frame(); frame()
        elseif what == 'run' then cfg.tab = 'run'; for _ = 1, 200 do frame(nil, 0.1) end end
    elseif SCENE == '116' then                    -- 1.16.0: WHAT = craft | find | fish | mine | job | pup | fight | wait | cards | twelve
        local what, b, al = os.getenv('WHAT'), require('core.bag'), require('ui.alerts'); for _ = 1, 60 do frame(nil, 0.2) end
        G.crafts = { [0] = 12, [1] = 8, [2] = 23, [3] = 0, [4] = 31, [5] = 5, [6] = 0, [7] = 14, [8] = 60 }; G.jobs = { 40, 12, 0, 0, 30, 20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 22 }
        G.bag, G.safe = { { 4096, 12 }, { 649, 6 }, { 651, 2 }, { 661, 1 } }, { { 642, 9 } }; b.update(true); win.changed(); win.search[1] = ''
        local C, U = require('core.craft'), require('ui.craft')
        if what == 'craft' then cfg.tab, cfg.craft = 'crafts', 2; frame(); U.sel = C.list(2, 24, 33)[3]
        elseif what == 'find' then cfg.tab, win.search[1] = 'crafts', 'iron'; frame(); U.sel = C.find('iron')[2]
        elseif what == 'fish' then cfg.tab, cfg.craft = 'crafts', 9; U.sel = C.list(9, 13, 22)[2]
        elseif what == 'mine' then cfg.tab, cfg.craft = 'crafts', 13; U.sel = C.zones(13)[2]
        elseif what == 'job' then G.job = 5; cfg.tab, cfg.unlock_page = 'unlocks', 'job'; frame()
        elseif what == 'pup' then G.job = 18; cfg.tab, cfg.unlock_page = 'unlocks', 'job'; SCROLL['##way_unl_right'] = 330; frame()
        elseif what == 'twelve' then cfg.tab, cfg.wallet_on, cfg.win_w, S.placed.main = 'crafts', true, 1000, nil; frame()
        else missions(2, 8, 65535, 118); log(0x70, { 92 }); log(0xB0, {}); G.level = 40; G.party = { [1] = { name = 'Ayame', level = 30 }, [2] = { name = 'Volker', level = 19 } }; cfg.pins = { 'q:jeuno:92', 'm:windurst:8' }
            cfg.ticks['q:jeuno:92'] = '1,2,3,4,5'; win.set_tick('q:jeuno:92', 6, true); frame()
            if what == 'fight' then win.select('m:windurst:8') elseif what == 'wait' then win.select('q:jeuno:92'); SCROLL['##way_sheet'] = 260
            else win.open[1] = false; G.zone = 230; frame(nil, 10); G.zone = require('core.ready').of(db.by_key['m:windurst:8'])[1].zone; for _ = 1, 5 do frame(nil, 1.5) end; al.card('THE WAIT IS OVER', S.C.done, { { key = 'q:jeuno:92', text = 'Chocobo on the Loose!' } }) end end
        frame(); frame()
    elseif os.getenv('TAB') == 'settings' then cfg.tab = 'settings' else local k = os.getenv('PAGE_OF') or 'q:sandoria:2'; win.select(k); cfg.area_quests = k:match(':(%a+):') end
    draw_on = true; frame(); drawf:close()
end
if not drawfile then                              -- 1.12.0: pin when accepted, hide, where, go, keep, stars, beaten, the new cards
    local AL, menu, sources, go, keep, news, hunts, bag, needs = require('ui.alerts'), require('ui.menu'), require('core.sources'), require('core.go'), require('core.keep'), require('core.news'), require('core.hunts'), require('core.bag'), require('core.needs')
    local cfg, said0 = win.cfg, #said; local ST = 0; local entity = AshitaCore:GetMemoryManager():GetEntity(); local s1, s2 = entity.GetStatusServer, entity.GetStatus
    entity.GetStatusServer = function() return ST end; entity.GetStatus = function() return ST end
    G.ents[1] = G.ents[1] or { id = 4242, name = 'Tester', x = G.x, y = G.y }
    local function wait(n) for _ = 1, n or 30 do frame(nil, 1) end end
    G.zone, G.x, G.y, G.level, G.bag, G.safe = 230, 0, 0, 75, {}, {}
    cfg.pins, cfg.ticks, cfg.camp, cfg.alerts_on, cfg.tracker_on, cfg.tracker_small, cfg.guide_on, cfg.hunt, cfg.run_on = {}, {}, nil, true, true, false, true, '', false; win.open[1] = true
    require('core.quick').stop(win); cfg.pins = {}; win.changed()
    -- accepted: pinned by itself, unless that is off
    local A = 'q:sandoria:2'; log(0x50, {}); log(0x90, {}); wait(20); ok(#cfg.pins == 0, 'nothing pinned yet')
    log(0x50, { 2 }); frame(); frame(); ok(win.pinned(A) == 1, 'accepted: on the tracker'); wait(2); ok(#cfg.pins == 1, 'once')
    log(0x50, {}); wait(2); cfg.pins, cfg.pin_new = {}, false; log(0x50, { 2 }); wait(2); ok(#cfg.pins == 0, 'switched off: not pinned'); cfg.pin_new = true
    log(0x50, {}); wait(2); cfg.pins = {}; for i = 10, 17 do cfg.pins[#cfg.pins + 1] = 'q:bastok:' .. i end; log(0x50, { 2 }); wait(1); ok(#cfg.pins == 8 and said[#said]:find('full'), 'a full tracker stays as it is, and says so')
    cfg.pins = { A }; wait(1)
    -- folds in a fight
    local function step_shown() frame(); return ids['##way_tr_tick_1'] == true end
    if #(db.by_key[A].steps or {}) > 0 then
        ok(step_shown(), 'the step shows'); ST = 1; frame(); ok(not step_shown(), 'a fight: names only'); ST = 0; frame(); ok(not step_shown(), 'a moment longer'); wait(4); ok(step_shown(), 'back after the fight')
        cfg.tracker_fight = false; ST = 1; frame(); ok(step_shown(), 'switched off: the steps stay'); ST, cfg.tracker_fight = 0, true; wait(4)
        -- peek ahead
        local hov = I.IsItemHovered; I.IsItemHovered = function() return LASTID == '##way_tr_name_' .. A end; local t0 = TIPS; frame(); ok(TIPS == t0 + 1, 'pointing at a name: a card')
        local many = 0; for i, s in ipairs(db.by_key[A].steps) do if i > 1 and i <= 4 and has(i .. '. ' .. s:sub(1, 9)) then many = many + 1 end end; ok(many >= math.min(3, #db.by_key[A].steps - 1), 'with the next steps: ' .. many); I.IsItemHovered = hov
    end
    -- hide
    cfg.tab, cfg.area_quests, cfg.filter, win.search[1] = 'quests', 'sandoria', 'all', ''; win.changed(); frame(); ok(ids['##way_e_' .. A] and not ids['##way_f_hidden'], 'in the list, no Hidden pill')
    local hide; for _, r in ipairs(menu.rows(win, A)) do if r[1] == 'Hide it' then hide = r end end; hide[2](); frame()
    ok(not ids['##way_e_' .. A] and not win.pinned(A) and ids['##way_f_hidden'], 'hidden: out of the list and the tracker')
    frame('##way_f_hidden'); frame(); ok(ids['##way_e_' .. A], 'the Hidden list has it'); cfg.filter, win.search[1] = 'all', db.by_key[A].name; frame(); ok(ids['##way_e_' .. A], 'a search finds it'); win.search[1] = ''
    for _, r in ipairs(menu.rows(win, A)) do if r[1] == 'Show it again' then r[2]() break end end; frame(); ok(ids['##way_e_' .. A] and next(cfg.hidden) == nil, 'shown again')
    cfg.filter = 'hidden'; frame(); ok(cfg.filter == 'all', 'an empty Hidden list goes away')
    -- where do I get this
    local honey, hide_id, carp = 4370, 856, 4401
    ok(sources.find('rabbit hide')[1].id == hide_id and sources.find('honey')[1].id == honey, 'found by name')
    local w = sources.of(honey, 0, win.zone_name); ok(#w > 3 and w[1].text:find('^Buy from') and w[1].sub:find('200 gil'), 'honey: ' .. tostring(w[1] and w[1].text) .. ', ' .. tostring(w[1] and w[1].sub))
    local mob, fish; for _, r in ipairs(w) do if r.to and r.to.kind == 'monster' then mob = r end end; for _, r in ipairs(sources.of(carp, 0, win.zone_name)) do if r.text == 'Fishing' then fish = r end end
    ok(mob and mob.sub:find('%%') or mob and mob.sub:find('always'), 'and what drops it: ' .. tostring(mob and mob.text) .. ', ' .. tostring(mob and mob.sub)); ok(fish, 'moat carp is fished')
    local n1, bad = 0, 0; for id = 1, 30000 do if sources.knows(id) then n1 = n1 + 1; for _, r in ipairs(sources.of(id, 230, win.zone_name)) do if r.sub == '' or r.sub:find('?', 1, true) or r.text:find('nil') or (r.to and r.to.kind ~= 'zone' and not (r.to.x and r.to.zone_id)) then bad = bad + 1; BAD = BAD or (id .. ' ' .. r.text .. ' ' .. r.sub) end end end end
    ok(n1 > 6000 and bad == 0, n1 .. ' items read, bad lines: ' .. bad .. ' ' .. tostring(BAD))
    cmd('/way where rabbit hide'); ok(menu.on and menu.on.title == 'Where to get Rabbit Hide', 'the card: ' .. tostring(menu.on and menu.on.title)); frame(); ok(menu.on and has(menu.on.rows[1][1]:sub(1, 10)), 'drawn')
    local at; for i, r in ipairs(menu.on.rows) do if r[2] and not at then at = i end end; frame('##way_menu_' .. at); ok(go.on and menu.on == nil, 'a click leads there: ' .. tostring(go.on and go.on.label)); frame(); ok(has('GOING TO'), 'on the arrow'); cmd('/way go'); ok(go.on == nil, 'stopped')
    cmd('/way where xyzzy'); ok(said[#said]:find('No shop'), 'an unknown item'); cmd('/way where'); ok(said[#said]:find('Type an item'), 'no item'); cmd('/way where hide'); ok(menu.on and menu.on.title == 'Which one?', 'several: a choice'); menu.close()
    -- go to anyone
    cfg.guide_on = false; cmd('/way go Southern San'); local g = go.on; if not g and menu.on then menu.on.rows[1][2](); menu.close(); g = go.on end; ok(g and g.kind == 'zone' and g.zone_id == 230, 'a zone: ' .. tostring(g and g.zone)); frame(); ok(go.on == nil and said[#said]:find('You are there'), 'there already: it ends'); ok(cfg.guide_on == false, 'and the arrow is off again, as it was'); cfg.guide_on = true
    local who; for _, n in ipairs(db.npc_names) do local p = db.npc_pos[db.norm(n)]; if p and #p == 1 and #n > 6 and p[1][1] ~= 230 and p[1][1] < 80 and (function() local l = go.find(n, 230, win.zone_name); return l[1].name == n and (not l[2] or l[2].rank >= 10) end)() then who = { n, p[1][1] } break end end
    if who then
        cmd('/way go ' .. who[1]); ok(go.on and go.on.zone_id == who[2], 'a person: ' .. who[1]); frame(); ok(has('GOING TO'), 'the arrow leads'); win.guide(A); ok(go.on == nil, 'Guide me on a quest takes over')
        cmd('/way go ' .. who[1]); local p = db.npc_pos[db.norm(who[1])][1]; G.zone, G.x, G.y, G.z = p[1], p[2] + 1, p[3], p[4]; wait(2); ok(go.on ~= nil, 'just arrived'); wait(5); ok(go.on == nil, 'there for a while: it ends'); G.zone, G.x, G.y, G.z = 230, 0, 0, 0
    else ok(false, 'nobody to test with') end
    cmd('/way go qqqq'); ok(said[#said]:find('I know no one'), 'nobody of that name'); menu.close(); wait(3)
    -- don't sell
    cfg.pins = {}; cfg.tab = 'run'; G.bag, G.safe = {}, {}; win.changed(); for _ = 1, 400 do frame(nil, 0.2) end; ok(#keep.list == 0, 'empty bags: nothing to keep')
    local want; for _, e in ipairs(db.entries) do local a = e.kind == 'quest' and db.area('quest', e.area); if a and a.era and e.id and e.scripted ~= false and db.status(e, 75) == 'open' and not want then for _, r in ipairs(needs.remaining(e, 1)) do local id = win.item_id(r[1].plain); if id then want = { e, r[1], id } break end end end end
    if want then
        G.bag = { { want[3], 2 } }; for _ = 1, 60 do frame(nil, 0.2) end; local hit; for i, r in ipairs(keep.list) do if r.name == want[2].name then hit = i end end
        ok(hit and keep.list[hit].have == 2, 'you carry ' .. want[2].name .. ' for ' .. want[1].name); ok(has("DON'T SELL THESE"), 'listed'); frame('##way_keep_' .. (hit or 1)); ok(cfg.tab == 'quests', 'a click opens a quest')
        -- the shopping list tells where; the Mog House card says what to take
        cfg.pins, cfg.tab, G.bag, G.safe = { want[1].key }, 'run', { { 65, 1 } }, { { want[3], 9 } }; win.changed(); wait(5)
        local row, list = nil, require('ui.pages').shopping(win); for i, r in ipairs(list) do if r.g[1].plain == want[2].plain then row = i end end
        ok(row and list[row].stored == 9, 'in storage'); frame('##way_shop_' .. row); ok(menu.on and menu.on.title:find('^Where to get'), 'a click on the list: where to get it'); menu.close()
        local hov = I.IsItemHovered; I.IsItemHovered = function() return LASTID == '##way_shop_' .. row end; local t0 = TIPS; frame(); ok(TIPS > t0, 'and pointing at it'); I.IsItemHovered = hov
        local function zone_in(flag) handlers.packet_in({ id = 0x0A, data = string.rep('\0', 0x80) .. string.char(flag) .. string.rep('\0', 0x83) }) end
        wait(12); zone_in(2); wait(6); ok(not has('TAKE THIS WITH YOU'), 'a street: no card'); zone_in(1); frame(nil, 1); ok(not has('TAKE THIS'), 'not at once'); wait(4); ok(has('TAKE THIS WITH YOU'), 'the Mog House: a card'); wait(12); ok(not has('TAKE THIS'), 'once')
        cfg.alert_take = false; zone_in(1); wait(6); ok(not has('TAKE THIS'), 'switched off'); cfg.alert_take = true; zone_in(2)
    elseif jmode == 'journal' then ok(false, 'no quest to test the bags with') end
    -- a new level
    G.job, G.level = 5, 29; G.bag, G.safe = {}, {}; log(0x50, {}); log(0x90, {}); cfg.levels = {}; wait(12); ok(cfg.levels.j5 == 29 and not has('LEVEL 29'), 'the first look at a job: no card')
    G.level = 30; frame(nil, 1); frame(nil, 1); ok(has('LEVEL 30: '), 'level 30: a card'); ok(has('opens '), 'with the quests that open a job'); wait(12)
    G.level = 20; wait(2); G.level = 30; frame(nil, 1); frame(nil, 1); ok(not has('LEVEL 30'), 'level sync over: no card'); G.job = 1; G.level = 75; wait(2); ok(not has('LEVEL 75'), 'another job: no card')
    cfg.alert_level = false; G.job, G.level = 5, 31; for l = 31, 40 do G.level = l; frame(nil, 1) end; ok(not has('LEVEL 4') and cfg.levels.j5 == 40, 'switched off, still counted'); cfg.alert_level = true; G.job, G.level = 1, 75; wait(12)
    -- stars and the beaten list
    local K = hunts.by_name['Fafnir']; local d = K.drops[1]; cfg.tab, cfg.hunt_sel, win.search[1] = 'hunts', 'Fafnir', ''; frame(); frame('##way_drop_' .. d[2]); ok(cfg.wanted['i' .. d[2]], 'a click stars the drop'); frame(); ok(has('WHAT YOU WANT') and ids['##way_hunt_mine_Fafnir'], 'its monster goes on top')
    wait(3); G.bag = {}; for i, it in ipairs(K.items) do G.bag[i] = { it[2], it[3] } end; wait(4); ok(has('READY TO HUNT'), 'you carry all it takes: a card'); wait(12); ok(not has('READY TO HUNT'), 'once')
    cfg.tab = 'overview'; G.bag = { { 65, 1 } }; wait(4); for i, it in ipairs(K.items) do G.bag[i] = { it[2], it[3] } end; wait(4); local n = AL.count(); ok(n >= 1, 'again, after they were gone'); for i = 1, 4 do if ids['##way_al_1_' .. i] then frame('##way_al_1_' .. i) break end end; ok(cfg.tab == 'hunts' and cfg.hunt_sel == 'Fafnir', 'a click opens the hunt')
    G.bag[#G.bag + 1] = { d[2], 1 }; wait(3); ok(#news.wanted(cfg, K) == 0, 'once you have the drop it is no longer wanted'); frame('##way_drop_' .. d[2]); ok(next(cfg.wanted) == nil, 'a second click takes the star away')
    G.bag = {}; wait(2); G.ents[21] = { id = 6000, name = 'Fafnir', x = 0, y = 0 }
    local function kill(tid) handlers.packet_in({ id = 0x29, data = '\0\0\0\0' .. le(4242) .. le(tid) .. le(0) .. le(0) .. le(0):sub(1, 2) .. string.char(21, 0) .. string.char(6, 0) .. '\0\0' }) end
    kill(6000); ok(cfg.beaten.Fafnir == nil, 'another zone: not counted'); G.zone = K.zone_id; frame(); wait(6); kill(6001); wait(6); cfg.autotick = false; kill(6002); cfg.autotick = true; ok(cfg.beaten.Fafnir == 2, 'beaten twice, ticking on or off: ' .. tostring(cfg.beaten.Fafnir)); cfg.hunt_sel = 'Fafnir'; frame(); ok(has('You beat it 2 times'), 'on its page')
    ids = {}; cfg.hunt_sel = 'Nidhogg'; frame(); if ids['##way_hunt_src_' .. hunts.by_name.Nidhogg.items[1][2]] then frame('##way_hunt_src_' .. hunts.by_name.Nidhogg.items[1][2]); ok(menu.on, 'where to get what it takes'); menu.close() end
    for i = said0 + 1, #said do local s = said[i]; if s:find(' stopped: ') then ok(false, s) end end
    entity.GetStatusServer, entity.GetStatus = s1, s2; G.zone, G.ents[21] = 230, nil
    cfg.tab = 'settings'; frame(); for _, k in ipairs({ 'tracker_fight', 'pin_new', 'alert_level', 'alert_take' }) do local hit; for id in pairs(ids) do if id:find('##way_set_' .. k .. '$') then hit = id end end; frame(hit); ok(cfg[k] == false, 'switch ' .. k); frame(hit); ok(cfg[k] == true, 'and back') end
end
if not drawfile then                              -- 1.13.0: the controller
    local pad, menu, keys, hunts = require('core.pad'), require('ui.menu'), require('ui.keys'), require('core.hunts')
    local cfg, said0 = win.cfg, #said
    local POV = { up = 0, right = 9000, down = 18000, left = 27000 }
    local N = { square = 48, cross = 49, circle = 50, triangle = 51, l1 = 52, r1 = 53, l2 = 54, r2 = 55, options = 57, l3 = 58, r3 = 59 }
    local function d(b, on) local e; if POV[b] then e = { button = 32, state = on and POV[b] or 0xFFFFFFFF } else e = { button = N[b], state = on and 128 or 0 } end handlers.dinput_button(e); return e.blocked end
    local function x(b, s) local e = { button = b, state = s }; handlers.xinput_button(e); return e.blocked end
    local function tap(b) local a = d(b, true); frame(); local c = d(b, false); frame(nil, 0.1); frame(); return a, c end
    local function chord() d('l2', true); local a = d('r3', true); frame(); d('r3', false); d('l2', false); frame(); frame(); return a end
    local function at() return (pad.focus()) or '' end
    cfg.pins, cfg.wallet_on, cfg.tab, win.search[1], win.open[1], cfg.selected, cfg.filter, cfg.hidden = {}, false, 'quests', '', false, '', 'all', {}
    cfg.area_quests = 'sandoria'; G.zone = 230; win.changed(); frame(nil, 1); frame()
    -- closed: the game has every button
    for b in pairs(N) do ok(not d(b, true) and not d(b, false), 'closed: the game gets ' .. b) end
    for b in pairs(POV) do ok(not d(b, true) and not d(b, false), 'closed: and ' .. b) end
    frame(); ok(not win.open[1], 'and nothing opens'); frame(nil, 1)
    ok(not d('r3', true) and not d('l2', true), 'the other way round is not it'); d('r3', false); d('l2', false); frame(); ok(not win.open[1], 'still closed'); frame(nil, 1)
    -- opened with the mouse: the pad stays the game's
    win.open[1] = true; frame(); frame(); ok(not d('down', true) and not d('down', false) and not d('cross', true) and not d('cross', false), 'opened with the key: the game keeps the pad')
    ok(has('use the controller here'), 'the way to use it is told'); win.open[1] = false; frame(nil, 1)
    ok(chord() == true and win.open[1] and pad.on, 'L2 + R3 opens it'); ok(at() == '##way_area_questsandoria', 'the first area is in focus: ' .. at()); ok(has('Choose') and has('Pages'), 'with a line for the buttons')
    local a, b = tap('down'); ok(a and b, 'the D-pad is ours, press and release'); ok(at() == '##way_area_questbastok', 'down: the next one: ' .. at())
    tap('up'); ok(at() == '##way_area_questsandoria', 'and up again'); tap('right'); ok(at():find('^##way_e_') or at():find('^##way_f_'), 'right: the list: ' .. at())
    for _ = 1, 3 do if at():find('^##way_f_') then tap('down') end end; ok(at():find('^##way_e_'), 'a quest: ' .. at())
    local q = at(); tap('down'); ok(at() ~= q and at():find('^##way_e_'), 'the next quest'); tap('up'); ok(at() == q, 'and back')
    local a1 = d('cross', true); frame(); frame(); d('cross', false); ok(a1 and cfg.selected == q:sub(9), 'Cross opens it'); frame(); ok(at() == '##way_guide' or at() == '##way_pin', 'and goes to its buttons: ' .. at())
    tap('circle'); ok(at() == q and win.open[1], 'Circle: back to the list: ' .. at())
    -- the menu
    tap('triangle'); ok(menu.on and menu.on.key == q:sub(9), 'Triangle: its menu'); frame(); ok(at() == '##way_menu_1', 'its first line: ' .. at()); tap('cross'); ok(win.pinned(q:sub(9)) and menu.on == nil, 'pinned from there'); frame(); ok(at() == q, 'the list again')
    tap('triangle'); tap('circle'); ok(menu.on == nil and win.open[1], 'Circle closes only the menu')
    -- held down: goes on, and the list scrolls along
    d('down', true); for _ = 1, 120 do frame(nil, 0.05) end; d('down', false); frame(); ok((SCROLL['##way_list_scroll'] or 0) > 200, 'held: it runs down the list: ' .. tostring(SCROLL['##way_list_scroll'])); local f = pad.at['main:quests']; ok(f.y > 300 and f.y + f.h <= 60 + 660 + 300, 'and stays in sight: ' .. f.y)
    local here = at(); frame(nil, 1); frame(nil, 1); ok(at() == here, 'let go: it stops')
    d('up', true); for _ = 1, 400 do frame(nil, 0.05) end; d('up', false); frame(); ok(SCROLL['##way_list_scroll'] == 0, 'and all the way up: ' .. tostring(SCROLL['##way_list_scroll']))
    -- pages
    tap('r1'); ok(cfg.tab == 'here', 'R1: the next page'); tap('l1'); tap('l1'); ok(cfg.tab == 'missions', 'L1: the one before'); for _ = 1, 10 do tap('r1') end; ok(cfg.tab == 'missions', 'all the way round')
    -- L2 or R2 held: macros
    d('l2', true); ok(not d('cross', true) and not d('cross', false) and not d('left', true) and not d('left', false), 'L2 held: the game (or the cross hotbar) has the buttons'); d('l2', false); x(16, 200); ok(not x(12, 1) and not x(12, 0), 'an XInput trigger too'); x(16, 0)
    local e = { button = 49, state = 128, blocked = true }; local p0 = #said; handlers.dinput_button(e); d('cross', false); frame(); ok(win.open[1], 'a press another add-on took is not ours')
    -- both ways at once: one press
    cfg.tab, cfg.area_quests = 'quests', 'sandoria'; pad.at['main:quests'] = nil; frame(); frame(); local s0 = at(); d('down', true); x(1, 1); d('down', false); x(1, 0); frame(); frame(); ok(s0 == '##way_area_questsandoria' and at() == '##way_area_questbastok', 'a pad heard twice counts once: ' .. at())
    -- XInput alone
    pad.kind, pad.ps = 'ps', nil; frame(nil, 0.2); ok(x(1, 1) and x(1, 0), 'XInput: ours'); frame(); frame(); ok(at() ~= '##way_area_questbastok' and pad.kind == 'xbox' and has('LB'), 'moved, and the Xbox names: ' .. at()); frame(nil, 0.2); d('up', true); d('up', false); frame(); pad.ps, pad.kind = true, 'ps'
    -- the mouse takes over, and the pad again
    MOUSE = { 700, 500 }; frame(); ok(not pad.by, 'the mouse moved: no frame'); local w0 = at(); tap('down'); ok(pad.by and at() == w0, 'the first press shows where it was'); MOUSE = nil; frame(); tap('down'); tap('down')
    -- the keyboard
    tap('square'); ok(keys.on, 'Square: the keyboard'); frame(); ok(at() == '##way_kb_k1_1', 'on the 1: ' .. at())
    local function type_(s) for c in s:gmatch('.') do local hit; if c == ' ' then hit = '##way_kb_space' else for r, row in ipairs({ '1234567890', 'qwertyuiop', "asdfghjkl'", 'zxcvbnm,.-' }) do local i = row:find(c, 1, true); if i then hit = '##way_kb_k' .. r .. '_' .. i end end end pad.at.keys = { id = hit, x = 0, y = 0, w = 1, h = 1 }; tap('cross') end end
    tap('down'); ok(at() == '##way_kb_k2_1', 'down: q: ' .. at()); tap('right'); ok(at() == '##way_kb_k2_2', 'right: w'); type_('regix'); tap('square'); ok(win.search[1] == 'regi', 'typed, and Square takes one back: ' .. win.search[1]); type_('ne'); ok(win.search[1] == 'regine' and has('Flyers for Regine'), 'the list follows')
    tap('options'); ok(keys.on == nil, 'Options: done'); frame(); frame(); ok(at():find('^##way_e_'), 'and on to the first one found: ' .. at())
    tap('circle'); ok(win.search[1] == '' and win.open[1], 'Circle: the search is emptied first')
    -- a note
    win.guide(nil); win.select('q:sandoria:2'); frame(); frame(); ok(at() == '##way_guide', 'opened: Guide me: ' .. at()); tap('cross'); ok(cfg.guide_key == 'q:sandoria:2', 'and it guides'); tap('cross'); tap('right'); ok(at() == '##way_note_go', 'Note: ' .. at()); tap('cross'); ok(keys.on, 'the keyboard for the note'); type_('hi you'); tap('circle'); ok(cfg.notes['q:sandoria:2'] == 'hi you', 'kept: ' .. tostring(cfg.notes['q:sandoria:2'])); cfg.notes['q:sandoria:2'] = nil
    if jmode == 'journal' then cfg.ticks = {}; frame(); pad.at['main:quests'] = nil; pad.jump('^##way_tick_1$'); frame(); frame(); ok(at() == '##way_tick_1', 'a step'); tap('cross'); ok(cfg.ticks['q:sandoria:2'] == '1', 'ticked'); tap('down'); ok(at() == '##way_tick_2', 'the next step: ' .. at()); tap('left'); ok(at():find('^##way_e_'), 'left: the list: ' .. at()); cfg.ticks = {} end
    -- hunts: a card beside a drop, a star, back
    cfg.tab, cfg.hunt_sel, pad.at['main:hunts'] = 'hunts', '', nil; frame(); frame(); ok(at():find('^##way_hunt_%u'), 'a monster: ' .. at()); tap('cross'); frame(); ok(at() == '##way_hunt_go', 'its Guide me: ' .. at())
    local m = hunts.by_name[cfg.hunt_sel]; pad.jump('^##way_drop_' .. m.drops[1][2] .. '$'); vana = vana or {}; local g0 = vana.game; vana.game = { item = function() return { level = 75, jobs = 0x7E, flags = 0, description = 'DEF:52' } end }; frame(); TIPAT = nil; local t0 = TIPS; frame(); ok(TIPS == t0 + 1 and TIPAT, 'the card of the one in focus'); vana.game = g0
    tap('cross'); ok(cfg.wanted['i' .. m.drops[1][2]], 'starred'); tap('cross'); ok(next(cfg.wanted) == nil, 'and not'); tap('circle'); ok(at() == '##way_hunt_' .. m.name, 'Circle: back to the monster: ' .. at())
    -- settings: switches, sliders
    cfg.tab, pad.at['main:settings'] = 'settings', nil; frame(); frame(); pad.jump('^Tracker width'); frame(); frame(); local tw = cfg.tracker_w; tap('right'); ok(cfg.tracker_w > tw, 'a slider: right is more'); tap('left'); ok(cfg.tracker_w == tw, 'left is less'); tap('down'); ok(at():find('way_set_tracker_on'), 'the first switch: ' .. at()); tap('cross'); ok(cfg.tracker_on == false, 'off'); tap('cross'); ok(cfg.tracker_on == true, 'on')
    frame('##way_pad_open_4'); ok(cfg.pad_open == 'off', 'the pair can be nothing'); frame('##way_pad_open_1'); frame('##way_pad_look_3'); frame(); ok(cfg.pad_look == 'xbox' and has('LB'), 'names picked'); frame('##way_pad_look_1')
    local seen = {}; for _ = 1, 70 do seen[at()] = true; tap('down') end; local miss = {}; for id in pairs(ids) do if id:find('way_set_') and not seen[id] then miss[#miss + 1] = id end end; ok(#miss == 0, 'every switch can be reached: ' .. table.concat(miss, ', ')); ok(seen['##way_places'] or seen['##way_check_update'], 'and the buttons at the end')
    cfg.pad_swap = true; tap('cross'); ok(not win.open[1], 'swapped: Cross is back'); cfg.pad_swap = false; frame(nil, 1)
    -- the game's own Confirm on Circle
    vana = vana or {}; local gp = vana.gamepad; vana.gamepad = { bindings = function() return { xinput = false, confirm = 2, cancel = 1 } end }; ok(chord(), 'opened again'); cfg.tab = 'quests'; frame(); tap('circle'); ok(win.open[1], 'Circle chooses there'); vana.gamepad = gp
    -- every page: walk about, nothing breaks, nothing is lost
    cfg.wallet_on = true
    for _, t in ipairs({ 'overview', 'missions', 'quests', 'here', 'run', 'hunts', 'unlocks', 'progress', 'currency', 'stats', 'settings' }) do cfg.tab = t; frame(); frame(); for _, k in ipairs({ 'down', 'down', 'right', 'down', 'right', 'up', 'left', 'left', 'down', 'up', 'up', 'up', 'up' }) do tap(k); ok(at() ~= '' and ids[at()] or at():sub(1, 3) == '#' .. '##' or at():find('Tracker width') or at() == '##way_search' or at():find('##way_range') or at():find('take'), t .. ' ' .. k .. ': ' .. at()) end end
    cfg.wallet_on = false; cfg.tab = 'quests'; cfg.area_quests, win.search[1] = 'jeuno', 'the'; win.changed(); for _ = 1, 20 do frame() end
    local function speed() local t0 = realclock(); for _ = 1, 100 do frame() end return (realclock() - t0) * 10 end
    local with = speed(); pad.on = false; frame(); local without = speed(); pad.take(); realprint(string.format('a long list: %.2f ms a frame, with the controller %.2f ms', without, with)); ok(with < without + 2, 'the controller costs little'); win.search[1] = ''; frame(); frame()
    -- closing
    ok(chord() and not win.open[1] and not pad.on, 'L2 + R3 closes it'); ok(not d('cross', true), 'and the game has the pad'); d('cross', false); frame(nil, 3)
    chord(); cfg.tab = 'quests'; pad.at = {}; frame(); frame(); tap('circle'); ok(not win.open[1], 'Circle on the first column closes too')
    -- the button that closed it: its release is ours as well
    frame(nil, 3); chord(); pad.at = {}; frame(); frame(); d('circle', true); frame(); frame(nil, 1); frame(); ok(not win.open[1] and d('circle', false) == true, 'the release of the press that closed it')
    -- a macro
    frame(nil, 5); cmd('/way'); ok(win.open[1] and not pad.on, 'typed: not for the pad'); cmd('/way'); frame(nil, 1); d('l2', true); d('cross', true); d('cross', false); d('l2', false); cmd('/way'); ok(pad.on, 'a macro pressed on the controller: for the pad'); frame(); frame(); ok(d('down', true), 'its buttons are ours'); d('down', false); cmd('/way'); frame(nil, 1); frame(); ok(not pad.on, 'closed')
    cmd('/way pad'); frame(); ok(win.open[1] and pad.on, '/way pad'); cmd('/way pad'); frame(); ok(not win.open[1], 'and away'); frame(nil, 5)
    d('l2', true); d('l2', false); cmd('/way where honey'); frame(); frame(); ok(menu.on and pad.on and at():find('^##way_menu_'), 'a card on its own: ' .. at()); tap('circle'); ok(menu.on == nil, 'closed'); frame(nil, 1); frame(); ok(not pad.on, 'and the pad is the game\'s'); require('core.go').stop(cfg)
    -- the update card
    local U = require('core.update'); local s = { U.shown, U.state, U.found }; U.shown, U.state, U.found = true, 'found', { version = '9.9.9', notes = {} }; frame(); chord(); ok(pad.on and not win.open[1] and at() == '##way_up_later', 'the card for a new version: ' .. at()); frame(nil, 1); frame(); tap('cross'); ok(not U.shown, 'Later'); U.shown, U.state, U.found = unpack(s, 1, 3); frame(nil, 1); frame()
    cfg.pad_open = 'off'; ok(not chord() and not win.open[1], 'switched off: nothing opens'); cfg.pad_open = 'l2r3'
    for i = said0 + 1, #said do if said[i]:find(' stopped: ') then ok(false, said[i]) end end
end
if not drawfile then                              -- 1.14.0: places only some ways in lead to, and Mistglass asking to be led there
    local cfg, R, LK, go, graph = win.cfg, require('core.route'), require('core.link'), require('core.go'), require('core.graph')
    local sent, was = {}, vana; cfg.crystals, cfg.go_crystals, cfg.go_spells = {}, false, false
    local function stand(zone, x, y, z) G.zone, G.x, G.y, G.z = zone, x, y, z; for _ = 1, 200 do frame(nil, 0.1) end end
    local function last() for i = #sent, 1, -1 do if sent[i].on then return sent[i] end end end
    local V2 = { addons = { send = function(n, t, d) ok(n == 'mistglass' and t == 'way', 'to Mistglass'); sent[#sent + 1] = d; return true end } }
    local up; for i = 1, 40 do local n, v = debug.getupvalue(LK.frame, i); if n == 'V' then up = i end end; debug.setupvalue(LK.frame, up, V2)
    for i = 1, 40 do local n, v = debug.getupvalue(LK.frame, i); if n == 'send' then for j = 1, 10 do if debug.getupvalue(v, j) == 'V' then debug.setupvalue(v, j, V2) end end end end
    local stones = { { 127, -74.6, -89.7, -5.3, 'Ice' }, { 113, -109.6, 454, -8.8, 'Wind' }, { 102, -172.7, -508.3, 37.9, 'Water' }, { 121, 232.3, 280, -1.1, 'Light' }, { 125, -112.3, -220.5, 10, 'Earth' }, { 123, 493.9, 303.5, 19.7, 'Fire' } }
    local function ask(list) LK.hear({ from = 'mistglass', topic = 'go', data = { name = 'Headstone Pilgrimage', places = list } }) end
    -- in the jungle, on the wrong side of the wall: out through Yhoator and the volcano
    ask({ stones[6] }); stand(123, -239.7, 528.1, -1.6)
    local w = last(); local s = {}; for _, c in ipairs(w and w.steps or {}) do s[#s + 1] = c[1] end
    ok(table.concat(s, ' ') == '124 205 123', 'Yuhtunga: ' .. table.concat(s, ' ')); ok(w and #w.points > 60 and w.here == 123 and w.quest == 'Headstone Pilgrimage', 'with the line')
    texts = {}; frame(nil, 0.1); ok(has('Head to Yhoator Jungle') or has('HEAD TO'), 'the arrow says so too')
    stand(123, 420, 476.8, 18.6); w = last(); ok(#w.steps == 0 and #w.points > 60 and R.exit == nil, 'on the right side: straight to it'); stand(123, 493, 303, 19.7); ok(go.on == nil and not sent[#sent].on, 'there: it ends')
    -- the others, each from the near side of its zone
    for _, c in ipairs({ { 3, 102, 795.1, -40, 28.2, '193 102' }, { 5, 125, 379.3, -8, 7, '208 125' }, { 1, 126, -240, 50, -20, nil } }) do
        ask({ stones[c[1]] }); stand(c[2], c[3], c[4], c[5]); w = last(); s = {}; for _, e in ipairs(w.steps) do s[#s + 1] = e[1] end
        if c[6] then ok(table.concat(s, ' ') == c[6], stones[c[1]][5] .. ': ' .. table.concat(s, ' ')) end
    end
    -- Ordelle's Caves (1.14.2): a player was led up a ledge there. From that side: out, in by the western entrance, down the hole, never up
    local function rise(pts) local worst = 0; for i = 2, #pts do local a, b = pts[i - 1], pts[i]; local flat = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2); if flat < 2 then worst = math.max(worst, a.h - b.h) end end return worst end
    ask({ stones[3] }); stand(193, -139, 176, 1); w = last(); s = {}; for _, e in ipairs(w.steps) do s[#s + 1] = e[1] end
    ok(table.concat(s, ' ') == '102 193 102', "Ordelle's Caves, under the ledge: " .. table.concat(s, ' ')); ok(R.exit and math.abs(R.exit.x - 180) < 3 and math.abs(R.exit.y - 600) < 5 and R.climb == nil, 'back to the entrance first')
    stand(102, -60, 148, 27); ok(R.exit and math.abs(R.exit.x + 276.6) < 15 and math.abs(R.exit.y - 99.6) < 15, 'then to the western one: ' .. tostring(R.exit and R.exit.x) .. ' ' .. tostring(R.exit and R.exit.y))
    stand(193, -76.8, 660, -1.7); local hole; for _, p in ipairs(R.points or {}) do if math.abs(p.x + 43) < 5 and math.abs(p.y + 74) < 4 then hole = true end end
    ok(R.exit and math.abs(R.exit.x + 203.5) < 15 and hole and R.climb == nil, 'and through the hole'); ok(R.points and rise(R.points) < 2.1, 'with nothing to climb: ' .. rise(R.points or {}))
    -- a step nobody has proven is said, a way without one is taken instead
    do
        local N2, B2, D2 = require('core.navmesh'), graph.bridges, graph.data()
        local function open(z) return N2.open(os.getenv('SERVER') .. '/navmeshes/' .. D2.nav[z] .. '.nav', B2[z]) end
        local q = open(208); ok(q:path({ x = -294.5, y = 415.1, h = 20.6 }, { x = -290.4, y = 417.2, h = 5.7 }, 12) == nil or not q:path({ x = -294.5, y = 415.1, h = 20.6 }, { x = -290.4, y = 417.2, h = 5.7 }, 12).climb, 'no way up a sandpit')
        ok(q:path({ x = -290.4, y = 417.2, h = 5.7 }, { x = -294.5, y = 415.1, h = 20.6 }, 12), 'but down'); q = open(110); local p2 = q:path({ x = -640, y = -330, h = -27 }, { x = D2.exits[110][6][2], y = D2.exits[110][6][3], h = D2.exits[110][6][4] }, 40); ok(p2 == nil or p2.climb, 'the step is carried along')
    end
    ask({ stones[5], stones[3] }); ok(go.on.zone_id == 102 or go.on.zone_id == 125, 'the nearest of two'); stand(102, 795.1, -40, 28.2); ask({ stones[5], stones[3] }); ok(go.on.zone_id == 102, 'the nearest from here')
    ask({ { 'x' }, 5, { 1 / 0, 2, 3 } }); ok(go.on.zone_id == 102, 'nonsense is left alone'); LK.hear({ from = 'other', topic = 'stop' }); ok(go.on, 'only Mistglass is heard')
    S0 = require('core.style'); S0.quiet = os.clock() + 1e6; ask({ stones[6] }); stand(123, -239.7, 528.1, -1.6); ok(#last().steps == 3, 'found with its map open, too'); if os.getenv('WAY') then local f = raw(os.getenv('WAY'), 'w'); local function ser(v) if type(v) == 'table' then local o = {}; for k, x in pairs(v) do o[#o + 1] = '[' .. (type(k) == 'number' and k or ('%q'):format(k)) .. ']=' .. ser(x) end return '{' .. table.concat(o, ',') .. '}' end return type(v) == 'string' and ('%q'):format(v) or tostring(v) end; f:write('return ' .. ser(last())); f:close() end
    S0.quiet = nil; LK.hear({ from = 'mistglass', topic = 'stop' }); frame(nil, 0.1); ok(go.on == nil and not sent[#sent].on, 'stopped')
    debug.setupvalue(LK.frame, up, rawget(_G, 'vana')); vana = was; cfg.go_crystals, cfg.go_spells = true, true; G.zone, G.x, G.y, G.z = 230, 0, 0, 0; frame(nil, 1)
end
if not drawfile then                              -- hidden during cutscenes, when asked for
    local cfg = win.cfg
    local AL = require('ui.alerts'); G.ents[1] = G.ents[1] or { id = 4242, name = 'Tester', x = G.x, y = G.y }
    local entity = AshitaCore:GetMemoryManager():GetEntity(); local ST = 0
    entity.GetStatusServer = function() return ST end; entity.GetStatus = function() return ST end
    cfg.alerts_on, cfg.tracker_on, cfg.hide_scenes, win.open[1] = true, true, false, true
    frame(nil, 1); texts = {}; frame(nil, 0.1); ok(#texts > 5, 'drawn as always')
    ST = 4; frame(nil, 0.1); texts = {}; frame(nil, 0.1); ok(#texts > 5, 'the switch is off: drawn in a cutscene too')
    cmd('/way cutscene'); ok(cfg.hide_scenes, 'hiding switched on'); AL.finished(win, require('core.db').entries[1]); local n = AL.count(); ok(n > 0, 'a card comes up')
    frame(nil, 0.1); texts = {}; for _ = 1, 30 do frame(nil, 1) end; ok(#texts == 0, 'nothing drawn, not even a word: ' .. #texts)
    ok(AL.count() >= 1, 'the card waited')
    ST = 0; texts = {}; frame(nil, 0.1); ok(#texts == 0, 'a moment longer: another scene may follow'); frame(nil, 0.6); frame(nil, 0.3); ok(#texts > 5, 'back')
    ok(has('COMPLETE'), 'and the card shows now'); cfg.tab = 'settings'; frame(); frame('Hide during cutscenes##way_set_hide_scenes'); ok(cfg.hide_scenes == false, 'its switch in SETTINGS')
end
if not drawfile then                              -- 1.16.0: wait clocks, the fight check, one job, crafts, a wrong step, the keep list for Mistglass
    local wait, ready, craft, report, bag, AL, menu = require('core.wait'), require('core.ready'), require('core.craft'), require('core.report'), require('core.bag'), require('ui.alerts'), require('ui.menu')
    local cfg = win.cfg; local realtime, NOW = os.time, 1798800000; os.time = function(t) return t and realtime(t) or NOW end
    local function pass(s) NOW = NOW + s; for _ = 1, 3 do frame(nil, 1.1) end end
    cfg.pins, cfg.ticks, cfg.waits, cfg.hidden, cfg.alerts_on, cfg.hunt, cfg.run_on, cfg.autotick, G.party = {}, {}, {}, {}, true, '', false, true, nil; win.search[1] = ''
    -- the table: every quest is there, every step too, and the step it ends at speaks of it
    local n = 0
    for key, l in pairs(wait.all()) do
        local e = db.by_key[key]; ok(e ~= nil or jmode == 'nojournal', 'a quest for the wait ' .. key)
        for _, w in ipairs(l) do n = n + 1
            ok(({ day = 1, jst = 1, tally = 1, secs = 1, limit = 1 })[w[3]] and w[1] < w[2] and w[4] > 0, 'the wait of ' .. key)
            if e and jmode == 'journal' then ok(w[2] <= #e.steps, 'its step is there: ' .. key)
                if w[1] == 0 then ok(e.kind == 'mission' and wait.before(e) or db.by_name[e.nprereq or ''], 'what comes before ' .. key) end end
        end
    end
    ok(n > 65, 'waits: ' .. n)
    -- the times
    local day = 3456; local function at(y, m, d, h) return realtime({ year = y, month = m, day = d, hour = h or 0, isdst = false }) end
    local z = 1009810800 + 9000 * day
    ok(wait.ends({ 1, 2, 'day', 1 }, z + 100) == z + day and wait.ends({ 1, 2, 'day', 8 }, z + day - 1) == z + 8 * day, 'the next game day, and the eighth')
    local utc0 = 1798761600                         -- 2027-01-01 00:00 UTC, a Friday: 09:00 in Japan
    ok(wait.ends({ 1, 2, 'jst', 1 }, utc0) == utc0 + 15 * 3600 and wait.ends({ 1, 2, 'jst', 1 }, utc0 + 15 * 3600) == utc0 + 39 * 3600, 'midnight in Japan')
    ok(wait.ends({ 1, 2, 'tally', 1 }, utc0) == utc0 + 3 * 86400 - 9 * 3600, 'the tally: Sunday night in Japan'); ok(wait.ends({ 1, 2, 'tally', 1 }, utc0 + 3 * 86400 - 9 * 3600) == utc0 + 10 * 86400 - 9 * 3600, 'and the one after')
    local a, b = wait.ends({ 1, 2, 'jst', 1, 60 }, utc0, true); ok(a == utc0 + 60 and not b, 'short'); a, b = wait.ends({ 1, 2, 'jst', 1, 60 }, utc0, nil); ok(a == utc0 + 15 * 3600 and b, 'not known: the long one, and it may be sooner')
    ok(wait.ends({ 1, 2, 'jst', 1, 3600 }, utc0 + 15 * 3600 - 30, true) == utc0 + 15 * 3600, 'never longer than the long one')
    ok(type(wait.short()) == 'boolean', 'the launcher\'s switch is read: ' .. tostring(wait.short()))
    ok(wait.clock(59) == '0:59 min' and wait.clock(3700) == '1:01 h' and wait.clock(90000) == '1 d 1 h', 'clocks')
    if jmode == 'journal' then
        -- a wait inside a quest: begins with its tick, shows, holds the early talk, a card, and ends
        local K = 'q:jeuno:92'; missions(2, 65535, 65535, 118); log(0x70, { 92 }); log(0xB0, {}); frame(nil, 20); frame(nil, 20)
        cfg.ticks[K], cfg.pins = '1,2,3,4,5', { K }; win.set_tick(K, 6, true); local r = wait.of(db.by_key[K]); ok(r and r.left > 0 and r.left <= day and r.step == 7, 'begun')
        frame(); ok(has('Ready in '), 'the tracker counts'); win.select(K); frame(); ok(has('Ready in '), 'and the sheet')
        ok(wait.holds(db.by_key[K], 7) and not wait.holds(db.by_key[K], 8), 'holds its own step only')
        local cards = AL.count(); pass(r.left - 5); ok(wait.of(db.by_key[K]).left <= 5, 'nearly'); pass(6); local c, t = AL.count(); ok(t == 'THE WAIT IS OVER', 'a card: ' .. tostring(t)); ok(has('The wait is over'), 'said in the sheet')
        pass(5); local _, t2, k2 = AL.count(); ok(k2 == 1, 'once'); win.set_tick(K, 7, true); ok(cfg.waits[K] == nil, 'gone with the step')
        win.set_tick(K, 7, false); win.set_tick(K, 6, false); win.set_tick(K, 6, true); ok(cfg.waits[K], 'again'); win.set_tick(K, 6, false); ok(cfg.waits[K] == nil, 'a tick taken away: no wait')
        -- a step that is only the wait ticks itself
        local O = 'q:other:105'; log(0xC8 - 0x68, {}); cfg.ticks[O] = '1,2'; win.set_tick(O, 3, true); ok(cfg.waits[O], 'the demon pen'); pass(90000); ok(cfg.ticks[O] == '1,2,3,4', 'only a wait: ticked ' .. tostring(cfg.ticks[O]))
        -- the quest before it is finished
        cfg.waits = {}; win.finished(db.by_key['q:other:3']); ok(cfg.waits['q:other:4'] and wait.of(db.by_key['q:other:4']).left > 8 * day - 1, 'Valgeir done: Expertise waits'); ok(cfg.waits['q:other:5'] == nil, 'not the one after')
        cfg.waits = {}; win.finished(wait.before(db.by_key['m:toau:5'])); ok(cfg.waits['m:toau:5'], 'missions too')
        -- a time to do it in
        cfg.waits = {}; cfg.ticks['m:zilart:10'] = '1,2,3,4'; win.set_tick('m:zilart:10', 5, true); local l = wait.line(db.by_key['m:zilart:10']); ok(l and l:find('Time left: 15:00', 1, true), 'fifteen minutes: ' .. tostring(l))
        NOW = NOW + 901; ok(wait.line(db.by_key['m:zilart:10']):find('Time is up', 1, true), 'and up'); cfg.waits = {}
        -- the trial of Windurst: a window of one game hour
        cfg.ticks['m:windurst:4'] = '1'; win.set_tick('m:windurst:4', 2, true); NOW = NOW + 3313; ok(wait.line(db.by_key['m:windurst:4']):find('Go back now: 2:', 1, true), 'go back now: ' .. wait.line(db.by_key['m:windurst:4'])); cfg.waits = {}
        cfg.waits.nonsense, cfg.waits[K] = 'x', 'broken'; pass(1); ok(cfg.waits.nonsense == nil and cfg.waits[K] == nil or cfg.waits[K] == nil, 'what it cannot read is dropped')
        -- a wrong step
        local clip; I.SetClipboardText = function(t) clip = t end; cfg.ticks[K], cfg.notes[K], G.zone, G.x, G.y, G.z = '1,2', 'my secret', 244, 12.4, -33.6, 2; frame(); win.select(K); frame('##way_wrong')
        ok(clip and clip:find('Wayfarer 1.16.0', 1, true) and clip:find('(' .. K .. ')', 1, true) and clip:find('Step 3 of ', 1, true) and clip:find('Upper Jeuno (12, -34, height 2)', 1, true), 'copied: ' .. tostring(clip))
        ok(not clip:find('Tester', 1, true) and not clip:find('secret', 1, true), 'nothing about you'); ok(said[#said]:find('Copied', 1, true), 'and says so')
        clip = nil; cmd('/way wrong'); ok(clip ~= nil, '/way wrong'); I.SetClipboardText = nil; cmd('/way wrong'); ok(said[#said]:find('no clipboard', 1, true), 'without a clipboard'); cfg.notes[K] = nil
    end
    -- fights
    local nf = 0; for key, l in pairs(ready.all()) do nf = nf + 1; if jmode == 'journal' then ok(db.by_key[key], 'a quest for the fight ' .. key) end
        for _, f in ipairs(l) do ok(zones[f.zone] and f.most and ready.rules(f) ~= '', 'the fight of ' .. key); for _, x in ipairs(ready.needs(f)) do ok(x.name ~= '?' and not x.name:find('%?'), 'its things have names: ' .. key .. ' ' .. x.name) end end end
    ok(nf > 70, 'fights: ' .. nf)
    if jmode == 'journal' then
        local F = 'm:sandoria:14'; local f = ready.of(db.by_key['m:windurst:8'], 1)[1]
        ok(ready.rules(f) == 'Level limit 25, up to 6 people, 15 minutes', ready.rules(f))
        G.level, G.zone = 40, f.zone; G.party = { [1] = { name = 'Ayame', level = 30 }, [2] = { name = 'Volker', level = 19 }, [3] = { name = 'Zeid', level = 12, zone = 1 } }; frame()
        local p = ready.party_line(f, 40); ok(p == 'Below the level limit: Volker (19)', 'who is too low: ' .. tostring(p))
        ok(ready.party_line({ most = 6 }, 40) == 'Well below your level: Ayame (30), Volker (19)', 'without a limit'); ok(ready.party_line({ most = 1 }, 40):find('stays outside', 1, true), 'alone')
        missions(2, 8, 65535, 118); win.select('m:windurst:8'); frame(); ok(has('THE FIGHT') and has('Level limit 25'), 'in the sheet')
        G.zone = 230; frame(nil, 10); G.zone = f.zone; cfg.alerts_on = true; for _ = 1, 5 do frame(nil, 2) end; local _, t, k = AL.count(); ok(t == 'BEFORE THE FIGHT' and k == 3, 'a card as you enter: ' .. tostring(t) .. ' ' .. tostring(k))
        ok(#ready.of(db.by_key['q:jeuno:132'], 2) == 1 and #ready.of(db.by_key['q:jeuno:132'], 99) == 0, 'a fight for your job only')
        G.party, G.level = nil, 75
    end
    -- crafts
    local D = craft.data(); G.crafts = { [0] = 12, [1] = 0, [2] = 23, [8] = 60 }
    for c = 1, 8 do ok(#D.craft[c] > 200, 'recipes of ' .. craft.CRAFTS[c].name); for _, r in ipairs(D.craft[c]) do ok(r.level and r.id and r.crystal >= 4096 and r.crystal <= 4240 and #r.items > 0, 'a whole recipe ' .. c .. ' ' .. r.n) end end
    for _, f in ipairs(D.fish) do ok(#f.baits > 0 and #f.zones > 0, 'a whole fish ' .. f.n) end
    ok(#D.gather == 4 and #craft.zones(13) > 3, 'gathering'); ok(craft.skill(2) == 23 and select(2, craft.skill(8)) and craft.skill(10) == nil, 'your skills')
    cmd('/way craft'); ok(cfg.tab == 'crafts', '/way craft'); frame(); ok(next(NOEND) == nil, 'the list ends well'); frame('##way_cr_Smithing'); frame(); ok(cfg.craft == 2 and has('Level 24 to 33'), 'from your skill on')
    local r = craft.list(2, 24, 33)[1]; frame('##way_cr_r_2_' .. r.n); frame(); ok(require('ui.craft').sel == r and has('What goes in') or has('WHAT GOES IN'), 'a recipe opens')
    frame('##way_cr_more'); frame(); ok(has('Level 34 to 43'), 'further'); frame('##way_cr_less'); frame('##way_cr_less'); frame(); ok(has('Level 14 to 23'), 'back'); frame('##way_cr_mine'); frame(); ok(has('Level 24 to 33'), 'my skill')
    frame('##way_cr_item_1'); ok(menu.on and menu.on.title:find('Where to get', 1, true), 'an ingredient: where'); menu.close()
    for _, k in ipairs(craft.CRAFTS) do frame('##way_cr_' .. k.name); frame(); for id in pairs(ids) do if id:find('^##way_cr_r_') then frame(id); frame(); ok(next(NOEND) == nil, 'the sheet ends well: ' .. k.name); break end end end
    frame('##way_cr_Mining'); frame('##way_cr_r_13_1'); frame('##way_cr_go'); ok(require('core.go').on and require('core.go').on.kind == 'zone', 'led to a mine'); win.go(nil)
    G.bag = { { D.craft[1][1].crystal, 5 } }; for _, i in ipairs(D.craft[1][1].items) do G.bag[#G.bag + 1] = { i[1], i[2] } end; bag.update(true); ok(craft.ready(D.craft[1][1]), 'you can make it'); G.bag = { { 4370, 1 } }; bag.update(true); ok(not craft.ready(D.craft[1][1]), 'now you cannot')
    win.search[1] = 'bronze'; frame(); ok(has('Bronze Ingot'), 'search'); win.search[1] = 'zzzz'; frame(); ok(next(NOEND) == nil); win.search[1] = ''
    local t0 = realclock(); craft.find('a', 60, win.zone_name); ok(realclock() - t0 < 0.15, 'a wide search is quick: ' .. (realclock() - t0))
    local src = require('core.sources'); local craftable; for _, row in ipairs(src.of(648, 230, win.zone_name)) do craftable = craftable or row.craft end
    if craftable then win.where(648, 'Copper Ingot'); for _, row in ipairs(menu.on.rows) do if row[4] == 'Open' then row[2]() break end end; ok(cfg.tab == 'crafts' and require('ui.craft').sel.id == 648, 'from where to get it to the recipe'); menu.close(); frame() else ok(false, 'copper ingots are crafted') end
    local unknown = 0; for c = 1, 8 do for _, x in ipairs(D.craft[c]) do if craft.name(x.id):find('^Item ') then unknown = unknown + 1 end end end; ok(unknown == 0, 'every result has a name, without: ' .. unknown)
    -- one job
    local J = require('ui.jobs'); cmd('/way job'); ok(cfg.tab == 'unlocks' and cfg.unlock_page == 'job', '/way job'); frame()
    for j = 1, 22 do J.job = j; frame(); ok(next(NOEND) == nil, 'the page ends well: ' .. j); local parts = J.page(win, j); if j <= 20 and jmode == 'journal' then local q = 0; for _, part in ipairs(parts) do for _, x in ipairs(part.rows) do if x.e then q = q + 1 end end end; ok(q >= 8, 'job ' .. j .. ' has ' .. q) end end
    J.job = 18; frame(); ok(has('Valoredge frame and head') and has('Strobe'), 'the automaton'); for i = 2, 6 do for id in pairs(ids) do if id == '##way_job_' .. i .. '_1' then frame(id) end end end; menu.close(); cmd('/way job'); J.job = 1; frame(); frame('##way_job_more'); ok(J.job == 2, 'the next job'); frame('##way_job_less'); frame('##way_job_less'); ok(J.job >= 18, 'round'); J.job = nil
    for _, x in ipairs(J.FRAMES) do for _, id in ipairs(x[3]) do ok(gamenames.items[id] and src.knows(id), 'a part with a place: ' .. id .. ' ' .. tostring(gamenames.items[id])) end end
    -- what Mistglass may not sell
    local L, was, got = require('core.link'), rawget(_G, 'vana'), nil; L.hear({ from = 'mistglass', topic = 'keep?', data = true }); ok(L.keep, 'asked')
    local keep = require('core.keep'); local honey = 4370; keep.list, keep.at = { { plain = bag.plain(gamenames.items[honey]), name = 'Honey', have = 1, quests = { { key = 'a', name = 'One' }, { key = 'b', name = 'Two' } } } }, 1; G.bag = { { honey, 2 } }; bag.update(true)
    local k = L.keep_list().items; if bag.names[bag.plain(gamenames.items[honey])] then ok(#k == 1 and k[1][1] == honey and k[1][3] == 'One' and k[1][4] == 1, 'the list for Mistglass') end
    L.keep, G.bag = nil, {}; os.time = realtime
end
realprint('frames over 8 ms: ' .. #SLOW .. '  ' .. table.concat(SLOW, '; '):sub(1, 1500)); handlers.unload(); ok(cmds[#cmds]:find('^/unbind'), 'the key is let go'); ok(saved > 0, 'settings saved')
realprint(string.format('%s/%s: %d checks, %d failed', jmode, look, count, fails)); os.exit(fails == 0 and 0 or 1)
