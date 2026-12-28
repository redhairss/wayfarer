--[[
Wayfarer - cdata/walkthroughs.lua
Wayfarer's own walkthroughs, for the quests the Journal data has no steps for. Written for Wayfarer in its own words.
What to do was checked against BG-Wiki (bg-wiki.com) and against the server's own quest scripts (LandSandBoat); where the
two differ, the server is right.

  quests  [key] = { name, npc, zone, loc, req, prereq, items, reward, steps }
          a step is a text, or { text, at = { zone, x, y, height } } when it leads to a spot that has no
          name of its own; a fifth value names it
  names   people named in these steps whose place the other data has
  npcs    where people and things named in these steps stand, as in cdata/npcs.lua: { zone, x, y, height }
]]
local LJ, UJ, PJ, RU = 'Lower Jeuno', 'Upper Jeuno', 'Port Jeuno', "Ru'Lude Gardens"
local WOTG = 'Wings of the Goddess switched on in the server settings'
local Q = {}

-----------------------------------
-- San d'Oria, Bastok, Outlands
-----------------------------------
Q['q:sandoria:76'] = { name = 'The Competition', npc = 'Joulet', zone = "Port San d'Oria", loc = "Port San d'Oria (H-8)",
    items = 'Moat Carp or Forest Carp (10,000 in all)', reward = "Lu Shang's Fishing Rod, Testimonial (key item)", steps = {
    "Speak with Joulet in Port San d'Oria (H-8) and side with him against his brother Gallijaux. Siding with Gallijaux instead is the quest The Rivalry.",
    "Catch Moat Carp and Forest Carp and trade them to Joulet, a few stacks at a time. He pays 10 gil for each Moat Carp and 15 gil for each Forest Carp.",
    "Ask Ufanne in Port San d'Oria (H-8) how many you have handed in so far.",
    "At 10,000 fish in all, Joulet gives you Lu Shang's Fishing Rod." } }
Q['q:sandoria:119'] = { name = "Trust: San d'Oria", npc = 'Gondebaud', zone = "Southern San d'Oria", loc = "Southern San d'Oria (L-6)",
    req = 'Lv.5+', reward = "San d'Oria Trust permit (key item), Trust: Excenmille", steps = {
    "Speak with Gondebaud in Southern San d'Oria (L-6). He gives you the key item Red institute card.",
    "Speak with Excenmille in Northern San d'Oria (D-9). If you already did the Trust quest of another nation, this completes the quest.",
    "If this is your first Trust quest, go out to West Ronfaure or East Ronfaure and use the Trust spell you were given.",
    "Go back to Excenmille in Northern San d'Oria (D-9) for the permit." } }
Q['q:bastok:23'] = { name = 'Past Perfect', npc = 'Evi', zone = 'Port Bastok', loc = 'Port Bastok (H-6)', req = 'Fame 2 (Bastok)',
    reward = 'Scale Mail', steps = {
    { "Speak with Evi in Port Bastok (H-6), then with Rafaela standing beside, then with Evi again.", at = { 236, -4.7, 1.7, -2.1, 'Evi' } },
    { "Travel to Konschtat Highlands and examine the ??? near the windmill at (G-8) to receive the key item Tattered mission orders.", at = { 108, -201, 80, 16 } },
    { "Return to Evi in Port Bastok (H-6) to complete the quest.", at = { 236, -4.7, 1.7, -2.1, 'Evi' } } } }
Q['q:bastok:49'] = { name = "Altana's Sorrow", npc = 'Virnage', zone = 'Bastok Mines', loc = 'Bastok Mines (I-5)', req = 'Lv.10+, Fame 4 (Bastok)',
    reward = 'Scroll of Teleport-Dem', steps = {
    "Speak with Virnage in Bastok Mines (I-5), on the upper level of the Bat's Lair Inn.",
    { "Enter Garlaige Citadel from Sauromugue Champaign and examine the ??? at (H-8) on the first map to receive the key item Bucket of divine paint. The room is full of bats that hear you coming.", at = { 200, -282.3, 261.7, 0 } },
    "Return to Virnage in Bastok Mines (I-5), who swaps the paint for the key item Letter from Virnage.",
    "Take the letter to Eperdur in Northern San d'Oria (M-7), inside the Cathedral, to complete the quest." } }
Q['q:bastok:82'] = { steps = {
    "During or after Promathia Mission 6-4, speak with Ghebi Damomohe in Lower Jeuno (I-7) and take the job.",
    "Obtain a Carmine Chip in Pso'Xja. Snow Lizards and Frost Lizards drop it. Enter by the tower at (F-7) or (I-7) up on the glacier and go two floors down.",
    "Obtain a Gray Chip in Pso'Xja. Every kind of Diremite there can drop it; the weakest ones live just behind most of the towers.",
    "Obtain a Cyan Chip in Pso'Xja. It comes from the treasure chests that turn out to be monsters: enter by the tower at (G-9) up on the glacier.",
    { "Trade the Carmine Chip, the Gray Chip and the Cyan Chip to Cid in Metalworks to complete the quest. You can do this again, but you can hold only one CCB Polymer Pump at a time.", at = { 237, -12, 1, -12, 'Cid' } } } }
Q['q:outlands:164'] = { name = 'Divine Might (repeat)', npc = "Yve'noile", zone = "The Shrine of Ru'Avitau", loc = "Shrine of Ru'Avitau (G/H-11)",
    prereq = 'Divine Might', req = 'You no longer own an earring from Divine Might', reward = 'Abyssal Earring, Beastly Earring, Bushinomimi, Knight\'s Earring or Suppanomimi', steps = {
    { "Examine the unmarked spot at (G/H-11) in the main entrance of The Shrine of Ru'Avitau to take the quest again. You must not own one of its earrings any more.", at = { 178, -40, -151, 0 } },
    "Obtain a Light Ore, an Illuminink and a Parchment.",
    "Go to Ro'Maeve on a night of the full moon, between 18:00 and 6:00. Trade the Light Ore to Qu'Hau Spring to receive the key item Moonlight ore.",
    "The same night, trade the Illuminink and the Parchment together to Qu'Hau Spring in Ro'Maeve to receive an Ark Pentasphere.",
    "Win the battlefield Divine Might in La'Loff Amphitheater while you hold the Moonlight ore.",
    { "Examine the same spot in The Shrine of Ru'Avitau again and choose your earring.", at = { 178, -40, -151, 0 } } } }

-----------------------------------
-- Jeuno
-----------------------------------
Q['q:jeuno:0'] = { name = 'Crest of Davoi', npc = 'Baudin', zone = UJ, loc = 'Upper Jeuno (G-8)', req = 'Silver bell (key item)', items = 'Coeurl Meat',
    reward = 'Crest of Davoi (key item)', steps = {
    "You need the key item Silver bell, from mission 4-1 of your nation. Speak with Baudin in Upper Jeuno (G-8).",
    "Obtain a Coeurl Meat. Coeurls drop it, and so do their stronger kin such as Champaign Coeurls and Toramas.",
    "Trade the Coeurl Meat to Baudin in Upper Jeuno (G-8) to receive the key item Crest of Davoi." } }
