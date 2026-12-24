--[[
Chronicle - core/camp.lua
Camp Training (the server's custom/late/camp_training.lua) prints "[Camp] ..." lines: defeat a number of monsters in
the leveling area you are in. This reads them so the tracker can show the task: "[Camp] Valkurm Dunes: Kills 3/10".
The per-kill line is hidden from chat while the tracker is on.
]]

local C = {}

local function clean(text)
    text = text:gsub('[\30\31].', ''):gsub('[\r\n\127]', '')
    return text
end

-- "Valkurm Dunes: Kills 3/10" -> { zone, items = { {'Kills', 3, 10} } }
local function parse(line)
    local zone, k, n = line:match('^(.-): Kills (%d+)/(%d+)')
    if zone == nil then
        return nil
    end
    return { zone = zone, items = { { 'Kills', tonumber(k), tonumber(n) } } }
end

-- Returns true when the line should be hidden from chat.
function C.text_in(cfg, message)
    local text = clean(message or '')
    local body = text:match('%[Camp%] (.*)$')
    if body == nil then
        return false
    end

    local after = body:match('^New camp task%. (.*)$') or body:match('^Camp task: (.*)$')
    if after then
        cfg.camp = parse(after) or cfg.camp
        cfg.camp_cleared = nil
        return false
    end

    if body:match('^Camp task cleared') then
        cfg.camp_cleared = os.time()
        return false
    end

    if body:match('^Camp tasks off') or body:match('^No camp task') then
        cfg.camp = nil
        return false
    end

    local page = parse(body)
    if page then                                       -- a kill counted, or a reminder on arrival
        cfg.camp = page
        return cfg.tracker_on == true
    end
    return false
end

return C
