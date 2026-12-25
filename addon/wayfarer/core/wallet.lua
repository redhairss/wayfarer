--[[
Wayfarer - core/wallet.lua
What you have of every currency, for the CURRENCY tab. The game shows only some of it, so this asks the server: "!wallet"
(XI: Forever Offline with its dynamis_keeper.lua) answers with "[WF:C]<word>:<amount>,..." lines and "[WF:C]end", read
here and kept out of the chat (wayfarer.lua stops them as packets, before any add-on's chat window sees them). Asked only after you pressed the button on the tab once, and while the tab is open.
]]

local W = { have = nil, first = nil, asked = -99, tries = 0, cfg = nil }
W.EVERY = 10             -- seconds between two looks while the tab is open

-- { word, name, where it goes }
W.GROUPS = {
    { 'Marks', { { 'bm', 'Battle Marks', 'AF Exchange, in the cities' }, { 'rm', 'Relic Marks', 'Rush Marshal, Ru\'Lude Gardens' } } },
    { 'Dynamis coins', { { 'bronze', 'Bronzepieces', 'Dynamis Keeper, in the cities' }, { 'shell', 'Whiteshells', 'Dynamis Keeper, in the cities' }, { 'byne', 'Byne Bills', 'Dynamis Keeper, in the cities' } } },
    { 'Money and points', { { 'gil', 'Gil' }, { 'cp', 'Conquest Points' }, { 'is', 'Imperial Standing' }, { 'allied', 'Allied Notes' }, { 'valor', 'Valor Points' }, { 'cruor', 'Cruor' }, { 'spark', 'Sparks of Eminence' }, { 'login', 'Login Points' } } },
    { 'Seals and coins', { { 'bseal', 'Beastmen\'s Seals' }, { 'kseal', 'Kindred\'s Seals' }, { 'kcrest', 'Kindred\'s Crests' }, { 'abc', 'Ancient Beastcoins' } } },
    { 'Aht Urhgan', { { 'leujaoam', 'Leujaoam Points' }, { 'mamool', 'Mamool Ja Points' }, { 'lebros', 'Lebros Points' }, { 'periqia', 'Periqia Points' }, { 'ilrusi', 'Ilrusi Points' }, { 'nyzul', 'Nyzul Isle Tokens' }, { 'zeni', 'Zeni' }, { 'ichor', 'Therion Ichor' } } },
    { 'Crystals stored', { { 'fire', 'Fire' }, { 'ice', 'Ice' }, { 'wind', 'Wind' }, { 'earth', 'Earth' }, { 'lightning', 'Lightning' }, { 'water', 'Water' }, { 'light', 'Light' }, { 'dark', 'Dark' } } },
}

function W.reset()
    W.have, W.first, W.coming, W.asked, W.tries = nil, nil, nil, -99, 0
end

-- called while the tab is on the screen; send(text, typed) says it to the server
function W.look(cfg, send)
    if not cfg.wallet_on then return end
    local now = os.clock()
    if W.have == nil and W.tries >= 3 then return end
    if now - W.asked < (W.have and W.EVERY or 5) then return end
    W.asked, W.tries = now, W.tries + 1
    if W.have == nil then W.typed = W.tries >= 3 end        -- (a server that only answers typed words keeps getting them)
    send('!wallet', W.typed)
end

function W.none() return W.have == nil and W.tries >= 3 and os.clock() - W.asked > 5 end

-- Returns true when the line is ours and has to stay out of the chat.
function W.text_in(message)
    local text = (message or ''):gsub('[\30\31].', ''):gsub('[\r\n\127]', '')
    if os.clock() - W.asked < 5 and text:match('^!wallet%s*$') then return true end          -- (our own words, echoed)
    local body = text:match('^[^%w%[]*%[WF:C%](.*)$')
    if body == nil then return false end
    W.line(body)
    return true
end

-- one line of the server's, without its "[WF:C]"
function W.line(body)
    if body:match('^end') then
        if W.coming then
            W.have, W.coming, W.tries = W.coming, nil, 0
            W.first = W.first or W.have
        end
        return
    end
    W.coming = W.coming or {}
    for word, n in body:gmatch('([%a_]+):(%d+)') do W.coming[word] = tonumber(n) end
end

-- the rows to show: { group name, rows = { { name, amount, gained, note, bag } } }; what you have none of is left out, except marks and coins
function W.rows()
    local out = {}
    for i, g in ipairs(W.GROUPS) do
        local rows = {}
        for _, c in ipairs(g[2]) do
            local n = W.have and W.have[c[1]] or 0
            local bag = W.have and W.have['bag_' .. c[1]] or 0
            if n > 0 or bag > 0 or i <= 2 then
                rows[#rows + 1] = { name = c[2], n = n, note = c[3], bag = bag, gained = n + bag - ((W.first and W.first[c[1]] or 0) + (W.first and W.first['bag_' .. c[1]] or 0)) }
            end
        end
        if #rows > 0 then out[#out + 1] = { g[1], rows = rows } end
    end
    return out
end

function W.comma(n)
    local s, k = tostring(math.floor(math.abs(n))), nil
    repeat s, k = s:gsub('^(%d+)(%d%d%d)', '%1,%2') until k == 0
    return (n < 0 and '-' or '') .. s
end

return W
