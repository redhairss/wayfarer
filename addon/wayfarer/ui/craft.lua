--[[
Wayfarer - ui/craft.lua
The CRAFTS tab: pick a craft, fishing or a way to gather; the middle shows what raises your skill now, the right how to make it.
]]
local pad = require('core.pad')
local imgui = pad.imgui
local S = require('core.style')
local craft = require('core.craft')
local bag = require('core.bag')
local sources = require('core.sources')
local ready = require('core.ready')
local pages = require('ui.pages')
local H = pages.H

local P = { sel = nil, from = nil }                           -- sel: the one open on the right; from: the lowest level shown (nil: your skill)
local SPAN = 10
local found = {}                                              -- the last search

-- where the list starts: just above your skill, the only ones that raise it
function P.start(c)
    if P.from then return P.from end
    return math.max(1, math.min(91, (craft.skill(c) or 0) + 1))
end

-- open a recipe from elsewhere ("Where do I get this?")
function P.open(win, id)
    local r = craft.recipe_of(id)
    if r == nil then return end
    win.cfg.tab, win.cfg.craft, win.search[1], win.open[1] = 'crafts', r.craft, '', true
    P.sel, P.from = r, math.max(1, r.level - 2)
    win.changed()
end

local function parts(r)                                        -- "Copper Ore x2, Bee Pollen"
    local t = {}
    for i, it in ipairs(r.items) do t[i] = craft.name(it[1]) .. (it[2] > 1 and ' x' .. it[2] or '') end
    return table.concat(t, ', ')
end

local function item_row(win, dl, id, n, w, tag)
    local carried, stored = bag.have_id(id)
    local full = carried >= n
    local rx, ry, rw, hit = H.row(dl, '##way_cr_item_' .. tag, 24)
    H.put(dl, rx + 8, ry + 3, full and S.C.done or S.C.text, H.fit(craft.name(id) .. (n > 1 and ' x' .. n or ''), rw - 150))
    local have = full and 'you have it' or (carried > 0 and carried .. ' of ' .. n or stored > 0 and stored .. ' in storage' or sources.knows(id) and 'Where?' or '')
    local p = S.font('small')
    local tw = imgui.CalcTextSize(have)
    S.unfont(p)
    H.put(dl, rx + rw - tw - 10, ry + 5, full and S.C.done or carried + stored > 0 and S.C.active or S.C.accent, have, 'small')
    if hit then win.where(id, craft.name(id)) end
end

local function go_row(win, dl, zone, tag, sub)
    local name = win.zone_name(zone) or '?'
    local rx, ry, rw, hit = H.row(dl, '##way_cr_zone_' .. tag, sub and 40 or 24)
    H.put(dl, rx + 8, ry + 3, S.C.text, H.fit(name, rw - 120))
    if sub then H.put(dl, rx + 8, ry + 22, S.C.dim, H.fit(sub, rw - 20, 'small'), 'small') end
    H.put(dl, rx + rw - 88, ry + 5, S.C.accent, zone == win.ctx.zone_id and 'You are here' or 'Lead me there', 'small')
    if hit and zone ~= win.ctx.zone_id then win.go({ kind = 'zone', zone_id = zone, name = name }) end
end

local function recipe_sheet(win, dl, r, w)
    local c = craft.CRAFTS[r.craft]
    local skill = craft.skill(r.craft) or 0
    H.small(r.level > skill and S.C.accent or S.C.dim, string.format('%s %d  -  %s', c.name, r.level, r.level > skill and (r.level - skill) .. ' above your skill' or 'no longer raises your skill'))
    for _, o in ipairs(r.others) do
        local s = craft.skill(o[1]) or 0
        H.small(s >= o[2] and S.C.dim or S.C.active, string.format('Also takes %s %d (you have %d)', craft.CRAFTS[o[1]].name, o[2], s))
    end
    if r.key then H.small(ready.has_key(r.key) and S.C.done or S.C.active, 'Key item: ' .. ready.key_name(r.key) .. (ready.has_key(r.key) and ', you have it' or ', from the guild for guild points')) end
    imgui.Dummy({ 1, 6 })
    H.title('What goes in')
    item_row(win, dl, r.crystal, 1, w, 'c')
    if bag.have_id(r.crystal) == 0 then H.small(S.C.faint, 'Crystals drop from monsters while you have Signet or Sanction.') end
    for i, it in ipairs(r.items) do item_row(win, dl, it[1], it[2], w, i) end
    local cost = craft.cost(r)
    if cost then H.small(S.C.dim, 'All of it bought in shops: ' .. cost .. ' gil, without the crystal.') end
    imgui.Dummy({ 1, 6 })
    H.title('What comes out')
    H.text(S.C.text, craft.name(r.id) .. (r.makes > 1 and ' x' .. r.makes or ''))
    if r.hq then H.small(S.C.gold, 'High quality: ' .. craft.name(r.hq)) end
    imgui.Dummy({ 1, 6 })
    H.wrapped(S.C.faint, 'Only what is above your skill raises it. The further above, the more often it breaks.')
