--[[
Wayfarer - ui/arrow.lua
The quest arrow on the screen (a small YunaUI-style plate you can drag) and the name tag over the NPC.
A monster picked on the HUNTS tab goes first. Else it follows the quest you chose with "Guide me" (the quest's page or the tracker's arrow), else your top pinned quest.
]]

local imgui = require('imgui')
local S = require('core.style')
local db = require('core.db')
local state = require('core.state')
local guide = require('core.guide')
local route = require('core.route')
local plan = require('core.plan')
local hunts = require('core.hunts')
local go = require('core.go')

local A = {}

local resolved = { sig = nil, t = nil, why = '' }

-- the quest the arrow follows
function A.guided(cfg, lvl)
    if not cfg.guide_on then
        return nil
    end
    local stop = plan.current(cfg, lvl)                        -- (following a run: its next stop)
    if stop then
        return stop.e, stop
    end
    local e = db.by_key[cfg.guide_key or '']
    if e and db.status(e, lvl) ~= db.DONE then
        return e
    end
    for _, key in ipairs(cfg.pins) do
        local p = db.by_key[key]
        if p and db.status(p, lvl) ~= db.DONE then
            return p
        end
    end
    return nil
end

function A.forget()
    resolved.sig = nil
    guide.reset_index()
end

local function arrow_shape(dl, cx, cy, r, ang, col, col2)
    local c, s = math.cos(ang), math.sin(ang)
    local function p(x, y)
        return { cx + x * c - y * s, cy + x * s + y * c }
    end
    local tip, l, n, rt = p(0, -r), p(-r * 0.66, r * 0.62), p(0, r * 0.22), p(r * 0.66, r * 0.62)
    dl:AddTriangleFilled(tip, l, n, col)
    dl:AddTriangleFilled(tip, n, rt, col2)
end

