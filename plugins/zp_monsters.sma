// [ZP] Monster waves 1.0 - Half-Life monsters (custom AI) that hunt the humans.
// Types, models, HP, damage, speed, sounds ... live in configs/zp_monsters.ini (add a section = add a monster).
// Waves: every minute of the round has 3-5 spawn events (random times); group size 3, 5, 7 ...; each minute +25% HP and +25% damage.
// Last minute of the round: big boost. Kills give ammo packs. Only humans can hurt the monsters.
#pragma tabsize 0

#include <amxmodx>
#include <amxmisc>
#include <fakemeta>
#include <hamsandwich>
#include <zp50_core>
#include <zp50_gamemodes>
#include <zp50_ammopacks>

#define MAXT        12
#define MAXENT      2200
#define MAXPTS      64
#define MON_MAGIC   77001
#define SPIT_MAGIC  77002
#define TASK_TICK   15500

#define ST_CHASE    0
#define ST_WINDUP   1
#define ST_RECOVER  2
#define ST_LEAP     3
#define ST_DEAD     4

#define MODE_MELEE  0
#define MODE_LEAP   1
#define MODE_SPIT   2
#define MODE_BLAST  3

// type data
new g_TCount
new g_TName[MAXT][24], g_TModel[MAXT][64], g_TSpitMdl[MAXT][64], g_TSndAtk[MAXT][48], g_TSndDie[MAXT][48]
new g_TOv[MAXT][5][24]
new Float:g_THp[MAXT], Float:g_TDmg[MAXT], Float:g_TSpd[MAXT], Float:g_TRange[MAXT], Float:g_TCd[MAXT]
new Float:g_TGround[MAXT], Float:g_TSpdMul[MAXT], Float:g_TSpitScale[MAXT], Float:g_TSpitMul[MAXT], Float:g_TBlast[MAXT]
new g_TSpitCnt[MAXT], g_THoming[MAXT]
new Float:g_TScale[MAXT], Float:g_TLeapRange[MAXT], Float:g_TSpitRange[MAXT], Float:g_TSpitSpeed[MAXT]
new g_TReward[MAXT], g_TWeight[MAXT], g_TSkin[MAXT], g_TBody[MAXT], g_TMode[MAXT], g_TBlood[MAXT]
new bool:g_TOk[MAXT]
new g_TSeq[MAXT][5]            // 0 idle, 1 run, 2 melee attack, 3 die, 4 ranged attack
new Float:g_TLen[MAXT][5]
new Float:g_TMin[MAXT][3], Float:g_TMax[MAXT][3]

// entity data
new g_ECur[MAXENT]
new g_ET[MAXENT], g_EState[MAXENT], g_ETarget[MAXENT], g_EKind[MAXENT]
new bool:g_EHitDone[MAXENT]
new Float:g_ENextAtk[MAXENT], Float:g_EHitAt[MAXENT], Float:g_EEnd[MAXENT], Float:g_EDmg[MAXENT]
new Float:g_ENextLeap[MAXENT], Float:g_ELeapT[MAXENT], Float:g_ENextTarget[MAXENT], Float:g_EDetUntil[MAXENT]
new Float:g_EDetOfs[MAXENT], Float:g_EDieAt[MAXENT]

// spawn points
new Float:g_Pts[MAXPTS][3]
new g_NumPts

// round state
new bool:g_Active, bool:g_LastOn
new Float:g_Start, Float:g_RoundEnd, Float:g_NewRoundT
new g_Minute = -1
new Float:g_EvTime[16]
new bool:g_EvDone[16]
new g_NEv

new g_pcOn, g_pcEvMin, g_pcEvMax, g_pcGrpStart, g_pcGrpStep, g_pcGrpMax, g_pcScaleHp, g_pcScaleDmg
new g_pcLastHp, g_pcLastDmg, g_pcHpMul, g_pcDmgMul, g_pcRewMul, g_pcMaxAlive, g_pcFirst, g_pcHull, g_pcRoundTime, g_pcMinDist, g_pcSpMax
new g_MaxPlayers, g_SprBlood, g_SprDrop, g_pcAnim, g_pcSpdMul, g_SprRing

public plugin_precache()
{
    load_ini()

    new path[96]

    for (new t = 0; t < g_TCount; t++)
    {
        g_TOk[t] = false

        if (!file_exists(g_TModel[t], true))
        {
            log_amx("[Monsters] %s: model %s not found - skipped", g_TName[t], g_TModel[t])
            continue
        }

        precache_model(g_TModel[t])

        if (g_TSpitMdl[t][0] && file_exists(g_TSpitMdl[t], true))
            precache_model(g_TSpitMdl[t])
        else
        {
            g_TSpitMdl[t][0] = 0

            if (g_TMode[t] == MODE_SPIT)
                g_TMode[t] = MODE_MELEE
        }

        if (g_TSndAtk[t][0])
        {
            formatex(path, charsmax(path), "sound/%s", g_TSndAtk[t])

            if (file_exists(path, true))
                precache_sound(g_TSndAtk[t])
            else
                g_TSndAtk[t][0] = 0
        }

        if (g_TSndDie[t][0])
        {
            formatex(path, charsmax(path), "sound/%s", g_TSndDie[t])

            if (file_exists(path, true))
                precache_sound(g_TSndDie[t])
            else
                g_TSndDie[t][0] = 0
        }

        scan_model(t, 0, false)
        g_TOk[t] = true

        log_amx("[Monsters] %s ready: seq idle %d run %d attack %d die %d ranged %d", g_TName[t], g_TSeq[t][0], g_TSeq[t][1], g_TSeq[t][2], g_TSeq[t][3], g_TSeq[t][4])
    }

    g_SprBlood = precache_model("sprites/bloodspray.spr")
    g_SprDrop = precache_model("sprites/blood.spr")
    g_SprRing = precache_model("sprites/shockwave.spr")
}

