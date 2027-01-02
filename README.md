# Wayfarer for XI Forever Offline

A quest and mission journal: what you've done, what you're on, what you can take next, and the way there.

- **Window** (`/way` or Ctrl+J): every quest and mission with its status, read from the game's own quest log. Filter, search, or see what starts in the zone you're in.
- **Tracker**: pin up to 8 quests or missions and see the step you're on.
- **Guide me**: an arrow to the next NPC or zone, a marker over them, and a line on the ground to follow, across zones too. It uses boats, airships, Home Points, Survival Guides and Teleport spells when they're quicker and you have them.
- **What next?** The overview suggests quests you can take now, with the reasons: near you, your level, opens a job, you already have the items.
- **Steps tick themselves** when you talk to the NPC, reach the zone, have the items or defeat the monsters a step names. The tracker counts along ("Honey 2/5").
- **Where do I get this?** Click an item on the shopping list: who sells it, what drops it, where it's gathered or crafted. A click leads you there.
- **Go to anyone**: `/way go` and a name leads you to any NPC, zone or monster, no quest needed.
- **Run**: puts the stops of all your pinned quests in one short trip and lists the items to bring. Follow it with the arrow.
- **Works with a controller**: the whole window, with a keyboard on the screen for the search and your notes (see Controller).
- **Crafts**: what to make next at your skill in all eight crafts, what goes in and whether you have it, which fish to catch with which bait, and where to mine, log, harvest and excavate, with "Lead me there".
- **One job, step by step** (UNLOCKS tab): everything a job has to do in order: getting it, artifact armor, weapon skill quests, level limits, and the automaton for Puppetmaster.
- **Wait clocks**: when a quest says to come back later, the step counts down and a card tells you when it's time.
- **Before a fight**: level limit, time limit, how many people and what to bring, and who in your party is too low.
- **A step is wrong?** One click under the walkthrough copies the quest, the step and where you stand, ready to paste into Discord.
- **Unlocks**: jobs, level limits, travel, bags, avatars and artifact armor, and what's left for each. Kept per character.
- **Progress**: how far you are with each city and expansion, your fame, and what you finished lately.
- **Currency and Stats**: your coins, marks and points, and your character in numbers with milestone cards. These two tabs need extra files on the server that aren't released yet (see Known limits).
- **Notes**: write your own on any quest. Search finds them too, and can look only in rewards or needed items.
- **Alerts** when a quest you can take is near, one in progress belongs to this zone, a new level opens quests, or something in your Mog House storage is needed.
- **Don't sell these**: the items you carry that an unfinished quest still asks for, on the RUN tab.

## What it needs

- XI Forever Offline. The marker and the line on the ground need VanaCore; the line also needs the server on the same PC.
- **Kxteel's Journal add-on, installed (it doesn't have to be loaded).** Most walkthroughs, the rewards and the missions are read from its files. Without it you get the server's quest list, statuses, start NPCs, the arrow to them and Wayfarer's own walkthroughs (about 160 quests), but no missions.
- Wayfarer's own walkthroughs fill the quests Journal has no steps for, most of them in Jeuno, and replace some where steps were missing or wrong. These pages say "Wayfarer's steps".
- With Mistglass 0.42.0 or later, pick a quest's place on its full map and Wayfarer leads you there, with the way drawn on Mistglass's maps.
- With the Mistglass add-on installed, Wayfarer wears its look and follows the skin you pick there with `/mist skin` (the painted skins need Mistglass 0.17.0 or later). `/way look` switches to the classic look.

## Install