Q['q:jeuno:1'] = { name = 'Save My Sister', npc = 'Baudin', zone = UJ, loc = 'Upper Jeuno (G-8)', req = 'Fame 4 (Jeuno)', prereq = 'Crest of Davoi',
    reward = 'Holy Mace, 3,000 gil', steps = {
    "Speak with Baudin in Upper Jeuno (G-8). The game shows this quest in your log only once it is done, so tick the steps here yourself.",
    "Speak with Mailloquetat in Upper Jeuno (H-9), inside the Temple of the Goddess.",
    "Speak with Baudin in Upper Jeuno (G-8) again.",
    "Speak with Neraf-Najiruf in Ru'Lude Gardens (G-7), in the guard post, to receive the key item Ducal Guard's lantern. You may have to speak twice.",
    { "Enter The Eldieme Necropolis from (I-10) in Batallia Downs. The four braziers must be examined in this order. First the one at (F-9), in the southwest.", at = { 195, 101, -59, -33 } },
    { "The second brazier in The Eldieme Necropolis is at (H-7), in the northeast.", at = { 195, 259, 99, -33 } },
    { "The third brazier in The Eldieme Necropolis is at (F-7), in the northwest.", at = { 195, 99, 98, -33 } },
    { "The fourth brazier in The Eldieme Necropolis is at (H-9), in the southeast. The lantern is now fully lit.", at = { 195, 259, -58, -33 } },
    "Return to Baudin in Upper Jeuno (G-8) for your reward. You can give the lantern back to Neraf-Najiruf afterwards." } }
Q['q:jeuno:2'] = { name = 'A Clock Most Delicate', npc = 'Collet', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Fame 2 (Jeuno)',
    reward = "Engineer's Gloves, 1,200 gil", steps = {
    "Speak with Collet in Upper Jeuno (G-7).",
    { "Examine the house door west of there in Upper Jeuno (G-7), beside the Marble Bridge tavern, and agree to help.", at = { 244, -80, 104, 0 } },
    "Do the quest Deal with Tenshodo (Garnev in Lower Jeuno) to receive the key item Clock tower oil.",
    { "Examine the same house door in Upper Jeuno (G-7) to hand over the oil and complete the quest.", at = { 244, -80, 104, 0 } } } }
Q['q:jeuno:3'] = { name = 'Save the Clock Tower', npc = 'Derrick', zone = LJ, loc = 'Lower Jeuno (H-7)', req = 'Fame 5 (Jeuno)', prereq = 'A Clock Most Delicate',
    steps = {
    "Speak with Derrick in Lower Jeuno (H-7), in the Chamber of Commerce, and start a petition. You receive a Tower Petition.",
    "Trade the Tower Petition to Zauko in Lower Jeuno (I-6). Each person signs it and gives it back.",
    "Trade the Tower Petition to Teigero-Bangero in Lower Jeuno (H-10).",
    "Trade the Tower Petition to Pitantimand in Port Jeuno (H-7).",
    "Trade the Tower Petition to Monberaux in Upper Jeuno (G-10), in the infirmary.",
    "Trade the Tower Petition to Constance in Upper Jeuno (G-9), in the infirmary.",
    "Trade the Tower Petition to Souren in Upper Jeuno (G-9), in the infirmary.",
    "Trade the Tower Petition to Baudin in Upper Jeuno (G-8).",
    "Trade the Tower Petition to Zuber in Upper Jeuno (F-7), in the Marble Bridge tavern.",
    "Trade the Tower Petition to Collet in Upper Jeuno (G-7).",
    "Trade the Tower Petition to Radeivepart in Ru'Lude Gardens (H-9). That makes ten names.",
    "Trade the Tower Petition to Derrick in Lower Jeuno (H-7) to complete the quest." } }
Q['q:jeuno:6'] = { name = 'A Candlelight Vigil', npc = 'Ilumida', zone = UJ, loc = 'Upper Jeuno (G-8)', req = 'Fame 4 (Jeuno)', reward = 'Flower Necklace', steps = {
    "Speak with Ilumida in Upper Jeuno (G-8) and agree to help.",
    "Do the quest Candle-making for Rouliette in Upper Jeuno (H-9), inside the Temple of the Goddess, to receive the key item Holy candle.",
    "Return to Ilumida in Upper Jeuno (G-8) to complete the quest." } }
Q['q:jeuno:7'] = { name = 'The Wonder Magic Set', npc = 'Panta-Putta', zone = LJ, loc = 'Lower Jeuno (G-10)', req = 'Fame 4 (Jeuno)', fame = { 'jeuno', 4 },
    reward = 'Mythril Earring', steps = {
    "Speak with Panta-Putta in Lower Jeuno (G-10), in the merchant's house, and agree to find the toy.",
    "Do the quest Child's Play for Karl in Port Jeuno (H-8) to receive the key item Wonder magic set.",
    "Return to Panta-Putta in Lower Jeuno (G-10) to complete the quest. Leave Lower Jeuno and come back before you ask the family for more." } }
Q['q:jeuno:8'] = { name = 'The Kind Cardian', npc = 'Monberaux', zone = UJ, loc = 'Upper Jeuno (G-10)', prereq = 'The Lost Cardian', items = 'Ten of Cups',
    reward = 'Green Cape', steps = {
    "This quest starts by itself when The Lost Cardian ends. Speak with Apururu in Windurst Woods (H-9), at the Manustery.",
    "Obtain the Ten of Cups card. The Cardian called Ten of Cups drops it (about 1 in 10): it appears at (J-8) in Outer Horutoto Ruins, reached from the tower at (F-11) in West Sarutabaruta.",
    "Trade the Ten of Cups card to Apururu in Windurst Woods (H-9).",
    "Return to Panta-Putta in Lower Jeuno (G-10) to complete the quest." } }
Q['q:jeuno:9'] = { name = 'Your Crystal Ball', npc = 'Kurou-Morou', zone = LJ, loc = 'Lower Jeuno (I-7)', req = 'Fame 2 (Jeuno)', items = 'Ahriman Lens',
    reward = 'Kurou-Morou tells your fortune from now on', steps = {
    "Speak with Kurou-Morou in Lower Jeuno (I-7), above the auction house.",
    "Obtain an Ahriman Lens. The floating eyes drop it, such as the Evil Eyes in Ranguemont Pass, Beaucedine Glacier and Xarcabard.",
    "Go to Maze of Shakhrami. Trade the Ahriman Lens to the Rockwell at (G-5) on the first map, east of the way out to Attohwa Chasm.",
    "Wait one minute, then examine the Rockwell in Maze of Shakhrami again to receive a Divination Sphere.",
    "Trade the Divination Sphere to Kurou-Morou in Lower Jeuno (I-7) to complete the quest." } }
