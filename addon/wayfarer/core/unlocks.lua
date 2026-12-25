--[[
Wayfarer - core/unlocks.lua
What a character can unlock, and the quests that do it: subjob, jobs, limit breaks, artifact armor, travel, bags, avatars.
Done when its quest is done, or when the game says you have it (a job's level, a key item), so a character who started with
jobs shows them too.
]]
local db = require('core.db')
local bag = require('core.bag')
local U = {}
U.cfg = nil

-- { name, quests (any of them does it), job = number, key = key item, level = from which level, later = after the era }
U.PAGES = {
    { key = 'jobs', name = 'Jobs', items = {
        { 'Support job', { 'The Old Lady', 'Elder Memories' }, job = 0, level = 18 },
        { 'Paladin', { "A Knight's Test" }, job = 7, level = 30 },
        { 'Dark Knight', { 'Blade of Darkness' }, job = 8, level = 30 },
        { 'Beastmaster', { 'Path of the Beastmaster' }, job = 9, level = 30 },
        { 'Bard', { 'Path of the Bard' }, job = 10, level = 30 },
        { 'Ranger', { 'The Fanged One' }, job = 11, level = 30 },
        { 'Samurai', { 'Forge Your Destiny' }, job = 12, level = 30 },
        { 'Ninja', { 'Ayame and Kaede' }, job = 13, level = 30 },
        { 'Dragoon', { 'The Holy Crest' }, job = 14, level = 30 },
        { 'Summoner', { 'I Can Hear a Rainbow' }, job = 15, level = 30 },
        { 'Blue Mage', { 'An Empty Vessel' }, job = 16, level = 30 },
        { 'Corsair', { 'Luck of the Draw' }, job = 17, level = 30 },
        { 'Puppetmaster', { 'No Strings Attached' }, job = 18, level = 30 },
        { 'Dancer', { 'Lakeside Minuet' }, job = 19, level = 30, later = true },
        { 'Scholar', { 'A Little Knowledge' }, job = 20, level = 30, later = true },
    } },
    { key = 'limits', name = 'Level limit', items = {
        { 'Level 55', { 'In Defiant Challenge' }, level = 50, reach = 51 },
        { 'Level 60', { 'Atop the Highest Mountains' }, level = 51, reach = 56 },
        { 'Level 65', { 'Whence Blows the Wind' }, level = 56, reach = 61 },
        { 'Level 70', { 'Riding on the Clouds' }, level = 61, reach = 66 },
        { 'Level 75', { 'Shattering Stars', 'The Beast Within', 'Breaking the Bonds of Fate', 'Achieving True Power' }, level = 66, reach = 71 },
    } },
    { key = 'travel', name = 'Travel and bags', items = {
        { 'Chocobo riding', { "Chocobo's Wounds" }, key = 'Chocobo license', level = 20 },
        { 'Airship pass', {}, key = 'Airship pass', note = 'From your nation\'s mission "Magicite", or bought from Derrick in Lower Jeuno.' },
        { 'Kazham airship pass', {}, key = 'Airship pass for Kazham', note = 'Guddal in Port Jeuno: trade the Ghelsba, Palborough and Giddeus Chest Keys, or pay 148,000 gil.' },
        { 'Aht Urhgan', { 'The Road to Aht Urhgan' }, key = 'Boarding permit' },
        { 'Tenshodo', { 'Tenshodo Membership' } },
        { 'Gobbiebag I', { 'The Gobbiebag Part I' } }, { 'Gobbiebag II', { 'The Gobbiebag Part II' } },
        { 'Gobbiebag III', { 'The Gobbiebag Part III' } }, { 'Gobbiebag IV', { 'The Gobbiebag Part IV' } },
        { 'Gobbiebag V', { 'The Gobbiebag Part V' } }, { 'Gobbiebag VI', { 'The Gobbiebag Part VI' } },
        { 'Gobbiebag VII', { 'The Gobbiebag Part VII' } }, { 'Gobbiebag VIII', { 'The Gobbiebag Part VIII' } },
        { 'Gobbiebag IX', { 'The Gobbiebag Part IX' } }, { 'Gobbiebag X', { 'The Gobbiebag Part X' } },
    } },
    { key = 'avatars', name = 'Avatars', items = {
        { 'Ifrit', { 'Trial by Fire', 'Trial-Size Trial by Fire' } }, { 'Shiva', { 'Trial by Ice', 'Trial-Size Trial by Ice' } },
        { 'Garuda', { 'Trial by Wind', 'Trial-Size Trial by Wind' } }, { 'Titan', { 'Trial by Earth', 'Trial-Size Trial by Earth' } },
        { 'Ramuh', { 'Trial by Lightning', 'Trial-Size Trial by Lightning' } }, { 'Leviathan', { 'Trial by Water', 'Trial-Size Trial by Water' } },
        { 'Fenrir', { 'The Moonlit Path' } }, { 'Diabolos', { 'Waking Dreams' } },
    } },
}

-- artifact armor: a page of its own, a job at a time
local AF = {
    { 'Warrior', 1, 'The Doorman', "The Talekeeper's Truth", "The Talekeeper's Gift", "Borghertz's Warring Hands" },
    { 'Monk', 2, 'Ghosts of the Past', 'The First Meeting', 'True Strength', "Borghertz's Striking Hands" },
    { 'White Mage', 3, 'Messenger from Beyond', 'Prelude of Black and White', "Pieuje's Decision", "Borghertz's Healing Hands" },
    { 'Black Mage', 4, 'The Three Magi', 'Recollections', 'The Root of the Problem', "Borghertz's Sorcerous Hands" },
    { 'Red Mage', 5, 'The Crimson Trial', 'Enveloped in Darkness', 'Peace for the Spirit', "Borghertz's Vermillion Hands" },
    { 'Thief', 6, 'The Tenshodo Showdown', 'As Thick as Thieves', 'Hitting the Marquisate', "Borghertz's Sneaky Hands" },
    { 'Paladin', 7, 'Sharpening the Sword', "A Boy's Dream", 'Under Oath', "Borghertz's Stalwart Hands" },
    { 'Dark Knight', 8, 'Dark Legacy', 'Dark Puppet', 'Blade of Evil', "Borghertz's Shadowy Hands" },
    { 'Beastmaster', 9, 'Wings of Gold', 'Scattered into Shadow', 'A New Dawn', "Borghertz's Wild Hands" },
    { 'Bard', 10, 'Painful Memory', 'The Requiem', 'The Circle of Time', "Borghertz's Harmonious Hands" },
    { 'Ranger', 11, 'Sin Hunting', 'Fire and Brimstone', 'Unbridled Passion', "Borghertz's Chasing Hands" },
    { 'Samurai', 12, 'The Sacred Katana', 'Yomi Okuri', 'A Thief in Norg!?', "Borghertz's Loyal Hands" },
    { 'Ninja', 13, '20 in Pirate Years', "I'll Take the Big Box", 'True Will', "Borghertz's Lurking Hands" },
    { 'Dragoon', 14, "A Craftsman's Work", 'Chasing Quotas', 'Knight Stalker', "Borghertz's Dragon Hands" },
    { 'Summoner', 15, 'The Puppet Master', 'Class Reunion', 'Carbuncle Debacle', "Borghertz's Calling Hands" },
    { 'Blue Mage', 16, 'Beginnings', 'Omens', 'Transformations' },
    { 'Corsair', 17, 'Equipped for All Occasions', 'Navigating the Unfriendly Seas', 'Against All Odds' },
    { 'Puppetmaster', 18, 'The Wayward Automaton', 'Operation Teatime', 'Puppetmaster Blues' },
    { 'Dancer', 19, 'The Unfinished Waltz', 'The Road to Divadom', 'Comeback Queen', later = true },
    { 'Scholar', 20, 'On Sabbatical', 'Downward Helix', 'Seeing Blood Red', later = true },
}
U.AF = AF

local function quest(name)
    return db.by_name[db.norm(name)]
end
U.quest = quest

-----------------------------------
-- the jobs the game says you have
-----------------------------------
-- packet 0x01B (at every zone change): which jobs are open, one bit each; bit 0 is the support job.
-- The six jobs everyone starts with are always in it; without them it isn't what we think it is, and is left alone.
function U.packet(id, data)
    if id ~= 0x01B or #data < 0x10 or U.cfg == nil then return false end
    local a, b, c = data:byte(0x0D, 0x0F)
    local mask = a + b * 256 + c * 65536
    if math.floor(mask / 2) % 64 == 63 and U.cfg.jobs ~= mask then
        U.cfg.jobs = mask
        return true
    end
    return false
end

function U.has_job(job)
    local mask = U.cfg and U.cfg.jobs
    if type(mask) == 'number' and math.floor(mask / 2 ^ job) % 2 == 1 then return true end
    if job == 0 then return false end
    local ok, l = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():GetJobLevel(job) end)
    return ok and (tonumber(l) or 0) > 0