function A.draw(win, zone_name_of)
    local cfg, ctx = win.cfg, win.ctx
    local e, stop
    if go.on and go.arrived(ctx, resolved.go and guide.dist or nil) then
        win.say('You are there: ' .. go.on.label .. '.')
        go.stop(cfg)
    end
    local free = cfg.guide_on and go.on or nil                 -- (/way go: before everything else)
    local hunt = not free and hunts.current(cfg) or nil
    if free then e = { name = free.label } elseif hunt then e = hunt else e, stop = A.guided(cfg, ctx.level) end
    if e == nil then
        A.target = nil
        guide.mark(nil, false)
        route.stop()
        return
    end
    local status = not hunt and not free and db.status(e, ctx.level)
    local sig = free and 'go' .. go.version or hunt and table.concat({ 'hunt', hunt.name, hunts.spot(cfg, hunt), zone_name_of(hunt.zone_id) or '' }, '|') or table.concat({ e.key, status, tostring(cfg.ticks[e.key]), tostring(ctx.zone_id), tostring(state.version), stop and ('run' .. stop.n) or '' }, '|')
    if sig ~= resolved.sig then
        local t, why
        if free then t = free elseif hunt then t = hunts.target(cfg, hunt, zone_name_of)
        elseif stop then t = {} for k, v in pairs(stop.t) do t[k] = v end
        else t, why = guide.resolve(e, status, cfg.ticks, ctx, zone_name_of) end
        resolved = { sig = sig, t = t, why = why or '', go = free ~= nil }
    end
    local t = resolved.t
    local here = t and t.kind == 'npc' and t.zone_id == ctx.zone_id
    local line_ok, line_err = true, nil                        -- (an error in the line takes only the line away)
    if cfg.guide_line ~= false and not A.line_err then line_ok, line_err = pcall(route.update, t, ctx) else route.stop() end
    local spot = t                                             -- what the arrow and the light are on: the place, or the exit to it
    local way = route.exit                                     -- (in the place's own zone too: when it's only reached from the next one)
    if way then here = false end
    if way and way.x then
        local to = zone_name_of(way.zone_id) or 'the next zone'
        local tag = (way.kind == 'ship' and ('Board ' .. way.name)) or (way.kind == 'crystal' and way.name) or ('To ' .. to)
        spot = { kind = 'npc', fixed = true, npc = tag, zone_id = ctx.zone_id, zone = to, x = way.x, y = way.y, z = way.z }
    end
    A.target = t
    guide.update(spot, ctx, route.ahead(7))
    if line_ok then line_ok, line_err = pcall(route.draw) end
    if not line_ok then
        A.line_err = tostring(line_err)
        route.stop()
        print('[Wayfarer] the line on the ground stopped: ' .. A.line_err)
    end
    guide.mark(spot, (here or spot ~= t) and cfg.guide_mark, S.MARK or '#E3447F')

    -- the plate
    local w, h = 330 + (S.inset or 0) * 2, 70 + (S.inset or 0) * 2
    S.place('guide', cfg.guide_x, cfg.guide_y or 64, w, h)
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always)
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0, 0, 0, 0 })
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 0 })
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 })
    local pushed = S.font('body')
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoScrollbar,
        ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoBringToFrontOnFocus)
    if imgui.Begin('Wayfarer Guide##wayfarer_guide', { true }, flags) then
        local x, y = imgui.GetWindowPos()
        if math.abs(x - (cfg.guide_x or 0)) > 1 or math.abs(y - (cfg.guide_y or 0)) > 1 then
            cfg.guide_x, cfg.guide_y = math.floor(x), math.floor(y)
            win.size_changed = os.clock()
        end
        local dl = imgui.GetWindowDrawList()
        S.glass(dl, x, y, x + w, y + h, 10)
        if not S.skinned then dl:AddLine({ x + 14, y }, { x + 80, y }, S.col(S.C.accent), 2) end
        local ins = S.inset or 0

        -- the dial
        local cx, cy, r = x + 36 + ins, y + h / 2, 24
        dl:AddCircleFilled({ cx, cy }, r, S.col({ 1, 1, 1, 0.05 }), 32)
        dl:AddCircle({ cx, cy }, r, S.col(S.C.accent, 0.55), 32, 1.5)
        if guide.angle and guide.dist and guide.dist > 4 then
            arrow_shape(dl, cx, cy, r * 0.72, guide.angle, S.col(S.C.accent), S.col(S.ACCENT_DARK or { 0.98, 0.55, 0.72, 1 }))
        elseif guide.dist and guide.dist <= 4 then
            local pulse = 0.5 + 0.5 * math.sin(os.clock() * 5)
            dl:AddCircle({ cx, cy }, r * (0.45 + 0.25 * pulse), S.col(S.C.done, 0.9), 24, 2)
            dl:AddCircleFilled({ cx, cy }, 4, S.col(S.C.done), 12)
        elseif t and not here then
            S.emblem(dl, cx, cy, 11)
        else
            dl:AddText({ cx - 4, cy - 9 }, S.col(S.C.dim), '?')
        end

        -- the words
        local tx = x + 72 + ins
        y = y + ins - (ins > 0 and 2 or 0)
        local ps = S.font('small')
        local head = free and 'GOING TO  -  ' or hunt and (#hunt.spots > 1 and string.format('HUNT, SPOT %d OF %d  -  ', hunts.spot(cfg, hunt), #hunt.spots) or 'HUNT  -  ') or stop and string.format('STOP %d OF %d  -  ', stop.n, #plan.stops) or (t and t.why == 'start') and 'START  -  ' or ((t and t.why == 'step') and 'NEXT  -  ' or '')
        local title = S.fit(head .. e.name:upper(), w - 84 - ins * 2)
        dl:AddText({ tx, y + 9 }, S.col(S.C.accent), title)
        S.unfont(ps)
        local line1, line2
        if t == nil then
            line1, line2 = 'No place to point at', resolved.why
        elseif route.why == 'aboard' and not here then
            line1, line2 = 'On board', 'Step off when it lands, then on to ' .. t.zone
        elseif way and way.kind == 'spell' then
            line1, line2 = 'Cast ' .. way.name, 'Then on to ' .. (t.kind == 'npc' and (t.npc .. ', ') or '') .. t.zone
        elseif way and way.kind == 'crystal' and spot ~= t then
            line1 = 'Use the ' .. way.name
            line2 = string.format('Go to %s%s  (%d yalms)', spot.zone, (way.out or ''):find('#') and (' ' .. way.out:match('#%d+')) or '',
                math.floor((route.left or guide.dist or 0) + 0.5))
        elseif way and way.kind == 'ship' and spot ~= t then
            line1 = 'Take ' .. way.name
            line2 = string.format('%d yalms to the dock', math.floor((route.left or guide.dist or 0) + 0.5))
        elseif spot ~= t then
            line1 = 'Head to ' .. spot.zone
            line2 = string.format('%d yalms', math.floor((route.left or guide.dist or 0) + 0.5))
                .. (route.hops > 1 and ('  -  ' .. route.hops .. ' zones to ' .. t.zone) or (t.kind == 'npc' and ('  -  then ' .. t.npc) or ''))
        elseif t.kind == 'zone' then
            line1, line2 = 'Head to ' .. t.zone, free and '' or 'Then open Wayfarer for the step'
        elseif not here then
            line1, line2 = t.npc, 'In ' .. t.zone
        elseif guide.dist and guide.dist <= 4 then
            line1, line2 = t.npc, free and 'Right here' or not hunt and 'Right here' or #hunt.spots > 1 and 'Not here? Press Next spot in HUNTS' or 'Trade the item here'
        else
            line1 = t.npc
            line2 = guide.dist and string.format('%d yalms%s', math.floor((route.left or guide.dist) + 0.5), t.live and '' or '  (map spot)') or ''
        end
        if route.climb and not (guide.dist and guide.dist <= 4 and spot == t) then      -- (core/navmesh.lua: up a step nobody has proven)
            line2 = line2 .. string.format('  -  %.0f-yalm step, unproven', math.max(1, route.climb.up))
            if A.climb_told ~= t.key and win.say then
                A.climb_told = t.key
                win.say(string.format('the line goes up a step of about %.1f yalms that I could not prove you can climb. If you get stuck there, there is another way round that I do not know.', route.climb.up))
            end
        end
        dl:AddText({ tx, y + 26 }, S.col(S.C.text), S.fit(line1, w - 84 - ins * 2))
        local ps2 = S.font('small')
        dl:AddText({ tx, y + 46 }, S.col(S.C.dim), S.fit(line2, w - 84 - ins * 2))
        S.unfont(ps2)

        -- click: open the quest; right-click: stop guiding
        local hov = imgui.IsWindowHovered()                   -- (no button over it, so the plate still drags)
        if hov and imgui.IsMouseClicked(1) then
            if free then win.go(nil) elseif hunt then win.hunt(nil) else cfg.guide_on = false; win.on_change() end
        elseif hov and imgui.IsMouseDoubleClicked(0) then
            if free then win.open[1] = true elseif hunt then cfg.tab, cfg.hunt_sel, win.search[1], win.open[1] = 'hunts', hunt.name, '', true; win.changed() else win.select(e.key) end
        end
        if hov then
            imgui.SetTooltip(free and 'Drag to move.  Right-click: stop.' or hunt and 'Drag to move.  Double-click: open the hunt.  Right-click: stop the hunt.' or 'Drag to move.  Double-click: open the quest.  Right-click: hide the arrow (/way guide).')
        end
    end
    imgui.End()
    S.unfont(pushed)
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(2)

    -- the name tag over the NPC
    if (here or spot ~= t) and cfg.guide_mark and guide.dist and guide.dist > 3 then
        local sx, sy = guide.to_screen(spot)
        if sx then
            local fl = nil
            pcall(function() fl = imgui.GetForegroundDrawList() end)
            if fl then
                local p2 = S.font('small')
                local label = string.format('%s  %d', spot.npc, math.floor(guide.dist + 0.5))
                local tw = imgui.CalcTextSize(label)
                local bob = math.sin(os.clock() * 2.4) * 3
                local bx, by = sx - tw / 2 - 10, sy - 30 + bob
                fl:AddRectFilled({ bx, by }, { bx + tw + 20, by + 22 }, S.col(S.C.bg, 0.85), 11)
                fl:AddRect({ bx, by }, { bx + tw + 20, by + 22 }, S.col(S.C.accent, 0.9), 11, 0, 1.2)
                fl:AddText({ bx + 10, by + 4 }, S.col(S.C.text), label)
                local ax = sx
                fl:AddTriangleFilled({ ax - 6, by + 22 }, { ax + 6, by + 22 }, { ax, by + 30 }, S.col(S.C.accent, 0.9))
                S.unfont(p2)
            end
        end
    end
end

function A.debug(say)
    local t = guide.target
    say(string.format('guide: vana %s, facing from %s, target %s, distance %s, angle %s, %s',
        tostring(guide.has_vana()), guide.facing_from, t and (t.kind == 'npc' and (t.npc .. ' @ ' .. t.zone .. (t.live and ' (live)' or ' (map)')) or ('zone ' .. t.zone)) or 'none',
        guide.dist and string.format('%.1f', guide.dist) or '-', guide.angle and string.format('%.0f deg', math.deg(guide.angle)) or '-',
        resolved.why ~= '' and resolved.why or ''))
    say(string.format('line: %s, %s yalms to walk, %s zones to go%s', route.points and (#route.points .. ' points') or 'none',
        route.left and math.floor(route.left) or '-', route.hops, route.why ~= '' and (' (' .. route.why .. ')') or ''))
end

function A.unload()
    route.stop()
    guide.mark(nil, false)
end

return A
