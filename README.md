# zp-evolution

My own AMX Mod X plugins for a **Zombie Plague 5.0.8** server (CS 1.6, LAN): zombie **evolution
chains** (so far the Shaman line: Shaman -> Licker -> Blotter -> Final Blotter) and **monster
waves** (Half-Life style monsters with custom AI that hunt the humans).

> Status: hobby project, actively changing. See *Known limitations*.

## Plugins

| Plugin | What it does |
| --- | --- |
| `plugins/zp_evolution_shaman.sma` | Shaman evolution line. Kills evolve the class; R = heal zombies, T = shockwave, grenades on key 4 for the later stages, leap for the final form. |
| `plugins/zp_monsters.sma` | Monster waves: groups spawn near the humans, each minute +25% HP and damage, bigger groups, a boost in the last minute, ammo packs for kills. Monsters are defined in `configs/zp_monsters.ini`. |

More plugins will be added once I have checked that they contain only my own code.

## What is NOT in this repository

Models, sounds, sprites and third-party plugins. See [`THIRD_PARTY.md`](THIRD_PARTY.md).
The monster models (Half-Life and community skins) are **not** included: put your own legally
obtained copies in `cstrike/models/zp_monsters/` and edit the paths in `configs/zp_monsters.ini`.
Missing models are skipped, the plugin keeps running.

## Requirements

Half-Life Dedicated Server, Metamod, AMX Mod X 1.10, Zombie Plague 5.0.8 (its `.inc` files,
including `zp50_ammopacks`).

## Build

```bash
cd addons/amxmodx/scripting
./amxxpc zp_monsters.sma     # must end with "Done."
```
Copy the `.amxx` to `addons/amxmodx/plugins/`, add the name at the **end** of your plugin list
(load order matters for dependencies) and copy `configs/zp_monsters.ini` to `addons/amxmodx/configs/`.

## Monster waves - quick use

* Every minute of the round: 3-5 spawn events at random times, group size 3, 5, 7 ... (max 13).
* Each minute: x1.25 HP and x1.25 damage (compound). Last minute of the round: x2 HP, x1.75 damage.
* Only living humans can hurt monsters; killing one gives ammo packs.
* Speed comes from the run animation of the model (like in Half-Life); `speed_mult` / `zp_mon_speed_mult` tune it.
* Console / rcon: `zp_mon_status`, `zp_mon_spawn <type|random> [count]`, `zp_mon_clear`,
  `zp_mon_seqs [type]` (lists model sequences), `zp_mon_dbg`, cvars `zp_mon_*` (see the top of the plugin).
* Add a monster: add a `[section]` to the ini, restart the map. Modes: `melee`, `leap`, `spit`
  (projectile, optional homing and burst), `blast` (area attack).

## Known limitations

* Monsters have no path finding: they can get stuck behind walls.
* Monster animations depend on the sequence names of the model; override them with `seq_*` in the ini.
* Several visual effects of the evolution line depend on custom models that are not distributed here.
* Bots (YaPB) do not always show a changed zombie model.

## AI assistance

Developed with help from an AI assistant (Claude). I tested everything on a real server and
can explain the code. Git history is unmodified.

## License

GPL-2.0 (Zombie Plague is GPL; derived plugins must be too). Add the standard GPL-2.0 text
as `LICENSE` (GitHub: Add file -> Create new file -> name it LICENSE -> "Choose a license template").
