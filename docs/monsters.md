# Monster waves - design notes

* **Movement**: `info_target` with a studio model, `MOVETYPE_STEP`, `FL_MONSTER`, moved with
  `EngFunc_WalkMove` every 0.1 s. Like the Half-Life monsters the plugin writes `frame` and `animtime`
  on every think; without it the client cannot interpolate the step (looks like 3 fps).
* **Speed**: ground speed of the run sequence = |linearmovement| * fps / (frames - 1), read from the .mdl.
* **Animations**: the model is parsed directly (`fopen`): sequence names are matched by keywords
  (idle, run, attack, die, range attack); `seq_*` in the ini overrides them. Models must live inside the
  mod folder to be readable (files in `valve/` can not be opened by `fopen`, copy them).
* **Hull**: taken from the model header (ideal movement hull), clamped by `zp_mon_max_hull`.
* **Damage**: monsters take damage through a `Ham_TakeDamage` hook (only humans can hurt them);
  they hurt players with `Ham_TakeDamage` and attacker 0.
* **Spawning**: a free spot on the floor, 450-900 units from a random living human, hidden from his
  view when possible.
