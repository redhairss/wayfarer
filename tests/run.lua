-- Runs the whole addon with a pretend game and ImGui: luajit tests/run.lua <addon folder> [journal|nojournal] [classic|mistglass] [draw file]
-- <addon folder> must sit beside the other addons (journal, mistglass) to test with them.
local dir, jmode, look, drawfile = arg[1], arg[2] or 'journal', arg[3] or 'classic', arg[4]
local raw = io.open
local lastpic
local function fix(p) return (p:gsub('\\', '/')) end
io.open = function(p, m)
    p = fix(p)
    if jmode == 'nojournal' and p:find('/journal/') then return nil end
    if look == 'classic' and p:find('/mistglass/') then return nil end
    if p:find('%.png$') or p:find('%.jpg$') then lastpic = p end
    return raw(p, m)
end
local rawdofile = dofile; dofile = function(p) return rawdofile(fix(p)) end
package.path = dir .. '/?.lua;' .. package.path
bit = require('bit')
T = function(t) return t end
package.preload.common = function() return true end
function string:args() local o = {} for w in self:gmatch('%S+') do o[#o + 1] = w end return o end
local CLOCK = 100; os.clock = function() return CLOCK end
local said, cmds, handlers, saved = {}, {}, {}, 0
local realprint = print; print = function(s) said[#said + 1] = tostring(s) end
addon = { path = dir .. '/' }
ashita = { events = { register = function(n, _, f) handlers[n] = f end } }
local zones = {}
for line in raw(os.getenv('SERVER') .. '/sql/zone_settings.sql'):lines() do
    for id, n in line:gmatch("%((%d+),'[^']*',%d+,'(.-[^\\])'%)") do zones[tonumber(id)] = n:gsub("\\'", "'"):gsub("''", "'"):gsub('_', ' ') end
end
G = { zone = 230, level = 75, x = 0, y = 0, z = 0, ents = {} }
local ent = { GetRawEntity = function(_, i) return G.ents[i] end, GetServerId = function(_, i) return G.ents[i].id end, GetName = function(_, i) return G.ents[i].name end,
    GetLocalPositionX = function(_, i) return i == 1 and G.x or G.ents[i].x end, GetLocalPositionY = function(_, i) return i == 1 and G.y or G.ents[i].y end,
    GetLocalPositionZ = function(_, i) return i == 1 and G.z or 0 end, GetLocalPositionYaw = function() return 0 end }
AshitaCore = {
    GetInstallPath = function() return '/none/' end,
    GetChatManager = function() return { QueueCommand = function(_, _, c) cmds[#cmds + 1] = c end } end,
    GetResourceManager = function() return { GetString = function(_, _, id) return zones[id] or '' end } end,
    GetMemoryManager = function() return {
        GetParty = function() return { GetMemberZone = function() return G.zone end, GetMemberTargetIndex = function() return 1 end } end,
        GetPlayer = function() return { GetMainJobLevel = function() return G.level end } end, GetEntity = function() return ent end } end }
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
function I.BeginChild(_, s) depth.child = depth.child + 1; st[#st + 1] = { cx, cy, ww, sx, wx, s }; wx = cx; if s[1] > 0 then ww = s[1] else ww = ww - (cx - wx) end pad = { 0, 0 }; sx = cx; return true end
function I.EndChild() depth.child = depth.child - 1; local t = table.remove(st); cx, cy, ww, sx, wx = t[4], t[2] + t[6][2], t[3], t[4], t[5] end
function I.GetWindowPos() return wx, wy end
function I.GetWindowSize() return ww, wh end
function I.GetWindowDrawList() return dl end
I.GetForegroundDrawList, I.GetBackgroundDrawList = I.GetWindowDrawList, I.GetWindowDrawList
function I.GetCursorScreenPos() return cx, cy end
function I.SetCursorScreenPos(p) cx, cy = p[1], p[2] end
function I.GetCursorPosX() return cx - wx end
function I.SetCursorPosX(v) cx = wx + v end
function I.GetContentRegionAvail() return ww - (cx - wx) - pad[1], 400 end
function I.SameLine(x) if x then cx = wx + x end; cy = LASTY or cy end
function I.Dummy(s) cy = cy + s[2] + 4; cx = sx end
function I.InvisibleButton(id, s) assert(s[1] > 0 and s[2] > 0, 'empty button ' .. id); LASTY = cy; cy = cy + s[2] + 4; cx = sx; ids[id] = true; return id == CLICK end
function I.Checkbox(l, v) dl:AddRect({ cx, cy }, { cx + 18, cy + 18 }, U({ 1, 1, 1, .6 })); if v[1] then dl:AddRectFilled({ cx + 4, cy + 4 }, { cx + 14, cy + 14 }, U({ 1, .8, .4, 1 })) end
    dl:AddText({ cx + 26, cy }, U(tcol[#tcol]), (l:gsub('##.*', ''))); LASTY = cy; cy = cy + 26; cx = sx; ids[l] = true; if CLICK == l then v[1] = not v[1]; return true end return false end
function I.SliderInt(l, v, a, b) dl:AddRectFilled({ cx, cy }, { cx + 240, cy + 20 }, U({ 1, 1, 1, .12 })); dl:AddText({ cx + 110, cy }, U(tcol[#tcol]), tostring(v[1])); dl:AddText({ cx + 250, cy }, U(tcol[#tcol]), (l:gsub('##.*', ''))); cy = cy + 26; cx = sx; return false end
function I.InputTextWithHint(_, hint) dl:AddText({ cx + 12, cy + 4 }, U({ 1, 1, 1, .4 }), hint) return false end
function I.TextUnformatted(s)
    LASTY = cy
    local S = require('core.style')
    for _, l in ipairs(depth.wrap > 0 and S.wrap(s, ww - (cx - wx) - 10) or { s }) do dl:AddText({ cx, cy }, U(tcol[#tcol]), l); cy = cy + font[2] + 2 end
    cy = cy + 4; cx = sx
end
I.Text = I.TextUnformatted
function I.TextWrapped(s) assert(not s:find('%%'), 'a % in formatted text'); I.TextUnformatted(s) end
function I.GetIO() return { DisplaySize = D } end
function I.SetTooltip() end
for _, f in ipairs({ 'IsItemHovered', 'IsItemClicked', 'IsWindowHovered', 'IsMouseClicked', 'IsMouseDoubleClicked' }) do I[f] = function() return false end end
for _, f in ipairs({ 'SetNextWindowSizeConstraints', 'SetNextWindowBgAlpha' }) do I[f] = function() end end
package.loaded.imgui = I
setmetatable(_G, { __index = function(_, k) if type(k) == 'string' and k:find('^ImGui') then return k == 'ImGuiCol_Text' and 0 or 1 end end })

-- the tests
local fails, count = 0, 0
local function ok(c, what) count = count + 1; if not c then fails = fails + 1; realprint('FAIL  ' .. what) end end
local function frame(click, dt)
    CLICK, ids, texts = click, {}, {}; CLOCK = CLOCK + (dt or 0.02)
    handlers.d3d_present()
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
dofile(dir .. '/chronicle.lua')
handlers.load()
local db, st_, win, S = require('core.db'), require('core.state'), require('ui.window'), require('core.style')
local cfg = win.cfg
ok(cmds[1] == '/bind ^j /chron', 'the key is bound')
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
cmd('/chron'); ok(win.open[1], '/chron opens')
for _, t in ipairs({ 'overview', 'missions', 'quests', 'here', 'settings' }) do frame('##chron_tab_' .. t); ok(cfg.tab == t, 'tab ' .. t); for _, f in ipairs({ 'all', 'active', 'open', 'done', 'locked' }) do frame('##chron_f_' .. f) end frame('##chron_f_all') end
cfg.all_eras = true
for _, e in ipairs(db.entries) do win.select(e.key); if #e.name > 30 or e.id == nil or (_ % 9 == 0) then frame() end end
for _, e in ipairs(db.entries) do if e.steps and _ % 5 == 0 then cfg.guide_key, cfg.guide_on = e.key, true; frame() end end
ok(#said <= (jmode == 'journal' and 0 or 1) or not said[#said]:find('stopped'), 'no part stopped: ' .. tostring(said[#said]))
cfg.all_eras = false
-- pins, guide, ticks
local key = jmode == 'journal' and 'q:sandoria:2' or 'q:sandoria:2'
cfg.pins, cfg.ticks, cfg.camp = {}, {}, nil
log(0x50, { 2 }); log(0x90, {})
win.select(key); frame('##chron_pin'); ok(win.pinned(key), 'pinned by its button')
if cfg.guide_key == key then win.guide(nil) end
frame('##chron_guide'); ok(cfg.guide_key == key and cfg.guide_on, 'guide me'); frame('##chron_guide'); ok(not cfg.guide_on, 'stop guiding')
if jmode == 'journal' then cfg.autotick, cfg.ticks = false, {}; frame('##chron_tick_1'); ok(cfg.ticks[key] == '1', 'tick a step'); cfg.autotick = true end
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
-- settings page
frame('##chron_tab_settings'); frame('Tracker##chron_set_tracker_on'); ok(cfg.tracker_on == false, 'tracker off'); frame('Tracker##chron_set_tracker_on'); ok(cfg.tracker_on == true, 'tracker on')
-- key
cmds = {}; cmd('/chron key !k'); ok(cmds[1] == '/unbind ^j' and cmds[2] == '/bind !k /chron', 'key changed'); cmd('/chron key off'); ok(cfg.key == '', 'key off'); cmd('/chron key ^j')
cmd('/chron key "x;/quit"'); ok(cfg.key == '^j', 'a bad key is refused')
-- small screen
win.guide(key); cfg.pins = { key }; D = { x = 1024, y = 768 }; cmd('/chron places'); frame()
for id, w in pairs(winpos) do if id:find('Chronicle') then ok(w.pos[1] >= 0 and w.pos[2] >= 0 and w.pos[1] + w.size[1] <= 1024 and w.pos[2] < 768, id .. ' is on a small screen') end end
D = { x = 1920, y = 1080 }; cmd('/chron places'); frame()
-- one part breaks: the others go on, and nothing is switched off for good
local tr = require('ui.tracker'); local real = tr.draw; tr.draw = function() error('boom') end
frame(); ok(said[#said - 1]:find('tracker stopped', 1, true), 'the error is told'); local c0 = #said; frame(); ok(#said == c0, 'once'); ok(cfg.tracker_on and cfg.alerts_on, 'settings kept'); tr.draw = real
cmd('/chron reload'); frame(); ok(win.open[1], 'reload')
-- another character
local p = cfg.pins; onset({}); ok(win.cfg.pins ~= p and #win.cfg.pins == 0, 'another character has their own pins'); local a = win.cfg.pins; onset({}); ok(win.cfg.pins ~= a, 'and no shared table')
frame()
-- pictures
if drawf then
    onset(SAVED or {}); cfg = win.cfg; cfg.pins = { 'q:sandoria:2', 'm:cop:118', 'q:windurst:36' }; cfg.guide_key, cfg.guide_on = 'q:sandoria:2', true
    missions(2, 65535, 65535, 118); log(0x50, { 2, 4 }); log(0x60, { 36 }); log(0x90, { 0, 1, 3, 7, 9 }); G.zone = 230; G.x, G.y = 0, 0
    cfg.tracker_x, cfg.tracker_y, cfg.guide_x, cfg.guide_y, cfg.win_x, cfg.win_y = 1560, 60, 60, 60, 420, 300; S.placed = {}
    win.open[1] = true
    if os.getenv('TAB') == 'settings' then cfg.tab = 'settings' else win.select('q:sandoria:2'); cfg.area_quests = 'sandoria' end
    draw_on = true; frame(); drawf:close()
end
handlers.unload(); ok(cmds[#cmds]:find('^/unbind'), 'the key is let go'); ok(saved > 0, 'settings saved')
realprint(string.format('%s/%s: %d checks, %d failed', jmode, look, count, fails)); os.exit(fails == 0 and 0 or 1)