end

local function best_level()
    local top = 0
    for j = 1, 22 do
        local ok, l = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():GetJobLevel(j) end)
        if ok then top = math.max(top, tonumber(l) or 0) end
    end
    return top
end

-- how an item stands: { name, done, without = done some other way than the quest, e = the quest to show, status, note }
function U.look(it, lvl)
    local r = { name = it[1], level = it.level, note = it.note, status = db.UNKNOWN }
    local rank = { active = 4, open = 3, locked = 2, unknown = 1 }
    for _, name in ipairs(it[2]) do
        local e = quest(name)
        if e then
            local s = db.status(e, lvl)
            if s == db.DONE then r.done, r.e, r.status = true, e, s break end
            if r.e == nil or rank[s] > rank[r.status] then r.e, r.status = e, s end
        end
    end
    if not r.done then
        if (it.job and U.has_job(it.job)) or (it.key and bag.has_key(it.key)) or (it.reach and best_level() >= it.reach) then
            r.done, r.without, r.status = true, true, db.DONE
        end
    end
    if r.status == db.OPEN and it.level and lvl and lvl < it.level then r.status = db.LOCKED end
    -- the chain to it: the first quest before it that isn't done
    if r.e and not r.done and r.status == db.LOCKED then
        local e, seen = r.e, {}
        while e and e.nprereq and not seen[e.key] do
            seen[e.key] = true
            local p = db.by_name[e.nprereq]
            if p == nil or db.status(p, lvl) == db.DONE then break end
            e = p
        end
        if e ~= r.e then r.first = e end
    end
    return r
end

-- what a quest opens, for the suggestions: { name, done, level }
local index = nil
function U.reset() index = nil end
function U.of(e)
    if index == nil then
        index = {}
        for _, page in ipairs(U.PAGES) do
            for _, it in ipairs(page.items) do
                for _, name in ipairs(it[2]) do
                    local q = quest(name)
                    if q then index[q.key] = { it = it, page = page.key } end
                end
            end
        end
    end
    local x = index[e.key]
    if x == nil then return nil end
    if x.page == 'jobs' or x.page == 'limits' or x.page == 'travel' then
        return { name = x.page == 'limits' and ('the way to ' .. x.it[1]:lower()) or x.it[1], done = U.look(x.it).done, level = x.it.level }
    end
    return nil
end

return U