public plugin_init()
{
    register_plugin("[ZP] Monster waves", "1.0", "Claude")

    g_pcOn = register_cvar("zp_mon_enabled", "1")
    g_pcAnim = register_cvar("zp_mon_anim", "0")
    g_pcSpdMul = register_cvar("zp_mon_speed_mult", "1.0")
    g_pcEvMin = register_cvar("zp_mon_events_min", "3")
    g_pcEvMax = register_cvar("zp_mon_events_max", "5")
    g_pcGrpStart = register_cvar("zp_mon_group_start", "3")
    g_pcGrpStep = register_cvar("zp_mon_group_step", "2")
    g_pcGrpMax = register_cvar("zp_mon_group_max", "13")
    g_pcScaleHp = register_cvar("zp_mon_scale_hp", "0.25")
    g_pcScaleDmg = register_cvar("zp_mon_scale_dmg", "0.25")
    g_pcLastHp = register_cvar("zp_mon_last_hp", "2.0")
    g_pcLastDmg = register_cvar("zp_mon_last_dmg", "1.75")
    g_pcHpMul = register_cvar("zp_mon_hp_mult", "1.0")
    g_pcDmgMul = register_cvar("zp_mon_dmg_mult", "1.0")
    g_pcRewMul = register_cvar("zp_mon_reward_mult", "1.0")
    g_pcMaxAlive = register_cvar("zp_mon_max_alive", "24")
    g_pcFirst = register_cvar("zp_mon_first_delay", "15.0")
    g_pcHull = register_cvar("zp_mon_max_hull", "28.0")
    g_pcRoundTime = register_cvar("zp_mon_roundtime", "0")
    g_pcMinDist = register_cvar("zp_mon_spawn_dist", "450.0")
    g_pcSpMax = register_cvar("zp_mon_spawn_dist_max", "900.0")

    RegisterHam(Ham_TakeDamage, "info_target", "fw_MonDamage")

    register_forward(FM_Think, "fw_Think")
    register_forward(FM_Touch, "fw_Touch")

    register_event("HLTV", "ev_newround", "a", "1=0", "2=0")

    register_concmd("zp_mon_spawn", "cmd_spawn", ADMIN_RCON, "[type|random] [count] - spawn a group (in front of you)")
    register_concmd("zp_mon_clear", "cmd_clear", ADMIN_RCON, "- remove all monsters")
    register_concmd("zp_mon_status", "cmd_status", ADMIN_RCON, "- state of the waves")
    register_concmd("zp_mon_dbg", "cmd_dbg", ADMIN_RCON, "- debug: state of every monster")
    register_concmd("zp_mon_seqs", "cmd_seqs", ADMIN_RCON, "[type] - list the sequences of a model")

    g_MaxPlayers = get_maxplayers()
    set_task(1.0, "task_tick", TASK_TICK, _, _, "b")
}

public plugin_cfg()
{
    new e = -1

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "info_player_deathmatch")) > 0 && g_NumPts < MAXPTS)
    {
        pev(e, pev_origin, g_Pts[g_NumPts])
        g_NumPts++
    }

    e = -1

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "info_player_start")) > 0 && g_NumPts < MAXPTS)
    {
        pev(e, pev_origin, g_Pts[g_NumPts])
        g_NumPts++
    }

    log_amx("[Monsters] %d types, %d spawn points", g_TCount, g_NumPts)
}

// ---------- ini ----------

load_ini()
{
    new path[128], line[192], key[32], val[160]
    new t = -1

    get_configsdir(path, charsmax(path))
    add(path, charsmax(path), "/zp_monsters.ini")

    new f = fopen(path, "rt")

    if (!f)
    {
        log_amx("[Monsters] %s not found", path)
        return
    }

    while (!feof(f))
    {
        fgets(f, line, charsmax(line))
        trim(line)

        if (!line[0] || line[0] == ';' || line[0] == '#')
            continue

        if (line[0] == '[')
        {
            if (g_TCount >= MAXT)
                break

            new e = contain(line, "]")

            if (e > 1)
                line[e] = 0

            t = g_TCount
            g_TCount++
            copy(g_TName[t], charsmax(g_TName[]), line[1])
            ini_defaults(t)
            continue
        }

        if (t < 0)
            continue

        new eq = contain(line, "=")

        if (eq < 1)
            continue

        line[eq] = 0
        copy(key, charsmax(key), line)
        copy(val, charsmax(val), line[eq + 1])
        trim(key)
        trim(val)
        strtolower(key)

        if (equal(key, "model"))
            copy(g_TModel[t], charsmax(g_TModel[]), val)
        else if (equal(key, "spit_model"))
            copy(g_TSpitMdl[t], charsmax(g_TSpitMdl[]), val)
        else if (equal(key, "snd_attack"))
            copy(g_TSndAtk[t], charsmax(g_TSndAtk[]), val)
        else if (equal(key, "snd_die"))
            copy(g_TSndDie[t], charsmax(g_TSndDie[]), val)
        else if (equal(key, "hp"))
            g_THp[t] = str_to_float(val)
        else if (equal(key, "dmg"))
            g_TDmg[t] = str_to_float(val)
        else if (equal(key, "speed"))
            g_TSpd[t] = str_to_float(val)
        else if (equal(key, "range"))
            g_TRange[t] = str_to_float(val)
        else if (equal(key, "cooldown"))
            g_TCd[t] = str_to_float(val)
        else if (equal(key, "scale"))
            g_TScale[t] = str_to_float(val)
        else if (equal(key, "leap_range"))
            g_TLeapRange[t] = str_to_float(val)
        else if (equal(key, "spit_range"))
            g_TSpitRange[t] = str_to_float(val)
        else if (equal(key, "spit_speed"))
            g_TSpitSpeed[t] = str_to_float(val)
        else if (equal(key, "speed_mult"))
            g_TSpdMul[t] = str_to_float(val)
        else if (equal(key, "spit_scale"))
            g_TSpitScale[t] = str_to_float(val)
        else if (equal(key, "spit_mult"))
            g_TSpitMul[t] = str_to_float(val)
        else if (equal(key, "blast_radius"))
            g_TBlast[t] = str_to_float(val)
        else if (equal(key, "spit_count"))
            g_TSpitCnt[t] = str_to_num(val)
        else if (equal(key, "homing"))
            g_THoming[t] = str_to_num(val)
        else if (equal(key, "reward"))
            g_TReward[t] = str_to_num(val)
        else if (equal(key, "weight"))
            g_TWeight[t] = str_to_num(val)
        else if (equal(key, "skin"))
            g_TSkin[t] = str_to_num(val)
        else if (equal(key, "body"))
            g_TBody[t] = str_to_num(val)
        else if (equal(key, "blood"))
            g_TBlood[t] = str_to_num(val)
        else if (equal(key, "mode"))
        {
            if (equali(val, "leap"))
                g_TMode[t] = MODE_LEAP
            else if (equali(val, "spit"))
                g_TMode[t] = MODE_SPIT
            else if (equali(val, "blast"))
                g_TMode[t] = MODE_BLAST
            else
                g_TMode[t] = MODE_MELEE
        }
        else if (equal(key, "enabled"))
        {
            if (str_to_num(val) == 0)
            {
                g_TCount--
                t = -1
            }
        }
        else if (equal(key, "seq_idle"))
            copy(g_TOv[t][0], 23, val)
        else if (equal(key, "seq_run"))
            copy(g_TOv[t][1], 23, val)
        else if (equal(key, "seq_attack"))
            copy(g_TOv[t][2], 23, val)
        else if (equal(key, "seq_die"))
            copy(g_TOv[t][3], 23, val)
        else if (equal(key, "seq_ranged"))
            copy(g_TOv[t][4], 23, val)
    }

    fclose(f)
}

ini_defaults(t)
{
    g_TModel[t][0] = 0
    g_TSpitMdl[t][0] = 0
    g_TSndAtk[t][0] = 0
    g_TSndDie[t][0] = 0

    for (new k = 0; k < 5; k++)
    {
        g_TOv[t][k][0] = 0
        g_TSeq[t][k] = -1
        g_TLen[t][k] = 0.0
    }

    g_THp[t] = 100.0
    g_TDmg[t] = 10.0
    g_TSpd[t] = 220.0
    g_TRange[t] = 64.0
    g_TCd[t] = 1.0
    g_TScale[t] = 1.0
    g_TLeapRange[t] = 220.0
    g_TSpitRange[t] = 600.0
    g_TSpitSpeed[t] = 800.0
    g_TGround[t] = 0.0
    g_TSpdMul[t] = 1.0
    g_TSpitScale[t] = 1.0
    g_TSpitMul[t] = 0.7
    g_TBlast[t] = 300.0
    g_TSpitCnt[t] = 1
    g_THoming[t] = 0
    g_TReward[t] = 1
    g_TWeight[t] = 1
    g_TSkin[t] = 0
    g_TBody[t] = 0
    g_TMode[t] = MODE_MELEE
    g_TBlood[t] = 195
    g_TOk[t] = false
}

