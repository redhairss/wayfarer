--[[
Wayfarer - core/update.lua
New versions (the same way Mistglass does it): looks for one on GitHub, says so in a card, and installs it when you say yes.
Only the files that changed are fetched. Each is checked (SHA-256) before anything of yours is touched, and if a file
can't be written the old ones go back. files.json lists what this version holds; the same list comes with each release.
This needs VanaCore; it is in a file of its own because VanaCore tells an add-on's kind by its main file.
]]

local bit = require('bit')
local imgui = require('core.pad').imgui                       -- (ImGui, and the controller walks over it)
local S = require('core.style')
local U = { state = 'idle', shown = false, note = '', part = 0 }
local LIST = 'https://github.com/redhairss/wayfarer/releases/latest/download/files.json'
local FILES = 'https://raw.githubusercontent.com/redhairss/wayfarer/v%s/addon/wayfarer/%s'
local PAGE = 'github.com/redhairss/wayfarer/releases'

local band, bxor, rol, ror, rshift, bnot, tobit = bit.band, bit.bxor, bit.rol, bit.ror, bit.rshift, bit.bnot, bit.tobit
local K, H0 = {}, {}
do                                              -- SHA-256's constants: the first primes' roots
    local n, p = 0, 2
    local function frac(v) return tobit(math.floor((v - math.floor(v)) * 4294967296)) end
    local function cube(v)                      -- (v ^ (1/3) alone is a digit short for some)
        local r = v ^ (1 / 3)
        return r - (r * r * r - v) / (3 * r * r)
    end
    while n < 64 do
        local prime = true
        for d = 2, math.floor(math.sqrt(p)) do if p % d == 0 then prime = false break end end
        if prime then n = n + 1; K[n] = frac(cube(p)); if n <= 8 then H0[n] = frac(math.sqrt(p)) end end
        p = p + 1
    end
end
function U.sha256(s)
    local len = #s
    s = s .. '\128' .. ('\0'):rep((55 - len) % 64)
    local bits, tail = len * 8, {}
    for i = 8, 1, -1 do tail[i] = string.char(bits % 256); bits = math.floor(bits / 256) end
    s = s .. table.concat(tail)
    local h, w = { unpack(H0) }, {}
    for at = 1, #s, 64 do
        for i = 1, 16 do
            local a, b, c, d = s:byte(at + i * 4 - 4, at + i * 4 - 1)
            w[i] = tobit(a * 16777216 + b * 65536 + c * 256 + d)
        end
        for i = 17, 64 do
            local x, y = w[i - 15], w[i - 2]
            w[i] = tobit(w[i - 16] + bxor(ror(x, 7), ror(x, 18), rshift(x, 3)) + w[i - 7] + bxor(ror(y, 17), ror(y, 19), rshift(y, 10)))
        end
        local a, b, c, d, e, f, g, z = unpack(h)
        for i = 1, 64 do
            local t1 = tobit(z + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) + bxor(band(e, f), band(bnot(e), g)) + K[i] + w[i])
            local t2 = tobit(bxor(ror(a, 2), ror(a, 13), ror(a, 22)) + bxor(band(a, b), band(a, c), band(b, c)))
            z, g, f, e, d, c, b, a = g, f, e, tobit(d + t1), c, b, a, tobit(t1 + t2)
        end
        h[1], h[2], h[3], h[4] = tobit(h[1] + a), tobit(h[2] + b), tobit(h[3] + c), tobit(h[4] + d)
        h[5], h[6], h[7], h[8] = tobit(h[5] + e), tobit(h[6] + f), tobit(h[7] + g), tobit(h[8] + z)
    end
    local out = {}
    for i = 1, 8 do out[i] = bit.tohex(h[i]) end
    return table.concat(out)
end

