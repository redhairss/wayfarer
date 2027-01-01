--[[
Wayfarer - cdata/fuller.lua
Fuller steps for quests and missions whose walkthrough in the Journal data leaves something out (a fight, a key item,
the way back) or differs from the server. Same form as cdata/walkthroughs.lua; these take the place of the Journal's steps.
Written for Wayfarer in its own words, checked against BG-Wiki (bg-wiki.com) and the server's own scripts (LandSandBoat).
]]
local Q = {}
local function q(key, name, steps, more)
    local o = more or {}
    o.name, o.steps = name, steps
    Q[key] = o
end

-----------------------------------
-- the weapon skill trials: one course for all of them
-----------------------------------
local function trial(key, name, npc, where, weapon, skill, level, nm, spot, way)
    q(key, name, {
        { string.format("At level 71 or higher with %s skill %d or more, speak with %s in %s to receive the %s and the key item Weapon training guide. Only one weapon skill quest can be open at a time.", skill, level, npc, where, weapon) },
        string.format("Equip the %s and use weapon skills on enemies that are worth experience. It needs 300 points; closing skillchains counts for more. It is ready when its elemental resistances are gone from your equipment window.", weapon),
        string.format("Trade the %s to %s in %s to receive the key item Map to the Annals of Truth.", weapon, npc, where),
        { way .. " Examine the ??? there and defeat " .. nm .. ".", at = spot },
        { "Examine the same ??? again, where " .. nm .. " fell, to receive the key item Annals of Truth. Do this before you leave the area.", at = spot },
        string.format("Return to %s in %s to learn the weapon skill.", npc, where) }, { npc = npc })
end
trial('q:bastok:66', 'Weight of Your Limits', 'Iron Eater', 'Metalworks (J-8)', 'Axe of Trials', 'Great Axe', 240, 'Greenman', { 121, -324, 474, 1 },
    "Travel to The Sanctuary of Zi'Tah and go to its far northern side; the way in from Ro'Maeve is the closest.")
trial('q:bastok:67', 'Shoot First, Ask Questions Later', 'Cid', 'Metalworks (H-8)', 'Gun of Trials', 'Marksmanship', 250, 'Beet Leafhopper', { 153, -11, -177, -19 },
    "Travel to The Boyahda Tree. On the second map take the tunnel at (G-10) south to (J-8) on the third map. Bring Silent Oil.")
trial('q:bastok:68', 'Inheritance', 'Gumbah', 'Bastok Mines (J-7)', 'Sword of Trials', 'Great Sword', 250, 'Maharaja', { 125, -660, -338, 0 },
    "Travel to Western Altepa Desert and go to the south side of the oasis at (E-9).")
trial('q:bastok:69', 'The Walls of Your Mind', 'Oggbi', 'Port Bastok (E-6)', 'Knuckles of Trials', 'Hand-to-Hand', 250, 'Bodach', { 167, 20, -140, 17 },
    "Travel to Bostaunieux Oubliette, through the eastern door of Chateau d'Oraguille's entry hall. Go south and west, drop down at (E-7), then follow the path to (I-8). Bring Silent Oil.")
trial('q:sandoria:98', 'Methods Create Madness', 'Balasiel', "Southern San d'Oria (F-7)", 'Spear of Trials', 'Polearm', 240, 'Water Leaper', { 176, 107, -125.3, 0.7 },
    "Travel to Sea Serpent Grotto with a Sahagin Key for the Ornamented Door at (J-10). Go through it and south over the bridge to (H-6).")
trial('q:sandoria:99', 'Souls in Shadow', 'Novalmauge', 'Bostaunieux Oubliette (G-8)', 'Scythe of Trials', 'Scythe', 240, 'Mokumokuren', { 160, 118, -281, 36 },
    "Travel to Den of Rancor; the way in by the temple needs the key item Paintbrush of souls. Turn east where the first room opens up, follow the north tunnel to the large room and go south to (I-13).")
trial('q:sandoria:102', 'Old Wounds', 'Curilla', "Chateau d'Oraguille (I-9)", 'Sapara of Trials', 'Sword', 240, 'Girtablulu', { 208, -145, 446, 2 },
    "Travel to Quicksand Caves by the Altepa Gate in the desert's west. The key item Loadstone, from the quest Open Sesame, works the floor switches alone. Go to the large northern room at (I-6).")
trial('q:windurst:85', 'From Saplings Grow', 'Perih Vashai', 'Windurst Woods (K-7)', 'Bow of Trials', 'Archery', 250, 'Stolas', { 113, -157, 198.2, -8 },
    "Travel to Cape Teriggan, through Kuftal Tunnel if you have no crystal there, and go to (G-7).")
trial('q:windurst:86', 'Orastery Woes', 'Kuroido-Moido', 'Port Windurst (E-6)', 'Club of Trials', 'Club', 230, 'Eldhrimnir', { 122, 197, -27.5, -8 },
    "Travel to Ro'Maeve and go past the Moongate to (M-8), in front of a closed tunnel. The dolls and weapons there notice magic.")
trial('q:windurst:87', 'Blood and Glory', 'Shantotto', 'Windurst Walls (K-7)', 'Pole of Trials', 'Staff', 230, 'Cailleach Bheur', { 205, 119, 144, 20 },
    "Travel to Ifrit's Cauldron. From the crystal go up to the rim, drop off the ledge at (J-4) and take the tunnel at (J-8); it is the bridge to the north. On foot from the jungle, bring an Ice Cluster for the Flame Spout.")
trial('q:jeuno:59', 'Axe the Competition', 'Brutus', 'Upper Jeuno (G-7)', 'Pick of Trials', 'Axe', 240, 'Yallery Brown', { 159, 218, 206, -8 },
    "Travel to Temple of Uggalepih. Go through the granite door at (J-7), leave the temple at (K-3), and follow the right wall outside to the next way in. The spot is at (G-9).")
trial('q:outlands:13', 'Cloak and Dagger', 'Jakoh Wahcondalo', 'Kazham (J-9)', 'Dagger of Trials', 'Dagger', 230, 'Baronial Bat', { 212, 52.8, 19.9, -1 },
    "Travel to Gustav Tunnel. Take the western tunnel at (G-9), keep east at the fork, and leave the large room by the tunnel at (I-8). The spot is at (I-9).")
trial('q:outlands:146', 'The Potential Within', 'Jaucribaix', 'Norg (K-8)', 'Tachi of Trials', 'Great Katana', 250, 'Kettenkaefer', { 174, 200, 99, 11 },
    "Travel to Kuftal Tunnel. Go north at the first junction as far as (I-5), then southeast to (L-7). Bring Silent Oil and Prism Powder.")
trial('q:outlands:147', 'Bugi Soden', 'Ryoma', 'Norg (H-8)', 'Kodachi of Trials', 'Katana', 250, 'Megapod Megalops', { 213, 110, 162, 15 },
    "Travel to Labyrinth of Onzozo. Take the eastern tunnel at (H-9), the tunnel at (J-8) in the large room, then the one at (H-7), and go north to (I-5).")

