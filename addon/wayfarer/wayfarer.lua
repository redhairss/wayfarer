addon.name    = 'wayfarer'
addon.author  = 'redhairss'
addon.version = '1.16.0'
addon.desc    = 'Wayfarer: your quests and missions, an on-screen tracker and alerts, and a guide to the next step.'
addon.link    = 'https://github.com/redhairss/wayfarer'

--[[
Wayfarer, a quest and mission journal for XI Forever Offline (GPLv3, see LICENSE)

  /way                open or close the window (Ctrl+J does the same)
  /way tracker        show or hide the on-screen tracker
  /way alerts         turn the "in progress here" / "quest nearby" cards on or off
  /way find <words>   open the window searching for <words>
  /way quick <min>    find a trip of short quests near you (again: end it)
  /way where <item>   who sells an item, what drops it, where it is found
  /way go <name>      the arrow to anyone, any zone or any monster (again without a name: stop)
  /way keep           the items you carry that a quest still wants
  /way craft <words>  what to craft, fish or gather at your skill, and how
  /way job            everything for your job in order: unlock, armor, weapon skills, limits
  /way wrong          copies the step you are on, to report that it is wrong
  /way run            plan your pinned quests as one trip and follow it (again: stop)
  /way reward <words> the quests that give it
  /way guide          show or hide the quest arrow ("Guide me" on a quest picks which one it follows)
  /way guide mark     the light and name tag over the NPC on or off
  /way guide line     the line on the ground to walk along on or off
  /way autotick       ticking steps by themselves (talking to the step's NPC, reaching a zone, having the items, kills)
  /way cutscene       hide everything during cutscenes and while you talk to an NPC
  /way look           Mistglass's look or Wayfarer's own (it starts again to change)
  /way key <key|off>  the key that opens the window (^j is Ctrl+J, !j is Alt+J)
  /way pad            the window with the controller, open or close (for a macro)
  /way update         look for a new version, and install it when there is one
  /way places         put the windows back where they started
  /way reload         read the quest data again

Camp Training (the server's !camp tasks) shows at the top of the tracker; the per-kill "[Camp]" line is kept out
of chat while the tracker is on.

Quest and mission details: the Journal addon's data where Journal is installed (read in place, not copied), plus
the XI Forever server's own quest list (cdata/server_quests.lua). Progress: the game's quest log packets.
Banners: made with Krea for Wayfarer. Font: TeX Gyre Adventor (GUST Font License, assets/fonts).
]]

require('common')
local imgui = require('imgui')
local settings = require('settings')

local S = require('core.style')
local db = require('core.db')
local where = require('core.where')
local state = require('core.state')
local window = require('ui.window')
local tracker = require('ui.tracker')
local alerts = require('ui.alerts')
local arrow = require('ui.arrow')
local link = require('core.link')
local menu = require('ui.menu')
local keys = require('ui.keys')
local pad = require('core.pad')
local quick = require('core.quick')
local autotick = require('core.autotick')
local camp = require('core.camp')
local bag = require('core.bag')
local needs = require('core.needs')
local fame = require('core.fame')
local graph = require('core.graph')
local plan = require('core.plan')
local suggest = require('core.suggest')
local unlocks = require('core.unlocks')
local wallet = require('core.wallet')
local stats = require('core.stats')
local miles = require('core.miles')
local update = require('core.update')
local hunts = require('core.hunts')
local sources = require('core.sources')
local go = require('core.go')
local keep = require('core.keep')
local news = require('core.news')
local wait = require('core.wait')
local ready = require('core.ready')
local report = require('core.report')

local defaults = T{
    tab = 'overview',
    filter = 'all',
    selected = '',
    pins = T{},
    parked = T{},            -- your own pins while a quick trip is on (core/quick.lua)
    trip = T{},              -- the quests of that trip
    ticks = T{},
    all_eras = false,
    tracker_on = true,
    tracker_small = false,   -- the tracker shows only the names
    tracker_fight = true,    -- only the names while you fight
    tracker_w = 320,
    pin_new = true,          -- a quest you accept goes on the tracker
    hidden = T{},            -- quests you never want to see (right-click, Hide it)
    wanted = T{},            -- starred drops of the HUNTS tab: i<item number>
    beaten = T{},            -- the monsters of the HUNTS tab you beat, and how often
    levels = T{},            -- the highest level seen of each job: j<job> (core/news.lua)
    alert_take = true,       -- a card in the Mog House: what your pinned quests need from storage
    alert_level = true,      -- a card for a new level: the quests it opens
    alert_wait = true,       -- a card when a wait is over (core/wait.lua)
    alert_ready = true,      -- a card as you enter a battlefield's area (core/ready.lua)
    waits = T{},             -- the waits running: when they end
    craft = 1,               -- the one open on the CRAFTS tab
    unpin_done = true,       -- what is finished leaves the tracker
    reopen = false,          -- started again from the SETTINGS tab: open the window there
    hide_scenes = false,     -- nothing on screen during a cutscene (the game says the same while you talk to an NPC)
    look = 'mistglass',      -- or 'classic' (/way look)
    alerts_on = true,
    alert_miles = true,      -- a card for each milestone (core/miles.lua)
    alert_range = 25,
    win_w = 1080,
    win_h = 660,
    guide_on = true,
    guide_key = '',
    hunt = '',               -- the notorious monster the arrow leads to, before the quests (core/hunts.lua)
    hunt_spot = 1,           -- which of its places, for the ones that move
    hunt_sel = '',           -- the one open on the HUNTS tab
    guide_mark = true,
    guide_line = true,       -- the line on the ground (core/route.lua)
    autotick = true,
    autotick_say = true,     -- the chat line for each step ticked by itself
    key = '^j',              -- '' for none
    pad_open = 'l2r3',       -- the two buttons that open the window with a controller (core/pad.lua), or 'off'
    pad_look = 'auto',       -- how the buttons are drawn: auto, ps, xbox, switch
    pad_swap = false,        -- choose and back the other way round than in the game
    alert_done = true,       -- the card for a finished quest
    go_ships = true,         -- the ways the guide may use (core/graph.lua)
    go_crystals = true,
    go_spells = true,
    crystals = T{},          -- the Home Points and Survival Guides you have, as the game last said
    fame = T{},              -- core/fame.lua
    steps_seen = 0,          -- the ticks fit this edition of cdata/fuller.lua (fit_ticks)
    jobs = 0,                -- the jobs open to you, one bit each (core/unlocks.lua)
    unlock_page = 'jobs',
    wallet_on = false,       -- the CURRENCY and STATS tabs may ask the server (core/wallet.lua, core/stats.lua)
    miles = T{},             -- the milestones passed, and the ones that got a card (core/miles.lua)
    miles_log = T{},
    best = T{},              -- your biggest hits: { hit, shot, ws, spell } (core/stats.lua)
    update_check = true,     -- look for a new version once you are in the game (core/update.lua)
    update_skip = '',        -- the version you do not want
    update_done = '',        -- just installed: said once after the reload
    run_on = false,          -- following the run (core/plan.lua)
    kills = T{},             -- counts for the steps that ask to defeat something
    notes = T{},
    history = T{},           -- what was finished lately: "key|time"
    progress = T{},          -- the quest log, kept between sessions (core/state.lua)
}

local cfg = nil
local dirty_at = nil
local broken = {}            -- a part that had an error rests until /way reload (the others go on)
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
    graph.cfg, fame.cfg, unlocks.cfg, sources.cfg, pad.cfg = cfg, cfg, cfg, cfg, cfg
    wait.cfg = cfg
    wait.reset()
    ready.reset()
    keep.reset()
    news.reset()
    go.on = nil
    db.notes = cfg.notes
    fame.version = (fame.version or 0) + 1
    window.version = window.version + 1
    bag.reset()
    plan.reset()
    quick.reset()
    suggest.reset()
    wallet.reset()
    stats.reset()
    S.placed = {}
    autotick.reset()
    state.reset()
    state.from_table(cfg.progress)
end

local function say(text)
    print('\30\81[Wayfarer]\30\01 ' .. text)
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
        cm:QueueCommand(-1, '/bind ' .. bound .. ' /way')
    end
end

local function set_key(key)
    cfg.key = key
    bind_key()
    save_soon()
    say(key == '' and 'No key opens the window now.' or ('The window opens with ' .. window.key_name(key) .. '.'))
end

local function restart()                      -- (for the look: it is read as the add-on starts)
    cfg.reopen = window.open[1]
    settings.save()
    AshitaCore:GetChatManager():QueueCommand(-1, '/addon reload wayfarer')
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

local function read_data()
    db.load(S.addon_path, AshitaCore:GetInstallPath())
    where.place(db, S.addon_path, zone_name)
    db.counted = nil
    db.index_names()
    needs.learn(db.entries)
    unlocks.reset()
    suggest.reset()
    plan.reset()
    quick.reset()
end

-- ticks are kept by step number: where the steps were replaced, old ticks would sit on the wrong ones (once per character)
local STEPS = 2
local function fit_ticks()
    if cfg.steps_seen ~= STEPS and db.by_key ~= nil and next(db.fuller or {}) then
        for key in pairs(db.fuller) do
            local same = (db.same or {})[key]
            if cfg.steps_seen == STEPS - 1 and same == nil then same = math.huge end      -- (this time only cdata/checked.lua is new)
            local keep = {}
            for n in tostring(type(cfg.ticks[key]) == 'string' and cfg.ticks[key] or ''):gmatch('%d+') do if tonumber(n) <= (same or 0) then keep[#keep + 1] = n end end
            cfg.ticks[key] = keep[1] and table.concat(keep, ',') or nil
        end
        cfg.steps_seen = STEPS
        save_soon()
    end
end

local function read_game()
    local ctx = window.ctx
    pcall(function()
        local mm = AshitaCore:GetMemoryManager()
        local party = mm:GetParty()
        local player = mm:GetPlayer()
        ctx.level = player:GetMainJobLevel()
        ctx.job, ctx.sub, ctx.sublevel = player:GetMainJob(), player:GetSubJob(), player:GetSubJobLevel()
        ctx.name = party:GetMemberName(0)
        ctx.zone_id = party:GetMemberZone(0)
        ctx.zone_name = zone_name(ctx.zone_id)
        local idx = party:GetMemberTargetIndex(0)
        local ent = mm:GetEntity()
        if idx and idx > 0 then
            ctx.x, ctx.y, ctx.z = ent:GetLocalPositionX(idx), ent:GetLocalPositionY(idx), ent:GetLocalPositionZ(idx)
            ctx.yaw = ent:GetLocalPositionYaw(idx)
            local ok, a, b = pcall(function() return ent:GetStatusServer(idx), ent:GetStatus(idx) end)
            ctx.scene = ok and (a == 4 or b == 4)
            if ok and (a == 1 or b == 1) then ctx.fought = os.clock() end
            ctx.fight = ctx.fought ~= nil and os.clock() - ctx.fought < 3      -- (a moment longer: the next monster often follows)
        else
            ctx.x, ctx.y, ctx.z, ctx.yaw = nil, nil, nil, nil
            ctx.scene, ctx.fight = false, false
        end
    end)
end

-- A "!" command for the server. It goes as the server's own packet for add-ons (0x1F0), which says nothing in the chat;
-- typed = true says it with /say, for a server that did not answer the packet.
local function tell_server(line, typed)
    if not typed then
        local bytes = {}
        for i = 1, math.ceil((8 + #line + 1) / 4) * 4 do bytes[i] = 0 end
        bytes[1], bytes[2], bytes[5] = 0xF0, 1 + (#bytes / 4) * 2, 1
        for i = 1, #line do bytes[8 + i] = line:byte(i) end
        local pm = AshitaCore:GetPacketManager()
        if pcall(pm.AddOutgoingPacket, pm, 0x1F0, bytes) then return end
    end
    AshitaCore:GetChatManager():QueueCommand(1, '/say ' .. line)
end

ashita.events.register('load', 'wayfarer_load', function()
    S.addon_path = path_of_addon()
    use(settings.load(defaults))
    S.has_skin = require('core.skin').installed(S.addon_path)
    if S.has_skin and cfg.look ~= 'classic' then
        require('core.skin').apply(S, S.addon_path)            -- (Mistglass's glass and frames, where that addon is installed)
    end
    S.load_fonts(S.addon_path)
    read_data()
    fit_ticks()
    db.fame = fame.check
    window.zone_name = zone_name
    window.send = tell_server
    db.learn_zones(function(id)
        return AshitaCore:GetResourceManager():GetString('zones.names', id)
    end)
    window.on_change = save_soon
    window.say = say
    window.set_key = set_key
    window.restart = restart
    link.start(window, function() return cfg and cfg.guide_on and arrow.target or nil end)
    if cfg.reopen then
        cfg.reopen, window.open[1] = false, true
        save_soon()
    end
    window.check_update = function() update.start(cfg, say, settings.save) end
    for _, p in ipairs(db.problems) do
        say('data: ' .. p)
    end
    if not db.journal_found then
        say('For walkthrough steps, install the Journal add-on (it needs only to be there, not loaded).')
    end
    bind_key()
end)

settings.register('settings', 'wayfarer_settings', function(s)
    if s ~= nil then
        use(s)
        fit_ticks()
        bind_key()
    end
end)

ashita.events.register('unload', 'wayfarer_unload', function()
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

-- what an NPC's window tells: your fame, or the Home Points and Survival Guides you have
local function learn(id, data)
    local index = id == 0x034 and data:byte(0x29) + data:byte(0x2A) * 256 or data:byte(0x09) + data:byte(0x0A) * 256
    local npc = AshitaCore:GetMemoryManager():GetEntity():GetName(index)
    local area, level = fame.packet(id, data, window.ctx.zone_id, npc)
    if area then
        say(string.format('Your fame in %s is level %d.', area.name, level))
        window.changed()
        return
    end
    local new, first = graph.packet(id, data)
    if new then
        save_soon()
        if first then
            say(first == 'home' and 'Home Points learned: the guide can use yours now.' or 'Survival Guides learned: the guide can use yours now.')
        end
    end
end

-- who and what a battle packet names
local names = {
    target = function(id)
        local n = AshitaCore:GetMemoryManager():GetEntity():GetName(id % 0x1000)
        return type(n) == 'string' and n or nil
    end,
    ws = function(id) local a = AshitaCore:GetResourceManager():GetAbilityById(id); return a and a.Name[1] end,
    spell = function(id) local a = AshitaCore:GetResourceManager():GetSpellById(id); return a and a.Name[1] end,
}
for k, fn in pairs(names) do names[k] = function(id) local ok, n = pcall(fn, id); return ok and n or nil end end

ashita.events.register('packet_in', 'wayfarer_packet', function(e)
    local data = e.data_modified or e.data
    if e.id == 0x017 and cfg then                -- the server's answers to us: read here, so no chat window ever gets them
        local which, body = data:match('%z%[WF:([CS])%]([^%z]*)')
        if which then
            pcall((which == 'C' and wallet or stats).line, body)
            e.blocked = true
        end
    elseif e.id == 0x028 and cfg then
        local ok, new = pcall(stats.packet, cfg.best, data, AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0), names)
        if ok and new then
            save_soon()
        end
    elseif e.id == 0x00A then
        pcall(news.packet, data)
    elseif e.id == 0x056 then
        state.on_packet(data)
    elseif cfg and (e.id == 0x029 or e.id == 0x032 or e.id == 0x033 or e.id == 0x034 or e.id == 0x052) then
        pcall(autotick.packet, window, e.id, data, say)
        if e.id == 0x032 or e.id == 0x034 then
            pcall(learn, e.id, data)
        end
    elseif cfg and e.id == 0x01B then
        local ok, new = pcall(unlocks.packet, e.id, data)
        if ok and new then
            save_soon()
        end
    end
end)

ashita.events.register('text_in', 'wayfarer_text', function(e)
    if cfg == nil then
        return
    end
    local msg = e.message_modified or e.message
    if msg and (msg:find('[WF:C]', 1, true) or msg:find('!wallet', 1, true)) then
        local ok, ours = pcall(wallet.text_in, msg)
        if ok and ours then
            e.blocked = true
        end
        return
    end
    if msg and (msg:find('[WF:S]', 1, true) or msg:find('!lifestats', 1, true)) then
        local ok, ours = pcall(stats.text_in, msg)
        if ok and ours then
            e.blocked = true
        end
        return
    end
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

for name, hear in pairs({ dinput_button = pad.dinput, xinput_button = pad.xinput }) do
    ashita.events.register(name, 'wayfarer_' .. name, function(e)
        if cfg == nil then return end
        local ok, ours = pcall(hear, e)
        if ok and ours then e.blocked = true end
    end)
end

local command
ashita.events.register('command', 'wayfarer_command', function(e)
    local was, card = window.open[1], menu.on
    command(e)
    if (window.open[1] and not was or menu.on ~= nil and menu.on ~= card) and pad.recent() then pad.take() end      -- (a macro on the controller)
end)
function command(e)
    local args = e.command:args()
    if #args == 0 or (args[1]:lower() ~= '/way' and args[1]:lower() ~= '/wayfarer') then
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
        restart()
    elseif sub == 'find' then
        window.search[1], window.scope = table.concat(args, ' ', 3), 'all'
        cfg.tab = 'quests'
        window.open[1] = true
        window.changed()
    elseif sub == 'reward' then
        window.search[1], window.scope = table.concat(args, ' ', 3), 'reward'
        cfg.tab = 'quests'
        window.open[1] = true
        window.changed()
    elseif sub == 'hunt' or sub == 'hunts' then
        window.search[1] = table.concat(args, ' ', 3)
        cfg.tab = 'hunts'
        window.open[1] = true
        window.changed()
    elseif sub == 'where' then
        local words = table.concat(args, ' ', 3)
        local list = sources.find(words, 9)
        if words == '' then say('Type an item after it. Example: /way where rabbit hide')
        elseif #list == 0 then say('No shop, monster or craft I know gives "' .. words .. '".')
        elseif #list == 1 or (list[1].rank == 0 and list[2].rank ~= 0) then window.where(list[1].id, list[1].name)
        else
            local rows = {}
            for i, r in ipairs(list) do rows[i] = { r.name, function() window.where(r.id, r.name) end } end
            menu.choose('Which one?', rows)
        end
    elseif sub == 'go' then
        local words = table.concat(args, ' ', 3)
        if words == '' or words:lower() == 'stop' or words:lower() == 'off' then
            say(go.on and 'Stopped leading you to ' .. go.on.label .. '.' or 'Type a name after it. Example: /way go Rycharde')
            window.go(nil)
        else
            local list = go.find(words, window.ctx.zone_id, zone_name, 9)
            if #list == 0 then say('I know no one and no zone called "' .. words .. '".')
            elseif #list == 1 or (list[1].rank < 10 and list[2].rank >= 10) then window.go(list[1])
            else
                local rows = {}
                for i, p in ipairs(list) do rows[i] = { p.name, function() window.go(p) end, p.kind == 'zone' and 'zone' or zone_name(p.zone_id) or '?' } end
                menu.choose('Go where?', rows)
            end
        end
    elseif sub == 'keep' then
        cfg.tab, window.search[1], window.open[1] = 'run', '', true
        window.changed()
    elseif sub == 'craft' or sub == 'crafts' then
        window.search[1] = table.concat(args, ' ', 3)
        cfg.tab, window.open[1] = 'crafts', true
        window.changed()
    elseif sub == 'job' or sub == 'jobs' then
        cfg.tab, cfg.unlock_page, window.search[1], window.open[1] = 'unlocks', 'job', '', true
        window.changed()
    elseif sub == 'wrong' or sub == 'report' then
        report.copy(window)
    elseif sub == 'run' then
        if #cfg.pins == 0 then
            say('Pin some quests first: right-click one in the QUESTS tab.')
        else
            cfg.run_on = not cfg.run_on
            if cfg.run_on then
                cfg.guide_on, cfg.hunt = true, ''
                plan.start(window, zone_name)
            end
            say(cfg.run_on and 'Following your run: the arrow goes to each stop in turn.' or 'Stopped following the run.')
            window.changed()
        end
    elseif sub == 'quick' then
        if quick.on(cfg) then
            quick.stop(window)
            say('Quick trip ended. Your own pins are back.')
        else
            quick.start(window, math.max(5, math.min(120, math.floor(tonumber(args[3]) or 15))), zone_name)
            cfg.tab, window.search[1], window.open[1] = 'run', '', true
            window.changed()
        end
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
    elseif sub == 'pad' or sub == 'controller' then
        pad.hooks.toggle()
    elseif sub == 'cutscene' or sub == 'cutscenes' then
        cfg.hide_scenes = not cfg.hide_scenes
        say('Hiding during cutscenes and NPC talk ' .. (cfg.hide_scenes and 'on.' or 'off.'))
        save_soon()
    elseif sub == 'key' then
        local key = args[3]
        if key == nil then
            say('Key: ' .. (cfg.key ~= '' and cfg.key or 'none') .. '.  /way key ^j is Ctrl+J, !j is Alt+J, off for none.')
        elseif not key:match('^[%^!@#+]*%w+$') then
            say('That is not a key I can use. Example: /way key ^j')
        else
            set_key(key:lower() == 'off' and '' or key)
        end
    elseif sub == 'update' then
        update.start(cfg, say, settings.save)
    elseif sub == 'places' then
        window.reset_places()
        say('Windows put back.')
    elseif sub == 'reload' then
        broken = {}
        arrow.line_err = nil
        read_data()
        arrow.forget()
        say(string.format('%d quests and missions read%s.', #db.entries, db.journal_found and '' or ' (Journal data not found)'))
    else
        if sub ~= 'help' then say('There is no /way ' .. sub .. '. These work:') end
        for _, line in ipairs({
            '/way opens the window. /way find WORDS searches, /way reward WORDS looks in the rewards.',
            '/way hunt WORDS finds a notorious monster you call with an item, by its name or its gear.',
            '/way where ITEM tells who sells it and what drops it. /way go NAME leads you to anyone, any zone or monster.',
            '/way keep lists what you carry that a quest still wants, so you do not sell it.',
            '/way craft WORDS tells how to make or catch something, /way craft alone what raises your skill. /way job is all about your job.',
            '/way wrong copies the step you are on, to report that it is wrong.',
            '/way run plans your pinned quests as one trip. /way quick 15 finds a trip of 15 minutes, again ends it.',
            'On or off: /way tracker, alerts, guide, guide mark, guide line, autotick, cutscene',
            '/way pad opens the window for the controller (for a macro; ' .. pad.open_name() .. ' does the same).',
            '/way key ^j sets the key (^ is Ctrl, ! is Alt), /way key off takes it away.',
            '/way look, /way places (windows back), /way update, /way reload' }) do say(line) end
    end
end


-- in a cutscene, and a moment after it (one often follows another)
local scene_at = nil
local function in_scene()
    if not cfg.hide_scenes then scene_at = nil; return false end
    local now = os.clock()
    if window.ctx.scene then scene_at = now end
    return scene_at ~= nil and now - scene_at < 0.5
end

-- the third word: it draws, so it waits for the end of a cutscene when that is asked for
local PARTS = {
    { 'item reading', function() bag.update() end },
    { 'quick trip', function() quick.update(window) end },
    { 'keep list', function() if window.open[1] and cfg.tab == 'run' or link.keep then keep.update(window) end end },
    { 'run planner', function() plan.update(window, zone_name) end },
    { 'window', function() window.draw() end, true },
    { 'tracker', function() tracker.draw(window) end, true },
    { 'step ticking', function() autotick.update(window, zone_name, say) end },
    { 'menu', function() menu.draw(window) end, true },
    { 'keyboard', function() keys.draw() end, true },
    { 'arrow', function() arrow.draw(window, zone_name) end, true },
    { 'news', function() news.update(window, alerts.card) end },
    { 'wait clock', function() wait.update(window, alerts.card) end },
    { 'fight check', function() ready.update(window, alerts.card) end },
    { 'alerts', function() alerts.update(window); alerts.draw(window) end, true },
    { 'updater', function()
        update.background(cfg, state.loaded, say, settings.save)
        if not in_scene() then update.draw(cfg, say, settings.save) end
    end },
    { 'milestones', function()
        if state.loaded and cfg.alert_miles ~= false then stats.background(cfg, tell_server) end
        if not stats.fresh then return end
        stats.fresh = false
        local new, first = miles.check(cfg)
        if #new > 0 then alerts.milestone(window, new) end
        if #new > 0 or first then save_soon() end
    end },
}

ashita.events.register('d3d_present', 'wayfarer_present', function()
    if cfg == nil then
        return
    end
    read_game()
    if S.quiet and os.clock() < S.quiet then
        link.frame(true)
        return
    end
    pad.frame()                                                  -- (what the controller pressed since the last frame)
    if S.follow then S.follow() end                              -- (the skin picked in Mistglass)
    local scene = in_scene()
    alerts.wait(scene)
    for _, p in ipairs(PARTS) do
        if not broken[p[1]] and not (scene and p[3]) then
            local ok, err = pcall(p[2])
            if not ok then
                broken[p[1]] = true
                say(string.format('The %s stopped: %s', p[1], tostring(err)))
                say('/way reload starts it again.')
                if p[1] == 'arrow' then
                    pcall(arrow.unload)
                end
            end
        end
    end
    link.frame(false)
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
