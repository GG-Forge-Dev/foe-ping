# Plantillas de descripción

Hay dos, porque las normas no son iguales:
- **CurseForge** permite la web del autor y enlaces de donación **al final** de la descripción, en tamaño moderado (Moderation Policies, oct. 2026).
- **Wago** prohíbe "any form of advertising or promotion to a brand or service" en el addon y en su página (Developer Agreement, cláusula 1(c)(7)). Allí va solo el crédito de autor, sin enlace ni llamada a visitar la web; la web va en el campo **Website** de la ficha, que es un campo propio de Wago. Si Wago confirma por escrito que se permite más, se cambia.

Sustituye el texto entre corchetes. Va en inglés (es el idioma que más se lee en las dos webs); la línea de idiomas avisa de que el addon está en español y portugués.

## CurseForge

---

A free addon for **World of Warcraft Forever**, made by [GG Forge](https://gg-forge.com/en/?ref=foeping).

Know when enemy players are around in the open world: a short list of nearby enemies, a discreet alert, a stealth warning and your wins and losses against each player. A lightweight replacement for Spy.

## How it works

1. Turn on enemy nameplates and "Always show nameplates" (FoePing reminds you once if they are off). Forever closes the combat log to addons, so FoePing watches nameplates, your target, your focus and the mouse.
2. When an enemy player shows up, a line at the top tells you who (class colour, level) with a short sound, and the list opens. Click a name to target that player. The list closes by itself when they leave.
3. If a nearby enemy goes into Stealth, Vanish, Prowl or Shadowmeld, you get a red warning.
4. Your killing blows count as wins and the death recap counts losses; hover a player to see them.

It watches the open world only: not in dungeons, raids or sanctuaries, and in battlegrounds and arenas only if you ask (`/foe bg`).

## Commands

- `/foe` or `/foeping`: open or close the list.
- `/foe sound`, `/foe auto`, `/foe bg`: sound, auto-open list, battlegrounds and arenas.
- `/foe minimap`: show or hide the minimap icon.
- `/foe mem`: memory used.

## Lightweight

Event-driven: nothing runs every frame and nothing scans on a schedule. The only timer exists while enemies are listed. Saved data is capped (300 players, 90 days). English, Spanish and Portuguese.

## More from GG Forge

More free addons for WoW Forever: **[all GG Forge addons on CurseForge](https://www.curseforge.com/members/gg_forge/projects)**.

Source code: https://github.com/GG-Forge-Dev/foe-ping

---

## Wago

---

A free addon for **World of Warcraft Forever**, by GG Forge.

[Mismo texto que en CurseForge desde "Una o dos frases" hasta "Lightweight", incluido.]

Source code: https://github.com/GG-Forge-Dev/foe-ping

---

Campo **Website** de la ficha: `https://gg-forge.com/en/?ref=foeping`