Q['q:jeuno:10'] = { name = 'Collect Tarut Cards', npc = 'Chululu', zone = LJ, loc = 'Lower Jeuno (I-8)', req = 'Fame 3 (Jeuno)',
    items = 'Tarut: The Fool, Tarut: Death, Tarut: The Hermit, Tarut: The King', reward = 'Chululu tells your fortune from now on', steps = {
    "Speak with Chululu in Lower Jeuno (I-8). You are given five copies of one Tarut card, picked at random.",
    "Collect all four: Tarut: The Fool, Tarut: Death, Tarut: The Hermit and Tarut: The King. Swap with other players, or speak with Chululu again after midnight Japanese time each real day for five more of a random card.",
    "Trade one of each of the four cards to Chululu in Lower Jeuno (I-8) to complete the quest." } }
Q['q:jeuno:11'] = { name = 'The Old Monument', npc = 'Mertaire', zone = LJ, loc = 'Lower Jeuno (I-8)', req = 'Lv.30+', items = 'Parchment', reward = 'Poetic Parchment', steps = {
    "Speak with Mertaire in Lower Jeuno (I-8), in the Merry Minstrel. The game shows this quest in your log only once it is done, so tick the steps here yourself.",
    "Obtain a Parchment. Pikini-Mikini in Mhaura (G-9) sells it, and it is on the auction house under leathercraft materials.",
    "Examine the Song Runes in Buburimu Peninsula (G-9). From (H-9), just west of Mhaura, go down to the beach and through the tunnel at its southwest corner.",
    "Trade the Parchment to the Song Runes in Buburimu Peninsula (G-9) to receive the Poetic Parchment and complete the quest." } }
Q['q:jeuno:12'] = { name = 'A Minstrel in Despair', npc = 'Mertaire', zone = LJ, loc = 'Lower Jeuno (I-8)', prereq = 'The Old Monument', items = 'Poetic Parchment', reward = '2,100 gil', steps = {
    "Trade the Poetic Parchment from The Old Monument to Mertaire in Lower Jeuno (I-8). If you lost it, the last step of The Old Monument gives you another." } }
Q['q:jeuno:13'] = { name = 'Rubbish Day', npc = 'Chululu', zone = LJ, loc = 'Lower Jeuno (I-8)', prereq = 'Collect Tarut Cards', items = 'Garlaige Key', reward = 'Chain Choker, 6,000 gil', steps = {
    "Have Chululu in Lower Jeuno (I-8) test how well you get along with someone, on three different game days. Type the name of another player who is in Lower Jeuno right now: without a second player there, the test does not count.",
    "Speak with Chululu in Lower Jeuno (I-8) on a later game day. You are handed the key item Magic trash.",
    "Obtain a Garlaige Key. The Fallen Evacuees near the entrance of Garlaige Citadel drop it (about 1 in 20).",
    "In Garlaige Citadel, pass the first two Banishing Gates, then trade the Garlaige Key to the Crematory Hatch at (I-7) on the third map. The quest Making Amens! uses the same room, so do both at once.",
    "Speak with Mashira behind the hatch in Garlaige Citadel, who burns the trash.",
    "Return to Chululu in Lower Jeuno (I-8) for your reward." } }
Q['q:jeuno:14'] = { name = 'Never to Return', npc = 'Kurou-Morou', zone = LJ, loc = 'Lower Jeuno (I-7)', req = 'Fame 5 (Jeuno)', prereq = 'Your Crystal Ball', items = 'Horn Hairpin',
    reward = 'Garnet Ring, 1,200 gil', steps = {
    "Have Kurou-Morou in Lower Jeuno (I-7) read your fortune on three different game days.",
    "Speak with Kurou-Morou in Lower Jeuno (I-7) on a later game day and agree to replace the hairpin.",
    "Obtain a Horn Hairpin. It is only made by crafters, so look on the auction house.",
    "Trade the Horn Hairpin to Kurou-Morou in Lower Jeuno (I-7) to complete the quest." } }
Q['q:jeuno:15'] = { name = 'Community Service', npc = 'Zauko', zone = LJ, loc = 'Lower Jeuno (I-6)', reward = "Jeuno fame; Lamp lighter's membership card (key item) the second time", steps = {
    "Speak with Zauko in Lower Jeuno (I-6) between 18:00 and 23:00 game time. Only one person a night gets the job.",
    "Light all 12 streetlamps of Lower Jeuno before 1:00 game time: walk up to each one and examine it.",
    "Return to Zauko in Lower Jeuno (I-6) for your thanks. You can do this again on another night." } }
Q['q:jeuno:16'] = { name = "Cook's Pride", npc = 'Naruru', zone = LJ, loc = 'Lower Jeuno (H-10)', prereq = 'The Wonder Magic Set', reward = 'Mythril Ring, 3,000 gil', steps = {
    "Speak with Naruru in Lower Jeuno (H-10), in the merchant's house, and agree to find a new pot.",
    "Do the quest Hoist the Jelly, Roger for Maysoon in Windurst Waters (E-9) to receive the key item Super soup pot.",
    "Return to Naruru in Lower Jeuno (H-10) to complete the quest." } }
Q['q:jeuno:17'] = { name = 'Tenshodo Membership', npc = 'Ghebi Damomohe', zone = LJ, loc = 'Lower Jeuno (I-7)', req = 'Fame 3 (Jeuno), or a Tenshodo Invite',
    reward = "Tenshodo member's card (key item), Tenshodo Invite", steps = {
    "Speak with Ghebi Damomohe in Lower Jeuno (I-7), in Neptune's Spire, and pick the blank third line. If you already have a Tenshodo Invite, just trade it here: that completes the quest at once, whatever your fame.",
    "Speak with Jabbar in Port Bastok, on the upper level of Warehouse 2, to receive the key item Tenshodo application form.",
    "Return to Ghebi Damomohe in Lower Jeuno (I-7) to become a member." } }
Q['q:jeuno:18'] = { name = 'The Lost Cardian', npc = 'Teigero-Bangero', zone = LJ, loc = 'Lower Jeuno (H-10)', prereq = "Cook's Pride", reward = '2,100 gil, Two of swords (key item)', steps = {
    "Speak with Teigero-Bangero in Lower Jeuno (H-10), in the merchant's house.",
    "Speak with Panta-Putta in the same house in Lower Jeuno (G-10).",
    "Speak with Monberaux in Upper Jeuno (G-10), in the infirmary. You may have to speak more than once. This completes the quest and starts The Kind Cardian." } }
Q['q:jeuno:21'] = { name = 'The Clockmaster', npc = 'Collet', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Fame 5 (Jeuno)', prereq = 'Save the Clock Tower', reward = 'Time Hammer, 1,200 gil', steps = {
    { "Examine the house door in Upper Jeuno (G-7), beside the Marble Bridge tavern: Galmut lives there. This completes the quest.", at = { 244, -80, 104, 0 } } } }