-----------------------------------
-- Borghertz's hands: one course for all fifteen jobs
-----------------------------------
local BORG = {
    { 44, 'Warring', 'Warrior', "The Talekeeper's Truth", 'The Eldieme Necropolis', 'Eldieme Coffer Key', "Fighter's Cuisses in Castle Zvahl Baileys and the Fighter's Mask in Crawlers' Nest" },
    { 45, 'Striking', 'Monk', 'The First Meeting', "Crawlers' Nest", 'Nest Coffer Key', 'Temple Cyclas in Beadeaux and the Temple Crown in Garlaige Citadel' },
    { 46, 'Healing', 'White Mage', 'Prelude of Black and White', 'Beadeaux', 'Beadeaux Coffer Key', "Healer's Pantaloons in Crawlers' Nest and the Healer's Cap in Garlaige Citadel" },
    { 47, 'Sorcerous', 'Black Mage', 'Recollections', 'Garlaige Citadel', 'Garlaige Coffer Key', "Wizard's Coat in Monastic Cavern and the Wizard's Tonban in The Eldieme Necropolis" },
    { 48, 'Vermillion', 'Red Mage', 'Enveloped in Darkness', 'The Eldieme Necropolis', 'Eldieme Coffer Key', "Warlock's Tabard in Castle Oztroja and the Warlock's Tights in Garlaige Citadel" },
    { 49, 'Sneaky', 'Thief', 'As Thick as Thieves', 'Monastic Cavern', 'Davoi Coffer Key', "Rogue's Culottes in Castle Oztroja and the Rogue's Vest in Castle Zvahl Baileys" },
    { 50, 'Stalwart', 'Paladin', "A Boy's Dream", 'The Eldieme Necropolis', 'Eldieme Coffer Key', 'Gallant Breeches in Beadeaux and the Gallant Coronet in Garlaige Citadel' },
    { 51, 'Shadowy', 'Dark Knight', 'Dark Puppet', 'The Eldieme Necropolis', 'Eldieme Coffer Key', 'Chaos Cuirass in Castle Oztroja and the Chaos Flanchard in Monastic Cavern' },
    { 52, 'Wild', 'Beastmaster', 'Scattered Into Shadow', "Crawlers' Nest", 'Nest Coffer Key', 'Beast Jackcoat in Beadeaux and the Beast Helm in Garlaige Citadel' },
    { 53, 'Harmonious', 'Bard', 'The Requiem', 'Castle Zvahl Baileys', 'Zvahl Coffer Key', "Choral Cannions in Castle Oztroja and the Choral Roundlet in Crawlers' Nest" },
    { 54, 'Chasing', 'Ranger', 'Fire and Brimstone', 'Garlaige Citadel', 'Garlaige Coffer Key', "Hunter's Braccae in Crawlers' Nest and the Hunter's Jerkin in Monastic Cavern" },
    { 55, 'Loyal', 'Samurai', 'Yomi Okuri', 'Kuftal Tunnel', 'Kuftal Coffer Key', 'Myochin Haidate in Quicksand Caves and the Myochin Domaru in Temple of Uggalepih' },
    { 56, 'Lurking', 'Ninja', "I'll Take the Big Box", "Ifrit's Cauldron", 'Cauldron Coffer Key', 'Ninja Kyahan in Sea Serpent Grotto and the Ninja Hatsuburi in The Boyahda Tree' },
    { 57, 'Dragon', 'Dragoon', 'Chasing Quotas', 'The Boyahda Tree', 'Boyahda Coffer Key', "Drachen Mail in Ifrit's Cauldron and the Drachen Greaves in Quicksand Caves" },
    { 58, 'Calling', 'Summoner', 'Class Reunion', 'Sea Serpent Grotto', 'Grotto Coffer Key', "Evoker's Doublet in Temple of Uggalepih and the Evoker's Pigaches in Toraimarai Canal" },
}
local SHOP, CRATES, TORCH = { 244, -5, 48, 1, 'Guslam' }, { 246, -51, -4, 8 }, { 161, 63, 21, -24, 'Torch' }
for _, b in ipairs(BORG) do
    local id, word, job, before, zone, key, more = unpack(b)
    q('q:jeuno:' .. id, "Borghertz's " .. word .. ' Hands', {
        { string.format("As a %s of level 50 or higher who has done the quest %s, speak with Guslam in Upper Jeuno (H-8), in the Durable Shields shop. Only one of Borghertz's quests can be open at a time.", job, before), at = SHOP },
        string.format("Obtain %s %s. The monsters of %s drop it. A Thief can pick the coffer's lock instead.", key:find('^[AEIOU]') and 'an' or 'a', key, zone),
        string.format("Trade the %s to a Treasure Coffer in %s to receive the key item Old gauntlets. Any job will do.", key, zone),
        { string.format("Return to Guslam in Upper Jeuno (H-8) with the gauntlets. As a %s you can now also open two more coffers for your armor: the %s.", job, more), at = SHOP },
        { "Only if these are your first gloves from Borghertz: speak with Deadly Minnow in the same shop in Upper Jeuno (H-8).", at = { 244, -5, 48, 1, 'Deadly Minnow' } },
        { "Only if these are your first gloves from Borghertz: speak with Yin Pocanakhu in Lower Jeuno (J-8), at the Tenshodo, and pay the 1,000 gil.", at = { 245, 35, -43, 4, 'Yin Pocanakhu' } },
        { "Examine the ??? by the crates in Port Jeuno (H-8), below the Duty-Free Shop.", at = CRATES },
        { "Travel to Castle Zvahl Baileys and examine a Torch at (F-8) on the first map. Defeat the Dark Spark that comes out.", at = TORCH },
        { "Examine the Torch in Castle Zvahl Baileys again to receive the key item Shadow flames.", at = TORCH },
        { "Go back to the ??? by the crates in Port Jeuno (H-8) to receive your gloves.", at = CRATES } })
end

-----------------------------------
-- San d'Oria
-----------------------------------
q('q:sandoria:85', 'Enveloped in Darkness', {
    "As a Red Mage of level 50 or higher who has done The Crimson Trial, speak with Curilla in Chateau d'Oraguille (I-9) and accept, to receive the key item Old pocket watch. Other jobs can do the rest.",
    "Speak with Pagisalis in Northern San d'Oria (L-7), in the basement of the Cathedral.",
    "Obtain a Velvet Cloth.",
    "Trade the Velvet Cloth to Pagisalis in Northern San d'Oria (L-7) to receive the key item Old boots.",
    "Speak with Curilla in Chateau d'Oraguille (I-9) again.",
    "Obtain a Nest Chest Key. The monsters of Crawlers' Nest drop it.",
    "Trade the Nest Chest Key to a Treasure Chest in Crawlers' Nest to receive the key item Crawler blood.",
    "Examine the ??? at (I-10) on the second map of Crawlers' Nest and bury the boots and the blood.",
    "Wait about a minute, then examine the ??? at (I-10) in Crawlers' Nest once more to receive the Warlock's Boots." })
q('q:sandoria:86', 'Peace for the Spirit', {
    "As a Red Mage of level 50 or higher, speak with Curilla in Chateau d'Oraguille (I-9). Other jobs can do the rest.",
    "Speak with Sharzalion in Southern San d'Oria (K-6), in the Lion Springs Tavern.",
    "Defeat Miser Murphy in Fei'Yin, at (H-8) on the first map.",
    "Obtain an Antique Coin. Miser Murphy in Fei'Yin drops it.",
    { "Trade the Antique Coin to the Dry Fountain in Fei'Yin (H-8).", at = { 204, -17, 71, -16, 'Dry Fountain' } },
    "Return to Sharzalion in Southern San d'Oria (K-6) and tell of the fountain.",
    "Speak with Daggao, who is in the same tavern in Southern San d'Oria.",
    { "Travel to Garlaige Citadel, behind the first banishing gate, and examine the Oaken Box at (G-8) on the second map. Defeat the Guardian Statue. If nothing happens, take off Sneak.", at = { 200, -164, 225, 0, 'Oaken Box' } },
    "Obtain a Nail Puller. The Guardian Statue in Garlaige Citadel drops it.",
    { "Trade the Nail Puller to the same Oaken Box in Garlaige Citadel (G-8).", at = { 200, -164, 225, 0, 'Oaken Box' } },
    "Enter Northern San d'Oria for the last scene and the Warlock's Chapeau." })
q('q:sandoria:91', "A Boy's Dream", {
    "As a Paladin of level 50 or higher, speak with Ailbeche in Northern San d'Oria (J-8).",
    "Speak with Exoroche in Southern San d'Oria (K-7), at Helbort's Blades.",
    "Return to Ailbeche in Northern San d'Oria (J-8) and speak again. If you skip this, the next trade is lost.",
    { "Obtain a Giant Shell Bug, better two or more: one is traded, the others are your bait. Dreadbug drops them; examine the ??? southwest of (H-9) on the second map of Crawlers' Nest to call it.", at = { 197, -18, 124, -8 } },
    "Trade one Giant Shell Bug to Ailbeche in Northern San d'Oria (J-8).",
    "Obtain an Odontotyrannus: fish in Castle Oztroja with a Giant Shell Bug as bait and a rod for big fish. The monster you pull up drops it.",
    "Trade the Odontotyrannus to Zaldon in Selbina (H-9), in the Fishermen's Guild, to receive the key item Knight's boots.",
    "Show the boots to Ailbeche in Northern San d'Oria (J-8).",
    "Speak with Exoroche in Southern San d'Oria (K-7) about the boots.",
    { "Examine the door of Prince Trion's room in Chateau d'Oraguille (H-7) to receive the Gallant Leggings.", at = { 233, -38, 73, -3, "Prince Royal's Rm" } } })
q('q:sandoria:92', 'Under Oath', {
    { "As a Paladin of level 50 or higher, examine the door of Prince Trion's room in Chateau d'Oraguille (H-7). Other jobs can do the rest.", at = { 233, -38, 73, -3, "Prince Royal's Rm" } },
    "Speak with Vemalpeau in Southern San d'Oria (M-7), inside the house.",
    "Speak with Najjar in Southern San d'Oria (K-6), in the Lion Springs Tavern.",
    "Speak with Ullasa in Southern San d'Oria (B-6), in the Count's Manor.",
    "Obtain a Zvahl Coffer Key. The Ahriman and the demons of Castle Zvahl Baileys drop it. A Thief can pick the coffer's lock instead.",
    "Trade the Zvahl Coffer Key to a Treasure Coffer in Castle Zvahl Baileys to receive the key item Mique's paintbrush.",
    "Return to Vemalpeau in Southern San d'Oria (M-7) with the paintbrush.",
    "Go upstairs in Vemalpeau's house and examine the painting to receive the key item Strange sheet of paper.",
    "Take the sheet of paper to Exoroche in Southern San d'Oria (K-7).",
    "Travel to Davoi and examine the Village Well at (G-9). Defeat One-eyed Gwajboj and Three-eyed Prozpuz.",
    "Obtain a Well Weight. One-eyed Gwajboj in Davoi drops it.",
    "Trade the Well Weight to the Village Well in Davoi (G-9) to receive the key item Knight's confession.",
    "Speak with Ailbeche in Northern San d'Oria (J-8).",
    { "Travel to Jugner Forest and walk up to the Maiden's Spring at (E-6). A scene starts when you are close.", at = { 104, -484, 292, 0, "Maiden's Spring" } },
    { "Go back to the door of Prince Trion's room in Chateau d'Oraguille (H-7) for your reward.", at = { 233, -38, 73, -3, "Prince Royal's Rm" } } })
q('q:sandoria:93', 'The Holy Crest', {
    "At level 30 or higher, speak with Ceraulian in Port San d'Oria (I-9), in Cargo Room A.",
    "Speak with Novalmauge in Bostaunieux Oubliette (G-8), who walks up and down near there. The way in is through Chateau d'Oraguille, which opens at rank 2 or on mission 2-3.",
    { "Speak with Morjean in Northern San d'Oria (L-7), in the Cathedral's manuscript room. The quest is in your log from here.", at = { 231, 99, 116, 0, 'Morjean' } },
    "Obtain a Pickaxe.",
    "Trade the Pickaxe to an Excavation Point in Maze of Shakhrami to receive a Wyvern Egg. Other finds don't count; go on with more pickaxes.",
    { "Return to Morjean in Northern San d'Oria (L-7) with the Wyvern Egg in your bag.", at = { 231, 99, 116, 0, 'Morjean' } },
    { "Trade the Wyvern Egg to the ??? in Meriphataud Mountains (K-8), at the foot of Drogaroga's Spine.", at = { 119, 641, 7, -15 } },
    "Speak with Rahal in Chateau d'Oraguille (H-9) to receive the key item Dragon curse remedy.",
    { "Travel to Ghelsba Outpost and examine the Hut Door. Win the battlefield The Holy Crest to become a Dragoon.", at = { 140, -162, 78, -11, 'Hut Door' } } })