function U.newer(a, b)                          -- is version a newer than b?
    local x, y = {}, {}
    for n in tostring(a):gmatch('%d+') do x[#x + 1] = tonumber(n) end
    for n in tostring(b):gmatch('%d+') do y[#y + 1] = tonumber(n) end
    for i = 1, math.max(#x, #y) do
        if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) > (y[i] or 0) end
    end
    return false
end
-- a list is only used when all of it makes sense; a file's name can never lead out of the add-on's folder
local function safe(p) return type(p) == 'string' and #p < 200 and p:match('^[%w_][%w_./-]*$') and not p:find('..', 1, true) and not p:find('//', 1, true) and p ~= 'files.json' end
function U.valid(m)
    if type(m) ~= 'table' or type(m.version) ~= 'string' or not m.version:match('^%d+%.%d+%.%d+$') or type(m.files) ~= 'table' then return false end
    for p, f in pairs(m.files) do
        if not safe(p) or type(f) ~= 'table' or type(f[1]) ~= 'number' or type(f[2]) ~= 'string' or not f[2]:match('^%x+$') or #f[2] ~= 64 then return false end
    end
    return m.files['wayfarer.lua'] ~= nil
end

local function read(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local s = f:read('*a'); f:close()
    return s
end
local function here(p) return S.addon_path .. p:gsub('/', '\\') end
local function log(t) vana.log('wayfarer update: ' .. t) end
local function decode(s) local ok, m = pcall(vana.json.decode, s or ''); return ok and U.valid(m) and m or nil end
local function why(e) return type(e) == 'table' and (e.message or e.code) or tostring(e) end

-- asked: you asked for it, so "nothing new" and a failure are said too
function U.check(data, say, asked)
    if U.state == 'checking' or U.state == 'working' or U.state == 'done' then return end
    if not (vana and vana.http and vana.async) then if asked then say('updates need VanaCore. Get the newest version from ' .. PAGE) end return end
    U.state = 'checking'
    vana.async(function ()
        local ok, res = pcall(function () return vana.http.get(LIST, { strict = true, timeout = 15, max_size = 1048576 }):await() end)
        local m = ok and decode(res.body)
        U.state = 'idle'
        if not m then
            log('could not look: ' .. (ok and 'the list makes no sense' or why(res)))
            if asked then say('could not look for a new version. Try again later, or see ' .. PAGE) end
        elseif not U.newer(m.version, addon.version) then
            if asked then say('you have the newest version (' .. addon.version .. ').') end
        elseif asked or data.update_skip ~= m.version then
            U.found, U.state, U.shown = m, 'found', true
            log(m.version .. ' is out')
            say(m.version .. ' is out. Click Update now, or type /way update')
        end
    end)
end

local function wanted(new)                      -- the files that differ from what is here, wayfarer.lua last
    local old, list, size = decode(read(here('files.json'))), {}, 0
    for p, f in pairs(new.files) do
        local same
        if old and old.version == addon.version and old.files[p] then same = old.files[p][2] == f[2] and vana.fs.exists(here(p))
        else local s = read(here(p)); same = s ~= nil and #s == f[1] and U.sha256(s) == f[2]; coroutine.sleepf(1) end
        if not same then list[#list + 1] = p; size = size + f[1] end
    end
    table.sort(list, function (a, b)            -- (cut short, the old version number is still there: it is offered again)
        if (a == 'wayfarer.lua') ~= (b == 'wayfarer.lua') then return b == 'wayfarer.lua' end
        return a < b
    end)
    return list, size, old
end

local function install(data, save)
    local new = U.found
    local list, size, old = wanted(new)
    local store = vana.paths.install .. '\\settings\\addons\\wayfarer\\update'
    if not vana.fs.create_dir(store .. '\\old') then error('no room for the download', 0) end
    local got = 0
    for i, p in ipairs(list) do                 -- all of it first: nothing of yours is touched yet
        U.note = ('Fetching %d of %d'):format(i, #list)
        local f, body = new.files[p], nil
        for try = 1, 3 do
            local ok, res = pcall(function () return vana.http.get(FILES:format(new.version, p), { strict = true, max_size = 33554432 }):await() end)
            if ok and type(res.body) == 'string' and #res.body == f[1] and U.sha256(res.body) == f[2] then body = res.body break end
            log(p .. ': ' .. (ok and 'not the file it should be' or why(res)))
            if try < 3 then coroutine.sleep(try * 2) end
        end
        if not body then error('a file could not be fetched', 0) end
        if not vana.fs.write(store .. '\\' .. i, body) then error('the download could not be saved', 0) end
        got = got + f[1]; U.part = got / math.max(1, size) * 0.9
        coroutine.sleepf(1)
    end
    U.note = 'Putting it in place'
    local done = {}
    local ok, bad = pcall(function ()
        for i, p in ipairs(list) do
            local was, body = read(here(p)), read(store .. '\\' .. i)
            if not body or #body ~= new.files[p][1] then error(p .. ': the download is gone', 0) end
            if was and not vana.fs.write(store .. '\\old\\' .. i, was) then error(p .. ': no backup', 0) end
            local dir = here(p):match('^(.*)\\')
            if not vana.fs.exists(dir) then vana.fs.create_dir(dir) end
            done[#done + 1] = { i = i, p = p, was = was ~= nil }
            local fine, reason = vana.fs.write(here(p), body)
            if not fine then error(p .. ': ' .. tostring(reason), 0) end
        end
    end)
    if not ok then
        log(tostring(bad))
        local back = true
        for n = #done, 1, -1 do
            local d = done[n]
            if d.was then local s = read(store .. '\\old\\' .. d.i); back = s ~= nil and vana.fs.write(here(d.p), s) and back
            else vana.fs.remove(here(d.p)) end
        end
        error(back and 'a file could not be written, so the old version is back' or 'some files could not be put back. Install it again from ' .. PAGE, 0)
    end
    vana.fs.write(here('files.json'), vana.json.encode(new, true))
    if old then for p in pairs(old.files) do if not new.files[p] then vana.fs.remove(here(p)) end end end   -- (only files of ours)
    for i = 1, #list do vana.fs.remove(store .. '\\' .. i); vana.fs.remove(store .. '\\old\\' .. i) end
    data.update_done = new.version; save()
    log(('%s installed, %d files'):format(new.version, #list))
end

function U.start(data, say, save)
    if U.state == 'failed' and U.found then U.state = 'found' end
    if U.state ~= 'found' then return U.check(data, say, true) end
    U.state, U.shown, U.part, U.note = 'working', true, 0, 'Looking at what changed'
    vana.async(function ()
        local ok, bad = pcall(install, data, save)
        if ok then
            U.state, U.part, U.note = 'done', 1, 'Done. Starting it again'
            coroutine.sleep(1)
            vana.chat.run('/addon reload wayfarer')
        else
            U.state, U.note = 'failed', tostring(bad)
            log('stopped: ' .. tostring(bad)); say('the update stopped: ' .. tostring(bad))
        end
    end)
end
function U.later() if U.state ~= 'working' and U.state ~= 'done' then U.shown = false end end
function U.skip(data, save) if U.found then data.update_skip = U.found.version; save() end; U.later() end

-- once, a little after you are in the game
local since, looked
function U.background(data, in_game, say, save)
    if looked or not in_game then return end
    since = since or os.clock()
    if os.clock() - since < 10 then return end
    looked = true
    local done = data.update_done or ''
    if done ~= '' then
        data.update_done = ''; save()
        if done == addon.version then say('updated to ' .. done .. '.') end
    end
    if data.update_check ~= false and vana then U.check(data, say) end
end

function U.draw(data, say, save)
    if not U.shown or not U.found then return end
    local busy = U.state == 'working' or U.state == 'done'
    local w, notes = 520, {}
    local pushed = S.font('body')
    if U.state == 'found' then
        for i, n in ipairs(type(U.found.notes) == 'table' and U.found.notes or {}) do
            if i <= 5 and type(n) == 'string' then
                local lines = S.wrap(n, w - 84)
                for j = 1, math.min(3, #lines) do
                    notes[#notes + 1] = { (j == 3 and #lines > 3) and lines[j] .. ' ...' or lines[j], j == 1 }
                end
            end
        end
    end
    local h = busy and 124 or U.state == 'failed' and 142 or 136 + #notes * 20
    local size = imgui.GetIO().DisplaySize
    local x, y = math.floor((size.x - w) / 2), math.floor(size.y * 0.27)
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always)
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
    imgui.SetNextWindowBgAlpha(0)
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,
        ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing)
    if imgui.Begin('##wayfarer_update', { true }, flags) then
        local dl = imgui.GetWindowDrawList()
        S.glass(dl, x, y, x + w, y + h, 8, 1)
        S.emblem(dl, x + 32, y + 32, 7)
        local pt = S.font('title')
        dl:AddText({ x + 48, y + 20 }, S.col(S.C.text), 'Wayfarer ' .. U.found.version)
        S.unfont(pt)
        if busy then
            dl:AddText({ x + 28, y + 54 }, S.col(S.C.dim), U.note)
            dl:AddRectFilled({ x + 28, y + 84 }, { x + w - 28, y + 94 }, S.col(S.C.line, 0.25), 4)
            dl:AddRectFilled({ x + 28, y + 84 }, { x + 28 + math.max(4, (w - 56) * U.part), y + 94 }, S.col(S.C.accent), 4)
        else
            local failed = U.state == 'failed'
            dl:AddText({ x + 28, y + 52 }, S.col(failed and S.C.active or S.C.dim), failed and 'The update stopped.' or 'A new version is out. You have ' .. addon.version .. '.')
            if failed then dl:AddText({ x + 28, y + 74 }, S.col(S.C.dim), S.fit(U.note, w - 56)) end
            for i, n in ipairs(notes) do
                if n[2] then dl:AddText({ x + 28, y + 58 + i * 20 }, S.col(S.C.text), '-') end
                dl:AddText({ x + 42, y + 58 + i * 20 }, S.col(S.C.text), n[1])
            end
            local bw, by = (w - 56 - 20) / 3, y + h - 46
            if S.button('##way_up_now', failed and 'Try again' or 'Update now', x + 28, by, S.C.accent, bw) then U.start(data, say, save) end
            if S.button('##way_up_later', 'Later', x + 38 + bw, by, S.C.accent2, bw) then U.later() end
            if S.button('##way_up_skip', 'Skip this one', x + 48 + bw * 2, by, S.C.accent2, bw) then U.skip(data, save) end
        end
    end
    imgui.End()
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(1)
    S.unfont(pushed)
end

return U