Q['q:jeuno:22'] = { name = 'Candle-making', npc = 'Rouliette', zone = UJ, loc = 'Upper Jeuno (H-9)', req = 'A Candlelight Vigil under way', items = 'Lanolin Cube', reward = 'Holy candle (key item)', steps = {
    "While A Candlelight Vigil is under way, speak with Rouliette in Upper Jeuno (H-9), inside the Temple of the Goddess.",
    "Obtain a Lanolin Cube. Battering Rams in La Theine Plateau drop it (about 1 in 7), and more rarely the rams in Lufaise Meadows.",
    "Trade the Lanolin Cube to Rouliette in Upper Jeuno (H-9) to receive the key item Holy candle." } }
Q['q:jeuno:23'] = { name = "Child's Play", npc = 'Karl', zone = PJ, loc = 'Port Jeuno (H-8)', req = 'The Wonder Magic Set under way', items = 'White Rock', reward = 'Wonder magic set (key item)', steps = {
    "While The Wonder Magic Set is under way, speak with Karl in Port Jeuno (H-8).",
    "Obtain a White Rock. It can be mined, and it is on the auction house under goldsmithing materials.",
    "Trade the White Rock to Karl in Port Jeuno (H-8) to receive the key item Wonder magic set." } }
Q['q:jeuno:26'] = { name = 'Deal with Tenshodo', npc = 'Garnev', zone = LJ, loc = 'Lower Jeuno (J-7)', req = 'Fame 2 (Norg), A Clock Most Delicate under way', fame = { 'norg', 2 },
    items = 'Gold Orcmask', reward = 'Clock tower oil (key item)', steps = {
    "While A Clock Most Delicate is under way, speak with Garnev in Lower Jeuno (J-7). You need Tenshodo fame 2.",
    "Obtain a Gold Orcmask. Orcish Troopers in Davoi and Monastic Cavern drop it (about 1 in 10); the Orcish Overlord in Monastic Cavern always does.",
    "Trade the Gold Orcmask to Garnev in Lower Jeuno (J-7) to receive the key item Clock tower oil." } }
Q['q:jeuno:31'] = { name = 'Mysteries of Beadeaux I', npc = 'Sattal-Mansal', zone = LJ, loc = 'Lower Jeuno (J-8)', req = 'Silver bell (key item)', items = 'Quadav Charm', reward = 'Coruscant rosary (key item)', steps = {
    "You need the key item Silver bell, from mission 4-1 of your nation. Speak with Sattal-Mansal in Lower Jeuno (J-8).",
    "Obtain a Quadav Charm in Beadeaux. De'Vyu Headhunter, a notorious monster around (I-9) and (I-10), always drops it.",
    "Trade the Quadav Charm to Sattal-Mansal in Lower Jeuno (J-8) to receive the key item Coruscant rosary." } }
Q['q:jeuno:32'] = { name = 'Mysteries of Beadeaux II', npc = 'Sattal-Mansal', zone = LJ, loc = 'Lower Jeuno (J-8)', req = 'Silver bell (key item)', items = 'Quadav Augury Shell', reward = 'Black matinee necklace (key item)', steps = {
    "Speak with Sattal-Mansal in Lower Jeuno (J-8). It starts together with Mysteries of Beadeaux I.",
    "Obtain a Quadav Augury Shell in Beadeaux. Go'Bhu Gascon, a notorious monster around (F-6), always drops it.",
    "Trade the Quadav Augury Shell to Sattal-Mansal in Lower Jeuno (J-8) to receive the key item Black matinee necklace." } }
Q['q:jeuno:41'] = { name = 'Fistful of Fury', npc = 'Vola', zone = LJ, loc = 'Lower Jeuno (J-8)', req = 'Fame 3 (Norg)', fame = { 'norg', 3 }, prereq = 'Silence of the Rams',
    items = 'Nue Fang, Dodo Skin, Morbolger Vine', reward = 'Brown Belt', steps = {
    "Speak with Vola in Lower Jeuno (J-8), in the Tenshodo's back room behind Neptune's Spire. You need Tenshodo fame 3.",
    "Obtain a Nue Fang from Nue, a notorious tiger in Beaucedine Glacier, or from the battlefield Eye of the Tiger.",
    "Obtain a Dodo Skin from Deadly Dodo, a notorious cockatrice in Sauromugue Champaign, or from the battlefield Moa Constrictors.",
    "Obtain a Morbolger Vine from Morbolger, a notorious morbol in Ordelle's Caves, or from the battlefield Contaminated Colosseum.",
    "Trade the Nue Fang, the Dodo Skin and the Morbolger Vine together to Vola in Lower Jeuno (J-8) for the Brown Belt." } }
Q['q:jeuno:42'] = { name = 'The Goblin Tailor', npc = 'Guttrix', zone = LJ, loc = 'Lower Jeuno (H-10)', req = 'Lv.10+, Fame 3 (Jeuno)', items = 'Ordelle Chest Key, Gusgen Chest Key or Shakhrami Chest Key',
    reward = 'One piece of the armor of your race', steps = {
    "Speak with Guttrix in Lower Jeuno (H-10).",
    "Open a treasure chest with its key to find the key item Magical pattern. The place changes every game week between Ordelle's Caves, Gusgen Mines and Maze of Shakhrami, and so does the race whose turn it is. On XI: Forever Offline, type !rse to see today's race and place, and !rse day to find patterns on any day.",
    "Take the Magical pattern to Guttrix in Lower Jeuno (H-10) and choose body, hands, legs or feet. Do it four times for the whole set." } }
Q['q:jeuno:43'] = { name = 'Pretty Little Things', npc = 'Zona Shodhun', zone = PJ, loc = 'Port Jeuno (E-8)', items = 'Yellow Rock', reward = 'Your Mog House lets you out into any part of Jeuno', steps = {
    "Speak with Zona Shodhun in Port Jeuno (E-8).",
    "Obtain a Yellow Rock. It is on the auction house under goldsmithing materials, and it can be mined in Gusgen Mines or Yughott Grotto.",
    "Trade the Yellow Rock to Zona Shodhun in Port Jeuno (E-8) to complete the quest. Other rocks and flowers are only looked at." } }
Q['q:jeuno:62'] = { name = 'A New Dawn', npc = 'Osker', zone = UJ, loc = 'Lower Jeuno (G-11)', req = 'Lv.50+ BST', prereq = 'Scattered Into Shadow', items = 'Mahogany Lumber', reward = 'Beast Trousers', steps = {
    "As a Beastmaster of level 50 or higher, examine the door of the merchant's house in Lower Jeuno (G-11), on the upper level. After this you can be on any job.",
    "Speak with Osker in Upper Jeuno (G-7), by the chocobos.",
    "Obtain a Mahogany Lumber. It is on the auction house under woodworking materials.",
    "Trade the Mahogany Lumber to Osker in Upper Jeuno (G-7) to receive the key item Tamer's whistle.",
    { "Enter The Eldieme Necropolis from (F-5) in Batallia Downs, which you reach from Beaucedine Glacier. In the room at (D-4), examine the northeast sarcophagus: Sturm appears with two tigers, Taifun and Trombe. Only Sturm has to fall, and the tigers can be charmed.", at = { 195, -421, 503, 6.5 } },
    { "Examine the same sarcophagus in The Eldieme Necropolis again to complete the quest.", at = { 195, -421, 503, 6.5 } } } }