// ---------- model scan: sequences + clipping box, read straight from the .mdl ----------

seq_score(kind, name[])
{
    switch (kind)
    {
        case 0:
        {
            if (equal(name, "idle1") || equal(name, "idle"))
                return 100

            if (contain(name, "idle") == 0)
                return 80

            if (contain(name, "idle") > 0)
                return 50

            if (contain(name, "stand") >= 0)
                return 30
        }
        case 1:
        {
            if (equal(name, "run"))
                return 100

            if (contain(name, "run") == 0)
                return 80

            if (contain(name, "run") > 0)
                return 60

            if (equal(name, "walk"))
                return 40

            if (contain(name, "walk") == 0)
                return 30

            if (contain(name, "walk") > 0)
                return 20
        }
        case 2:
        {
            if (contain(name, "range") >= 0 || contain(name, "spit") >= 0 || contain(name, "shoot") >= 0 || contain(name, "throw") >= 0)
                return 5

            if (equal(name, "attack1"))
                return 100

            if (equal(name, "attack"))
                return 95

            if (contain(name, "bite") >= 0 || contain(name, "whip") >= 0 || contain(name, "melee") >= 0)
                return 90

            if (contain(name, "claw") >= 0 || contain(name, "slash") >= 0 || contain(name, "swipe") >= 0)
                return 85

            if (contain(name, "smash") >= 0 || contain(name, "strike") >= 0 || contain(name, "punch") >= 0)
                return 80

            if (contain(name, "attack") >= 0)
                return 70

            if (contain(name, "jump") >= 0 || contain(name, "leap") >= 0)
                return 40
        }
        case 3:
        {
            if (equal(name, "diesimple"))
                return 100

            if (contain(name, "die") == 0)
                return 90

            if (contain(name, "die") > 0 || contain(name, "death") >= 0)
                return 70

            if (contain(name, "dead") >= 0)
                return 40
        }
        case 4:
        {
            if (contain(name, "range") >= 0)
                return 100

            if (contain(name, "spit") >= 0)
                return 95

            if (contain(name, "shoot") >= 0)
                return 90

            if (contain(name, "throw") >= 0)
                return 80

            if (contain(name, "attack") >= 0)
                return 30
        }
    }

    return 0
}

scan_model(t, id, bool:show = false)
{
    new f = fopen(g_TModel[t], "rb", true, "GAME")

    if (!f)
        return

    new v, numseq, seqidx, i, s, k
    new name[32]
    new best[5], score[5], sc

    for (k = 0; k < 5; k++)
    {
        best[k] = -1
        score[k] = 0
    }

    fseek(f, 88, SEEK_SET)

    for (i = 0; i < 3; i++)
    {
        fread(f, v, BLOCK_INT)
        g_TMin[t][i] = Float:v
    }

    for (i = 0; i < 3; i++)
    {
        fread(f, v, BLOCK_INT)
        g_TMax[t][i] = Float:v
    }

    if (g_TMax[t][2] - g_TMin[t][2] < 8.0)
    {
        fseek(f, 112, SEEK_SET)

        for (i = 0; i < 3; i++)
        {
            fread(f, v, BLOCK_INT)
            g_TMin[t][i] = Float:v
        }

        for (i = 0; i < 3; i++)
        {
            fread(f, v, BLOCK_INT)
            g_TMax[t][i] = Float:v
        }
    }

    fseek(f, 164, SEEK_SET)
    fread(f, numseq, BLOCK_INT)
    fread(f, seqidx, BLOCK_INT)

    if (numseq < 0 || numseq > 300)
        numseq = 0

    for (s = 0; s < numseq; s++)
    {
        read_label(f, seqidx + s * 176, name, charsmax(name))
        strtolower(name)

        if (show)
            console_print(id, "  [%d] %s", s, name)

        for (k = 0; k < 5; k++)
        {
            if (g_TOv[t][k][0] && equal(name, g_TOv[t][k]))
            {
                best[k] = s
                score[k] = 1000
                continue
            }

            sc = seq_score(k, name)

            if (sc > score[k])
            {
                score[k] = sc
                best[k] = s
            }
        }
    }

    for (k = 0; k < 5; k++)
    {
        if (g_TOv[t][k][0] >= '0' && g_TOv[t][k][0] <= '9')
            best[k] = str_to_num(g_TOv[t][k])

        g_TSeq[t][k] = best[k]
        g_TLen[t][k] = 0.0

        if (best[k] >= 0 && best[k] < numseq)
        {
            new fps, frames

            fseek(f, seqidx + best[k] * 176 + 32, SEEK_SET)
            fread(f, fps, BLOCK_INT)
            fseek(f, seqidx + best[k] * 176 + 56, SEEK_SET)
            fread(f, frames, BLOCK_INT)

            if (Float:fps > 0.0 && frames > 0)
                g_TLen[t][k] = float(frames) / Float:fps
        }
    }

    // ground speed of the run sequence (linear movement * fps / frames) = the speed the legs match
    g_TGround[t] = 0.0

    if (g_TSeq[t][1] >= 0 && g_TSeq[t][1] < numseq)
    {
        new lm[3], gfps, gframes

        fseek(f, seqidx + g_TSeq[t][1] * 176 + 76, SEEK_SET)
        fread(f, lm[0], BLOCK_INT)
        fread(f, lm[1], BLOCK_INT)
        fread(f, lm[2], BLOCK_INT)
        fseek(f, seqidx + g_TSeq[t][1] * 176 + 32, SEEK_SET)
        fread(f, gfps, BLOCK_INT)
        fseek(f, seqidx + g_TSeq[t][1] * 176 + 56, SEEK_SET)
        fread(f, gframes, BLOCK_INT)

        if (gframes > 1 && Float:gfps > 0.0)
        {
            new Float:ll = floatsqroot(Float:lm[0] * Float:lm[0] + Float:lm[1] * Float:lm[1] + Float:lm[2] * Float:lm[2])
            g_TGround[t] = ll * Float:gfps / float(gframes - 1)
        }
    }

    // ranged attack falls back to the melee one
    if (g_TSeq[t][4] < 0)
    {
        g_TSeq[t][4] = g_TSeq[t][2]
        g_TLen[t][4] = g_TLen[t][2]
    }

    fclose(f)
}

read_label(f, off, name[], len)
{
    new c, n = 0

    fseek(f, off, SEEK_SET)

    for (new i = 0; i < 32; i++)
    {
        fread(f, c, BLOCK_BYTE)

        if (c == 0)
            break

        if (n < len)
            name[n++] = c
    }

    name[n] = 0
}

// ---------- round / waves ----------

public ev_newround()
{
    g_Active = false
    g_NewRoundT = get_gametime()
    kill_all()
}