end

local function fish_sheet(win, dl, f, w)
    local skill = craft.skill(9) or 0
    H.small(f.level > skill and S.C.accent or S.C.dim, string.format('Fishing %d  -  %s%s%s', f.level, f.level > skill and (f.level - skill) .. ' above your skill' or 'no longer raises your skill', f.big and ', big fish' or '', f.legend and ', legendary' or ''))
    imgui.Dummy({ 1, 6 })
    H.title('Bait, best first')
    for i, b in ipairs(f.baits) do item_row(win, dl, b, 1, w, i) end
    imgui.Dummy({ 1, 6 })
    H.title('Where')
    local all, n = win.cfg.all_eras, 0
    for i, z in ipairs(f.zones) do if sources.shown(z) or all then n = n + 1; go_row(win, dl, z, i) end end
    if n == 0 then H.wrapped(S.C.dim, 'Only in areas that are not open.') end
end

local function gather_sheet(win, dl, z, w)
    H.small(S.C.dim, craft.CRAFTS[z.craft].name)
    imgui.Dummy({ 1, 6 })
    H.title('Bring')
    item_row(win, dl, z.tool, 1, w, 't')
    H.small(S.C.faint, 'They break now and then: bring a stack.')
    imgui.Dummy({ 1, 6 })
    local bx, by = imgui.GetCursorScreenPos()
    if z.zone == win.ctx.zone_id then H.small(S.C.done, 'You are here: look for a ' .. craft.CRAFTS[z.craft].name .. ' Point.')
    else
        if S.button('##way_cr_go', 'Lead me there', bx, by, S.C.accent) then win.go({ kind = 'zone', zone_id = z.zone, name = win.zone_name(z.zone) or '?' }) end
        imgui.SetCursorScreenPos({ bx, by + 34 })
        imgui.Dummy({ 1, 2 })
    end
    H.title('What you find')
    for i, it in ipairs(z.items) do
        local rx, ry, rw, hit = H.row(dl, '##way_cr_find_' .. i, 22)
        H.put(dl, rx + 8, ry + 2, S.C.text, H.fit(craft.name(it[1]), rw - 90))
        H.put(dl, rx + rw - 60, ry + 4, S.C.dim, it[2] .. '%', 'small')
        if hit then win.where(it[1], craft.name(it[1])) end
    end
end