Q['q:jeuno:63'] = { name = 'Painful Memory', npc = 'Mertaire', zone = LJ, loc = 'Lower Jeuno (I-8)', req = 'Lv.40+ BRD', prereq = 'Path of the Bard', reward = 'Paper Knife', steps = {
    "As a Bard of level 40 or higher, speak with Mertaire in Lower Jeuno (I-8) to receive the key item Mertaire's bracelet. After this you can be on any job.",
    "Go to the pool at (E-5) in Ranguemont Pass and examine the Waters of Oblivion. The notorious monster Tros appears: defeat it.",
    "Examine the Waters of Oblivion in Ranguemont Pass again to receive the Paper Knife." } }
Q['q:jeuno:64'] = { name = 'The Requiem', npc = 'Bki Tbujhja', zone = LJ, loc = 'Lower Jeuno (H-8)', req = 'Lv.50+ BRD', prereq = 'Painful Memory', items = 'Holy Water', reward = 'Choral Slippers', steps = {
    "As a Bard of level 50 or higher, speak with Bki Tbujhja in Lower Jeuno (H-8), in the Merry Minstrel.",
    "Obtain a Holy Water.",
    "Trade the Holy Water to Bki Tbujhja in Lower Jeuno (H-8). You get it back, blessed for the task. After this you can be on any job.",
    { "Enter The Eldieme Necropolis from (F-5) in Batallia Downs, which you reach from Beaucedine Glacier. In the room at (D-4), trade the Holy Water to the marked sarcophagus. Yum Kimil appears with two guardians, all undead: Yum Kimil is the one that has to fall.", at = { 195, -421, 503, 6.5 } },
    { "Examine the same sarcophagus in The Eldieme Necropolis to receive the key item Star ring.", at = { 195, -421, 503, 6.5 } },
    "Return to Bki Tbujhja in Lower Jeuno (H-8) for the Choral Slippers." } }
Q['q:jeuno:66'] = { name = 'Searching for the Right Words', npc = 'Kurou-Morou', zone = LJ, loc = 'Lower Jeuno (I-7)', req = 'Fame 6 (Jeuno); also needs A Candlelight Vigil and Rubbish Day', prereq = 'Never to Return',
    reward = 'Scroll of Sleepga II, 3,000 gil', steps = {
    "Speak with Kurou-Morou in Lower Jeuno (I-7).",
    "Speak with Ilumida in Upper Jeuno (G-8) until you are asked for a moondrop.",
    { "Go to The Boyahda Tree between 19:00 and 4:00 game time, on any night but the new moon. Examine the ??? at (H-8) on the second map: Agas, a notorious eye, appears. It casts strong area magic, and Level 5 Petrify hits everyone whose level divides by five.", at = { 153, 34.7, -61.6, -20.2 } },
    { "With Agas defeated, examine the ??? in The Boyahda Tree again, still between 19:00 and 4:00, to receive the key item Moondrop.", at = { 153, 34.7, -61.6, -20.2 } },
    "Return to Ilumida in Upper Jeuno (G-8) for your reward." } }
Q['q:jeuno:67'] = { name = 'Beat Around the Bushin', npc = 'Vola', zone = LJ, loc = 'Lower Jeuno (J-8)', req = 'Lv.71+ MNK, Fame 6 (Norg)', fame = { 'norg', 6 }, prereq = 'Fistful of Fury',
    items = 'Wyrm Beard, Behemoth Tongue, Adamantoise Egg, Brown Belt', reward = 'Black Belt', steps = {
    "As a Monk of level 71 or higher, speak with Vola in Lower Jeuno (J-8), in the Tenshodo's back room. You need Tenshodo fame 6.",
    { "Examine the inner door of Neptune's Spire in Lower Jeuno (I-7), the one to the back room, to meet Atori-Tutori.", at = { 245, 35, -15, 0 } },
    "Obtain a Wyrm Beard from Nidhogg in Dragon's Aery, or from the battlefield Early Bird Catches the Wyrm.",
    { "Trade the Wyrm Beard to the same door in Lower Jeuno.", at = { 245, 35, -15, 0 } },
    "Speak with Degenhard in Bastok Markets (I-10).",
    "Obtain a Behemoth Tongue from King Behemoth in Behemoth's Dominion, or from the battlefield Horns of War.",
    { "Trade the Behemoth Tongue to the same door in Lower Jeuno.", at = { 245, 35, -15, 0 } },
    "Speak with Maat in Ru'Lude Gardens (H-5).",
    "Obtain an Adamantoise Egg from Aspidochelone in Valley of Sorrows, or from the battlefield The Hills are Alive.",
    { "Trade the Adamantoise Egg to the same door in Lower Jeuno.", at = { 245, 35, -15, 0 } },
    { "Trade your Brown Belt to the same door in Lower Jeuno. You lose it, and receive the Black Belt.", at = { 245, 35, -15, 0 } } } }
Q['q:jeuno:69'] = { name = 'In the Mood for Love', npc = 'Odasel', zone = LJ, loc = 'Lower Jeuno (H-9)', req = 'Promathia Mission 3-2 done', items = 'Chameleon Diamond', reward = '4,800 gil', steps = {
    "Speak with Odasel in Lower Jeuno (H-9), outside the gem shop.",
    "Obtain a Chameleon Diamond. The Gigas in Lufaise Meadows drop it (about 1 in 10).",
    "Trade the Chameleon Diamond to Odasel in Lower Jeuno (H-9) to complete the quest. Matoaka, inside the shop, has a last word about it." } }
Q['q:jeuno:71'] = { name = 'Hook, Line, and Sinker', npc = 'Omer', zone = LJ, loc = 'Lower Jeuno (G-10)', req = 'Promathia Mission 3-2 done', items = 'Egret Fishing Rod', reward = '3,000 gil', steps = {
    "Speak with Omer in Lower Jeuno (G-10).",
    "Obtain an Egret Fishing Rod. The Kraken you can fish up in Qufim Island drops it (about 1 in 20). No fishing skill is needed, and only someone on this quest can hook it.",
    "Trade the Egret Fishing Rod to Omer in Lower Jeuno (G-10) to complete the quest." } }
Q['q:jeuno:72'] = { name = "A Chocobo's Tale", npc = 'Nevela', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Promathia Mission 3-2 done', items = 'Warding Oil x3', reward = '5,200 gil', steps = {
    "Speak with Nevela in Upper Jeuno (G-7), at the chocobo stables.",
    "Speak with Wobke in Bastok Mines (I-9).",
    { "Examine the Outpost Gate in Pashhow Marshlands.", at = { 109, 473.6, 413.1, 23.4 } },
    "Obtain Warding Oil x3. Emerald Quadav in Beadeaux drop it (about 1 in 20). Take your time: the two days mentioned in the story don't count.",
    { "Trade the three Warding Oils together to the Outpost Gate in Pashhow Marshlands.", at = { 109, 473.6, 413.1, 23.4 } },
    "Speak with Wobke in Bastok Mines (I-9).",
    { "Examine the ??? on the headstone in Batallia Downs (H-6). Five tigers, all called Badshah, attack: defeat them.", at = { 105, -39.4, 307.3, -11.1 } },
    { "Examine the ??? in Batallia Downs again to receive the key item Silver Comet's collar.", at = { 105, -39.4, 307.3, -11.1 } },
    "Return to Nevela in Upper Jeuno (G-7) to complete the quest." } }