q('q:sandoria:109', 'Tea with a Tonberry?', {
    "Speak with Sobane in Southern San d'Oria (D-6). If nothing happens after Signed in Blood, change areas first.",
    "Obtain an Attohwa Ginseng. Gallinippers and Ogreflies in Attohwa Chasm drop it.",
    "Trade the Attohwa Ginseng to Anguenet in Carpenters' Landing (J-10) to receive the key item Tonberry blackboard. Come in from Jugner Forest at (J-8).",
    "Buy a barge ticket and board the barge that goes to Central Landing by Emfea Way. It leaves at 0:50 from the docks beside Anguenet in Carpenters' Landing (J-10). On board, speak with Riche and ask all five questions.",
    "Obtain a Treasury Gold. The Shadows of Fei'Yin drop it.",
    { "Trade the Treasury Gold to the ??? in Davoi (J-11) and defeat Hematic Cyst.", at = { 149, 189.2, -383.9, 1.3 } },
    { "Examine the ??? in Davoi (J-11) again for a scene.", at = { 149, 189.2, -383.9, 1.3 } },
    "Return to Sobane in Southern San d'Oria (D-6) for your reward." })
q('q:sandoria:113', "Lure of the Wildcat (San d'Oria)", {
    "Speak with Amutiyaal in Southern San d'Oria (L-6) to receive the key item Red Sentinel badge. Then speak with these twenty people, in any order.",
    "In Southern San d'Oria: Daggao (K-5), Authere (J-9), Rouva and Femitte (I-8), Deraquien (G-8).",
    "In Northern San d'Oria: Giaunne (I-9), Maloquedil and Anilla (J-8), Phairupegiont (H-8), Bertenont (E-4).",
    "In Chateau d'Oraguille: Halver and Curilla (I-9), Rahal (H-9), Perfaumand (H-7), Chalvatot (F-7).",
    "In Port San d'Oria: Perdiouvilet (G-7), Pomilla and Cherlodeau (H-8), Parcarin (H-10), Rugiette (J-8).",
    "Return to Amutiyaal in Southern San d'Oria (L-6), who swaps the badge for the key item Red invitation card.",
    "Once you are one of Salaheem's Sentinels, speak with Naja Salaheem in Aht Urhgan Whitegate (I-10) with the card. She pays more for each city you have done." })

-----------------------------------
-- Bastok
-----------------------------------
q('q:bastok:28', 'Blade of Darkness', {
    "At level 30 or higher, speak with Gumbah in Bastok Mines (J-7), upstairs, more than once if needed: the right talk is about Zeid.",
    "Keep one place free in your bag. Travel to Palborough Mines, go up to the third map, board the boat at (H-8) and pull the Dock Lever. After the scene you hold the Chaosbringer.",
    "Equip the Chaosbringer and strike down 100 enemies with it. Any enemy counts, but the last blow must be yours and a plain hit of the sword: no weapon skill, no spell, no helper.",
    "Lost the sword? Ride the boat in Palborough Mines again. The count starts over.",
    "After the 100 kills, travel to Pashhow Marshlands and walk into Beadeaux from there. The scene makes you a Dark Knight." })
q('q:bastok:52', 'The First Meeting', {
    "As a Monk of level 50 or higher, speak with Oggbi in Port Bastok (E-6), in the Steaming Sheep. If you just did Ghosts of the Past, change areas first. Other jobs can do the rest.",
    "Travel to Fei'Yin, enter Qu'Bia Arena and come straight back out to receive the key item Letter from Dalzakk.",
    { "Travel to Davoi and examine the Hide Flap of the huts near (F-7). Defeat Deloknok and Bilopdop.", at = { 149, -124, -43, 3, 'Hide Flap' } },
    { "The Hide Flap has moved to another hut in Davoi nearby. Find it and examine it to receive the key item San d'Orian martial arts scroll.", at = { 149, -124, -43, 3, 'Hide Flap' } },
    "Return to Oggbi in Port Bastok (E-6) to receive the Temple Gaiters." })
q('q:bastok:59', 'Blade of Evil', {
    "As a Dark Knight of level 50 or higher who has done Dark Puppet, enter Beadeaux from Pashhow Marshlands. Other jobs can do the rest.",
    "Obtain a Quadav Mage Blood. Topaz Quadavs in Beadeaux drop it.",
    { "Travel to Middle Delkfutt's Tower. The teleporter at (J-6) on the 7th floor leads down to a closed round room. Trade the Quadav Mage Blood to the ??? there and defeat Gerwitz's Scythe.", at = { 157, 84, 77, -79 } },
    { "Take the teleporter in Middle Delkfutt's Tower back up. The scene there ends the quest and gives you the Chaos Burgeonet.", at = { 157, 84, 77, -79, 'the teleporter' } } })
q('q:bastok:74', 'Brygid the Stylist Returns', {
    "Do Brygid the Stylist first. Speak with Brygid in Bastok Markets (K-9) while you wear at least one piece of plain artifact armor, not a +1. You hear which body armor and which leg armor to wear next.",
    "Put on both of those pieces, whatever they are, and speak with Brygid in Bastok Markets (K-9) again. Choose one of the level 50 body armors.",
    "You are told which Subligar to bring for it. The Fomors of Phomiuna Aqueducts drop them, each job another one; those of Sacrarium do too.",
    "Trade that Subligar to Brygid in Bastok Markets (K-9) to receive the body armor. You can do this again for another one." })
q('q:bastok:78', 'Return to the Depths', {
    "With Bastok fame 5, speak with Ayame in Metalworks (K-7).",
    "Enter Oldton Movalpolos for a scene.",
    "Obtain a Misareaux Garlic. The Orcs of Misareaux Coast drop it.",
    "Trade the Misareaux Garlic to Muckvix in Lower Jeuno (H-10), in the Junk Shop, to receive 2,000 gil and the key item Letter from Muckvix.",
    { "Trade 10,000 gil to Magriffon in Kazham (I-7), in the inn, to receive the key items Letter from Magriffon and Providence pot. You get the money back later.", at = { 250, 60.6, -33.9, -12, 'Magriffon' } },
    "Return to Muckvix in Lower Jeuno (H-10), who swaps them for the key item Pungent providence pot.",
    "Go back to Oldton Movalpolos for a scene, then speak with Tarnotik there and say yes both times.",
    "Obtain an Ahriman Tears for each of you.",
    "Trade the Ahriman Tears to Tarnotik in Oldton Movalpolos to be taken to the mine shaft. Each try costs another one.",
    "In Mine Shaft #2716, examine the Shaft Entrance twice and win the battlefield Return to the Depths against Twilotak. Up to six can enter; no Trusts. You get the 10,000 gil back.",
    "Return to Ayame in Metalworks (K-7) to receive the Bowyer Ring.",
    "Afterwards, Ravorara in Port Bastok pays 1,000 gil for the pungent pot." })

-----------------------------------
-- Windurst
-----------------------------------
q('q:windurst:53', 'To Catch a Falling Star', {
    "Speak with Sigismund in Port Windurst (E-7), on top of the Orastery.",
    "Speak with Tohopka, who stands beside Sigismund in Port Windurst (E-7).",
    "Obtain a Pugil Scales. Pugils drop them, and there are some in East Sarutabaruta.",
    { "Go to the Twinkle Tree in West Sarutabaruta (I-6), on Starfall Hillock. Between 0:00 and 3:00 at night, trade the Pugil Scales to it to receive a Starfall Tear.", at = { 115, 156, 333.7, -40.8, 'Twinkle Tree' } },
    "Trade the Starfall Tear to Sigismund in Port Windurst (E-7) to receive the Fish Scale Shield." })
q('q:windurst:67', 'Recollections', {
    "As a Black Mage of level 50 or higher, speak with Chumimi in Heavens Tower, in the basement. If you just did The Three Magi, leave the tower first.",
    "Obtain a Bag of Seeds. Fire Elementals and Water Elementals drop it, deep in Crawlers' Nest near (H-8) on the third map. They are only there while the weather fits; it is the same weather as in the fields outside.",
    "Trade the Bag of Seeds to Chumimi in Heavens Tower.",
    "Obtain a Whine Cellar Key. The Demon Generals, Magistrates, Chancellors and Commanders of Castle Zvahl Baileys drop it, at the bottom of the four corner towers.",
    { "Enter Castle Zvahl Keep, keep to the right wall and trade the Whine Cellar Key to the Ore Door at (H-7) to receive the key item Foe Finder Mk. I.", at = { 162, -14, 69, 0, 'Ore Door' } },
    "Return to Chumimi in Heavens Tower to receive the Wizard's Sabots." })
