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
    if p:find('%.png$') or p:find('%.jpg$') then lastpic = p end
    return raw(p, m)
end
local rawdofile = dofile; dofile = function(p) return rawdofile(fix(p)) end
package.path = dir .. '/?.lua;' .. package.path
bit = require('bit')
T = function(t) return t end
package.preload.common = function() return true end
function string:args() local o = {} for w in self:gmatch('%S+') do o[#o + 1] = w end return o end
local realclock = os.clock; SLOW = {}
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
    GetResourceManager = function() return { GetItemById = function(_, id) local n = gamenames.items[id]; return n and { Name = { n }, LogNameSingular = { gamenames.long[id] } } or nil end,
        GetString = function(_, t, id) if t == 'keyitems.names' then return gamenames.keys[id] end return zones[id] or '' end } end,
    GetMemoryManager = function() return {
        GetParty = function() return { GetMemberZone = function() return G.zone end, GetMemberTargetIndex = function() return 1 end,
            GetMemberIsActive = function(_, i) return i == 0 and 1 or 0 end, GetMemberServerId = function(_, i) return i == 0 and 4242 or 0 end, GetMemberName = function() return G.name end } end,
        GetPlayer = function() return { GetMainJobLevel = function() return G.level end, GetMainJob = function() return G.job end, GetSubJob = function() return G.sub end,
            GetSubJobLevel = function() return G.sublevel end, GetJobLevel = function(_, i) return G.jobs[i] or 0 end, HasKeyItem = function(_, i) return G.keys[i] == true end, HasSpell = function(_, i) return G.spells[i] == true end } end,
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
function dl:AddLine(a, b, c) if a[2] == b[2] or a[1] == b[1] then out('RECT', a[1], a[2], math.max(b[1], a[1] + 1), math.max(b[2], a[2] + 1), c, 0) end end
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
function I.InputTextMultiline(id, b, _, s) ids[id] = true; dl:AddRectFilled({ cx, cy }, { cx + s[1], cy + s[2] }, U({ 1, 1, 1, .05 })); dl:AddText({ cx + 6, cy + 4 }, U({ 1, 1, 1, .9 }), b[1]); cy = cy + s[2] + 4; cx = sx; if TYPE and TYPE[1] == id then b[1] = TYPE[2]; TYPE = nil; return true end return false end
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
for _, t in ipairs({ 'overview', 'missions', 'quests', 'here', 'run', 'unlocks', 'progress', 'settings' }) do frame('##way_tab_' .. t); ok(cfg.tab == t, 'tab ' .. t); if ids['##way_f_all'] then for _, f in ipairs({ 'all', 'active', 'open', 'done', 'locked' }) do frame('##way_f_' .. f) end frame('##way_f_all') end end
cfg.all_eras = true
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
    elseif os.getenv('TAB') == 'settings' then cfg.tab = 'settings' else win.select('q:sandoria:2'); cfg.area_quests = 'sandoria' end
    draw_on = true; frame(); drawf:close()
end
realprint('frames over 8 ms: ' .. #SLOW .. '  ' .. table.concat(SLOW, '; '):sub(1, 1500)); handlers.unload(); ok(cmds[#cmds]:find('^/unbind'), 'the key is let go'); ok(saved > 0, 'settings saved')
realprint(string.format('%s/%s: %d checks, %d failed', jmode, look, count, fails)); os.exit(fails == 0 and 0 or 1)
