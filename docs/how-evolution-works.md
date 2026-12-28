# How zombie evolution works (Shaman line)

* Four zombie classes are registered: `Shaman`, `Licker`, `Blotter`, `Final Blotter`. Only the
  Shaman is selectable; the others are hidden with `zp_fw_class_zombie_select_pre`.
* Kills (cvars `zp_evo4_kills_*`) trigger an evolve: the plugin switches the class, swaps model and
  claws, applies the stats and plays the effects. The next life starts again from the class the
  player picked.
* Keys: R = heal nearby zombies, T = shockwave (impulse 201, Licker+), leap with duck + jump (Final).
  Blotter+ get real grenades on key 4 (HE = zombie bomb, flashbang = heal bomb, smoke = rotating bomb).
* Class stats can be tuned in `zp_zombieclasses.ini`, cvars in `zombieplague.cfg`.