public zp_fw_gamemodes_start(game_mode_id)
{
    new Float:rt = get_pcvar_float(g_pcRoundTime)

    if (rt <= 0.0)
        rt = get_cvar_float("mp_roundtime")

    g_Active = true
    g_LastOn = false
    g_Start = get_gametime()
    g_Minute = -1
    g_NEv = 0
    g_RoundEnd = g_NewRoundT + get_cvar_float("mp_freezetime") + rt * 60.0
}

public zp_fw_gamemodes_end(game_mode_id)
{
    g_Active = false
    kill_all()
}

public task_tick()
{
    if (!g_Active || !get_pcvar_num(g_pcOn))
        return

    if (count_humans() < 1)
        return

    new Float:now = get_gametime()
    new minute = floatround((now - g_Start) / 60.0, floatround_floor)

    if (minute != g_Minute)
    {
        g_Minute = minute
        plan_minute(minute)
    }

    if (!g_LastOn && g_RoundEnd > g_Start && g_RoundEnd - now <= 60.0)
    {
        g_LastOn = true
        apply_boost()
        client_print_color(0, print_team_default, "^4[ZP]^3 FINAL MINUTE!^1 The monsters are enraged: +%d%% HP, +%d%% damage!", floatround((get_pcvar_float(g_pcLastHp) - 1.0) * 100.0), floatround((get_pcvar_float(g_pcLastDmg) - 1.0) * 100.0))
    }

    for (new i = 0; i < g_NEv; i++)
    {
        if (!g_EvDone[i] && now >= g_EvTime[i])
        {
            g_EvDone[i] = true
            spawn_group(group_size(), -1, 0, 0.0)
        }
    }
}

group_size()
{
    new m = g_Minute

    if (m < 0)
        m = 0

    return min(get_pcvar_num(g_pcGrpStart) + get_pcvar_num(g_pcGrpStep) * m, get_pcvar_num(g_pcGrpMax))
}

plan_minute(minute)
{
    new n = random_num(get_pcvar_num(g_pcEvMin), max(get_pcvar_num(g_pcEvMin), get_pcvar_num(g_pcEvMax)))
    new Float:lo = 0.0

    if (n > 16)
        n = 16

    if (minute == 0)
        lo = get_pcvar_float(g_pcFirst)

    g_NEv = n

    for (new i = 0; i < n; i++)
    {
        g_EvTime[i] = g_Start + float(minute) * 60.0 + random_float(lo, 55.0)
        g_EvDone[i] = false
    }

    if (minute > 0)
        client_print_color(0, print_team_default, "^4[ZP]^1 Minute %d: monsters have ^3x%.2f HP^1 and ^3x%.2f damage^1, groups of ^3%d^1.", minute + 1, level_mult(get_pcvar_float(g_pcScaleHp)), level_mult(get_pcvar_float(g_pcScaleDmg)), group_size())
}

Float:level_mult(Float:scale)
{
    new m = g_Minute

    if (m < 0)
        m = 0

    return floatpower(1.0 + scale, float(m))
}

count_humans()
{
    new n = 0

    for (new i = 1; i <= g_MaxPlayers; i++)
    {
        if (valid_target(i))
            n++
    }

    return n
}

count_alive()
{
    new n = 0
    new e = -1

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "zp_monster")) > 0)
    {
        if (g_EState[e] != ST_DEAD)
            n++
    }

    return n
}

kill_all()
{
    new e = -1

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "zp_monster")) > 0)
        engfunc(EngFunc_RemoveEntity, e)

    e = -1

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "zp_mon_spit")) > 0)
        engfunc(EngFunc_RemoveEntity, e)
}

apply_boost()
{
    new e = -1
    new Float:hp, Float:mx
    new Float:cr[3]

    cr[0] = 255.0
    cr[1] = 40.0
    cr[2] = 20.0

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "zp_monster")) > 0)
    {
        if (g_EState[e] == ST_DEAD)
            continue

        pev(e, pev_health, hp)
        pev(e, pev_max_health, mx)
        set_pev(e, pev_health, hp * get_pcvar_float(g_pcLastHp))
        set_pev(e, pev_max_health, mx * get_pcvar_float(g_pcLastHp))
        g_EDmg[e] *= get_pcvar_float(g_pcLastDmg)

        set_pev(e, pev_renderfx, 19)
        set_pev(e, pev_rendercolor, cr)
        set_pev(e, pev_renderamt, 18.0)
    }
}

// ---------- spawning ----------

pick_type()
{
    new total = 0

    for (new t = 0; t < g_TCount; t++)
    {
        if (g_TOk[t])
            total += max(1, g_TWeight[t])
    }

    if (total < 1)
        return -1

    new r = random_num(1, total)

    for (new t = 0; t < g_TCount; t++)
    {
        if (!g_TOk[t])
            continue

        r -= max(1, g_TWeight[t])

        if (r <= 0)
            return t
    }

    return -1
}

// a spot near a random living human: out of his sight first, then anywhere; on the floor, hull free
pick_spawn(Float:out[3])
{
    new list[33], n = 0

    for (new i = 1; i <= g_MaxPlayers; i++)
    {
        if (valid_target(i))
            list[n++] = i
    }

    if (n < 1)
        return false

    new h = list[random_num(0, n - 1)]
    static Float:o[3], Float:p[3], Float:e[3], Float:eye[3], Float:fr
    new Float:dmin = get_pcvar_float(g_pcMinDist)
    new Float:dmax = get_pcvar_float(g_pcSpMax)

    if (dmax < dmin + 50.0)
        dmax = dmin + 50.0

    pev(h, pev_origin, o)
    eye[0] = o[0]
    eye[1] = o[1]
    eye[2] = o[2] + 17.0

    for (new pass = 0; pass < 2; pass++)
    {
        for (new tries = 0; tries < 24; tries++)
        {
            new Float:ang = random_float(0.0, 359.0)
            new Float:dist = random_float(dmin, dmax)

            p[0] = o[0] + floatcos(ang, degrees) * dist
            p[1] = o[1] + floatsin(ang, degrees) * dist
            p[2] = o[2] + 10.0

            if (!hull_free(p))
                continue

            e[0] = p[0]
            e[1] = p[1]
            e[2] = p[2] - 300.0

            engfunc(EngFunc_TraceLine, p, e, IGNORE_MONSTERS, 0, 0)
            get_tr2(0, TR_flFraction, fr)

            if (fr >= 1.0)
                continue

            get_tr2(0, TR_vecEndPos, e)
            p[0] = e[0]
            p[1] = e[1]
            p[2] = e[2] + 36.0

            if (pass == 0)
            {
                engfunc(EngFunc_TraceLine, eye, p, IGNORE_MONSTERS, h, 0)
                get_tr2(0, TR_flFraction, fr)

                if (fr >= 1.0)
                    continue
            }

            out[0] = e[0]
            out[1] = e[1]
            out[2] = e[2]
            return true
        }
    }

    return false
}

// type < 0 = random; base: use the given point when useBase
spawn_group(count, type, useBase, Float:unused, Float:bx = 0.0, Float:by = 0.0, Float:bz = 0.0)
{
    new Float:base[3]

    if (useBase)
    {
        base[0] = bx
        base[1] = by
        base[2] = bz
    }
    else if (!pick_spawn(base))
        return 0

    new made = 0
    new cap = get_pcvar_num(g_pcMaxAlive)

    for (new i = 0; i < count; i++)
    {
        if (count_alive() >= cap)
            break

        new t = type
        if (t < 0)
            t = pick_type()

        if (t < 0)
            break

        if (spawn_monster(t, base))
            made++
    }

    return made
}