q('q:windurst:71', 'Hitting the Marquisate', {
    "As a Thief of level 50 or higher, speak with Nanaa Mihgo in Windurst Woods (J-3) to receive the key item Cat Burglar's note. If you just did As Thick as Thieves, change areas first.",
    { "Speak with Yatniel in Lower Jeuno (G-10), on the top floor.", at = { 245, -66.8, -126.6, -7, 'Yatniel' } },
    "Obtain Quake Grenade x4.",
    { "Trade the Quake Grenade x4 to Yatniel in Lower Jeuno (G-10). The quest can't end without this.", at = { 245, -66.8, -126.6, -7, 'Yatniel' } },
    { "Speak with Hagain in Mhaura (H-8), upstairs in the inn, to receive the key item Bomb incense.", at = { 249, 12.6, 81.4, -16, 'Hagain' } },
    { "Use the incense at seven spots of Garlaige Citadel, in this order; they are up in the ceiling. The first ??? is at (I-9).", at = { 200, -220, 194.2, -5.5 } },
    { "The second ??? in Garlaige Citadel is just west of the first, at (H-9).", at = { 200, -259.9, 194.4, -5.5 } },
    { "The third ??? in Garlaige Citadel is behind Banishing Gate #1, at (F-9) on the second map.", at = { 200, -245.6, 139.9, -5.5 } },
    { "The fourth ??? in Garlaige Citadel is across the hall to the east.", at = { 200, -194.2, 140, -5.5 } },
    { "The fifth ??? in Garlaige Citadel is back toward the gate, at (G-8).", at = { 200, -139.9, 154.5, -5.5 } },
    { "The sixth ??? in Garlaige Citadel is north of the large room, at (G-7). Walk around the edge: there are holes in the middle.", at = { 200, -140, 286, -5.5 } },
    { "The seventh ??? in Garlaige Citadel is at (I-6). It wakes the bomb Chandelier: claim it at once, or it blows itself up and you must wait ten minutes. If you leave the citadel, all seven start over.", at = { 200, 19.9, 325.8, -5.5 } },
    "Obtain a Chandelier Coal. Chandelier in Garlaige Citadel drops it.",
    { "Trade the Chandelier Coal to Hagain in Mhaura (H-8).", at = { 249, 12.6, 81.4, -16, 'Hagain' } },
    "Return to Nanaa Mihgo in Windurst Woods (J-3). Any answer will do.",
    "Obtain a Pickaxe.",
    { "Trade the Pickaxe to the ??? in La Theine Plateau for your reward. If the trade is refused, step into Ordelle's Caves and back out first.", at = { 102, -73, -443.1, 54.6 } } })
q('q:windurst:75', 'I Can Hear a Rainbow', {
    "Obtain a Carbuncle's Ruby. Leeches drop it, not often. Keep it in your bag for the whole quest.",
    { "At level 30 or higher, examine the door of the House of the Hero in Windurst Walls (G-3).", at = { 239, -26, 260, -13, 'House of the Hero' } },
    "Now enter areas while the weather is on; a short scene confirms each of the seven colors. Waiting inside for it to change does nothing, and weather from a spell doesn't count. Ask a weather forecaster in town what is coming.",
    "Orange is a clear sky in any field. Yellow is dust, often in Tahrongi Canyon.",
    "Green is wind, often in Buburimu Peninsula. Blue is rain, often in the marsh and jungles.",
    "Violet is thunder, often in Pashhow Marshlands.",
    "Indigo is snow, nearly always in Beaucedine Glacier.",
    "Red is heat, the rare one. The Altepa deserts have it all year; look in at Western Altepa Desert now and then.",
    { "Trade the Carbuncle's Ruby to the ??? in La Theine Plateau (G-6) to become a Summoner.", at = { 102, -179, 254, 8 } } })
q('q:windurst:82', 'Class Reunion', {
    { "As a Summoner of level 50 or higher, examine the door of the House of the Hero in Windurst Walls (G-3) to receive the key item Carbuncle's Tear. If you just did The Puppet Master, change areas first.", at = { 239, -26, 260, -13, 'House of the Hero' } },
    "Speak with Koru-Moru in Windurst Walls (E-7).",
    "Obtain Astragalos x4.",
    "Trade the Astragalos x4 to Koru-Moru in Windurst Walls (E-7).",
    { "Speak with Fuepepe in Windurst Waters (L-6), in the Aurastery, a few times if needed.", at = { 238, 161, 161, -2, 'Fuepepe' } },
    { "Speak with Furakku-Norakku in Windurst Waters (G-8), in the Optistery.", at = { 238, -19, 101, -5, 'Furakku-Norakku' } },
    "Speak with Shantotto in Windurst Walls (K-7). Go on until you hear of Sunny-Pabonny.",
    "Speak with Gulmama in Northern San d'Oria (E-7) to receive an Ice Pendulum.",
    "Travel to Fei'Yin; the Cloister of Frost is at (I-5) on its second map. Trade the Ice Pendulum to the Protocrystal and win the battlefield Class Reunion against six Dryads.",
    "Return to Koru-Moru in Windurst Walls (E-7) for your reward." })
q('q:windurst:83', 'Carbuncle Debacle', {
    { "As a Summoner of level 50 or higher, examine the door of the House of the Hero in Windurst Walls (G-3). If you just did Class Reunion, change areas first.", at = { 239, -26, 260, -13, 'House of the Hero' } },
    "Speak with Koru-Moru in Windurst Walls (E-7) about Carbuncle.",
    "Speak with Ripapa in Mhaura (I-9) to receive a Lightning Pendulum.",
    "Travel to The Boyahda Tree; the Cloister of Storms is reached through it. Trade the Lightning Pendulum to the Protocrystal and defeat both gremlins in the battlefield Carbuncle Debacle.",
    "Return to Koru-Moru in Windurst Walls (E-7) to receive the key item Daze-breaker charm.",
    "Speak with Agado-Pugado in Rabao (G-9) to receive a Wind Pendulum.",
    "Travel to Cape Teriggan; the Cloister of Gales is at (F-5). Trade the Wind Pendulum to the Protocrystal and defeat Ogmios in the battlefield Carbuncle Debacle.",
    "Return to Koru-Moru in Windurst Walls (E-7) to receive the Evoker's Horn." })
q('q:windurst:91', 'Tuning Out', {
    "Speak with Leepe-Hoppe in Windurst Waters (J-9), at least a minute after you finished Tuning In.",
    "Speak with Jakoh Wahcondalo in Kazham (J-9).",
    "Speak with Romaa Mihgo in Kazham (H-11).",
    { "Travel to Yuhtunga Jungle and examine the ??? at (K-7), above Gemini Falls; the tunnel at (I-7) leads up there. Defeat the five Nasus.", at = { 123, 362.6, 220.1, 4 } },
    { "Examine the ??? above Gemini Falls in Yuhtunga Jungle (K-7) again.", at = { 123, 362.6, 220.1, 4 } },
    "Return to Romaa Mihgo in Kazham (H-11) and report.",
    "Obtain Habaneros, a Black Curry and a Mutton Tortilla.",
    { "Trade the Habaneros, the Black Curry and the Mutton Tortilla together to Comitiolus in Norg (K-8).", at = { 252, 100, -13, -7, 'Comitiolus' } },
    { "Speak with Torino-Samarino in Beaucedine Glacier (I-7), at the tower.", at = { 111, 105, 140, -20, 'Torino-Samarino' } },
    "Return to Leepe-Hoppe in Windurst Waters (J-9) to receive the Cache-nez." })
q('q:windurst:92', 'One Good Deed?', {
    "With Windurst fame 5, speak with Chipmy-Popmy in Port Windurst (C-8), more than once if needed.",
    { "Take the Manaclipper from Bibiki Bay to Purgonorgo Isle. Examine the ??? at (H-9) and defeat the Peerifools; they put you to sleep.", at = { 4, -321.4, -738.1, -2.6 } },
    { "Examine the same ??? on Purgonorgo Isle in Bibiki Bay again to receive the key item Deed to Purgonorgo Isle.", at = { 4, -321.4, -738.1, -2.6 } },
    "Return to Chipmy-Popmy in Port Windurst (C-8) with the deed.",
    "Cross Attohwa Chasm, from Maze of Shakhrami, to its tunnel at (F-6).",
    "Enter Boneyard Gully by that tunnel to receive the key item Map of the Attohwa Chasm.",
    "Return to Chipmy-Popmy in Port Windurst (C-8) for your reward." })

-----------------------------------
-- Jeuno, other areas
-----------------------------------
q('q:jeuno:89', 'Apocalypse Nigh', {
    "After Shadows of the Departed, change areas and wait for the next game day. You also need Zilart Mission 17 and Promathia Mission 8-4 done. Then enter the palace in Ru'Lude Gardens.",
    "Enter Sealion's Den for a scene, then speak with Sueleen there to be taken to the sea.",
    { "Go through to Grand Palace of Hu'Xzoi and examine the Gate of the Gods, the way into the garden.", at = { 34, -20, -283, 0.1, 'Gate of the Gods' } },
    "Travel to Empyreal Paradox and examine the Transcendental Radiance for a scene.",
    "Examine the Transcendental Radiance in Empyreal Paradox again and win the battlefield Apocalypse Nigh against Kam'lanaut and Eald'narche.",
    { "Speak with Aldo in Lower Jeuno (J-8), at the Tenshodo. If nothing happens, wait for the next game day.", at = { 245, 20, -58, 3, 'Aldo' } },
    { "Speak with Gilgamesh in Norg and choose one of the four earrings.", at = { 252, 122.5, -12, -9, 'Gilgamesh' } },
    "Took the wrong one? Drop it, enter Empyreal Paradox, erase your memories at the ??? near the entrance and do the last two quests again." })
q('q:other:7', "Orlando's Antiques", {
    "With a chocobo license and Windurst fame 2, speak with Orlando in Mhaura (G-9).",
    "Collect eight of one kind. For eight he pays: Gold Beastcoin 900 gil, Mythril Beastcoin 800, Silver Beastcoin 750, Beastcoin 600, Teeth Sack 250, Goblin Cup or Fingernail Sack 200, Rotten Meat 150, Goblin Die or Chicken Bone 120, Fish Bones 100.",
    "Take the eight pieces to Orlando in Mhaura (G-9). You can do this again and again, and Windurst fame rises each time." })