Q['q:jeuno:77'] = { name = 'Unlisted Qualities', npc = 'Luto Mewrilah', zone = UJ, loc = 'Upper Jeuno (G-8)', steps = {
    "Speak with Luto Mewrilah in Upper Jeuno (G-8) and choose a race and a name. This decides who your Adventuring Fellow will be, so choose with care: you can't change it later without starting over.",
    "Speak with Akta in Ru'Lude Gardens and choose how tall your fellow is.",
    "Speak with Kuah Dakonsa in Lower Jeuno and choose the face.",
    "Speak with Red Ghost in Port Jeuno and choose the personality.",
    "Speak with Bheem in Upper Jeuno.",
    "Return to Luto Mewrilah in Upper Jeuno (G-8) to complete the quest. Girl in the Looking Glass follows." } }
Q['q:jeuno:90'] = { name = 'Lure of the Wildcat (Jeuno)', npc = 'Ajithaam', zone = UJ, loc = 'Upper Jeuno', reward = 'White invitation card (key item)', steps = {
    "Speak with Ajithaam in Upper Jeuno to receive the key item White sentinel badge. Then see 20 people in all four parts of Jeuno, in any order.",
    "In Ru'Lude Gardens, speak with Albiona, Crooked Arrow, Muhoho, Adolie and Yavoraile.",
    "In Upper Jeuno, speak with Sibila-Mobla, Shiroro, Luto Mewrilah, Renik and Hinda.",
    "In Lower Jeuno, speak with Sutarara, Saprut, Bluffnix, Naruru and Gurdern.",
    "In Port Jeuno, speak with Red Ghost, Karl, Shami, Rinzei and Sagheera.",
    "Return to Ajithaam in Upper Jeuno to receive the key item White invitation card. Naja Salaheem in Aht Urhgan Whitegate pays you for it." } }
Q['q:jeuno:91'] = { name = 'The Road to Aht Urhgan', npc = 'Faursel', zone = LJ, loc = 'Lower Jeuno (J-8)', reward = 'Boarding permit (key item)', steps = {
    "Speak with Faursel in Lower Jeuno (J-8), in the Tenshodo's back room behind Neptune's Spire, and pick the blank last line.",
    "Speak with Faursel in Lower Jeuno (J-8) again, say you want to go, and hear the four ways to pay. Say you will think about it, unless you want to pay 500,000 gil on the spot.",
    { "Gather one of these: a coffer key of Davoi, Beadeaux, Castle Oztroja, Temple of Uggalepih, Den of Rancor, Quicksand Caves or Sea Serpent Grotto; any testimony; the three chips of Pso'Xja; a Jade Cryptex, a Silver Engraving and a 13-Knot Quipu; or the six items of the support job quests.", at = { 245, 38, -45.2, 3.1, 'Faursel' } },
    "Trade what you gathered to Faursel in Lower Jeuno (J-8).",
    "Leave Lower Jeuno, and speak with Faursel in Lower Jeuno (J-8) again on the next game day to receive the key item Boarding permit.",
    "Take the ship from Mhaura to Aht Urhgan. Laughing Bison in Mhaura (I-9) tells you where the next one goes. Naja Salaheem in Aht Urhgan Whitegate (I-10) starts the missions." } }
Q['q:jeuno:95'] = { name = 'Lakeside Minuet', npc = 'Laila', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Lv.30+; ' .. WOTG, reward = 'Dancer job', steps = {
    "At level 30 or higher, speak with Laila in Upper Jeuno (G-7) and insist that you want to dance.",
    "Speak with Rhea Myuliah beside Laila in Upper Jeuno (G-7).",
    "Speak with Valderotaux in Southern San d'Oria (K-6), at the bar of the Lion Springs tavern, and dance. Any move will do.",
    "Return to Rhea Myuliah in Upper Jeuno (G-7) to learn what the pebbles are.",
    "Travel to the past and examine the Glowing Pebbles by the lake in Jugner Forest [S] (I-5) to receive the key item Stardust pebble. They don't really glow: tap through your targets near the shore.",
    "Return to Laila in Upper Jeuno (G-7) to become a Dancer." } }
Q['q:jeuno:96'] = { name = 'The Unfinished Waltz', npc = 'Laila', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Lv.40+ DNC; ' .. WOTG, prereq = 'Lakeside Minuet', reward = 'War Hoop', steps = {
    "As a Dancer of level 40 or higher, speak with Laila in Upper Jeuno (G-7).",
    "Speak with Rhea Myuliah beside Laila in Upper Jeuno (G-7).",
    { "As a Dancer, examine the ??? between the trees of Witchfire Glen in Grauberg [S] (F-5), then examine it again: Migratory Hippogryph appears. Defeat it.", at = { 89, -157.2, 596.9, -8 } },
    { "Examine the ??? in Grauberg [S] again to receive the key item The essence of dance.", at = { 89, -157.2, 596.9, -8 } },
    "Open your key items and read The essence of dance.",
    "Return to Laila in Upper Jeuno (G-7) for the War Hoop." } }
Q['q:jeuno:97'] = { name = 'The Road to Divadom', npc = 'Laila', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Lv.50+ DNC; ' .. WOTG, prereq = 'The Unfinished Waltz', items = 'Yagudo Glue', reward = "Dancer's Tights", steps = {
    "On a later game day than The Unfinished Waltz, speak with Laila in Upper Jeuno (G-7) as a Dancer of level 50 or higher. Leave Upper Jeuno once in between.",
    "Obtain a Yagudo Glue. The Yagudo musicians of the past drop it, for example in Castle Oztroja [S].",
    "Enter Jugner Forest [S] for a scene, then examine the Glowing Pebbles at (I-5).",
    "As a Dancer, trade the Yagudo Glue to the Glowing Pebbles in Jugner Forest [S] (I-5).",
    "Return to Laila in Upper Jeuno (G-7), as a Dancer, for your reward." } }
Q['q:jeuno:98'] = { name = 'Comeback Queen', npc = 'Laila', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Lv.50+ DNC; ' .. WOTG, prereq = 'The Road to Divadom', reward = "Dancer's Casaque", steps = {
    "On a later game day than The Road to Divadom, speak with Laila in Upper Jeuno (G-7) as a Dancer to receive the key item Wyatt's proposal. Leave Upper Jeuno once in between.",
    "Speak with Harmodios in Bastok Markets (K-10), in the music shop.",
    "Return to Laila in Upper Jeuno (G-7).",
    "Practise with Rhea Myuliah in Upper Jeuno (G-7) if you like. Young adults want a Waltz, older people a Samba and children a Jig.",
    "On the next game day, speak with Laila in Upper Jeuno (G-7) and dance for the crowd. When someone turns away, use the dance they like. The crowd is mostly children and young adults, so lean on Jigs and Waltzes.",
    "If the show fails, leave Upper Jeuno and try again with Laila on the next game day." } }