bool:hull_free(Float:org[3])
{
    engfunc(EngFunc_TraceHull, org, org, DONT_IGNORE_MONSTERS, HULL_HUMAN, 0, 0)

    if (get_tr2(0, TR_StartSolid) || get_tr2(0, TR_AllSolid) || !get_tr2(0, TR_InOpen))
        return false

    return true
}

spawn_monster(t, Float:base[3])
{
    static Float:org[3]
    new ok = false

    for (new tries = 0; tries < 10; tries++)
    {
        org[0] = base[0] + random_float(-1.0, 1.0) * (50.0 + float(tries) * 12.0)
        org[1] = base[1] + random_float(-1.0, 1.0) * (50.0 + float(tries) * 12.0)
        org[2] = base[2] + 40.0

        if (hull_free(org))
        {
            ok = true
            break
        }
    }

    if (!ok)
        return 0

    new ent = engfunc(EngFunc_CreateNamedEntity, engfunc(EngFunc_AllocString, "info_target"))

    if (!pev_valid(ent))
        return 0

    if (ent >= MAXENT)
    {
        engfunc(EngFunc_RemoveEntity, ent)
        return 0
    }

    new Float:mn[3], Float:mx[3], Float:ang[3]
    new Float:hw = get_pcvar_float(g_pcHull)
    new Float:now = get_gametime()
    new Float:hpm = level_mult(get_pcvar_float(g_pcScaleHp)) * get_pcvar_float(g_pcHpMul)
    new Float:dmm = level_mult(get_pcvar_float(g_pcScaleDmg)) * get_pcvar_float(g_pcDmgMul)

    if (g_LastOn)
    {
        hpm *= get_pcvar_float(g_pcLastHp)
        dmm *= get_pcvar_float(g_pcLastDmg)
    }

    for (new i = 0; i < 3; i++)
    {
        mn[i] = g_TMin[t][i] * g_TScale[t]
        mx[i] = g_TMax[t][i] * g_TScale[t]
    }

    // sane hull
    if (mx[2] - mn[2] < 8.0)
    {
        mn[0] = -16.0
        mn[1] = -16.0
        mn[2] = 0.0
        mx[0] = 16.0
        mx[1] = 16.0
        mx[2] = 48.0
    }

    for (new i = 0; i < 2; i++)
    {
        if (mn[i] < -hw)
            mn[i] = -hw

        if (mx[i] > hw)
            mx[i] = hw
    }

    ang[1] = random_float(0.0, 359.0)

    set_pev(ent, pev_classname, "zp_monster")
    set_pev(ent, pev_iuser4, MON_MAGIC)
    set_pev(ent, pev_movetype, MOVETYPE_STEP)
    set_pev(ent, pev_solid, SOLID_SLIDEBOX)
    set_pev(ent, pev_flags, pev(ent, pev_flags) | FL_MONSTER)

    engfunc(EngFunc_SetModel, ent, g_TModel[t])
    engfunc(EngFunc_SetSize, ent, mn, mx)
    engfunc(EngFunc_SetOrigin, ent, org)

    set_pev(ent, pev_angles, ang)
    set_pev(ent, pev_takedamage, 1.0)
    set_pev(ent, pev_health, g_THp[t] * hpm)
    set_pev(ent, pev_max_health, g_THp[t] * hpm)
    set_pev(ent, pev_gravity, 1.0)
    set_pev(ent, pev_skin, g_TSkin[t])
    set_pev(ent, pev_body, g_TBody[t])

    if (g_TScale[t] != 1.0)
        set_pev(ent, pev_scale, g_TScale[t])

    if (g_LastOn)
    {
        new Float:cr[3]

        cr[0] = 255.0
        cr[1] = 40.0
        cr[2] = 20.0
        set_pev(ent, pev_renderfx, 19)
        set_pev(ent, pev_rendercolor, cr)
        set_pev(ent, pev_renderamt, 18.0)
    }

    engfunc(EngFunc_DropToFloor, ent)

    g_ET[ent] = t
    g_ECur[ent] = 0
    g_EState[ent] = ST_CHASE
    g_ETarget[ent] = 0
    g_EKind[ent] = 0
    g_EHitDone[ent] = false
    g_ENextAtk[ent] = now + 0.5
    g_EHitAt[ent] = 0.0
    g_EEnd[ent] = 0.0
    g_EDmg[ent] = g_TDmg[t] * dmm
    g_ENextLeap[ent] = now + 1.0
    g_ELeapT[ent] = 0.0
    g_ENextTarget[ent] = 0.0
    g_EDetUntil[ent] = 0.0
    g_EDetOfs[ent] = 0.0
    g_EDieAt[ent] = 0.0

    set_pev(ent, pev_sequence, max(0, g_TSeq[t][0]))
    set_pev(ent, pev_frame, 0.0)
    set_pev(ent, pev_framerate, 1.0)
    set_pev(ent, pev_animtime, now)
    set_pev(ent, pev_nextthink, now + 0.1)

    return ent
}

// ---------- AI ----------

bool:valid_target(id)
{
    if (id < 1 || id > g_MaxPlayers)
        return false

    return bool:(is_user_alive(id) && !zp_core_is_zombie(id))
}

find_target(Float:org[3])
{
    static Float:p[3]
    new best = 0
    new Float:bd = 99999.0

    for (new i = 1; i <= g_MaxPlayers; i++)
    {
        if (!valid_target(i))
            continue

        pev(i, pev_origin, p)

        new Float:d = floatsqroot((p[0] - org[0]) * (p[0] - org[0]) + (p[1] - org[1]) * (p[1] - org[1]) + (p[2] - org[2]) * (p[2] - org[2]))

        if (d < bd)
        {
            bd = d
            best = i
        }
    }

    return best
}

set_anim(ent, t, kind, Float:now, bool:restart)
{
    new seq = g_TSeq[t][kind]

    if (seq < 0)
        return

    if (!restart && pev(ent, pev_sequence) == seq)
        return

    g_ECur[ent] = kind
    set_pev(ent, pev_sequence, seq)
    set_pev(ent, pev_frame, 0.0)
    set_pev(ent, pev_framerate, 1.0)
    set_pev(ent, pev_animtime, now)
}

// what the Half-Life monsters do every think: advance the frame and stamp animtime,
// otherwise the client can not interpolate the movement (looks like 3 fps / teleporting)
advance_anim(ent, t, Float:now)
{
    new Float:last, Float:fr, Float:dt, Float:len
    new kind = g_ECur[ent]

    pev(ent, pev_animtime, last)
    dt = now - last

    if (dt < 0.0)
        dt = 0.0

    if (dt > 0.5)
        dt = 0.5

    len = g_TLen[t][kind]

    if (len < 0.1)
        len = 1.0

    pev(ent, pev_frame, fr)
    fr += dt * 256.0 / len

    if (fr >= 256.0)
    {
        if (kind <= 1)
        {
            while (fr >= 256.0)
                fr -= 256.0
        }
        else
            fr = 255.0
    }

    set_pev(ent, pev_frame, fr)
    set_pev(ent, pev_animtime, now)
}

