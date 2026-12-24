# Chronicle for XI Forever Offline

A quest and mission journal: what you've done, what you're on, what you can take next, and the way there.

- **Window** (`/chron` or Ctrl+J): every quest and mission with its status, read from the game's own quest log. Filter, search, or see what starts in the zone you're in.
- **Tracker**: pin up to 8 quests or missions and see the step you're on.
- **Guide me**: an arrow to the next NPC or zone, a marker over them, and a line on the ground to follow, across zones too.
- **Steps tick themselves** when you talk to the NPC or reach the zone a step names. Steps to defeat something or get an item are yours to tick.
- **Alerts** when a quest you can take is near, or one in progress belongs to this zone.

## What it needs

- XI Forever Offline. The marker and the line on the ground need VanaCore; the line also needs the server on the same PC.
- **Kxteel's Journal add-on, installed (it doesn't have to be loaded).** The walkthrough steps, rewards and missions are read from its files. Without it you get the server's quest list, statuses, start NPCs and the arrow to them, but no steps and no missions.
- With the Mistglass add-on installed, Chronicle wears its look. `/chron look` switches.

## Install

Put the `chronicle` folder in `Ashita/addons`, then `/addon load chronicle`.

It has the same folder name as Jintawk's Chronicle, which is a different add-on: you can't have both.

## Commands

| Command | Does |
|---|---|
| `/chron` | open or close the window |
| `/chron find <words>` | search |
| `/chron tracker`, `/chron alerts`, `/chron guide`, `/chron autotick` | turn a part on or off |
| `/chron guide mark`, `/chron guide line` | the marker, the line on the ground |
| `/chron key <key or off>` | the key for the window (`^j` is Ctrl+J, `!j` is Alt+J) |
| `/chron places` | put the windows back where they started |
| `/chron reload` | read the data again, and restart a part that stopped |

Most of these are on the SETTINGS tab as well.

## Known limits

- The line knows walking only: no boats, airships, teleports or door puzzles.
- Fame isn't checked, so a quest can say "Available" before your fame is high enough.
- Quest data was made from XI Forever 0.5.7. A later update may add quests it doesn't know.

## Credits

Quest list, NPC places, zone exits: [LandSandBoat](https://github.com/LandSandBoat/server) (GPLv3). Walkthroughs: [Journal](https://github.com/Kxteel/ffxi-journal) by Kxteel, read from your copy, not included. Font: TeX Gyre Adventor by GUST. The banners are AI-made (Krea). Licence: GPLv3.