q('q:other:29', "It's Raining Mannequins!", {
    "Speak with Fyi Chalmwoh in Mhaura (G-8), in the Goldsmiths' Guild. You need Windurst fame 4.",
    "Speak with Ramona in Selbina (H-9), in the Weavers' Guild, to receive the key item Ye Olde Mannequin Catalogue.",
    { "Speak with Cheupirudaux in Northern San d'Oria (F-3), at the Carpenters' Guild, to receive the key item Mannequin joint diagrams.", at = { 231, -138.2, 250.9, 12, 'Cheupirudaux' } },
    "Obtain a Mannequin Head, a Mannequin Body, a Mannequin Hands, a Mannequin Legs and a Mannequin Feet.",
    "Trade the Mannequin Head, the Mannequin Body, the Mannequin Hands, the Mannequin Legs and the Mannequin Feet together to Fyi Chalmwoh in Mhaura (G-8).",
    "Wait a minute, change areas and speak with Fyi Chalmwoh in Mhaura (G-8) again for your mannequin." })
q('q:other:32', 'Waking the Beast', {
    { "Once you can call all six avatars, examine the ??? in La Theine Plateau (G-6) to receive the key item Rainbow resonator.", at = { 102, -179, 254, 8 } },
    "Win Waking the Beast at each of the six cloisters, in any order. These avatars are far stronger than in their trials, up to 18 can enter, and Trusts are not allowed. Cloister of Flames, in Ifrit's Cauldron: key item Eye of flames.",
    "Cloister of Frost, in Fei'Yin: key item Eye of frost.",
    "Cloister of Gales, in Cape Teriggan: key item Eye of gales.",
    "Cloister of Storms, in The Boyahda Tree: key item Eye of storms.",
    "Cloister of Tides, in Den of Rancor: key item Eye of tides.",
    "Cloister of Tremors, in Quicksand Caves: key item Eye of tremors.",
    "With all six eyes, enter Full Moon Fountain and win Waking the Beast there. Carbuncle calls one avatar at three quarters of its health, two at half and three at a quarter. Then five Carbuncles come at once. If you lose, you keep the eyes.",
    { "Return to the ??? in La Theine Plateau (G-6) with the key item Faded ruby to complete the quest.", at = { 102, -179, 254, 8 } } })
q('q:other:65', 'X Marks the Spot', {
    "After Promathia Mission 2-5, speak with Despachiaire in Tavnazian Safehold (K-10), top floor, behind the Walnut Door.",
    "Speak with Parelbriaux in Tavnazian Safehold (K-7), top floor.",
    { "Speak with Odeya in Tavnazian Safehold (J-10), top floor.", at = { 26, 83.3, -70, -34.3, 'Odeya' } },
    "Obtain a Tavnazian Liver. The Tavnazian Sheep of Lufaise Meadows drop it.",
    { "Trade the Tavnazian Liver to Odeya in Tavnazian Safehold (J-10).", at = { 26, 83.3, -70, -34.3, 'Odeya' } },
    "Obtain a Bronze Key for the Iron Gate at (J-6) in Phomiuna Aqueducts. A Thief can pick the lock instead.",
    { "Travel to Phomiuna Aqueducts. Go up the ladder at (F-6), through the Iron Gate at (J-6) and up the ladder at (M-8). In the library at (J-9) examine the ??? behind the ladder; a hidden hallway opens. Examine the second Ornate Gate there, at (K-8).", at = { 27, 138.1, 60.3, -24, 'Ornate Gate' } },
    { "Return to Odeya in Tavnazian Safehold (J-10) for your 4,000 gil.", at = { 26, 83.3, -70, -34.3, 'Odeya' } } })
q('q:other:68', 'Paradise, Salvation, and Maps', {
    "Speak with Nivorajean in Tavnazian Safehold (I-9). You need Promathia Mission 4-3 begun, which also opens the Sacrarium.",
    "Obtain a Sacrarium Chest Key. The monsters of Sacrarium drop it.",
    "Trade the Sacrarium Chest Key to a Treasure Chest in Sacrarium to receive the key item Piece of ripped floorplans. Remember where on the map the chest stood.",
    "Return to Nivorajean in Tavnazian Safehold (I-9) and point to that place.",
    "On the next game day, speak with Nivorajean in Tavnazian Safehold (I-9) for the key item Map of the Sacrarium." })
q('q:other:73', 'Secrets of Ovens Lost', {
    "Speak with Despachiaire in Tavnazian Safehold (K-10), top floor. Spice Gals must be done.",
    { "Speak with Jonette in Tavnazian Safehold (G-9), on the middle floor near the stream.", at = { 26, -70.9, 10, -11.2, 'Jonette' } },
    "Find the key item Tavnazian cookbook. It is a ??? at a bookshelf in Phomiuna Aqueducts, in one of the four libraries on the third map: (F-7), (F-9), (J-7) or (J-9). It moves on about every ten minutes. You need a Bronze Key for the iron doors.",
    "Or look in Sacrarium, if that is open to you: the ??? is in one of the four corner rooms, (F-5), (H-5), (F-11) or (H-11). One cookbook is enough.",
    { "Take the cookbook to Jonette in Tavnazian Safehold (G-9) for your reward.", at = { 26, -70.9, 10, -11.2, 'Jonette' } } })
q('q:other:74', 'Petals for Parelbriaux', {
    "After Promathia Mission 3-5, speak with Chemioue in Tavnazian Safehold (J-6), top floor.",
    "Speak with Parelbriaux in Tavnazian Safehold (K-7), top floor. If you hear of a tracker instead, see Despachiaire (K-10) first, then come back.",
    "Speak with Ondieulix in Tavnazian Safehold (I-7), middle floor. The quest is in your log from here.",
    { "Travel to Lufaise Meadows and examine the ??? at (G-6) while there is fog, most often early in the morning. Defeat Baumesel.", at = { 24, -211.5, 287.2, -16 } },
    { "Examine the ??? in Lufaise Meadows (G-6) again to receive the key item Particularly poignant petal.", at = { 24, -211.5, 287.2, -16 } },
    "Return to Ondieulix in Tavnazian Safehold (I-7) to receive the Powerful Rope." })
q('q:other:75', 'Elderly Pursuits', {
    "Speak with Despachiaire in Tavnazian Safehold (K-10), top floor, to receive the key item Antique amulet. Secrets of Ovens Lost must be done.",
    "Speak with Rouva in Southern San d'Oria (I-8).",
    { "Travel to Carpenters' Landing by the way in at (E-6) in Jugner Forest. Examine the ??? at (F-9) and defeat Para. Low on health it makes copies of itself; only the first one counts.", at = { 2, -414.9, -363, 0 } },
    { "Examine the ??? in Carpenters' Landing (F-9) again, before you leave, to receive the key item Cathedral medallion.", at = { 2, -414.9, -363, 0 } },
    "Take the medallion to Rouva in Southern San d'Oria (I-8).",
    "Return to Despachiaire in Tavnazian Safehold (K-10) to receive the Elegant Ribbon." })
q('q:other:78', 'Knocking on Forbidden Doors', {
    "Speak with Enaremand in Tavnazian Safehold (J-7), top floor, at least a minute after Behind the Smile.",
    "Speak with Chemioue in Tavnazian Safehold (J-6), top floor.",
    "Travel to Phomiuna Aqueducts and climb the Wooden Ladder at (C-9) on the second map.",
    "Travel to Misareaux Coast and examine the ??? at (I-6), near the end of the river, to receive the key item Mire incense.",
    "Examine the ??? at (F-4) in Misareaux Coast, at the foot of the waterfall.",
    "Examine that ??? in Misareaux Coast (F-4) again and defeat Alsha. Below a fifth of her health she burns herself: the last blow must be yours.",
    "Examine the ??? in Misareaux Coast (F-4) once more to receive the key item Better Humes and Mannequins.",
    "Take the book to Fyi Chalmwoh in Mhaura (G-8). From now on she poses your mannequins for 200 gil." })
q('q:other:80', 'In Search of the Truth', {
    "After Darkness Named, speak with Tressia in Tavnazian Safehold (J-6), in the patrol room on the top floor.",
    { "Ask Fouagine in Tavnazian Safehold (I-9), top floor, under the archway.", at = { 26, 25.3, -20.9, -35.9, 'Fouagine' } },
    { "Ask Raminey in Tavnazian Safehold (J-7), top floor.", at = { 26, 82.4, 49.7, -36, 'Raminey' } },
    { "Ask Zadant in Tavnazian Safehold (H-8), on the ramp down from the middle floor.", at = { 26, -10.5, -15.7, -22, 'Zadant' } },
    { "Ask Noam in Tavnazian Safehold (G-9), middle floor, in the lower part.", at = { 26, -70.2, 6.8, -11.3, 'Noam' } },
    "Return to Tressia in Tavnazian Safehold (J-6) and put the reports in order: Fouagine, Zadant, then Raminey and Noam. If it is refused, swap the last two.",
    "Tell Tressia in Tavnazian Safehold (J-6) where the four reports came from: I-8, H-8, G-9, J-7.",
    { "Follow the trail through Tavnazian Safehold, in this order. The first ??? is next to Noam (G-9): key item Shaded cruse.", at = { 26, -73, 11.8, -11.1 } },
    { "The second ??? in Tavnazian Safehold is north and up the ramp, at (G-7).", at = { 26, -80.7, 65.9, -20 } },
    { "The third ??? in Tavnazian Safehold is by the open doors at (G-8).", at = { 26, -61.5, 44.1, -22 } },
    { "The fourth ??? in Tavnazian Safehold is through the hallway, at (H-8).", at = { 26, -26.1, 26.3, -22 } },
    { "The fifth ??? in Tavnazian Safehold is at the end of the hallway to the left, in the lower right of (H-8).", at = { 26, -4.7, 23.6, -22.7 } },
    "Return to Tressia in Tavnazian Safehold (J-6) with what you found.",
    "Speak with Ondieulix in Tavnazian Safehold (I-7), middle floor, to receive the Gramary Cape." })