Float:mon_speed(t)
{
    new Float:sp = g_TSpd[t]

    if (g_TGround[t] > 20.0)
        sp = g_TGround[t]

    return sp * g_TSpdMul[t] * get_pcvar_float(g_pcSpdMul)
}

face(ent, Float:yaw)
{
    static Float:a[3]

    a[0] = 0.0
    a[1] = yaw
    a[2] = 0.0
    set_pev(ent, pev_angles, a)
}

step_move(ent, Float:yaw, Float:dist, Float:now)
{
    new Float:offs[6] = {45.0, -45.0, 90.0, -90.0, 135.0, -135.0}

    if (g_EDetUntil[ent] > now)
    {
        if (engfunc(EngFunc_WalkMove, ent, yaw + g_EDetOfs[ent], dist, WALKMOVE_NORMAL))
            return
    }
    else if (engfunc(EngFunc_WalkMove, ent, yaw, dist, WALKMOVE_NORMAL))
        return

    for (new i = 0; i < 6; i++)
    {
        if (engfunc(EngFunc_WalkMove, ent, yaw + offs[i], dist, WALKMOVE_NORMAL))
        {
            g_EDetOfs[ent] = offs[i]
            g_EDetUntil[ent] = now + 0.8
            return
        }
    }
}

mon_think(ent)
{
    static Float:org[3], Float:po[3]
    new Float:now = get_gametime()
    new t = g_ET[ent]

    if (g_EState[ent] == ST_DEAD)
    {
        if (now >= g_EDieAt[ent])
        {
            engfunc(EngFunc_RemoveEntity, ent)
            return
        }

        if (get_pcvar_num(g_pcAnim) == 0)
            advance_anim(ent, t, now)

        set_pev(ent, pev_nextthink, now + 0.1)
        return
    }

    set_pev(ent, pev_nextthink, now + 0.1)

    if (get_pcvar_num(g_pcAnim) == 0)
        advance_anim(ent, t, now)

    pev(ent, pev_origin, org)

    new tgt = g_ETarget[ent]

    if (now >= g_ENextTarget[ent] || !valid_target(tgt))
    {
        tgt = find_target(org)
        g_ETarget[ent] = tgt
        g_ENextTarget[ent] = now + 0.7
    }

    if (tgt < 1)
    {
        set_anim(ent, t, 0, now, false)
        return
    }

    pev(tgt, pev_origin, po)

    new Float:dx = po[0] - org[0]
    new Float:dy = po[1] - org[1]
    new Float:dz = po[2] - org[2]
    new Float:d2 = floatsqroot(dx * dx + dy * dy)
    new Float:yaw = floatatan2(dy, dx, degrees)
    new st = g_EState[ent]

    if (st == ST_WINDUP)
    {
        face(ent, yaw)

        if (now >= g_EHitAt[ent])
        {
            attack_effect(ent, t, tgt, d2, dz)
            g_EState[ent] = ST_RECOVER
        }

        return
    }

    if (st == ST_RECOVER)
    {
        face(ent, yaw)

        if (now >= g_EEnd[ent])
            g_EState[ent] = ST_CHASE

        return
    }

    if (st == ST_LEAP)
    {
        if (!g_EHitDone[ent] && d2 <= g_TRange[t] * 1.3 && floatabs(dz) < 90.0)
        {
            hurt_player(ent, tgt)
            g_EHitDone[ent] = true
        }

        if (((pev(ent, pev_flags) & FL_ONGROUND) && now > g_ELeapT[ent] + 0.3) || now > g_ELeapT[ent] + 1.5)
            g_EState[ent] = ST_CHASE

        return
    }

    face(ent, yaw)

    if (d2 <= g_TRange[t] && floatabs(dz) < 90.0)
    {
        if (now >= g_ENextAtk[ent])
            begin_attack(ent, t, 0, now)
        else
            set_anim(ent, t, 0, now, false)

        return
    }

    if (g_TMode[t] == MODE_LEAP && d2 > g_TRange[t] * 1.5 && d2 < g_TLeapRange[t] && (pev(ent, pev_flags) & FL_ONGROUND) && now >= g_ENextLeap[ent])
    {
        static Float:v[3]
        new Float:sp = d2 * 2.8

        if (sp > 650.0)
            sp = 650.0

        v[0] = dx / d2 * sp
        v[1] = dy / d2 * sp
        v[2] = 280.0

        set_pev(ent, pev_velocity, v)
        set_pev(ent, pev_flags, pev(ent, pev_flags) & ~FL_ONGROUND)
        set_anim(ent, t, 2, now, true)
        emit_mon_sound(ent, g_TSndAtk[t])

        g_EState[ent] = ST_LEAP
        g_ELeapT[ent] = now
        g_EHitDone[ent] = false
        g_ENextLeap[ent] = now + g_TCd[t] * 2.0 + 1.0
        return
    }

    if (g_TMode[t] == MODE_SPIT && d2 > g_TRange[t] && d2 <= g_TSpitRange[t] && now >= g_ENextAtk[ent] && can_see(ent, tgt))
    {
        begin_attack(ent, t, 1, now)
        return
    }

    set_anim(ent, t, 1, now, false)
    step_move(ent, yaw, mon_speed(t) * 0.1, now)
}

begin_attack(ent, t, kind, Float:now)
{
    new k = 2
    new Float:len

    if (kind)
        k = 4

    g_EKind[ent] = kind
    set_anim(ent, t, k, now, true)

    len = g_TLen[t][k]

    if (len <= 0.0)
        len = 0.8

    g_EHitAt[ent] = now + floatmin(floatmax(len * 0.45, 0.2), 0.9)
    g_EEnd[ent] = now + floatmin(floatmax(len, 0.4), 1.6)
    g_ENextAtk[ent] = now + floatmax(g_TCd[t], len)
    g_EState[ent] = ST_WINDUP

    emit_mon_sound(ent, g_TSndAtk[t])
}

attack_effect(ent, t, tgt, Float:d2, Float:dz)
{
    if (!valid_target(tgt))
        return

    if (g_EKind[ent] == 0)
    {
        if (g_TMode[t] == MODE_BLAST)
            blast_attack(ent, t)
        else if (d2 <= g_TRange[t] * 1.4 && floatabs(dz) < 110.0)
            hurt_player(ent, tgt)
    }
    else
        fire_spit(ent, t, tgt)
}

hurt_player(ent, victim)
{
    ExecuteHamB(Ham_TakeDamage, victim, ent, 0, g_EDmg[ent] * 1.0, DMG_SLASH)
}

bool:can_see(ent, tgt)
{
    static Float:a[3], Float:b[3], Float:fr

    pev(ent, pev_origin, a)
    pev(tgt, pev_origin, b)
    a[2] += 24.0

    engfunc(EngFunc_TraceLine, a, b, IGNORE_MONSTERS | IGNORE_GLASS, ent, 0)
    get_tr2(0, TR_flFraction, fr)

    return bool:(fr >= 0.99)
}

