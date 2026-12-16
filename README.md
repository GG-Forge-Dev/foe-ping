# FoePing

[Español](README.es.md)

Addon for WoW Forever (client 1.60, Interface 16001), made by [GG Forge](https://gg-forge.com/en/?ref=foeping). In English, Spanish and Portuguese. A lightweight replacement for Spy.

It warns you when enemy players come near:

- **A short list** of nearby enemies (name in class colour, level and how long ago they were seen). It opens by itself with the first enemy and closes by itself when none are left. If you close it, it stays closed until they are all gone. Opened by hand with nobody around, it shrinks to one faint line that brightens on mouseover. **Click a name to target that player.** Hover a row for class, guild and your wins and losses against them. Escape does not close it: use its X or `/foe` (in combat, it closes when combat ends).
- **A discreet alert**: one line at the top that fades out in 4 s and a short game sound (at most one every 3 s). No second alert for the same player within 5 minutes, and none while you fly.
- **Stealth warning**: when a nearby enemy uses Stealth, Vanish, Prowl or Shadowmeld, a red alert and a warning sound, even if their nameplate is already gone.
- **Wins and losses** per player: your killing blow (or your pet's) is a win; losses come from the death recap. Shown on the player's tooltip, only when there are any.

How it sees enemies: enemy nameplates, your target, your focus and the mouse. Forever closes the combat log to addons, so **turn on enemy nameplates and "Always show nameplates"**; FoePing reminds you once if they are off.

Where it watches: the open world. Not in dungeons or raids (only your group gets in on Forever) nor in sanctuaries. Off by default in battlegrounds and arenas (everyone there is an enemy and the game already shows them); `/foe bg` turns it on there.

## Commands
- `/foe` (or `/foeping`) or the minimap icon: open or close the list.
- `/foe sound`: sound on or off.
- `/foe auto`: open the list by itself, or not.
- `/foe bg`: also watch in battlegrounds and arenas.
- `/foe minimap`: show or hide the minimap icon.
- `/foe mem`: memory used by FoePing (and Spy, if loaded).

## Lightweight
Nothing runs every frame and nothing scans on a schedule: each unit is read once when it appears. The only timer (every 5 s, to drop players who left) exists only while the list has enemies. Where it does not watch, it listens to no detection events. Saved data: only wins and losses, at most 300 players, forgotten after 90 days without meeting them.

## Development
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Releases are published to CurseForge and Wago by pushing a `vX.Y.Z` tag (see `docs/publicar.md`).