Download `wayfarer-1.16.0.zip` from the [latest release](https://github.com/redhairss/wayfarer/releases/latest) and unzip it into `Ashita/addons`, so you have `Ashita/addons/wayfarer/wayfarer.lua`. In game: `/addon load wayfarer`. Then press Ctrl+J or type `/way`. 
To load it every time, close the launcher, open `config.json` in the XI Forever Offline folder and add this line (if `vanacore_extra` is already there, add the text to its list):

```json
"vanacore_extra": ["/addon load wayfarer"],
```

## Easy start

- Pick a quest and press **Guide me**: an arrow shows the way.
- Right-click a quest, in the lists or the tracker, to pin it, be guided to it or move it to the top. The tracker holds up to 8.
- A quest you accept is pinned by itself. Point at a name in the tracker to see its next steps, and drag it up or down to change the order.
- Never going to do a quest? Right-click it and pick **Hide it**. The Hidden filter brings it back.
- Little time? **Plan a quick trip** on the RUN tab finds a few short quests near you that fit in 15, 30 or 60 minutes. Your own pins are put aside and come back afterwards. The time is a guess.
- After a piece of gear from a notorious monster? The HUNTS tab lists the ones you call with an item with everything they drop and the chance of it, and **Guide me** leads you to the spot. Click a drop to star it: its monster goes on top, and a card tells you when you carry everything it takes.
- **Note** on a quest opens your own notes for it. They show in the tracker too.
- The small arrow on the tracker folds the steps away. Its width, and the key that opens the window, are at the top of the SETTINGS tab.
- What you finish leaves the tracker by itself, and a finished mission makes room for the next one.

## Controller

Hold **L2** and press **R3** (LT and the right stick on an Xbox pad) to open the window. The same again closes it.

| Button | Does |
|---|---|
| D-pad | move; hold it to keep going |
| Cross / A | choose |
| Circle / B | back, and close at the end |
| Triangle / Y | on a quest: pin it, be guided there, write a note, hide it |
| Square / X | search, with a keyboard on the screen |
| L1, R1 | the page before, the next page |

- With VanaCore, choose and back follow the game's own Confirm button. A switch on the SETTINGS tab turns them round.
- The left stick still walks. While you hold L2 or R2, the buttons are the game's again: your macros and Mistglass's cross hotbar work as always.
- Opened with the keyboard, the window leaves the controller to the game. Hold L2 and press R3 to use the controller in it.
- Other button pairs, or none, are at the top of the SETTINGS tab. `/way pad` in a macro opens it too.
- The tracker and the pop-up cards themselves are for the mouse. What they do is in the window as well.

## Updates

Shortly after you log in, Wayfarer looks on GitHub for a new version. If there is one, a card shows what's new: click **Update now** (or type `/way update`), and it installs it and starts again by itself. **Later** asks again next time, **Skip this one** waits for the version after it. Your pins, notes and settings stay. Only changed files are downloaded, each one is checked, and if something goes wrong the old version goes back. Turn the check off on the SETTINGS tab. Updating needs VanaCore.

Versions before 1.5.0 can't do this yet: install 1.5.0 from the zip once.

## Commands

| Command | Does |
|---|---|
| `/way` | open or close the window |
| `/way find <words>` | search |
| `/way reward <words>` | search the rewards only |
| `/way quick <minutes>` | a trip of short quests near you (15 without a number); again to end it |
| `/way hunt <words>` | find a notorious monster you call with an item, by its name, anything it drops or its zone |
| `/way where <item>` | who sells an item, what drops it, where it's found |
| `/way go <name>` | the arrow to anyone, any zone or any monster; `/way go` alone stops |
| `/way craft <words>` | what you can make, catch or gather; with words, finds a recipe by its name or what goes in |
| `/way job` | everything your job has to do, in order |
| `/way wrong` | copies the step you're on and where you stand, to report it |
| `/way keep` | what you carry that a quest still wants |
| `/way run` | plan your pinned quests as one trip and follow it; again to stop |
| `/way tracker`, `/way alerts`, `/way guide`, `/way autotick` | turn a part on or off |
| `/way guide mark`, `/way guide line` | the marker, the line on the ground |
| `/way cutscene` | hide everything during cutscenes and NPC talk, or show it again |
| `/way pad` | open or close the window for the controller (for a macro) |
| `/way key <key or off>` | the key for the window (`^j` is Ctrl+J, `!j` is Alt+J) |
| `/way update` | look for a new version, and install it when there is one |
| `/way places` | put the windows back where they started |
| `/way reload` | read the data again, and restart a part that stopped |

Most of these are on the SETTINGS tab as well.

## Known limits

- The CURRENCY and STATS tabs (and the milestone cards) only work on a server that has the `!wallet` and `!lifestats` commands. A standard XI Forever Offline server doesn't, and those server files aren't released yet. So the two tabs stay hidden until you turn them on in SETTINGS.
- Wayfarer learns which Home Points and Survival Guides you have when you use one: use one of each once.
- The game never says your fame. Talk to a town's fame checker (the PROGRESS tab names them) and Wayfarer knows it from then on. Until then a quest can say "Available" too early.
- Door puzzles and lifts aren't on the walking map. There the arrow points straight at the exit and there's no line.
- A step's items and monsters are read from the walkthrough's words. When a step is unclear it isn't ticked for you, and you can always tick or untick it yourself.
- Travel times in a run are estimates.
- A wait clock starts when the step before it is ticked. If that happened while Wayfarer was off, there's no clock. It reads the launcher's Short quest waits only when the server is on the same PC; otherwise it counts the long wait and says it may be sooner.
- Where items come from is read from the standard server's files (XI Forever 0.5.10). A server with its own shops or drops can differ, and items only a quest, chest or event gives aren't listed.
- With Mistglass 0.9.3 or older, Wayfarer's tracker and arrow stay on screen while Mistglass's equipment screen is open.
- Quest data was made from XI Forever 0.5.7. A later update may add quests it doesn't know.

## Credits

Quest list, NPC places, zone exits: [LandSandBoat](https://github.com/LandSandBoat/server) (GPLv3). Walkthroughs: [Journal](https://github.com/Kxteel/ffxi-journal) by Kxteel, read from your copy, not included. Wayfarer's own walkthroughs are in our own words, checked against [BG-Wiki](https://www.bg-wiki.com) and the server's scripts. Font: TeX Gyre Adventor by GUST. The banners are AI-made (Krea). Licence: GPLv3.