emit_mon_sound(ent, snd[])
{
    if (snd[0])
        emit_sound(ent, CHAN_VOICE, snd, VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
}

// ---------- ranged (spit) ----------

fire_spit(ent, t, tgt)
{
    if (!g_TSpitMdl[t][0])
        return

    static Float:org[3], Float:po[3], Float:v[3], Float:a[3], Float:mx[3]
    new Float:mn[3] = {-3.0, -3.0, -3.0}
    new Float:hi[3] = {3.0, 3.0, 3.0}
    new Float:len
    new Float:now = get_gametime()
    new bool:isspr = bool:(contain(g_TSpitMdl[t], ".spr") > 0)

    pev(ent, pev_origin, org)
    pev(tgt, pev_origin, po)
    pev(ent, pev_maxs, mx)

    org[2] += mx[2] * 0.6
    po[2] += 17.0

    for (new n = 0; n < max(1, g_TSpitCnt[t]); n++)
    {
        new sp = engfunc(EngFunc_CreateNamedEntity, engfunc(EngFunc_AllocString, "info_target"))

        if (!pev_valid(sp))
            return

        v[0] = po[0] - org[0]
        v[1] = po[1] - org[1]
        v[2] = po[2] - org[2]
        len = floatsqroot(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])

        if (len < 1.0)
            len = 1.0

        v[0] = v[0] / len
        v[1] = v[1] / len
        v[2] = v[2] / len

        if (g_TSpitCnt[t] > 1)
        {
            v[0] += random_float(-0.12, 0.12)
            v[1] += random_float(-0.12, 0.12)
            v[2] += random_float(-0.06, 0.12)
        }

        v[0] *= g_TSpitSpeed[t]
        v[1] *= g_TSpitSpeed[t]
        v[2] *= g_TSpitSpeed[t]

        static Float:st[3]

        st[0] = org[0] + v[0] / g_TSpitSpeed[t] * 28.0
        st[1] = org[1] + v[1] / g_TSpitSpeed[t] * 28.0
        st[2] = org[2] + v[2] / g_TSpitSpeed[t] * 28.0

        engfunc(EngFunc_VecToAngles, v, a)

        set_pev(sp, pev_classname, "zp_mon_spit")
        set_pev(sp, pev_iuser4, SPIT_MAGIC)
        set_pev(sp, pev_iuser1, ent)
        set_pev(sp, pev_iuser2, tgt)
        set_pev(sp, pev_iuser3, g_THoming[t])
        set_pev(sp, pev_owner, ent)
        set_pev(sp, pev_movetype, MOVETYPE_FLY)
        set_pev(sp, pev_solid, SOLID_BBOX)

        engfunc(EngFunc_SetModel, sp, g_TSpitMdl[t])
        engfunc(EngFunc_SetSize, sp, mn, hi)
        engfunc(EngFunc_SetOrigin, sp, st)

        set_pev(sp, pev_angles, a)
        set_pev(sp, pev_velocity, v)
        set_pev(sp, pev_fuser1, g_EDmg[ent] * g_TSpitMul[t])
        set_pev(sp, pev_fuser2, g_TSpitSpeed[t])
        set_pev(sp, pev_dmgtime, now + 4.0)
        set_pev(sp, pev_nextthink, now + 0.1)

        if (isspr)
        {
            set_pev(sp, pev_rendermode, 4)
            set_pev(sp, pev_renderamt, 255.0)
            set_pev(sp, pev_scale, g_TSpitScale[t])
            set_pev(sp, pev_frame, 0.0)
        }
        else
        {
            set_pev(sp, pev_sequence, 0)
            set_pev(sp, pev_framerate, 1.0)
            set_pev(sp, pev_animtime, now)

            if (g_TSpitScale[t] != 1.0)
                set_pev(sp, pev_scale, g_TSpitScale[t])
        }
    }
}

// the homing part (hornets) and the lifetime of every projectile
spit_think(sp)
{
    static Float:v[3], Float:po[3], Float:o[3], Float:a[3]
    new Float:now = get_gametime()
    new Float:die, Float:spd, Float:len

    pev(sp, pev_dmgtime, die)

    if (now >= die)
    {
        engfunc(EngFunc_RemoveEntity, sp)
        return
    }

    set_pev(sp, pev_nextthink, now + 0.1)

    if (!pev(sp, pev_iuser3))
        return

    new tgt = pev(sp, pev_iuser2)

    if (!valid_target(tgt))
        return

    pev(sp, pev_fuser2, spd)
    pev(sp, pev_velocity, v)
    pev(sp, pev_origin, o)
    pev(tgt, pev_origin, po)
    po[2] += 17.0

    po[0] -= o[0]
    po[1] -= o[1]
    po[2] -= o[2]
    len = floatsqroot(po[0] * po[0] + po[1] * po[1] + po[2] * po[2])

    if (len < 1.0 || spd < 1.0)
        return

    v[0] = v[0] / spd * 0.6 + po[0] / len * 0.4
    v[1] = v[1] / spd * 0.6 + po[1] / len * 0.4
    v[2] = v[2] / spd * 0.6 + po[2] / len * 0.4

    len = floatsqroot(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])

    if (len < 0.01)
        return

    v[0] = v[0] / len * spd
    v[1] = v[1] / len * spd
    v[2] = v[2] / len * spd

    set_pev(sp, pev_velocity, v)
    engfunc(EngFunc_VecToAngles, v, a)
    set_pev(sp, pev_angles, a)
}

// houndeye: sonic blast around the monster
blast_attack(ent, t)
{
    static Float:o[3], Float:p[3]
    new Float:radius = g_TBlast[t]

    pev(ent, pev_origin, o)

    for (new i = 1; i <= g_MaxPlayers; i++)
    {
        if (!valid_target(i))
            continue

        pev(i, pev_origin, p)

        new Float:d = floatsqroot((p[0] - o[0]) * (p[0] - o[0]) + (p[1] - o[1]) * (p[1] - o[1]) + (p[2] - o[2]) * (p[2] - o[2]))

        if (d <= radius)
            ExecuteHamB(Ham_TakeDamage, i, ent, 0, g_EDmg[ent] * (1.0 - 0.5 * d / radius), DMG_BLAST)
    }

    o[2] += 24.0

    for (new k = 0; k < 2; k++)
    {
        engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
        write_byte(TE_BEAMCYLINDER)
        engfunc(EngFunc_WriteCoord, o[0])
        engfunc(EngFunc_WriteCoord, o[1])
        engfunc(EngFunc_WriteCoord, o[2])
        engfunc(EngFunc_WriteCoord, o[0])
        engfunc(EngFunc_WriteCoord, o[1])
        engfunc(EngFunc_WriteCoord, o[2] + radius * (1.0 + float(k) * 0.4))
        write_short(g_SprRing)
        write_byte(0)
        write_byte(0)
        write_byte(6)
        write_byte(24)
        write_byte(0)
        write_byte(220)
        write_byte(120)
        write_byte(255)
        write_byte(200)
        write_byte(0)
        message_end()
    }
}

public fw_Touch(ent, other)
{
    if (!pev_valid(ent) || pev(ent, pev_iuser4) != SPIT_MAGIC)
        return FMRES_IGNORED

    if (other > 0 && pev_valid(other))
    {
        new m = pev(other, pev_iuser4)

        if (m == MON_MAGIC || m == SPIT_MAGIC)
            return FMRES_IGNORED
    }

    if (valid_target(other))
    {
        new Float:d
        pev(ent, pev_fuser1, d)
        ExecuteHamB(Ham_TakeDamage, other, ent, 0, d, DMG_SLASH)
    }

    engfunc(EngFunc_RemoveEntity, ent)
    return FMRES_IGNORED
}

