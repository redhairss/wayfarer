--[[
Wayfarer - ui/jobs.lua
UNLOCKS, "One job": everything that is for one job, in order: how to get it, its artifact armor, its weapon skill quests and the level
limits. For a Puppetmaster the automaton's frames, heads and attachments too.
]]
local imgui = require('core.pad').imgui
local S = require('core.style')
local db = require('core.db')
local bag = require('core.bag')
local unlocks = require('core.unlocks')
local sources = require('core.sources')
local craft = require('core.craft')
local H = require('ui.pages').H
local SEP = package.config:sub(1, 1)

local J = { job = nil }                                       -- nil: the one you are on
local NAMES = { 'Warrior', 'Monk', 'White Mage', 'Black Mage', 'Red Mage', 'Thief', 'Paladin', 'Dark Knight', 'Beastmaster', 'Bard', 'Ranger', 'Samurai', 'Ninja', 'Dragoon', 'Summoner',
    'Blue Mage', 'Corsair', 'Puppetmaster', 'Dancer', 'Scholar', 'Geomancer', 'Rune Fencer' }
local ELEMENT = { [0] = 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark' }
local data
local function weapon_skills()
    if data == nil then
        local ok, d = pcall(dofile, S.addon_path .. 'cdata' .. SEP .. 'jobs.lua')
        data = ok and type(d) == 'table' and d or { parts = {} }
    end
    return data
end

-- what Ghatsad builds (the server's own script: scripts/zones/Aht_Urhgan_Whitegate/npcs/Ghatsad.lua and its era version)
local GHATSAD = { name = 'Ghatsad', zone_id = 50, x = 34.3, y = 57.5, z = -7.8, kind = 'person' }
local FRAMES = {
    { 'Valoredge frame and head', 'Melee', { 661, 2173, 2290, 16422 } },
    { 'Sharpshot frame and head', 'Ranged', { 718, 2288, 879, 17221 } },
    { 'Stormwaker frame and head', 'Magic', { 823, 828, 2289, 13465 } },
}
J.FRAMES = FRAMES

function J.jobs(win)                                          -- the ones that can be looked at
    local out = {}
    for j = 1, 22 do if j <= 18 or win.cfg.all_eras or unlocks.has_job(j) then out[#out + 1] = j end end
    return out
end

local function quest_row(win, e, tag, sub)
    local s = db.status(e, win.ctx.level)
    return { e = e, s = s, name = e.name, tag = tag, sub = sub or ((e.npc and e.npc ~= '') and e.npc .. (e.zone and ', ' .. e.zone or '') or e.zone or '') }
end

-- { { title, note, rows = { { name, sub, s = status, e = quest, item = id, need = ids } } } }
function J.page(win, job)
    local lvl, out = win.ctx.level, {}
    local get = { title = 'Getting the job', rows = {} }
    for _, page in ipairs(unlocks.PAGES) do
        for _, it in ipairs(page.key == 'jobs' and page.items or {}) do
            if it.job == job then
                local r = unlocks.look(it, lvl)
                if r.e then
                    local q = quest_row(win, r.e, 'Lv.' .. (it.level or 30))
                    if r.done then q.s = db.DONE end
                    if r.first then q.sub = 'First: ' .. r.first.name; q.to = r.first end
                    get.rows[1] = q
                end
            end
        end
    end
    if job <= 6 then get.note = 'One of the six jobs you can start with.' elseif #get.rows == 0 then get.note = unlocks.has_job(job) and 'You have it.' or 'No quest here that I know gives it.' end
    out[1] = get
    local af = { title = 'Artifact armor', rows = {} }
    for _, a in ipairs(unlocks.AF) do
        if a[2] == job then for i = 3, #a do local e = unlocks.quest(a[i]); if e then af.rows[#af.rows + 1] = quest_row(win, e, e.level and 'Lv.' .. e.level or '', (e.reward and e.reward ~= '') and 'Gives ' .. e.reward or nil) end end end
    end
    if #af.rows > 0 then out[#out + 1] = af end
    local ws = { title = 'Weapon skill quests', rows = {}, note = 'Each needs the weapon skill high enough first: the quest says how high.' }
    for _, w in ipairs(weapon_skills()) do
        for _, j in ipairs(w[4]) do
            if j == job and db.by_key[w[1]] then ws.rows[#ws.rows + 1] = quest_row(win, db.by_key[w[1]], w[3], 'Gives ' .. w[2]) end
        end
    end
    if #ws.rows > 0 then out[#out + 1] = ws end
    if job == 18 then
        local f = { title = 'Automaton: frames and heads', rows = {}, note = 'As a Puppetmaster of level 10, 20 and 30 speak with Ghatsad in Aht Urhgan Whitegate (I-7) and pick one. Trade the parts, and coins: 3 Imperial Silver Pieces for the first, 3 Mythril for the second, a Gold Piece for the third. '
            .. "Come back after midnight, Japanese time (at once with the launcher's Short quest waits on)." }
        for i, x in ipairs(FRAMES) do f.rows[i] = { name = x[1], tag = x[2], need = x[3], go = GHATSAD } end
        f.rows[4] = { name = 'Soulsoother head', tag = 'Lv.40', sub = 'White Puppet Turban, a scroll of Cure V, Regen or Cure II, and coins', item = 2502 }
        f.rows[5] = { name = 'Spiritreaver head', tag = 'Lv.40', sub = 'Black Puppet Turban, a scroll of Stone IV, Absorb-INT or Fire, and coins', item = 2501 }
        f.foot = 'The last two come after the three frames: the first for 2 Imperial Mythril Pieces, the other at level 50 for 4. Each takes a few days of work and an Imperial Coffee a day, or none with Short quest waits on.'
        out[#out + 1] = f
        local at = { title = 'Automaton: attachments', rows = {}, note = 'Speak once with Tateeya in Aht Urhgan Whitegate as a Puppetmaster, then trade them one attachment at a time. It is yours for good then, and you put it on in the Automaton menu. Yoyoroon in Nashmau sells the plain ones.' }
        for _, p in ipairs(weapon_skills().parts or {}) do
            if sources.knows(p[1]) then
                local list = sources.of(p[1], win.ctx.zone_id, win.zone_name)
                if #list > 0 then at.rows[#at.rows + 1] = { name = craft.name(p[1]), tag = ELEMENT[p[2]] or '', sub = list[1].text .. ', ' .. list[1].sub, item = p[1] } end
            end
        end
        if #at.rows > 0 then out[#out + 1] = at end
    end
    local lim = { title = 'Level limits', rows = {} }
    for _, page in ipairs(unlocks.PAGES) do
        for _, it in ipairs(page.key == 'limits' and page.items or {}) do
            local r = unlocks.look(it, lvl)
            if r.e then
                local q = quest_row(win, r.e, 'Lv.' .. it.level, it[1] .. ':  ' .. r.e.name)
                q.name, q.sub = it[1], r.e.name
                if r.done then q.s = db.DONE end
                lim.rows[#lim.rows + 1] = q
            end
        end
    end
    out[#out + 1] = lim
    return out
end

-- how far you are: quests done and quests in all
function J.count(win, job)
    local done, all = 0, 0
    for _, part in ipairs(J.page(win, job)) do for _, r in ipairs(part.rows) do if r.e then all = all + 1; if r.s == db.DONE then done = done + 1 end end end end
    return done, all
end

local kept = {}
function J.current(win) local j = J.job or win.ctx.job or 1; return NAMES[j] and j or 1 end
function J.look(win)                                          -- (the page again only when something changed)
    local job = J.current(win)
    local sig = table.concat({ job, require('core.state').version, bag.version, win.version, tostring(win.ctx.level), tostring(win.ctx.zone_id) }, '|')
    if kept.sig ~= sig then
        kept = { sig = sig, page = J.page(win, job), done = 0, all = 0 }
        for _, part in ipairs(kept.page) do for _, r in ipairs(part.rows) do if r.e then kept.all = kept.all + 1; if r.s == db.DONE then kept.done = kept.done + 1 end end end end
    end
    return kept
end

function J.draw(win, dl)
    local job, jobs = J.current(win), J.jobs(win)
    local at = 1
    for i, j in ipairs(jobs) do if j == job then at = i end end
    local bx, by = imgui.GetCursorScreenPos()
    if S.button('##way_job_less', '<', bx, by, S.C.dim, 30) then J.job = jobs[(at - 2) % #jobs + 1] end
    if S.button('##way_job_more', '>', bx + 36, by, S.C.dim, 30) then J.job = jobs[at % #jobs + 1] end
    local p = S.font('title')
    dl:AddText({ bx + 82, by }, S.col(S.C.text), NAMES[job])
    local tw = imgui.CalcTextSize(NAMES[job])
    S.unfont(p)
    if J.job and J.job ~= win.ctx.job and S.button('##way_job_mine', 'My job', bx + 100 + tw, by, S.C.accent2) then J.job = nil end
    imgui.SetCursorScreenPos({ bx, by + 36 })
    imgui.Dummy({ 1, 2 })
    for n, part in ipairs(J.look(win).page) do
        H.title(part.title)
        if part.note then H.wrapped(S.C.dim, part.note) end
        for i, r in ipairs(part.rows) do
            local sub, lacks = r.sub, 0
            if r.need then
                local t = {}
                for k, id in ipairs(r.need) do t[k] = craft.name(id); if bag.have_id(id) == 0 then lacks = lacks + 1 end end
                sub = table.concat(t, ', ') .. (lacks == 0 and '  -  you have them' or '')
            end
            local rx, ry, rw, hit = H.row(dl, '##way_job_' .. n .. '_' .. i, 42)
            if r.s then S.dot(dl, rx + 14, ry + 14, r.s) end
            local have = r.item and bag.have_id(r.item) > 0 or r.need and lacks == 0
            H.put(dl, rx + 30, ry + 4, r.s == db.DONE and S.C.dim or have and S.C.done or S.C.text, H.fit(r.name, rw - 190))
            H.put(dl, rx + 30, ry + 23, S.C.faint, H.fit(sub or '', rw - 50, 'small'), 'small')
            local tag = r.s == db.DONE and 'Done' or have and 'You have it' or r.tag or ''
            local p2 = S.font('small')
            local w2 = imgui.CalcTextSize(tag)
            S.unfont(p2)
            H.put(dl, rx + rw - w2 - 12, ry + 7, r.s == db.DONE and S.C.done or have and S.C.done or S.C.accent, tag, 'small')
            if hit then
                if r.e then win.select((r.to or r.e).key)
                elseif r.need then                             -- what it takes, each with where to get it
                    local rows = {}
                    for k, id in ipairs(r.need) do local a, b = bag.have_id(id); rows[k] = { craft.name(id), function() win.where(id, craft.name(id)) end, a > 0 and 'You have it' or b > 0 and 'In storage' or 'Where to get it', 'Open' } end
                    rows[#rows + 1] = { 'Ghatsad, who builds it', function() win.go(r.go) end, win.zone_name(r.go.zone_id) or '' }
                    require('ui.menu').choose(r.name, rows)
                elseif r.item then win.where(r.item, craft.name(r.item)) end
            end
        end
        if part.foot then H.wrapped(S.C.dim, part.foot) end
        imgui.Dummy({ 1, 8 })
    end
end

return J
