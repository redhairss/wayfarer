addon.name    = 'chronicle'
addon.author  = 'redhairss'
addon.version = '1.1.0'
addon.desc    = 'Chronicle: your quests and missions, an on-screen tracker and alerts, and a guide to the next step.'
addon.link    = ''

--[[
Chronicle, a quest and mission journal for XI Forever Offline (GPLv3, see LICENSE)

  /chron                open or close the window (Ctrl+J does the same)
  /chron tracker        show or hide the on-screen tracker
  /chron alerts         turn the "in progress here" / "quest nearby" cards on or off
  /chron find <words>   open the window searching for <words>
  /chron guide          show or hide the quest arrow ("Guide me" on a quest picks which one it follows)
  /chron guide mark     the light and name tag over the NPC on or off
  /chron guide line     the line on the ground to walk along on or off
  /chron autotick       ticking steps by themselves (talking to the step's NPC, starting a quest, reaching a zone)
  /chron look           Mistglass's look or Chronicle's own (seen after /addon reload chronicle)
  /chron key <key|off>  the key that opens the window (^j is Ctrl+J, !j is Alt+J)
  /chron places         put the windows back where they started
  /chron reload         read the quest data again

Camp Training (the server's !camp tasks) shows at the top of the tracker; the per-kill "[Camp]" line is kept out
of chat while the tracker is on.

Quest and mission details: the Journal addon's data where Journal is installed (read in place, not copied), plus
the XI Forever server's own quest list (cdata/server_quests.lua). Progress: the game's quest log packets.
Banners: made with Krea for Chronicle. Font: TeX Gyre Adventor (GUST Font License, assets/fonts).
]]

require('common')
local imgui = require('imgui')
local settings = require('settings')

local S = require('core.style')
local db = require('core.db')
local state = require('core.state')
local window = require('ui.window')
local tracker = require('ui.tracker')
local alerts = require('ui.alerts')
local arrow = require('ui.arrow')
local autotick = require('core.autotick')
local camp = require('core.camp')

local defaults = T{
    tab = 'overview',
    filter = 'all',
    selected = '',
    pins = T{},
    ticks = T{},
    all_eras = false,
    tracker_on = true,
    look = 'mistglass',      -- or 'classic' (/chron look)
    alerts_on = true,
    alert_range = 25,
    win_w = 1080,
    win_h = 660,
    guide_on = true,
    guide_key = '',
    guide_mark = true,
    guide_line = true,       -- the line on the ground (core/route.lua)
    autotick = true,
    autotick_say = true,     -- the chat line for each step ticked by itself
    key = '^j',              -- '' for none
    progress = T{},          -- the quest log, kept between sessions (core/state.lua)
}

local cfg = nil
local dirty_at = nil
local broken = {}            -- a part that had an error rests until /chron reload (the others go on)
local last_version = -1
local zone_names = {}

local function path_of_addon()
    local p = addon.path or ''
    if p ~= '' and p:sub(-1) ~= '\\' and p:sub(-1) ~= '/' then
        p = p .. '\\'
    end
    return p
end

local function save_soon()
    dirty_at = os.clock()
end

local function use(s)
    cfg = s
    for k, v in pairs(defaults) do
        if cfg[k] == nil then
            cfg[k] = type(v) == 'table' and T{} or v           -- (a table of its own: characters don't share pins)
        end
    end
    window.cfg = cfg
    S.placed = {}
    autotick.reset()
    state.reset()
    state.from_table(cfg.progress)
end

local function say(text)
    print('\30\81[Chronicle]\30\01 ' .. text)
end

local bound = nil
local function bind_key()
    local cm = AshitaCore:GetChatManager()
    if bound then
        cm:QueueCommand(-1, '/unbind ' .. bound)
        bound = nil
    end
    if cfg.key and cfg.key ~= '' then
        bound = cfg.key
        cm:QueueCommand(-1, '/bind ' .. bound .. ' /chron')
    end
end

local function zone_name(id)
    if id == nil then
        return nil
    end
    if zone_names[id] == nil then
        local ok, n = pcall(function()
            return AshitaCore:GetResourceManager():GetString('zones.names', id)
        end)
        zone_names[id] = (ok and n and n ~= '') and n or false
    end
    return zone_names[id] or nil
end

local function read_game()
    local ctx = window.ctx
    pcall(function()
        local mm = AshitaCore:GetMemoryManager()
        local party = mm:GetParty()
        local player = mm:GetPlayer()
        ctx.level = player:GetMainJobLevel()
        ctx.zone_id = party:GetMemberZone(0)
        ctx.zone_name = zone_name(ctx.zone_id)
        local idx = party:GetMemberTargetIndex(0)
        local ent = mm:GetEntity()
        if idx and idx > 0 then
            ctx.x, ctx.y, ctx.z = ent:GetLocalPositionX(idx), ent:GetLocalPositionY(idx), ent:GetLocalPositionZ(idx)
            ctx.yaw = ent:GetLocalPositionYaw(idx)
        else
            ctx.x, ctx.y, ctx.z, ctx.yaw = nil, nil, nil, nil
        end
    end)
end

ashita.events.register('load', 'chronicle_load', function()
    S.addon_path = path_of_addon()
    use(settings.load(defaults))
    S.has_skin = require('core.skin').installed(S.addon_path)
    if S.has_skin and cfg.look ~= 'classic' then
        require('core.skin').apply(S, S.addon_path)            -- (Mistglass's glass and frames, where that addon is installed)
    end
    S.load_fonts(S.addon_path)
    db.load(S.addon_path, AshitaCore:GetInstallPath())
    db.index_names()
    db.learn_zones(function(id)
        return AshitaCore:GetResourceManager():GetString('zones.names', id)
    end)
    window.on_change = save_soon
    for _, p in ipairs(db.problems) do
        say('data: ' .. p)
    end
    if not db.journal_found then
        say('For walkthrough steps, install the Journal add-on (it needs only to be there, not loaded).')
    end
    bind_key()
end)

settings.register('settings', 'chronicle_settings', function(s)
    if s ~= nil then
        use(s)
        bind_key()
    end
end)

ashita.events.register('unload', 'chronicle_unload', function()
    if cfg then
        cfg.progress = state.to_table()
        settings.save()
    end
    if bound then
        AshitaCore:GetChatManager():QueueCommand(-1, '/unbind ' .. bound)
    end
    arrow.unload()
    S.release()
end)

ashita.events.register('packet_in', 'chronicle_packet', function(e)
    if e.id == 0x056 then
        state.on_packet(e.data_modified or e.data)
    elseif cfg and (e.id == 0x032 or e.id == 0x033 or e.id == 0x034 or e.id == 0x052) then
        pcall(autotick.packet, window, e.id, e.data_modified or e.data, say)
    end
end)

ashita.events.register('text_in', 'chronicle_text', function(e)
    if cfg == nil then
        return
    end
    local msg = e.message_modified or e.message
    if msg == nil or not msg:find('[Camp]', 1, true) then
        return
    end
    local ok, hide = pcall(camp.text_in, cfg, msg)
    if ok then
        save_soon()
        if hide then
            e.blocked = true
        end
    end
end)

ashita.events.register('command', 'chronicle_command', function(e)
    local args = e.command:args()
    if #args == 0 or (args[1]:lower() ~= '/chron' and args[1]:lower() ~= '/chronicle') then
        return
    end
    e.blocked = true
    local sub = (args[2] or ''):lower()
    if sub == '' or sub == 'show' or sub == 'toggle' then
        window.open[1] = not window.open[1]
    elseif sub == 'tracker' then
        cfg.tracker_on = not cfg.tracker_on
        say('Tracker ' .. (cfg.tracker_on and 'on.' or 'off.'))
        save_soon()
    elseif sub == 'alerts' then
        cfg.alerts_on = not cfg.alerts_on
        say('Alerts ' .. (cfg.alerts_on and 'on.' or 'off.'))
        save_soon()
    elseif sub == 'look' then
        cfg.look = (cfg.look == 'classic') and 'mistglass' or 'classic'
        settings.save()
        say('Look: ' .. cfg.look .. '. Type /addon reload chronicle to see it.')
    elseif sub == 'find' then
        window.search[1] = table.concat(args, ' ', 3)
        cfg.tab = 'quests'
        window.open[1] = true
    elseif sub == 'guide' then
        local what = (args[3] or ''):lower()
        if what == 'mark' then
            cfg.guide_mark = not cfg.guide_mark
            say('Marker over the NPC ' .. (cfg.guide_mark and 'on.' or 'off.'))
        elseif what == 'line' then
            cfg.guide_line = cfg.guide_line == false
            say('Line on the ground ' .. (cfg.guide_line and 'on.' or 'off.'))
        elseif what == 'debug' then
            arrow.debug(say)
        elseif what == 'off' or what == 'on' then
            cfg.guide_on = what == 'on'
            say('Quest arrow ' .. (cfg.guide_on and 'on.' or 'off.'))
        else
            cfg.guide_on = not cfg.guide_on
            say('Quest arrow ' .. (cfg.guide_on and 'on.' or 'off.'))
        end
        save_soon()
    elseif sub == 'autotick' then
        cfg.autotick = not cfg.autotick
        say('Ticking steps by themselves ' .. (cfg.autotick and 'on.' or 'off.'))
        save_soon()
    elseif sub == 'key' then
        local key = args[3]
        if key == nil then
            say('Key: ' .. (cfg.key ~= '' and cfg.key or 'none') .. '.  /chron key ^j is Ctrl+J, !j is Alt+J, off for none.')
        elseif not key:match('^[%^!@#+]*%w+$') then
            say('That is not a key I can use. Example: /chron key ^j')
        else
            cfg.key = key:lower() == 'off' and '' or key
            bind_key()
            save_soon()
            say(cfg.key == '' and 'No key opens the window now.' or ('The window opens with ' .. cfg.key .. '.'))
        end
    elseif sub == 'places' then
        window.reset_places()
        say('Windows put back.')
    elseif sub == 'reload' then
        broken = {}
        arrow.line_err = nil
        db.load(S.addon_path, AshitaCore:GetInstallPath())
        db.index_names()
        arrow.forget()
        say(string.format('%d quests and missions read%s.', #db.entries, db.journal_found and '' or ' (Journal data not found)'))
    else
        say('/chron  |  /chron tracker  |  /chron alerts  |  /chron guide [line|mark|debug]  |  /chron autotick  |  /chron find <words>  |  /chron key <key|off>  |  /chron places  |  /chron reload')
    end
end)

local PARTS = {
    { 'window', function() window.draw() end },
    { 'tracker', function() tracker.draw(window) end },
    { 'step ticking', function() autotick.update(window, zone_name, say) end },
    { 'arrow', function() arrow.draw(window, zone_name) end },
    { 'alerts', function() alerts.update(window); alerts.draw(window) end },
}

ashita.events.register('d3d_present', 'chronicle_present', function()
    if cfg == nil then
        return
    end
    read_game()
    if S.quiet and os.clock() < S.quiet then
        return
    end
    for _, p in ipairs(PARTS) do
        if not broken[p[1]] then
            local ok, err = pcall(p[2])
            if not ok then
                broken[p[1]] = true
                say(string.format('The %s stopped: %s', p[1], tostring(err)))
                say('/chron reload starts it again.')
                if p[1] == 'arrow' then
                    pcall(arrow.unload)
                end
            end
        end
    end
    if state.version ~= last_version then
        last_version = state.version
        if state.loaded then
            cfg.progress = state.to_table()
            save_soon()
        end
    end
    if window.size_changed then
        window.size_changed = nil
        save_soon()
    end
    if dirty_at and os.clock() - dirty_at > 3 then
        dirty_at = nil
        settings.save()
    end
end)