q('q:other:83', 'Requiem of Sin', {
    "Speak with Despachiaire in Tavnazian Safehold (K-10), top floor, to receive the key item Letter from Shikaree Y. Tango with a Tracker must be done; if nothing happens, come back after the next conquest tally.",
    "Travel to Boneyard Gully, examine the Dark Miasma and win the battlefield Requiem of Sin against Shikaree X, Y and Z with their pets. Up to six can enter, each with a letter of their own; 30 minutes; no Trusts. The reward is in the chest.",
    "You can fight again once per conquest tally: Despachiaire in Tavnazian Safehold (K-10) gives you the key item Letter from the Mithran Trackers." })
q('q:other:108', 'A Moral Manifest?', {
    "At level 60 or higher, enter the Altar Room, high up in Castle Oztroja, and accept what Hooknox asks. If you refuse, the offer returns after the next conquest tally.",
    { "Speak with Ponono in Windurst Woods (G-12), at the Clothcraft Guild.", at = { 241, -38.2, -121, -1.3, 'Ponono' } },
    "Obtain a Velvet Cloth and a Rainbow Cloth, and have 10,000 gil.",
    { "Trade the Velvet Cloth, the Rainbow Cloth and 10,000 gil together to Ponono in Windurst Woods (G-12).", at = { 241, -38.2, -121, -1.3, 'Ponono' } },
    { "On the next game day, speak with Ponono in Windurst Woods (G-12) to receive a Yagudo Cutting. If you lose it, another one costs 100,000 gil.", at = { 241, -38.2, -121, -1.3, 'Ponono' } },
    "Have it made into a Yagudo Headgear: Clothcraft 80, with an Earth Crystal, the cutting, a Bugard Tusk, a Cockatrice Skin, a Wool Thread, two Yagudo Feathers and two Black Pearls.",
    "Wear the Yagudo Headgear and enter the Altar Room to receive the key item Vault quipus.",
    { "Still wearing it, examine the Stone Lid in the Altar Room and defeat the Yagudo Avatar. The six others vanish when it falls.", at = { 152, -316.4, 10.2, 24.8, 'Stone Lid' } },
    { "Examine the Stone Lid in the Altar Room again with the headgear on, then trade the Yagudo Headgear to it to receive Tsoo's Headgear.", at = { 152, -316.4, 10.2, 24.8, 'Stone Lid' } },
    "Wear Tsoo's Headgear, leave the Altar Room to the south and come back in for the last scene and a Gold Beastcoin." })

-----------------------------------
-- Outlands
-----------------------------------
q('q:outlands:3', 'A Question of Taste', {
    "Speak with Etteh Sulaej in Kazham (J-9) to receive the key item Letter to Angelica. You need Windurst fame 6 and A Pose by Any Other Name done.",
    { "Speak with Angelica in Windurst Waters, in the Rarab Tail Hostelry, to receive the key items Angelica's letter and \"Final Fantasy\", a painting.", at = { 238, -64, -9, -9.3, 'Angelica' } },
    "Take Angelica's letter to Etteh Sulaej in Kazham (J-9).",
    { "Travel to Temple of Uggalepih and hang the painting in the Stone Picture Frame at (G-8) on the first map, on the south wall. Defeat Trompe L'Oeil.", at = { 159, 79.9, -37, 0.5, 'Stone Picture Frame' } },
    { "Examine the Stone Picture Frame in Temple of Uggalepih again to receive the key item Ripped \"Final Fantasy\" painting.", at = { 159, 79.9, -37, 0.5, 'Stone Picture Frame' } },
    "Return to Etteh Sulaej in Kazham (J-9) for 3,000 gil." })
q('q:outlands:4', "Everyone's Grudging", {
    "Obtain an Unlit Lantern. Tonberry Maledictors in Temple of Uggalepih drop it.",
    { "Trade the Unlit Lantern to the Altar of Rancor in Den of Rancor to receive a Rancor Flame. This puts the curse on you. The way in by the temple needs the key item Paintbrush of souls.", at = { 160, -76, -1, 16, 'Altar of Rancor' } },
    "Speak with Jakoh Wahcondalo in Kazham (J-9), who drives you out. You need Windurst fame 7 and A Question of Taste done.",
    { "Back in Den of Rancor, light all four lamps at the other altar: trade it a Rancor Flame four times. You get the lantern back each time and can light it again. The last lamp turns into the Rancor Torch: defeat it.", at = { 160, 116.4, -318.7, 16, 'Altar of Rancor' } },
    "Return to Jakoh Wahcondalo in Kazham (J-9) for 11,000 gil." }, { npc = 'Jakoh Wahcondalo' })
q('q:outlands:11', 'The Opo-opo and I', {
    "After Even More Gullible's Travels, speak with Lulupp in Kazham (G-7), by the docks. Ten opo-opos each want one thing, in a fixed order. One wrong trade and you start over from the first, so have all ten things first.",
    "Trade a Broken Mithran Rod to Lulupp in Kazham (G-7). Breaking a Mithran Fishing Rod on something too heavy makes one.",
    { "Trade a Workbench to Kukupp in Kazham (I-11). It is made with Woodworking.", at = { 250, 44.1, -179, -11, 'Kukupp' } },
    { "Trade a Ten of Coins to Mumupp in Kazham (J-9). The cardian Ten of Coins in Outer Horutoto Ruins drops it.", at = { 250, 94.7, -114, -15, 'Mumupp' } },
    { "Trade a Sands of Silence to Roropp in Kazham (H-9). Demon Magistrates and Chancellors in Castle Zvahl Baileys drop it.", at = { 250, 17.3, -110.1, -8, 'Roropp' } },
    "Trade a Wandering Bulb to Popopp in Kazham (H-9). Utukku drop it.",
    "Trade a Giant Fish Bones to Bubupp in Kazham (I-8). Tonberry Stalkers drop it.",
    { "Trade a Blackened Toad to Tatapp, who walks around the whole of Kazham counter-clockwise. Brook Sahagins in Sea Serpent Grotto drop it.", at = { 250, 0.5, -87.6, -8, 'Tatapp' } },
    "Trade a Wyvern Skull to Kakapp in Kazham (J-9). Hurricane Wyverns drop it.",
    { "Trade an Ancient Salt to Lalapp in Kazham (F-9). Sand Diggers in Quicksand Caves drop it.", at = { 250, -63.2, -97.9, -11, 'Lalapp' } },
    { "Trade a Lucky Egg to Nenepp in Kazham (I-11), who runs in and out of reach, to receive the Opo-opo Crown. Knight Crawlers in The Boyahda Tree drop it.", at = { 250, 29, -183.9, -11, 'Nenepp' } } })
q('q:outlands:129', 'Forge Your Destiny', {
    "At level 30 or higher, speak with Jaucribaix in Norg (K-8).",
    { "Speak with Aeka in Norg (I-8) to receive an Oriental Steel.", at = { 252, 4, -4, 0, 'Aeka' } },
    { "Speak with Ranemaud in Norg (I-7) to receive a Sacred Sprig.", at = { 252, 15, 23, 0, 'Ranemaud' } },
    { "Trade the Oriental Steel to the ??? in the cave at (D-8) in Konschtat Highlands and defeat the bomb Forger. If you lose the steel, Aeka gives you another for a Darksteel Ore.", at = { 108, -709, 102, 2 } },
    "Obtain a Bomb Steel. Forger in Konschtat Highlands drops it.",
    "Obtain a Hatchet.",
    { "Trade the Hatchet to the ??? in The Sanctuary of Zi'Tah and defeat the Guardian Treant. The path starts in the north of (K-10) and leads off the map to (L-9), up a rock.", at = { 121, 642, -150, -5 } },
    { "Trade the Sacred Sprig to the same ??? in The Sanctuary of Zi'Tah to receive a Sacred Branch.", at = { 121, 642, -150, -5 } },
    "Trade the Bomb Steel and the Sacred Branch together to Jaucribaix in Norg (K-8).",
    "Wait three game days, a little under three hours. Then speak with Jaucribaix in Norg (K-8) to receive the Mumeito and become a Samurai. Keep the sword: The Sacred Katana needs it." })
q('q:outlands:142', 'A Thief in Norg!?', {
    "As a Samurai of level 50 or higher, speak with Jaucribaix in Norg (K-8). If you just did Yomi Okuri, change areas first. Other jobs can do the rest.",
    { "Speak with Sanosuke in Port Jeuno (H-8), in the Duty-Free Shop.", at = { 246, -63, 0, 7, 'Sanosuke' } },
    { "Speak with Phoochuchu in Mhaura (H-8), on the ground, under the bridge.", at = { 249, -4, 69, -4, 'Phoochuchu' } },
    { "Examine the closed door in Bastok Mines (J-6), on the lower level near the Alchemists' Guild.", at = { 234, 70, 2, 7, 'the door' } },
    "Enter Waughroon Shrine, from the top floor of Palborough Mines, for a scene.",
    "Speak with Jaucribaix in Norg (K-8) to receive a Banishing Charm.",
    "Trade the Banishing Charm to the Burning Circle in Waughroon Shrine and defeat the three demons to receive the key item Charred helm. 30 minutes; Trusts are allowed.",
    "Show the helm to Jaucribaix in Norg (K-8).",
    "Obtain a Gold Thread.",
    "Trade the Gold Thread to Jaucribaix in Norg (K-8).",
    "Leave Norg, come back and speak with Jaucribaix (K-8) to receive the Myochin Kabuto." })