function P.draw(win, w, h)
    local cfg = win.cfg
    local c = math.max(1, math.min(#craft.CRAFTS, tonumber(cfg.craft) or 1))
    local x, y = imgui.GetCursorScreenPos()
    local lines = imgui.GetWindowDrawList()
    local search = win.search[1]
    local lw, mw = 196, math.floor((w - 196) * 0.5)
    -- the crafts
    S.child('##way_cr_left', { lw, h })
    local dl = imgui.GetWindowDrawList()
    for i, k in ipairs(craft.CRAFTS) do
        if i == 1 then H.title('Crafts') elseif i == 9 then imgui.Dummy({ 1, 4 }); H.title('Fish and gather') end
        local rx, ry, rw, hit = H.row(dl, '##way_cr_' .. k.name, 28, search == '' and i == c)
        H.put(dl, rx + 10, ry + 5, S.C.text, k.name)
        local s, full = craft.skill(i)
        if s then H.put(dl, rx + rw - 36, ry + 7, full and S.C.gold or S.C.dim, tostring(s), 'small') end
        if hit then
            cfg.craft, P.from, P.sel, win.search[1] = i, nil, nil, ''
            win.changed()
        end
    end
    imgui.EndChild()
    lines:AddLine({ x + lw + 8, y }, { x + lw + 8, y + h }, S.col(S.C.line), 1)

    -- what there is
    imgui.SetCursorScreenPos({ x + lw + 18, y })
    S.child('##way_cr_mid', { mw - 18, h })
    dl = imgui.GetWindowDrawList()
    local k, list = craft.CRAFTS[c], nil
    if search ~= '' then
        if found.text ~= search then found.text = search; found.list, found.n = craft.find(search, 60, win.zone_name) end
        local n = found.n
        list = found.list
        H.title(n == 0 and 'Nothing with those words' or n > #list and 'The first ' .. #list .. ' of ' .. n or #list .. ' found')
    elseif k.gather then
        list = craft.zones(c)
        H.title('Where to go')
    else
        local lo = P.start(c)
        list = craft.list(c, lo, lo + SPAN - 1)
        local bx, by = imgui.GetCursorScreenPos()
        if S.button('##way_cr_less', '<', bx, by, S.C.dim, 30) then P.from = math.max(1, lo - SPAN); win.changed() end
        H.put(dl, bx + 40, by + 5, S.C.text, string.format('Level %d to %d', lo, lo + SPAN - 1))
        if S.button('##way_cr_more', '>', bx + 160, by, S.C.dim, 30) then P.from = math.min(111, lo + SPAN); win.changed() end
        if P.from and S.button('##way_cr_mine', 'My skill', bx + 200, by, S.C.accent2) then P.from = nil; win.changed() end
        imgui.SetCursorScreenPos({ bx, by + 32 })
        imgui.Dummy({ 1, 2 })
        if #list == 0 then H.wrapped(S.C.dim, 'Nothing between these levels.') end
    end
    for i, r in ipairs(list) do
        if r.zone == nil or sources.shown(r.zone) then
            local rx, ry, rw, hit = H.row(dl, '##way_cr_r_' .. r.craft .. '_' .. r.n, 42, P.sel == r)
            local head, sub, tag, can
            if r.kind == 'gather' then
                head, tag = win.zone_name(r.zone) or '?', r.zone == win.ctx.zone_id and 'here' or search ~= '' and craft.CRAFTS[r.craft].name or ''
                local t = {}
                for n = 1, math.min(4, #r.items) do t[n] = craft.name(r.items[n][1]) end
                sub = table.concat(t, ', ')
            elseif r.kind == 'fish' then
                head, sub = craft.name(r.id), craft.name(r.baits[1]) .. '  -  ' .. (#r.zones == 1 and (win.zone_name(r.zones[1]) or '?') or #r.zones .. ' places')
            else
                head, sub = craft.name(r.id) .. (r.makes > 1 and ' x' .. r.makes or ''), parts(r)
                can = craft.ready(r)
            end
            if r.level then tag = search ~= '' and craft.CRAFTS[r.craft].name .. ' ' .. r.level or tostring(r.level) end
            local p = S.font('small')
            local tw = imgui.CalcTextSize(tag)
            S.unfont(p)
            H.put(dl, rx + 10, ry + 3, S.C.text, H.fit(head, rw - tw - 50))
            if can then S.dot(dl, rx + rw - tw - 24, ry + 13, 'done', 4) end
            H.put(dl, rx + rw - tw - 12, ry + 6, S.C.dim, tag, 'small')
            H.put(dl, rx + 10, ry + 23, S.C.dim, H.fit(sub, rw - 24, 'small'), 'small')
            if hit then P.sel = r; pad.jump('^##way_cr_item_'); win.changed() end
        end
    end
    imgui.EndChild()
    lines:AddLine({ x + lw + mw + 8, y }, { x + lw + mw + 8, y + h }, S.col(S.C.line), 1)

    -- the one picked
    imgui.SetCursorScreenPos({ x + lw + mw + 20, y })
    S.child('##way_cr_sheet', { w - lw - mw - 20, h })
    dl = imgui.GetWindowDrawList()
    local r = P.sel
    if r == nil then
        H.text(S.C.text, k.gather and 'Pick an area' or 'Pick something to make or catch')
        H.wrapped(S.C.dim, k.gather and 'You see what is found there and how often, and the arrow leads you there.'
            or 'The list starts just above your skill: those are what raises it. A green dot means you carry everything for it.')
        H.wrapped(S.C.dim, 'The search box finds anything by what it makes or what goes in.')
    else
        local p = S.font('title')
        H.text(S.C.text, r.kind == 'gather' and (win.zone_name(r.zone) or '?') or craft.name(r.id))
        S.unfont(p)
        local sheet = r.kind == 'gather' and gather_sheet or r.kind == 'fish' and fish_sheet or recipe_sheet
        sheet(win, dl, r, w - lw - mw - 20)
    end
    imgui.EndChild()
end

pages.crafts = P.draw
return P