// ---------- damage / death ----------

public fw_Think(ent)
{
    if (!pev_valid(ent))
        return FMRES_IGNORED

    new m = pev(ent, pev_iuser4)

    if (m == MON_MAGIC)
    {
        mon_think(ent)
        return FMRES_SUPERCEDE
    }

    if (m == SPIT_MAGIC)
    {
        spit_think(ent)
        return FMRES_SUPERCEDE
    }

    return FMRES_IGNORED
}

public fw_MonDamage(ent, inflictor, attacker, Float:damage, bits)
{
    if (!pev_valid(ent) || pev(ent, pev_iuser4) != MON_MAGIC)
        return HAM_IGNORED

    if (g_EState[ent] == ST_DEAD)
        return HAM_SUPERCEDE

    // only living humans hurt the monsters
    if (attacker < 1 || attacker > g_MaxPlayers || !is_user_alive(attacker) || zp_core_is_zombie(attacker))
        return HAM_SUPERCEDE

    new Float:hp, Float:org[3]

    pev(ent, pev_health, hp)
    pev(ent, pev_origin, org)
    hp -= damage
    set_pev(ent, pev_health, hp)

    org[2] += 20.0
    engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, org, 0)
    write_byte(TE_BLOODSPRITE)
    engfunc(EngFunc_WriteCoord, org[0])
    engfunc(EngFunc_WriteCoord, org[1])
    engfunc(EngFunc_WriteCoord, org[2])
    write_short(g_SprBlood)
    write_short(g_SprDrop)
    write_byte(g_TBlood[g_ET[ent]])
    write_byte(5)
    message_end()

    if (hp <= 0.0)
        kill_mon(ent, attacker)

    return HAM_SUPERCEDE
}

kill_mon(ent, killer)
{
    new t = g_ET[ent]
    new Float:now = get_gametime()
    new Float:zero[3]
    new Float:len = g_TLen[t][3]

    g_EState[ent] = ST_DEAD

    set_pev(ent, pev_takedamage, 0.0)
    set_pev(ent, pev_solid, SOLID_NOT)
    set_pev(ent, pev_velocity, zero)
    set_pev(ent, pev_renderfx, 0)

    set_anim(ent, t, 3, now, true)
    emit_mon_sound(ent, g_TSndDie[t])

    if (len <= 0.0)
        len = 1.0

    g_EDieAt[ent] = now + floatmin(len + 1.5, 6.0)
    set_pev(ent, pev_nextthink, now + 0.2)

    if (killer >= 1 && killer <= g_MaxPlayers && is_user_connected(killer))
    {
        new m = g_Minute

        if (m < 0)
            m = 0

        new rw = floatround(float(g_TReward[t]) * (1.0 + 0.15 * float(m)) * get_pcvar_float(g_pcRewMul))

        if (rw < 1)
            rw = 1

        zp_ammopacks_set(killer, zp_ammopacks_get(killer) + rw)
        client_print(killer, print_center, "+%d ammo packs", rw)
    }
}

// ---------- admin commands ----------

public cmd_spawn(id, level, cid)
{
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED

    new arg[24], cnt[8]
    new type = -1
    new count = 3

    read_argv(1, arg, charsmax(arg))
    read_argv(2, cnt, charsmax(cnt))

    if (cnt[0])
        count = str_to_num(cnt)

    if (arg[0] && !equali(arg, "random"))
    {
        for (new t = 0; t < g_TCount; t++)
        {
            if (equali(arg, g_TName[t]) && g_TOk[t])
                type = t
        }

        if (type < 0)
        {
            console_print(id, "Unknown or unavailable type '%s' (see zp_mon_status)", arg)
            return PLUGIN_HANDLED
        }
    }

    new made = 0

    if (id > 0 && is_user_alive(id))
    {
        static Float:o[3], Float:va[3], Float:fw[3]

        pev(id, pev_origin, o)
        pev(id, pev_v_angle, va)
        va[0] = 0.0
        engfunc(EngFunc_MakeVectors, va)
        global_get(glb_v_forward, fw)

        made = spawn_group(count, type, 1, 0.0, o[0] + fw[0] * 220.0, o[1] + fw[1] * 220.0, o[2] - 16.0)
    }
    else
        made = spawn_group(count, type, 0, 0.0)

    console_print(id, "Spawned %d monsters", made)
    return PLUGIN_HANDLED
}

public cmd_clear(id, level, cid)
{
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED

    kill_all()
    console_print(id, "Monsters removed")
    return PLUGIN_HANDLED
}

public cmd_status(id, level, cid)
{
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED

    console_print(id, "Monsters: enabled %d, active round %d, minute %d, last minute %d, alive %d, group %d, HP x%.2f, DMG x%.2f, spawn points %d", get_pcvar_num(g_pcOn), g_Active, g_Minute + 1, g_LastOn, count_alive(), group_size(), level_mult(get_pcvar_float(g_pcScaleHp)), level_mult(get_pcvar_float(g_pcScaleDmg)), g_NumPts)

    for (new t = 0; t < g_TCount; t++)
        console_print(id, " %s ok %d  hp %.0f dmg %.0f speed %.0f mode %d weight %d reward %d  seq idle %d run %d atk %d die %d  model %s", g_TName[t], g_TOk[t], g_THp[t], g_TDmg[t], mon_speed(t), g_TMode[t], g_TWeight[t], g_TReward[t], g_TSeq[t][0], g_TSeq[t][1], g_TSeq[t][2], g_TSeq[t][3], g_TModel[t])

    return PLUGIN_HANDLED
}

public cmd_seqs(id, level, cid)
{
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED

    new arg[24]
    read_argv(1, arg, charsmax(arg))

    for (new t = 0; t < g_TCount; t++)
    {
        if (arg[0] && !equali(arg, g_TName[t]))
            continue

        console_print(id, "%s (%s):", g_TName[t], g_TModel[t])
        scan_model(t, id, true)
    }

    return PLUGIN_HANDLED
}

public cmd_dbg(id, level, cid)
{
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED

    new e = -1
    new Float:fr, Float:fps, Float:at, Float:org[3], Float:mn[3], Float:mx[3]
    new Float:now = get_gametime()

    while ((e = engfunc(EngFunc_FindEntityByString, e, "classname", "zp_monster")) > 0)
    {
        pev(e, pev_frame, fr)
        pev(e, pev_framerate, fps)
        pev(e, pev_animtime, at)
        pev(e, pev_origin, org)
        pev(e, pev_mins, mn)
        pev(e, pev_maxs, mx)

        console_print(id, "%d %s state %d seq %d kind %d frame %.1f framerate %.1f animtime-now %.2f len %.2f z %.0f hull z %.0f..%.0f flags %d", e, g_TName[g_ET[e]], g_EState[e], pev(e, pev_sequence), g_ECur[e], fr, fps, at - now, g_TLen[g_ET[e]][g_ECur[e]], org[2], mn[2], mx[2], pev(e, pev_flags))
    }

    return PLUGIN_HANDLED
}
