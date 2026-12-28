# Lessons learned

* The engine's 512 precache limit (sounds, models) caused map-start crashes (see goldsrc-asset-inspector).
* Fire sounds are played by client events, so they can only be replaced by same-name files.
* Never run `app_update 90 validate` on a Metamod server - it restores `liblist.gam`.
* The server can not `bind` keys on the client when `cl_filterstuffcmd 1`; bind keys by hand in the client console.
* A client and a dedicated server on one PC both bind UDP 27015: start the game with `-port 27016`.
* Custom entities that move with `MOVETYPE_STEP` must stamp `animtime` on every think, or they teleport.
* `fopen` can not read `valve/` models; copy them into the mod folder first.
* `TraceHull` for a "is this spot free" check needs the hull centre 36+ units above the floor.