Q['q:jeuno:166'] = { name = 'All in the Cards', npc = 'Chululu', zone = LJ, loc = 'Lower Jeuno (I-8)', prereq = 'Collect Tarut Cards', items = 'Tarut: The Fool, Tarut: Death, Tarut: The Hermit, Tarut: The King', reward = '600 gil', steps = {
    "On a later real day than Collect Tarut Cards, speak with Chululu in Lower Jeuno (I-8) for five copies of a random Tarut card.",
    "Collect all four: Tarut: The Fool, Tarut: Death, Tarut: The Hermit and Tarut: The King. Swap with other players, or speak with Chululu again each real day.",
    "Trade one of each of the four cards to Chululu in Lower Jeuno (I-8). You can do this again." } }
Q['q:jeuno:179'] = { name = 'Full Speed Ahead!', npc = 'Mapitoto', zone = UJ, loc = 'Upper Jeuno (G-7)', req = 'Lv.20+, Chocobo license, Map of the Jeuno area', reward = "Raptor companion, Trainer's whistle (key items)", steps = {
    "At level 20 or higher, with the key items Chocobo license and Map of the Jeuno area, speak with Mapitoto in Upper Jeuno (G-7). Say yes and you are taken straight to Batallia Downs on a raptor.",
    "Ride to the beams of light in Batallia Downs and feed the raptor at five of them within 10 minutes. The food is in the burrows. The raptor's motivation keeps falling: type /cheer when the Pep bar is half full or more to lift it. A round that works: (J-8), (I-7), (H-6), (G-6), (F-7).",
    "Ride to Syrillia in Batallia Downs (E-6) and speak from the saddle. You are taken back to Upper Jeuno. If the raptor runs off, you can try again on an easier setting.",
    "Speak with Mapitoto in Upper Jeuno (G-7) for your own raptor." } }

-- Bluffnix makes your bag bigger, ten times
local BAGS = {
    { 27, 'I', 1, 'Dhalmel Leather', 'Steel Ingot', 'Linen Cloth', 'Peridot' },
    { 28, 'II', 1, 'Ram Leather', 'Mythril Ingot', 'Wool Cloth', 'Turquoise' },
    { 29, 'III', 1, 'Tiger Leather', 'Gold Ingot', 'Velvet Cloth', 'Painite' },
    { 30, 'IV', 1, 'Cermet Chunk', 'Darksteel Ingot', 'Silk Cloth', 'Goshenite' },
    { 74, 'V', 3, 'Bugard Leather', 'Paktong Ingot', 'Moblinweave', 'Rhodonite' },
    { 75, 'VI', 3, 'High-Quality Eft Skin', 'Shakudo Ingot', 'Balloon Cloth', 'Iolite' },
    { 93, 'VII', 4, 'Lynx Leather', 'Adaman Ingot', 'Rainbow Cloth', 'Deathstone' },
    { 94, 'VIII', 4, 'Smilodon Leather', 'Electrum Ingot', 'Cilice', 'Angelstone' },
    { 123, 'IX', 5, 'Peiste Leather', 'Orichalcum Ingot', 'Oil-Soaked Cloth', 'Oxblood Orb' },
    { 124, 'X', 5, 'Griffon Leather', 'Molybdenum Ingot', 'Foulard', 'Angel Skin Orb' },
}
for i, b in ipairs(BAGS) do
    local four = string.format('%s, %s, %s and %s', b[4], b[5], b[6], b[7])
    Q['q:jeuno:' .. b[1]] = { name = 'The Gobbiebag Part ' .. b[2], npc = 'Bluffnix', zone = LJ, loc = 'Lower Jeuno (H-9)',
        req = b[3] > 1 and string.format('Fame %d (Jeuno)', b[3]) or nil, prereq = i > 1 and 'The Gobbiebag Part ' .. BAGS[i - 1][2] or nil,
        items = string.format('%s, %s, %s, %s', b[4], b[5], b[6], b[7]), reward = 'Your bag holds 5 more', steps = {
        "Speak with Bluffnix in Lower Jeuno (H-9), in Muckvix's Junk Shop.",
        string.format("Obtain %s. They are crafting materials: look on the auction house.", four),
        string.format("Trade the %s together to Bluffnix in Lower Jeuno (H-9). One Goblin Stew 880 does the same job as all four.", four) } }
end

-- Zalsuhm and the weapons of Nyzul Isle, one quest a job
local MYTHS = {
    { 'Warrior', 'Sturdy Axe', "King's Justice" }, { 'Monk', 'Burning Fists', "Ascetic's Fury" }, { 'White Mage', 'Werebuster', 'Mystic Boon' },
    { 'Black Mage', "Mage's Staff", 'Vidohunir' }, { 'Red Mage', 'Vorpal Sword', 'Death Blossom' }, { 'Thief', 'Swordbreaker', 'Mandalic Stab' },
    { 'Paladin', 'Brave Blade', 'Atonement' }, { 'Dark Knight', 'Death Sickle', 'Insurgency' }, { 'Beastmaster', 'Double Axe', 'Primal Rend' },
    { 'Bard', 'Dancing Dagger', 'Mordant Rime' }, { 'Ranger', 'Killer Bow', 'Trueflight' }, { 'Samurai', 'Windslicer', 'Tachi: Rana' },
    { 'Ninja', 'Sasuke Katana', 'Blade: Kamu' }, { 'Dragoon', 'Radiant Lance', 'Drakesbane' }, { 'Summoner', 'Scepter Staff', 'Garland of Bliss' },
    { 'Blue Mage', 'Wightslayer', 'Expiacion' }, { 'Corsair', 'Quicksilver', 'Leaden Salute' }, { 'Puppetmaster', 'Inferno Claws', 'Stringing Pummel' },
    { 'Dancer', 'Main Gauche', 'Pyrrhic Kleos' }, { 'Scholar', 'Elder Staff', 'Omniscience' },
}
for i, m in ipairs(MYTHS) do
    Q['q:jeuno:' .. (101 + i)] = { name = 'Unlocking a Myth (' .. m[1] .. ')', npc = 'Zalsuhm', zone = LJ, loc = 'Lower Jeuno (H-9)', req = m[1] .. ' as your main job',
        items = m[2], reward = 'Weapon skill: ' .. m[3], steps = {
        string.format("Obtain the %s, the weapon for this job from Nyzul Isle.", m[2]),
        string.format("As a %s with the %s equipped, speak with Zalsuhm in Lower Jeuno (H-9), in Muckvix's Junk Shop.", m[1], m[2]),
        string.format("Keep the %s equipped and use weapon skills on enemies that give experience, until it has 250 points. A weapon skill gives 5; one that closes a skillchain gives 7, 9 or 11 by the skillchain's level. Trade it to Zalsuhm at any time to hear how far along it is: you get it back.", m[2]),
        string.format("Trade the %s to Zalsuhm in Lower Jeuno (H-9) to learn %s for good. You keep the weapon.", m[2], m[3]) } }
