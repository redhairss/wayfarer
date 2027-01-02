--[[
Wayfarer - core/report.lua
"A step is wrong": puts on the clipboard what is needed to mend it (the quest, the step, the area and where you stand), to paste in a
post. Nothing about you: no name, no notes.
]]
local db = require('core.db')
local wait = require('core.wait')
local R = {}

local function round(v) return type(v) == 'number' and string.format('%.0f', v) or '?' end

function R.text(win, key, version)
    local e, ctx = db.by_key[key], win.ctx
    if e == nil then return nil end
    local i, step = db.current_step(e, win.cfg.ticks)
    local short, t = wait.short(), {}
    t[1] = 'Wayfarer ' .. tostring(version or '?') .. ': a step is wrong'
    t[2] = (e.kind == 'mission' and 'Mission: ' or 'Quest: ') .. e.name .. ' (' .. key .. ')'
    if i then t[#t + 1] = string.format('Step %d of %d: %s', i, #e.steps, step) else t[#t + 1] = #(e.steps or {}) > 0 and 'Every step is ticked (' .. #e.steps .. ')' or 'It has no steps' end
    t[#t + 1] = string.format('I am in: %s (%s, %s, height %s)', ctx.zone_name or '?', round(ctx.x), round(ctx.y), round(ctx.z))
    local a = require('ui.arrow')
    local g = a.guided and a.guided(win.cfg, ctx.level)
    if a.target and g and g.key == key then
        t[#t + 1] = 'The arrow leads to: ' .. (a.target.npc or a.target.label or '') .. ((a.target.npc or a.target.label) and a.target.zone and ', ' or '') .. (a.target.zone or '')
    end
    if wait.all()[key] then t[#t + 1] = 'Short quest waits: ' .. (short == nil and 'not known' or short and 'on' or 'off') end
    t[#t + 1] = 'What is wrong: '
    return table.concat(t, '\n')
end

-- the quest meant when none was named: the one the arrow follows, the one open in the window, the top pinned one
function R.which(win)
    local cfg = win.cfg
    local g = cfg.guide_on and cfg.guide_key ~= '' and cfg.guide_key
    if win.open[1] and db.by_key[cfg.selected or ''] and (cfg.tab == 'quests' or cfg.tab == 'missions') then g = cfg.selected end
    g = g or cfg.pins[1] or (db.by_key[cfg.selected or ''] and cfg.selected)
    return g and db.by_key[g] and g or nil
end

function R.copy(win, key)
    key = key or R.which(win)
    local say = win.say or function() end
    if key == nil then say('Pick a quest first: open it, or pin it.') return false end
    local text = R.text(win, key, rawget(_G, 'addon') and addon.version)
    local ok = pcall(function() require('imgui').SetClipboardText(text) end)
    say(ok and 'Copied. Paste it in the Wayfarer thread on Discord and say what is wrong: ' .. db.by_key[key].name .. '.' or 'This version of Ashita has no clipboard for add-ons, so I could not copy it.')
    return ok, text
end

return R