q('q:outlands:144', "I'll Take the Big Box", {
    "As a Ninja of level 50 or higher, speak with Ryoma in Norg (H-8). If you just did 20 in Pirate Years, change areas first. Other jobs can do the rest.",
    "Speak with Ensetsu in Port Bastok (I-5).",
    "Speak with Leodarion in Rabao (F-8), west of the lake near the windmill.",
    "Obtain an Oak Pole.",
    "Trade the Oak Pole to Leodarion in Rabao (F-8).",
    "On the next game day, speak with Leodarion in Rabao (F-8) to receive the key item Seance staff.",
    "Take the ferry from Mhaura to Selbina at 16:00 or 0:00 and defeat Enagakure on deck. It is only there from 20:00 to 4:00.",
    "Keep one place free in your bag and stay on board until the ship lands in Selbina. The scene there gives you the Ninja Hakama." })
q('q:outlands:145', 'True Will', {
    "As a Ninja of level 50 or higher who has done I'll Take the Big Box, speak with Ryoma in Norg (H-8).",
    { "Travel to Yhoator Jungle and examine the ??? at (I-7), northwest of Bloodlet Spring. Three Sahagin appear: Kappa Akuso, Kappa Biwa and Kappa Bonze. One of them is enough.", at = { 124, 203, 82, 0.1 } },
    { "Once they are gone, examine the ??? in Yhoator Jungle (I-7) again to receive the key item Old trick box.", at = { 124, 203, 82, 0.1 } },
    "Return to Ryoma in Norg (H-8) with the box.",
    "Speak with Leodarion in Rabao (F-8).",
    "Obtain a Kuftal Coffer Key. The monsters of Kuftal Tunnel drop it.",
    "Trade the Kuftal Coffer Key to a Treasure Coffer in Kuftal Tunnel to receive the key item Large trick box.",
    "Return to Leodarion in Rabao (F-8) to receive the Ninja Chainmail." })
q('q:outlands:199', 'Chasing Dreams', {
    { "Speak with Rudolfo in Rabao (J-7). You need Promathia Mission 2-1.", at = { 247, 119, 52, 8, 'Rudolfo' } },
    { "Speak with Zoriboh in Rabao (F-6).", at = { 247, -43, 82, 8, 'Zoriboh' } },
    "Speak with Sohyon in Norg (J-8).",
    "Speak with Washu, next to Sohyon in Norg (J-8), to receive the key item Washu's flask.",
    { "Fill the flask at four Giant Clams in Korroloka Tunnel. One is at (F-10) on the first map, near Zeruhn Mines.", at = { 173, -384, 53, -5, 'Giant Clam' } },
    { "Another Giant Clam in Korroloka Tunnel is at (I-10) on the second map.", at = { 173, -254, -56, -5, 'Giant Clam' } },
    { "Another Giant Clam in Korroloka Tunnel is at (K-6) on the third map.", at = { 173, -25, 183, -5, 'Giant Clam' } },
    { "The last Giant Clam in Korroloka Tunnel is at (G-11) on the fifth map. The full flask becomes the key item Flask of clam water.", at = { 173, 104, 17, -5, 'Giant Clam' } },
    "Return to Sohyon in Norg (J-8) to receive the key item Storeroom key.",
    { "Speak with Gimb in Norg (H-9).", at = { 252, -6, -43, -1, 'Gimb' } },
    "Speak with Kagetora in Port Bastok (F-6).",
    "Obtain Eastern Gem x5. The Riparian Sahagin of Sea Serpent Grotto drop them, behind the silver door.",
    { "Trade the Eastern Gem x5 to Patient Wheel in Port Bastok (F-5).", at = { 236, -106, 51, 5, 'Patient Wheel' } },
    "Speak with Abelard in Selbina (G-9).",
    "Enter Lufaise Meadows for a scene. The Swirling Vortex in Valkurm Dunes takes you there, in the cave at (I-9).",
    { "Return to Zoriboh in Rabao (F-6) for the Venerer Ring and 4,000 gil.", at = { 247, -43, 82, 8, 'Zoriboh' } } })

-----------------------------------
-- Aht Urhgan
-----------------------------------
local LAMP, SEAL, ACID = { 72, 209.4, 20, 0, 'the dark lamp' }, { 72, 125.5, 20, 0, 'Runic Seal' }, { 61, 271.9, -88, -32, 'Acid-eaten Door' }
local GATE = { 50, 152.8, 0, -2.2, 'Imperial Whitegate' }
q('q:toau:7', 'No Strings Attached', {
    "At level 30 or higher, speak with Shamarhaan in Bastok Markets (F-9).",
    "Speak with Iruki-Waraki in Aht Urhgan Whitegate (K-9).",
    "Speak with Ghatsad in Aht Urhgan Whitegate (I-7), inside the Automaton Workshop.",
    { "Travel to Arrapago Reef and examine the pile of discarded materials to receive the key item Antique Automaton.", at = { 54, 457.1, 60.8, -8.2, 'the pile of discarded materials' } },
    "Bring it to Ghatsad in Aht Urhgan Whitegate (I-7).",
    "Wait until the next game day, then speak with Ghatsad in Aht Urhgan Whitegate (I-7) again.",
    "Return to Iruki-Waraki in Aht Urhgan Whitegate (K-9) to become a Puppetmaster. You receive the Animator and name your automaton. Lost the Animator later? Trade them 10,000 gil for a new one." })
q('q:toau:22', 'Omens', {
    "As a Blue Mage of level 50 or higher, speak with Waoud in Aht Urhgan Whitegate (J-10), on a new game day after Beginnings. Other jobs can do the rest.",
    "Travel to Navukgo Execution Chamber, in Mount Zhayolm. Examine the Decorative Bronze Gate and win the battlefield Omens. The more of you go in, the more Immortal Flans there are. Trusts are allowed.",
    "Return to Waoud in Aht Urhgan Whitegate (J-10) to receive the key item Sealed Immortal envelope.",
    "Take the envelope to Lathuya in Aht Urhgan Whitegate (F-8), upstairs in the stall.",
    { "Go out to Wajaom Woodlands and into Aydeewa Subterrane by the way in at (K-9). Examine the unmarked spot by the pond at (H-7).", at = { 68, 342.1, -24.9, 36.5 } },
    "Return to Lathuya in Aht Urhgan Whitegate (F-8) to receive the Magus Charuqs." })
q('q:toau:23', 'Transformations', {
    "As a Blue Mage of level 50 or higher, speak with Waoud in Aht Urhgan Whitegate (J-10) and choose \"Gaze away.\" It costs 1,000 gil. If you just did Omens, change areas and wait a minute first.",
    { "Examine the Imperial Whitegate in Aht Urhgan Whitegate (L-8). The quest is in your log from here, and other jobs can do the rest.", at = GATE },
    "Walk through Alzadaal Undersea Ruins for two scenes. From the staging point at Nyzul Isle leave by the north exit, take the northeast teleporter on the large map, then the east one, then the west one, and walk to the way out at (H-9).",
    "Then take the west teleporter in the same room of Alzadaal Undersea Ruins and walk south to the way out.",
    "Obtain an Imperial Silver Piece for everyone who fights with you.",
    "Trade the Imperial Silver Piece to Nasheefa in Caedarva Mire (E-11), west of Nashmau, to be let into the ruins there.",
    { "In Alzadaal Undersea Ruins take the right teleporter at (I-9) and examine the unmarked spot in the northwest of (G-7). Defeat the Nepionic Soulflayer.", at = { 72, -529.7, 649.7, 0 } },
    { "Examine the same spot in Alzadaal Undersea Ruins (G-7) again to receive the Magus Keffiyeh.", at = { 72, -529.7, 649.7, 0 } } })
q('q:toau:24', 'Equipped for All Occasions', {
    "As a Corsair of level 40 or higher, speak with Ratihb in Aht Urhgan Whitegate (J-12), in the Shararat Teahouse.",
    "Obtain a Lamian Fang Key. The Lamiae and Draugar of Arrapago Reef drop it; the ??? at (I-7) in Caedarva Mire gives one each game day.",
    { "In Arrapago Reef open the Iron Gate at (J-10) with the key, go west to the second gate, and examine the ??? on the ship at (H-10), as a Corsair. Answer Maze of Shakhrami, or anything else.", at = { 54, 468.8, 111.8, -12.3 } },
    { "Travel to Maze of Shakhrami and examine the Iron Door at (K-9) on the second map. Defeat Lost Soul.", at = { 198, 247.7, -142.3, 18.5, 'Iron Door' } },
    { "Examine the Iron Door in Maze of Shakhrami (K-9) again to receive the key item Wheel lock trigger.", at = { 198, 247.7, -142.3, 18.5, 'Iron Door' } },
    { "Take the trigger to the ??? on the ship in Arrapago Reef (H-10). You need another Lamian Fang Key for the gate.", at = { 54, 468.8, 111.8, -12.3 } },
    "Return to Ratihb in Aht Urhgan Whitegate (J-12), twice if needed, to receive the Trump Gun." })
q('q:toau:28', 'Operation Teatime', {
    "As a Puppetmaster of level 50 or higher, speak with Iruki-Waraki in Aht Urhgan Whitegate (K-9). If you just did The Wayward Automaton, change areas first. Other jobs can do the rest.",
    "Obtain a Sleeping Potion and a Chai.",
    "Trade the Sleeping Potion and the Chai together to Iruki-Waraki in Aht Urhgan Whitegate (K-9).",
    "Speak with Dnegan in Nashmau (H-6), on the second floor. Don't ask about the automaton. Take either drink, and then the cup with the suspicious vapor. After a wrong answer you must wait for the next game day.",
    "Obtain a Lamian Fang Key. The ??? at (I-7) in Caedarva Mire gives one each game day.",
    { "Go through Arrapago Reef: in from Caedarva Mire at (I-6), through the Iron Gate at (J-10) with the key, north to (J-8), then the tunnel at (I-6), east and south, and out again. Examine the ??? by the tree at (K-5) for the Puppetry Churidars. Bring a way to warp home.", at = { 79, 473, 75, -31 } } })