end

-- the Nomad Moogle and the level cap above 75: only on servers that allow it (XI: Forever Offline stops at 75 unless you change it)
local function limit(id, name, level, prereq, cap, items, reward, steps)
    Q['q:jeuno:' .. id] = { name = name, npc = 'Nomad Moogle', zone = RU, loc = "Ru'Lude Gardens (H-5)", req = string.format('Lv.%d+; the server must allow levels above %d', level, cap),
        prereq = prereq, items = items, reward = reward, steps = steps }
end
limit(133, 'New Worlds Await', 75, nil, 75, "Kindred's Seal x5", 'Level cap 80', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5). Without the key item Limit breaker, it is given to you first.",
    "Obtain Kindred's Seal x5, and save up 3 merit points.",
    "Trade the Kindred's Seal x5 to the Nomad Moogle in Ru'Lude Gardens (H-5). The 3 merit points are used up." })
limit(134, 'Expanding Horizons', 76, 'New Worlds Await', 80, "Kindred's Crest x5", 'Level cap 85', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Obtain Kindred's Crest x5, and save up 4 merit points.",
    "Trade the Kindred's Crest x5 to the Nomad Moogle in Ru'Lude Gardens (H-5). The 4 merit points are used up." })
limit(135, 'Beyond the Stars', 81, 'Expanding Horizons', 85, "Kindred's Crest x10", 'Level cap 90', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Obtain Kindred's Crest x10, and save up 5 merit points.",
    "Trade the Kindred's Crest x10 to the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5) and play the guessing game. Raging Beast beats Silent Wind, Silent Wind beats Soaring Dragon, Soaring Dragon beats Raging Beast. It is all luck, and every game you lose makes the next one shorter." })
limit(136, 'Dormant Powers Dislodged', 86, 'Beyond the Stars', 90, "Kindred's Crest", 'Level cap 95, Soul gem (key item)', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5), who names one of ten simple items, picked at random.",
    "Find that item, one Kindred's Crest, and save up 10 merit points.",
    "Trade the item and the Kindred's Crest together to the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5) and push at the right moment: ten seconds after the start. Each line of dots is one second, and after the fourth you count on by yourself." })
limit(170, 'Prelude to Puissance', 91, 'Dormant Powers Dislodged', 95, 'Seasoning Stone', 'Soul gem clasp (key item)', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Obtain a Seasoning Stone. Most ordinary monsters of level 90 and up can drop it.",
    "Trade the Seasoning Stone to the Nomad Moogle in Ru'Lude Gardens (H-5) to receive the key item Soul gem clasp." })
limit(137, 'Beyond Infinity', 91, 'Prelude to Puissance', 95, nil, 'Level cap 99', {
    "Speak with the Nomad Moogle in Ru'Lude Gardens (H-5), accept, and choose one of four battlefields: Horlais Peak, Waughroon Shrine, Balga's Dais or Qu'Bia Arena. The fight is the same in each, and up to six can enter.",
    "Defeat Atori-Tutori in the battlefield Beyond Infinity. Hundred Fists clears every weakness you put on this master of fists.",
    "If you lose, speak with the Nomad Moogle in Ru'Lude Gardens (H-5): another clasp costs 1 merit point or High Kindred's Crest x5.",
    "Return to the Nomad Moogle in Ru'Lude Gardens (H-5) to complete the quest." })
limit(167, 'Martial Mastery', 96, nil, 95, nil, 'Heart of the bushin (key item)', {
    "At level 96 or higher, speak with the Nomad Moogle in Ru'Lude Gardens (H-5).",
    "Save up 15 merit points.",
    "Give the 15 merit points to the Nomad Moogle in Ru'Lude Gardens (H-5). The merit weapon skills open up; each needs 357 skill with its weapon." })

return { quests = Q, names = { 'Joulet', 'Ufanne', 'Excenmille', 'Evi', 'Virnage', 'Eperdur', 'Ghebi Damomohe', 'Cid', 'Baudin', 'Mailloquetat', 'Neraf-Najiruf',
    'Collet', 'Garnev', 'Zauko', 'Teigero-Bangero', 'Pitantimand', 'Monberaux', 'Radeivepart', 'Ilumida', 'Rouliette', 'Karl', 'Apururu', 'Kurou-Morou',
    'Rockwell', 'Chululu', 'Mertaire', 'Bki Tbujhja', 'Pikini-Mikini', 'Mashira', 'Maysoon', 'Jabbar', 'Sattal-Mansal', 'Guttrix', 'Osker', 'Degenhard', 'Maat',
    'Odasel', 'Omer', 'Nevela', 'Wobke', 'Akta', 'Bheem', 'Ajithaam', 'Faursel', 'Laila', 'Valderotaux', 'Harmodios', 'Bluffnix', 'Laughing Bison' }, npcs = {
    ['Gondebaud'] = { { 230, 123.8, 92.1, 0 } }, ['Derrick'] = { { 245, -32, -7, -1 } }, ['Constance'] = { { 244, -48, 4, 0 } }, ['Souren'] = { { 244, -51, 4, 0 } },
    ['Zuber'] = { { 244, -106, 90, 0 } }, ['Panta-Putta'] = { { 245, -61, -140, 0 } }, ['Naruru'] = { { 245, -56, -138, 0.1 } }, ['Vola'] = { { 245, 43, -45, 3 } },
    ['Song Runes'] = { { 118, -244, -280, 16 }, { 103, -721, 102, -7 } }, ['Zona Shodhun'] = { { 246, -175, -4, -5 } }, ['Waters of Oblivion'] = { { 166, -289, 212, -45 } },
    ['Luto Mewrilah'] = { { 244, -53, 45, 0 } }, ['Kuah Dakonsa'] = { { 245, -40, -65, 0 } }, ['Red Ghost'] = { { 246, -96.5, 7.7, 0 } }, ['Rhea Myuliah'] = { { 244, -56.2, 101.8, -1 } },
    ['Glowing Pebbles'] = { { 82, 104.2, 443.6, 4.1 } }, ['Zalsuhm'] = { { 245, -33, -117.5, 5.9 } }, ['Nomad Moogle'] = { { 243, 10, 121.9, 1.5 } },
    ['Cid'] = { { 237, -12, 1, -12 } }, ['Ghebi Damomohe'] = { { 245, 16, -5.2, -0.1 } }, ['Bki Tbujhja'] = { { 245, -22, -60, 0 } }, ['Excenmille'] = { { 231, -229.3, 23, 7 } },
    ['Mapitoto'] = { { 244, -54.3, 85.9, 8.2 } }, ["Qu'Hau Spring"] = { { 122, 0, 64, -29 } },
} }