q('q:toau:29', 'Puppetmaster Blues', {
    "As a Puppetmaster of level 50 or higher who has done Operation Teatime, speak with Iruki-Waraki in Aht Urhgan Whitegate (K-9). Other jobs can do the rest.",
    { "Speak with Shamarhaan in Bastok Markets (F-9) to receive the key item Valkeng's memory chip.", at = { 235, -285.4, -84.7, -12, 'Shamarhaan' } },
    "Travel to Mount Zhayolm and examine the ??? on the round steam vent at (L-8) to receive the key item Toggle switch.",
    { "Travel to Talacca Cove, examine the Rock Slab in the northwest and win the battlefield Puppetmaster Blues against the automaton Valkeng. Up to six can enter; Trusts are allowed.", at = { 57, -99, -91, -7, 'Rock Slab' } },
    { "Return to Shamarhaan in Bastok Markets (F-9). Any answer will do.", at = { 235, -285.4, -84.7, -12, 'Shamarhaan' } },
    "Speak with Iruki-Waraki in Aht Urhgan Whitegate (K-9) and pass it on.",
    "Enter Nashmau for a scene. If none starts, speak with Sajhra at the docks (H-9).",
    "Return to Iruki-Waraki in Aht Urhgan Whitegate (K-9) to receive the Puppetry Taj." })
q('q:toau:74', 'Waking the Colossus', {
    "With every Aht Urhgan mission done, go up to Naja Salaheem in Aht Urhgan Whitegate (I-10) for a scene.",
    { "Examine the Imperial Whitegate in Aht Urhgan Whitegate (L-8) to receive the key item Imperial missive.", at = GATE },
    { "Examine the Audience Chamber in Ru'Lude Gardens (H-6).", at = { 243, 0, 66, -5, 'Audience Chamber' } },
    "Now see the three nations, in any order. Speak with Halver in Chateau d'Oraguille (I-9): key item San d'Orian approval letter.",
    "Speak with Iron Eater in Metalworks (J-8): key item Bastokan approval letter.",
    "Speak with Kupipi in Heavens Tower: key item Windurstian approval letter.",
    { "Return to the Audience Chamber in Ru'Lude Gardens (H-6) to receive the key item Jeunoan approval letter.", at = { 243, 0, 66, -5, 'Audience Chamber' } },
    { "Take the four letters to the Imperial Whitegate in Aht Urhgan Whitegate (L-8) to receive the key item Present for Megomak.", at = GATE },
    { "Travel to Mount Zhayolm and examine the Acid-eaten Door at (I-9), past the Gates of Halvung, to receive the key item Megomak's shopping list. The gates need the key item Cast metal plate.", at = ACID },
    "Obtain Slab of Plumbago x3. The Trolls of Mount Zhayolm drop it.",
    { "Trade the Slab of Plumbago x3 to the Acid-eaten Door in Mount Zhayolm (I-9) to receive the key item Lightning cell.", at = ACID },
    { "Examine the dark lamp at the Nyzul Isle staging point in Alzadaal Undersea Ruins (J-8).", at = LAMP },
    { "Examine the Runic Seal in Alzadaal Undersea Ruins (I-8) and defeat Alexander. No Trusts. It calls up to three images of itself, and at low health Divine Judgment hits everyone near.", at = SEAL },
    { "Show the key item Whisper of radiance at the Imperial Whitegate in Aht Urhgan Whitegate (L-8).", at = GATE },
    "Speak with Naja Salaheem in Aht Urhgan Whitegate (I-10) and choose your reward." })
q('q:toau:75', 'Divine Interference', {
    "At least one real day after Waking the Colossus, go up to Naja Salaheem in Aht Urhgan Whitegate (I-10) for a scene. When you do it again, skip this.",
    { "Examine the Imperial Whitegate in Aht Urhgan Whitegate (L-8).", at = GATE },
    { "Travel to Mount Zhayolm and examine the Acid-eaten Door at (I-9), past the Gates of Halvung.", at = ACID },
    "Obtain Slab of Plumbago x3. Trolls in Mount Zhayolm drop it.",
    { "Trade the Slab of Plumbago x3 to the Acid-eaten Door in Mount Zhayolm (I-9) for the key item Lightning cell.", at = ACID },
    { "Examine the dark lamp in Alzadaal Undersea Ruins (J-8), at the Nyzul Isle staging point, for a scene.", at = LAMP },
    { "Examine the Runic Seal in Alzadaal Undersea Ruins (I-8) and defeat Alexander again. No Trusts.", at = SEAL },
    "Return to Naja Salaheem in Aht Urhgan Whitegate (I-10) and choose your reward. You can do this again." })

-- four missions that led to the wrong place, or to none
q('m:toau:3', 'Knight of Gold', {
    { "Speak with Cacaroon in Aht Urhgan Whitegate (G-11), across from the Mog House.", at = { 50, -72, -86, 0, 'Cacaroon' } },
    { "Trade 1,000 gil or one Imperial Bronze Piece to Cacaroon in Aht Urhgan Whitegate (G-11).", at = { 50, -72, -86, 0, 'Cacaroon' } },
    { "Enter the Walahra Temple in Aht Urhgan Whitegate (K-8).", at = { 50, 80, 22, -0.3, 'Walahra Temple' } },
    { "Enter the Shararat Teahouse in Aht Urhgan Whitegate (K-12). Ask about all three things, then answer: Raillefal's secret, a San d'Orian prince, Prince Trion.", at = { 50, 80, -117, -6, 'Shararat Teahouse' } } })
q('m:toau:32', "Sentinels' Honor", {
    "Leave Aht Urhgan Whitegate, come back and speak with Naja Salaheem (I-10)." })
q('m:toau:38', 'Allied Rumblings', {
    "Enter the palace in Ru'Lude Gardens for a scene." })
q('m:toau:39', 'Unraveling Reason', {
    { "Leave Ru'Lude Gardens and wait for the next game day. Then speak with Pherimociel in Ru'Lude Gardens (G-6). The scene takes you to Wajaom Woodlands.", at = { 243, -31.6, 68, 1, 'Pherimociel' } } })

return { quests = Q, replace = true, names = { 'Iron Eater', 'Gumbah', 'Oggbi', 'Balasiel', 'Novalmauge', 'Curilla', 'Perih Vashai', 'Kuroido-Moido', 'Shantotto', 'Brutus',
    'Jakoh Wahcondalo', 'Jaucribaix', 'Ryoma', 'Guslam', 'Pagisalis', 'Sharzalion', 'Daggao', 'Ailbeche', 'Exoroche', 'Zaldon', 'Vemalpeau', 'Ceraulian', 'Rahal',
    'Sobane', 'Anguenet', 'Amutiyaal', 'Ayame', 'Muckvix', 'Magriffon', 'Tarnotik', 'Brygid', 'Sigismund', 'Tohopka', 'Chumimi', 'Nanaa Mihgo', 'Koru-Moru', 'Gulmama',
    'Ripapa', 'Agado-Pugado', 'Leepe-Hoppe', 'Romaa Mihgo', 'Chipmy-Popmy', 'Sueleen', 'Gilgamesh', 'Orlando', 'Fyi Chalmwoh', 'Ramona', 'Despachiaire', 'Parelbriaux',
    'Nivorajean', 'Chemioue', 'Ondieulix', 'Rouva', 'Enaremand', 'Tressia', 'Etteh Sulaej', 'Lulupp', 'Ensetsu', 'Leodarion', 'Sohyon', 'Washu', 'Kagetora', 'Abelard',
    'Waoud', 'Lathuya', 'Ratihb', 'Iruki-Waraki', 'Dnegan', 'Naja Salaheem', 'Halver', 'Kupipi', 'Pherimociel' }, npcs = {
    ['Iron Eater'] = { { 237, 92, 1, -20 } }, ['Ayame'] = { { 237, 133, 34, -19 } }, ['Guslam'] = { { 244, -5, 48, 1 } }, ['Orlando'] = { { 249, -37, 58, -9 } },
    ['Fyi Chalmwoh'] = { { 249, -39, 70, -16 } }, ['Lulupp'] = { { 250, -27, -4, -4 } }, ['Jakoh Wahcondalo'] = { { 250, 101, -115, -16 } }, ['Etteh Sulaej'] = { { 250, 98, -113, -15 } },
    ['Ratihb'] = { { 50, 75, -137, -6 } }, ['Naja Salaheem'] = { { 50, 23, -46, -9 } }, ['Sigismund'] = { { 240, -110, 82, -10 } }, ['Chumimi'] = { { 242, 0, 21, 30 } },
    ['Nanaa Mihgo'] = { { 241, 62, 240, -4 } }, ['Perih Vashai'] = { { 241, 117, 92, -3 } }, ['Shantotto'] = { { 239, 122, 112, -2 } }, ['Waoud'] = { { 50, 65, -78, -6 } },
    ['Anguenet'] = { { 2, 215, -528, -3 } }, ['Tarnotik'] = { { 11, 161, -56, 11 } }, ['Pagisalis'] = { { 231, 97, 113, 0 } }, ['Lathuya'] = { { 50, -95, 32, -6 } },
    ['Brutus'] = { { 244, -55, 95, 8 } }, ['Oggbi'] = { { 236, -159, 5, -7 } }, ['Halver'] = { { 233, 2, 0, 0 } }, ['Kupipi'] = { { 242, 2, 30, 0 } },
    ['Tohopka'] = { { 240, -106, 84, -10 } }, ['Koru-Moru'] = { { 239, -120, 124, -6 } },
    ['Morjean'] = { { 231, 99, 116, 0 } }, ['Nasheefa'] = { { 79, -441, -740, 0.1 } },
} }
