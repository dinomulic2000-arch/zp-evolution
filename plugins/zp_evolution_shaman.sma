/*  [ZP] Zombie Evolution - Shaman line v1.5
    Shaman -> Licker -> Blotter -> Final Blotter. The evolved forms are hidden zombie classes.
    R = heal nearby zombies (all stages)   T = shockwave (Licker+)   Final: leap (duck + jump)
    Licker+: constant regeneration (stronger every stage)
    Blotter+: real grenades on key 4: HE = Zombie bomb, Flashbang = Heal bomb, Smoke = Strip -> Drug -> Nerf (-> Infect for the Final)
    Skill animation = the claw "stab" sequence (these claws have no skill animation).
    Based on the NZP Voodoo / Blotter classes (Lssj999) and the ZP Shock Wave class (Jim); code written from scratch. */

#pragma tabsize 0

#include <amxmodx>
#include <amxmisc>
#include <fakemeta>
#include <hamsandwich>
#include <fun>
#include <cs_ham_bots_api>
#include <amx_settings_api>
#include <cs_weap_restrict_api>
#include <zp50_core>
#include <zp50_class_zombie>
#include <zp50_class_nemesis>
#include <zp50_class_survivor>
#include <zp50_gamemodes>

#define TASK_EVOLVE   13000
#define TASK_HEAL     13100
#define TASK_HEALRDY  13200
#define TASK_SHRDY    13300
#define TASK_IDLE     13400
#define TASK_CAPTURE  13500
#define TASK_REGEN    13600
#define TASK_BOMBRG   13700
#define TASK_INFRG    13800
#define TASK_THROW    13900
#define TASK_DRUG     14000
#define TASK_CLOUD    14100
#define TASK_REGIVE   14200
#define TASK_GRANT    14500
#define TASK_XEN      14600
#define ALLOWED_BITS  ((1<<CSW_KNIFE)|(1<<CSW_HEGRENADE)|(1<<CSW_FLASHBANG)|(1<<CSW_SMOKEGRENADE))
#define MAX_CLOUDS    8

#define PRIMARY_BITS ((1<<CSW_SCOUT)|(1<<CSW_XM1014)|(1<<CSW_MAC10)|(1<<CSW_AUG)|(1<<CSW_UMP45)|(1<<CSW_SG550)|(1<<CSW_GALIL)|(1<<CSW_FAMAS)|(1<<CSW_AWP)|(1<<CSW_MP5NAVY)|(1<<CSW_M249)|(1<<CSW_M3)|(1<<CSW_M4A1)|(1<<CSW_TMP)|(1<<CSW_G3SG1)|(1<<CSW_SG552)|(1<<CSW_AK47)|(1<<CSW_P90))
#define SECONDARY_BITS ((1<<CSW_P228)|(1<<CSW_ELITE)|(1<<CSW_FIVESEVEN)|(1<<CSW_USP)|(1<<CSW_GLOCK18)|(1<<CSW_DEAGLE))

#define SKILL_ANIM    4
#define IDLE_ANIM     0
#define UNIT_SECOND   4096

new const ZP_SETTINGS_FILE[] = "zombieplague.ini"

new const SND_HEAL[]     = "zombie_plague/evo4/voodoo_heal.wav"
new const SPR_HEAL[]     = "sprites/zombie_plague/evo4/voodoo_heal.spr"
new const SND_STOMP[]    = "garg/gar_stomp1.wav"
new const SND_UP_MID[]   = "cso/zombi_evolvlup.wav"
new const SND_UP_FINAL[] = "zombie_plague/evo4/passzombie_pullout.wav"
new const SND_FSKILL[]   = "zombie_plague/evo4/passzombie_skill.wav"
new const FV_PAIN[2][]   = { "zombie_plague/evo4/passzombie_hurt1.wav", "zombie_plague/evo4/passzombie_hurt2.wav" }
new const FV_DIE[2][]    = { "zombie_plague/evo4/passzombie_death1.wav", "zombie_plague/evo4/passzombie_death2.wav" }
new const SND_MUSIC[]    = "zombie_plague/evo4/final_music.wav"
new const SND_THROW[]    = "zombie_plague/evo4/zbombs.wav"
new const SND_BEXPL[]    = "zombie_plague/evo4/zombiebomb_exp.wav"
new const SPR_BEXPL[]    = "sprites/zombie_plague/evo4/zombiebomb_exp.spr"
new const SPR_INF[]      = "sprites/zombie_plague/evo4/infect_ring.spr"
new const BOMB_V[6][]    = { "models/zombie_plague/evo4/v_zombiebomb.mdl", "models/zombie_plague/evo4/v_healbomb.mdl", "models/zombie_plague/evo4/v_stripbomb.mdl", "models/zombie_plague/evo4/v_drugbomb.mdl", "models/zombie_plague/evo4/v_nerfbomb.mdl", "models/zombie_plague/evo4/infect.mdl" }
new const BOMB_P[6][]    = { "models/zombie_plague/evo4/p_zombiebomb.mdl", "models/zombie_plague/evo4/p_healbomb.mdl", "models/zombie_plague/evo4/p_stripbomb.mdl", "models/zombie_plague/evo4/p_drugbomb.mdl", "models/zombie_plague/evo4/p_nerfbomb.mdl", "models/zombie_plague/evo4/p_zombiebomb.mdl" }
new const BOMB_MODEL[5][] = { "models/zombie_plague/evo4/w_zombiebomb.mdl", "models/zombie_plague/evo4/w_healbomb.mdl", "models/zombie_plague/evo4/w_stripbomb.mdl", "models/zombie_plague/evo4/w_drugbomb.mdl", "models/zombie_plague/evo4/w_nerfbomb.mdl" }
new const BOMB_NAME[6][]  = { "Zombie Bomb", "Heal Bomb", "Strip Bomb", "Drug Bomb", "Nerf Bomb", "Infect Bomb" }
new const BOMB_RGB[6][3]  = { {255, 60, 40}, {80, 255, 120}, {255, 230, 60}, {190, 80, 255}, {255, 150, 40}, {70, 130, 255} }

// stage 1..4 = class index 0..3
new const EVO_NAME[4][]  = { "Shaman", "Licker", "Blotter", "Final Blotter" }
new const EVO_INFO[4][]  = { "R: Heal zombies", "R: Heal  T: Shockwave  Regen", "R T  Bombs on key 4  Regen", "Leap  R T  Bombs + Infect on key 4  Regen" }
new const EVO_MODEL[4][] = { "evo4_shaman", "evo4_licker", "evo4_blotter", "evo4_final" }
new const EVO_CLAW[4][]  = { "models/zombie_plague/evo4/v_claw_shaman.mdl", "models/zombie_plague/evo4/v_claw_licker.mdl", "models/zombie_plague/evo4/v_claw_blotter.mdl", "models/zombie_plague/evo4/v_claw_final.mdl" }
new const EVO_HP[4]         = { 2000, 2800, 3500, 5000 }
new const Float:EVO_SPD[4]  = { 230.0, 280.0, 350.0, 800.0 }
new const Float:EVO_GRAV[4] = { 1.0, 0.8, 0.6, 0.4 }
new const Float:EVO_KB[4]   = { 1.0, 1.2, 1.5, 1.6 }
new const Float:ANIM_LEN[4] = { 1.34, 1.2, 1.5, 1.6 }

new g_Cls[4]
new g_MaxPlayers, g_Ring, g_Beam, g_Explo, g_Steam, g_SprHeal, g_SprBExpl, g_MsgShake, g_MsgFade, g_MsgFov
new bool:g_SndHeal, bool:g_SndStomp, bool:g_SndUpMid, bool:g_SndUpFin, bool:g_SndFSkill, bool:g_HasSprHeal
new bool:g_FinPain[2], bool:g_FinDie[2]
new bool:g_SndMusic, bool:g_SndThrow, bool:g_SndBExpl, bool:g_HasSprBExpl, bool:g_MusicOn
new bool:g_BombMdl[5], bool:g_BombVOk[6], bool:g_BombPOk[6], bool:g_HasInfSpr
new g_SprInf
new Array:g_ListPain, Array:g_ListDie

new g_Stage[33], g_Kills[33], g_Saved[33], g_MaxHp[33]
new bool:g_Evolving[33], bool:g_ShockAir[33]
new Float:g_NextHeal[33], Float:g_NextShock[33], Float:g_NextLeap[33], Float:g_NextPassive[33], Float:g_ShockT[33]
new Float:g_SlowUntil[33], Float:g_SlowNext[33], Float:g_LastSnd[33], Float:g_NerfUntil[33], Float:g_NextThrow[33]
new g_SmokeType[33], g_SmokeNext[33]

new Float:g_CloudOrg[MAX_CLOUDS][3], Float:g_CloudEnd[MAX_CLOUDS]
new g_CloudOwner[MAX_CLOUDS]
new bool:g_CloudOn[MAX_CLOUDS]

new g_pcKills[3]
new g_pcDelay
new g_pcHealCd, g_pcHealAmt, g_pcHealRad, g_pcPassive[4], g_pcRegen[3]
new g_pcShCd, g_pcShRange, g_pcShJump, g_pcShForce, g_pcShTime, g_pcShSlow, g_pcShHeight, g_pcShRangeF, g_pcShForceF
new g_pcBombLimit, g_pcBombCd, g_pcBombRad, g_pcFuse, g_pcThrowSpeed
new g_pcZDmg, g_pcZKnock, g_pcHBomb, g_pcDrugTime, g_pcNerfTime, g_pcNerfDiv
new g_pcInfRad, g_pcInfTime, g_pcInfDmg, g_pcInfFade, g_pcInfCd
new g_pcMusic, g_pcInfScale
new g_pcLeapForce, g_pcLeapHeight, g_pcLeapCd, g_pcHealRadF, g_pcDJump
new g_DJ[33]

// ---------- Init ----------

bool:pre_snd(const name[])
{
	static path[96]
	formatex(path, charsmax(path), "sound/%s", name)

	if (file_exists(path, true))
	{
		precache_sound(name)
		return true
	}

	log_amx("[Evolution4] sound not found: %s", name)
	return false
}

public plugin_precache()
{
	new i, path[96]

	for (i = 0; i < 4; i++)
	{
		g_Cls[i] = zp_class_zombie_register(EVO_NAME[i], EVO_INFO[i], EVO_HP[i], EVO_SPD[i], EVO_GRAV[i])
		zp_class_zombie_register_kb(g_Cls[i], EVO_KB[i])

		formatex(path, charsmax(path), "models/player/%s/%s.mdl", EVO_MODEL[i], EVO_MODEL[i])

		if (file_exists(path, true))
			zp_class_zombie_register_model(g_Cls[i], EVO_MODEL[i])
		else
		{
			log_amx("[Evolution4] model not found: %s (using zombie_source)", path)
			zp_class_zombie_register_model(g_Cls[i], "zombie_source")
		}

		if (file_exists(EVO_CLAW[i], true))
			zp_class_zombie_register_claw(g_Cls[i], EVO_CLAW[i])
		else
			log_amx("[Evolution4] claw model not found: %s (default claws)", EVO_CLAW[i])
	}

	g_SndHeal   = pre_snd(SND_HEAL)
	g_SndStomp  = pre_snd(SND_STOMP)
	g_SndUpMid  = pre_snd(SND_UP_MID)
	g_SndUpFin  = pre_snd(SND_UP_FINAL)
	g_SndFSkill = pre_snd(SND_FSKILL)

	for (i = 0; i < 2; i++)
	{
		g_FinPain[i] = pre_snd(FV_PAIN[i])
		g_FinDie[i]  = pre_snd(FV_DIE[i])
	}

	if (file_exists(SPR_HEAL, true))
	{
		g_SprHeal = precache_model(SPR_HEAL)
		g_HasSprHeal = true
	}
	else
		log_amx("[Evolution4] sprite not found: %s", SPR_HEAL)

	g_Ring = precache_model("sprites/shockwave.spr")
	g_Beam = precache_model("sprites/laserbeam.spr")
	g_Explo = precache_model("sprites/zerogxplode.spr")
	g_Steam = precache_model("sprites/steam1.spr")

	g_SndMusic = pre_snd(SND_MUSIC)
	g_SndThrow = pre_snd(SND_THROW)
	g_SndBExpl = pre_snd(SND_BEXPL)

	for (i = 0; i < 5; i++)
	{
		if (file_exists(BOMB_MODEL[i], true))
		{
			precache_model(BOMB_MODEL[i])
			g_BombMdl[i] = true
		}
		else
			log_amx("[Evolution4] bomb model not found: %s", BOMB_MODEL[i])
	}

	for (i = 0; i < 6; i++)
	{
		if (file_exists(BOMB_V[i], true))
		{
			precache_model(BOMB_V[i])
			g_BombVOk[i] = true
		}
		else
			log_amx("[Evolution4] bomb view model not found: %s", BOMB_V[i])

		if (i < 5 && file_exists(BOMB_P[i], true))
		{
			precache_model(BOMB_P[i])
			g_BombPOk[i] = true
		}
	}

	g_BombPOk[5] = g_BombPOk[0]

	if (file_exists(SPR_INF, true))
	{
		g_SprInf = precache_model(SPR_INF)
		g_HasInfSpr = true
	}
	else
		log_amx("[Evolution4] sprite not found: %s (steam puffs are used instead)", SPR_INF)

	if (file_exists(SPR_BEXPL, true))
	{
		g_SprBExpl = precache_model(SPR_BEXPL)
		g_HasSprBExpl = true
	}

	// the standard zombie sounds that ZP plays, so they can be replaced for the Final Blotter
	g_ListPain = ArrayCreate(64, 1)
	g_ListDie  = ArrayCreate(64, 1)
	amx_load_setting_string_arr(ZP_SETTINGS_FILE, "Sounds", "ZOMBIE PAIN", g_ListPain)
	amx_load_setting_string_arr(ZP_SETTINGS_FILE, "Sounds", "ZOMBIE DIE", g_ListDie)
}

public plugin_init()
{
	register_plugin("[ZP] Evolution: Shaman line", "1.5", "Moje Ime")

	g_MaxPlayers = get_maxplayers()
	g_MsgShake = get_user_msgid("ScreenShake")
	g_MsgFade = get_user_msgid("ScreenFade")
	g_MsgFov = get_user_msgid("SetFOV")

	g_pcKills[0] = register_cvar("zp_evo4_kills_licker", "5")
	g_pcKills[1] = register_cvar("zp_evo4_kills_blotter", "5")
	g_pcKills[2] = register_cvar("zp_evo4_kills_final", "5")

	g_pcDelay = register_cvar("zp_evo4_effect_delay", "0.5")

	g_pcHealCd  = register_cvar("zp_evo4_heal_cooldown", "20.0")
	g_pcHealAmt = register_cvar("zp_evo4_heal_amount", "1500")
	g_pcHealRad = register_cvar("zp_evo4_heal_radius", "300.0")
	g_pcPassive[0] = register_cvar("zp_evo4_passive_shaman", "100")
	g_pcPassive[1] = register_cvar("zp_evo4_passive_licker", "200")
	g_pcPassive[2] = register_cvar("zp_evo4_passive_blotter", "300")
	g_pcPassive[3] = register_cvar("zp_evo4_passive_final", "500")

	g_pcRegen[0] = register_cvar("zp_evo4_regen_licker", "10")
	g_pcRegen[1] = register_cvar("zp_evo4_regen_blotter", "25")
	g_pcRegen[2] = register_cvar("zp_evo4_regen_final", "50")

	g_pcShCd     = register_cvar("zp_evo4_shock_cooldown", "20.0")
	g_pcShRange  = register_cvar("zp_evo4_shock_range", "260.0")
	g_pcShHeight = register_cvar("zp_evo4_shock_height_limit", "60.0")
	g_pcShJump   = register_cvar("zp_evo4_shock_jump", "320.0")
	g_pcShForce  = register_cvar("zp_evo4_shock_force", "500.0")
	g_pcShTime   = register_cvar("zp_evo4_shock_slow_time", "6.0")
	g_pcShSlow   = register_cvar("zp_evo4_shock_slow", "0.8")
	g_pcShRangeF = register_cvar("zp_evo4_shock_range_final", "450.0")
	g_pcShForceF = register_cvar("zp_evo4_shock_force_final", "1800.0")

	g_pcBombLimit  = register_cvar("zp_evo4_bomb_limit", "2")
	g_pcBombCd     = register_cvar("zp_evo4_bomb_cooldown", "30.0")
	g_pcBombRad    = register_cvar("zp_evo4_bomb_radius", "250.0")
	g_pcFuse       = register_cvar("zp_evo4_bomb_fuse", "1.5")
	g_pcThrowSpeed = register_cvar("zp_evo4_bomb_speed", "900.0")
	g_pcZDmg       = register_cvar("zp_evo4_zbomb_damage", "50.0")
	g_pcZKnock     = register_cvar("zp_evo4_zbomb_knockback", "800.0")
	g_pcHBomb      = register_cvar("zp_evo4_healbomb_hp", "1500")
	g_pcDrugTime   = register_cvar("zp_evo4_drugbomb_duration", "3.0")
	g_pcNerfTime   = register_cvar("zp_evo4_nerfbomb_duration", "15.0")
	g_pcNerfDiv    = register_cvar("zp_evo4_nerfbomb_divisor", "5.0")
	g_pcInfRad     = register_cvar("zp_evo4_infect_radius", "220.0")
	g_pcInfTime    = register_cvar("zp_evo4_infect_time", "10.0")
	g_pcInfDmg     = register_cvar("zp_evo4_infect_damage", "8.0")
	g_pcInfFade    = register_cvar("zp_evo4_infect_fade", "170")
	g_pcInfCd      = register_cvar("zp_evo4_infect_cooldown", "60.0")
	g_pcMusic      = register_cvar("zp_evo4_music", "1")
	g_pcInfScale   = register_cvar("zp_evo4_infect_sprite_scale", "17")

	g_pcHealRadF = register_cvar("zp_evo4_heal_radius_final", "800.0")
	g_pcDJump = register_cvar("zp_evo4_doublejump_height", "320")
	g_pcLeapForce  = register_cvar("zp_evo4_leap_force", "500")
	g_pcLeapHeight = register_cvar("zp_evo4_leap_height", "300")
	g_pcLeapCd     = register_cvar("zp_evo4_leap_cooldown", "5.0")

	register_forward(FM_PlayerPreThink, "fw_PreThink")
	register_forward(FM_CmdStart, "fw_CmdStart")
	register_forward(FM_EmitSound, "fw_EmitSound")
	RegisterHam(Ham_TakeDamage, "player", "fw_TakeDamage_Pre", 0)
	RegisterHamBots(Ham_TakeDamage, "fw_TakeDamage_Pre", 0)

	register_forward(FM_SetModel, "fw_SetModel_Post", 1)
	RegisterHam(Ham_Think, "grenade", "fw_ThinkGrenade")
	RegisterHam(Ham_Item_Deploy, "weapon_hegrenade", "fw_DeployHE", 1)
	RegisterHam(Ham_Item_Deploy, "weapon_flashbang", "fw_DeployFL", 1)
	RegisterHam(Ham_Item_Deploy, "weapon_smokegrenade", "fw_DeploySM", 1)
	register_concmd("zp_evo4_next", "cmd_next", ADMIN_BAN, "<name> - evolve one step")
	register_concmd("zp_evo4_set", "cmd_set", ADMIN_BAN, "<name> <1-4> - set the stage directly")
	register_event("DeathMsg", "event_death", "a")
	register_event("HLTV", "event_newround", "a", "1=0", "2=0")
}

// the evolved classes are not selectable in the class menu
public zp_fw_class_zombie_select_pre(id, classid)
{
	for (new i = 1; i < 4; i++)
	{
		if (classid == g_Cls[i] && !g_Evolving[id])
			return ZP_CLASS_DONT_SHOW
	}

	return ZP_CLASS_AVAILABLE
}

// ---------- Helpers ----------

hint(id, r, g, b, const text[])
{
	set_dhudmessage(r, g, b, -1.0, 0.66, 0, 0.0, 2.5, 0.1, 0.4)
	show_dhudmessage(id, "%s", text)
}

stage_from_class(cls)
{
	for (new i = 0; i < 4; i++)
	{
		if (cls == g_Cls[i])
			return i + 1
	}

	return 0
}

ring_at(Float:o[3], Float:radius, life, width, r, g, b)
{
	engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
	write_byte(TE_BEAMCYLINDER)
	engfunc(EngFunc_WriteCoord, o[0])
	engfunc(EngFunc_WriteCoord, o[1])
	engfunc(EngFunc_WriteCoord, o[2])
	engfunc(EngFunc_WriteCoord, o[0])
	engfunc(EngFunc_WriteCoord, o[1])
	engfunc(EngFunc_WriteCoord, o[2] + radius)
	write_short(g_Ring)
	write_byte(0)
	write_byte(0)
	write_byte(life)
	write_byte(width)
	write_byte(0)
	write_byte(r)
	write_byte(g)
	write_byte(b)
	write_byte(200)
	write_byte(0)
	message_end()
}

ring(id, Float:radius, life, width, r, g, b)
{
	static Float:o[3]
	pev(id, pev_origin, o)
	o[2] -= 16.0
	ring_at(o, radius, life, width, r, g, b)
}

flash(id, r, g, b)
{
	static Float:o[3]
	pev(id, pev_origin, o)

	engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
	write_byte(TE_DLIGHT)
	engfunc(EngFunc_WriteCoord, o[0])
	engfunc(EngFunc_WriteCoord, o[1])
	engfunc(EngFunc_WriteCoord, o[2])
	write_byte(28)
	write_byte(r)
	write_byte(g)
	write_byte(b)
	write_byte(12)
	write_byte(40)
	message_end()
}

shake(id, amp, dur, freq)
{
	message_begin(MSG_ONE_UNRELIABLE, g_MsgShake, _, id)
	write_short(UNIT_SECOND * amp)
	write_short(UNIT_SECOND * dur)
	write_short(UNIT_SECOND * freq)
	message_end()
}

send_anim(id, anim)
{
	set_pev(id, pev_weaponanim, anim)

	message_begin(MSG_ONE, 35, _, id)
	write_byte(anim)
	write_byte(pev(id, pev_body))
	message_end()
}

lock_weapon(id, Float:dur)
{
	new wpn = get_pdata_cbase(id, 373, 5)

	if (wpn > 0)
	{
		set_pdata_float(wpn, 46, dur, 4)
		set_pdata_float(wpn, 47, dur, 4)
		set_pdata_float(wpn, 48, dur, 4)
	}

	set_pdata_float(id, 83, dur, 5)
}

// plays the claw "stab" animation and keeps the weapon from attacking until it is over
skill_anim(id)
{
	if (get_user_weapon(id) != CSW_KNIFE || g_Stage[id] < 1)
		return

	new Float:len = ANIM_LEN[g_Stage[id] - 1]

	send_anim(id, SKILL_ANIM)
	lock_weapon(id, len)

	remove_task(id + TASK_IDLE)
	set_task(len + 0.05, "task_idle", id + TASK_IDLE)

	if (g_Stage[id] == 4 && g_SndFSkill)
		emit_sound(id, CHAN_VOICE, SND_FSKILL, 1.0, ATTN_NORM, 0, PITCH_NORM)
}

public task_idle(taskid)
{
	new id = taskid - TASK_IDLE

	if (is_user_alive(id) && zp_core_is_zombie(id) && get_user_weapon(id) == CSW_KNIFE)
		send_anim(id, IDLE_ANIM)
}

bool:cooldown_ok(id, Float:next, const what[])
{
	new Float:now = get_gametime()

	if (now >= next)
		return true

	new text[64]
	formatex(text, charsmax(text), "%s ON COOLDOWN^n%d s", what, floatround(next - now, floatround_ceil))
	hint(id, 255, 120, 120, text)
	return false
}

bool:can_affect(h)
{
	if (!is_user_alive(h) || zp_core_is_zombie(h) || get_user_godmode(h))
		return false

	// fully upgraded HEV humans are immune to the effects (zp_hev_upgrade sets this flag)
	if (pev(h, pev_iuser4) == 7710)
		return false

	if (zp_core_is_last_human(h))
		return false

	if (zp_class_survivor_get(h))
		return false

	return true
}

drop_current(h)
{
	new wid = get_user_weapon(h)

	if (((1 << wid) & PRIMARY_BITS) || ((1 << wid) & SECONDARY_BITS))
	{
		static wname[32]
		get_weaponname(wid, wname, charsmax(wname))
		engclient_cmd(h, "drop", wname)
	}
}

// ---------- Kills and evolution ----------

add_kill(id)
{
	if (id < 1 || id > g_MaxPlayers || !is_user_alive(id))
		return

	new stage = g_Stage[id]
	if (stage < 1 || stage > 3)
		return

	g_Kills[id]++

	new need = get_pcvar_num(g_pcKills[stage - 1])

	if (g_Kills[id] < need)
	{
		new text[40]
		formatex(text, charsmax(text), "EVOLUTION %d / %d", g_Kills[id], need)
		hint(id, 120, 255, 120, text)
		return
	}

	if (task_exists(id + TASK_EVOLVE))
		return

	set_task(0.1, "task_evolve", id + TASK_EVOLVE)
}

public task_evolve(taskid)
{
	new id = taskid - TASK_EVOLVE

	if (!is_user_alive(id) || !zp_core_is_zombie(id) || g_Stage[id] < 1 || g_Stage[id] > 3)
		return

	new stage = g_Stage[id] + 1

	if (do_evolve(id, stage))
		announce(id, stage)
}

bool:do_evolve(id, stage)
{
	if (stage < 1 || stage > 4)
		return false

	new cls = g_Cls[stage - 1]
	if (cls == ZP_INVALID_ZOMBIE_CLASS)
		return false

	if (stage == 2 || g_Stage[id] < 1)
		g_Saved[id] = zp_class_zombie_get_next(id)

	g_Evolving[id] = true
	zp_class_zombie_set_next(id, cls)

	new bool:ok = bool:zp_core_force_infect(id)

	g_Evolving[id] = false

	if (!ok)
	{
		if (g_Saved[id] != ZP_INVALID_ZOMBIE_CLASS)
			zp_class_zombie_set_next(id, g_Saved[id])

		return false
	}

	return true
}

announce(id, stage)
{
	new name[32]
	get_user_name(id, name, charsmax(name))

	flash(id, 80, 255, 120)

	switch (stage)
	{
		case 2:
		{
			if (g_SndUpMid)
				emit_sound(id, CHAN_VOICE, SND_UP_MID, 1.0, ATTN_NORM, 0, PITCH_NORM)

			ring(id, 150.0, 6, 22, 120, 255, 120)
			client_print_color(0, print_team_default, "^4[ZP]^3 %s^1 evolved into the ^4LICKER^1!", name)
			hint(id, 130, 255, 130, "YOU EVOLVED: LICKER^n[R] Heal   [T] Shockwave   Regeneration")
		}
		case 3:
		{
			if (g_SndUpMid)
				emit_sound(id, CHAN_VOICE, SND_UP_MID, 1.0, ATTN_NORM, 0, PITCH_NORM)

			ring(id, 170.0, 6, 22, 200, 255, 60)
			ring(id, 300.0, 10, 14, 200, 255, 60)
			client_print_color(0, print_team_default, "^4[ZP]^3 %s^1 evolved into the ^4BLOTTER^1!", name)
			hint(id, 200, 255, 80, "YOU EVOLVED: BLOTTER^nBombs: press [4] (HE / Flash / Smoke)")
		}
		case 4:
		{
			if (g_SndUpFin)
				emit_sound(id, CHAN_VOICE, SND_UP_FINAL, 1.0, ATTN_NORM, 0, PITCH_NORM)

			ring(id, 200.0, 7, 30, 255, 255, 255)
			ring(id, 360.0, 11, 18, 120, 255, 120)
			remove_task(id + TASK_XEN)
			set_task(0.1, "task_xen", id + TASK_XEN, _, _, "a", 30)
			client_print_color(0, print_team_default, "^4[ZP]^3 %s^1 became the ^4FINAL BLOTTER^1!", name)
			hint(id, 255, 255, 255, "YOU ARE THE FINAL BLOTTER^nLeap: duck + jump   Infect bomb is in the Smoke slot [4]")

			if (g_SndMusic && get_pcvar_num(g_pcMusic))
			{
				client_cmd(0, "spk ^"zombie_plague/evo4/final_music^"")
				g_MusicOn = true
			}
		}
	}
}

// green Xen-style energy bolts around the new Final Blotter (3 s, the player is not frozen)
public task_xen(taskid)
{
	new id = taskid - TASK_XEN

	if (!is_user_alive(id) || g_Stage[id] != 4)
	{
		remove_task(taskid)
		return
	}

	static Float:o[3], Float:e[3]
	pev(id, pev_origin, o)

	for (new i = 0; i < 5; i++)
	{
		new Float:a = random_float(0.0, 6.2832)
		new Float:r = random_float(150.0, 450.0)

		e[0] = o[0] + floatcos(a, radian) * r
		e[1] = o[1] + floatsin(a, radian) * r
		e[2] = o[2] + random_float(-20.0, 160.0)

		engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
		write_byte(TE_BEAMPOINTS)
		engfunc(EngFunc_WriteCoord, o[0])
		engfunc(EngFunc_WriteCoord, o[1])
		engfunc(EngFunc_WriteCoord, o[2] + 20.0)
		engfunc(EngFunc_WriteCoord, e[0])
		engfunc(EngFunc_WriteCoord, e[1])
		engfunc(EngFunc_WriteCoord, e[2])
		write_short(g_Beam)
		write_byte(0)
		write_byte(0)
		write_byte(4)
		write_byte(25)
		write_byte(70)
		write_byte(80)
		write_byte(255)
		write_byte(80)
		write_byte(255)
		write_byte(20)
		message_end()
	}
}

// ---------- Class hooks ----------

public zp_fw_core_infect_post(id, attacker)
{
	new bool:evo = g_Evolving[id]

	if (!evo && attacker >= 1 && attacker <= g_MaxPlayers && attacker != id)
		add_kill(attacker)

	clear_tasks(id)

	g_Stage[id] = stage_from_class(zp_class_zombie_get_current(id))
	g_Kills[id] = 0
	g_MaxHp[id] = 0
	g_SlowUntil[id] = 0.0

	if (!evo)
		g_Saved[id] = ZP_INVALID_ZOMBIE_CLASS
	else if (g_Stage[id] >= 2)
	{
		// the next life starts from the class the player picked, not from the evolved one
		new back = g_Saved[id]

		if (back == ZP_INVALID_ZOMBIE_CLASS)
			back = g_Cls[0]

		zp_class_zombie_set_next(id, back)
	}

	g_NextHeal[id] = 0.0
	g_NextShock[id] = 0.0
	g_NextLeap[id] = 0.0
	g_NextPassive[id] = 0.0

	if (g_Stage[id] >= 2)
		set_task(1.0, "task_regen", id + TASK_REGEN, _, _, "b")

	if (g_Stage[id] >= 3)
	{
		g_SmokeType[id] = 2
		g_SmokeNext[id] = 2
		set_task(1.0, "task_grant", id + TASK_GRANT)
	}

	// remember the full health of every zombie, so the heal knows where to stop
	set_task(0.6, "task_capture", id + TASK_CAPTURE)
}

public task_capture(taskid)
{
	new id = taskid - TASK_CAPTURE

	if (!is_user_alive(id) || !zp_core_is_zombie(id))
		return

	static Float:hp
	pev(id, pev_health, hp)
	g_MaxHp[id] = floatround(hp)
}

clear_tasks(id)
{
	remove_task(id + TASK_HEAL)
	remove_task(id + TASK_HEALRDY)
	remove_task(id + TASK_SHRDY)
	remove_task(id + TASK_IDLE)
	remove_task(id + TASK_CAPTURE)
	remove_task(id + TASK_REGEN)
	remove_task(id + TASK_GRANT)
	remove_task(id + TASK_XEN)
	remove_task(id + TASK_REGIVE)
	remove_task(id + TASK_REGIVE + 100)
	remove_task(id + TASK_REGIVE + 200)
	remove_task(id + TASK_DRUG)

	g_ShockAir[id] = false
}

reset_player(id)
{
	remove_task(id + TASK_EVOLVE)
	clear_tasks(id)

	g_Stage[id] = 0
	g_Kills[id] = 0
	g_MaxHp[id] = 0
	g_Saved[id] = ZP_INVALID_ZOMBIE_CLASS
	g_Evolving[id] = false
	g_SlowUntil[id] = 0.0
	g_NerfUntil[id] = 0.0
}

public zp_fw_core_spawn_post(id)
{
	reset_player(id)
}

public zp_fw_core_cure_post(id, attacker)
{
	reset_player(id)
}

public client_disconnected(id)
{
	reset_player(id)
}

public event_newround()
{
	for (new i = 1; i <= g_MaxPlayers; i++)
		reset_player(i)

	clear_clouds()

	if (g_MusicOn)
	{
		g_MusicOn = false
		client_cmd(0, "stopsound")
	}
}

public zp_fw_gamemodes_end(game_mode_id)
{
	for (new i = 1; i <= g_MaxPlayers; i++)
		reset_player(i)

	clear_clouds()
}

public event_death()
{
	new killer = read_data(1)
	new victim = read_data(2)

	if (killer >= 1 && killer <= g_MaxPlayers && killer != victim && victim >= 1 && victim <= g_MaxPlayers && !zp_core_is_zombie(victim))
		add_kill(killer)

	if (victim >= 1 && victim <= g_MaxPlayers)
	{
		g_SlowUntil[victim] = 0.0

		// the stage stays for a second so the death sound can still be replaced
		if (g_Stage[victim] > 0)
			set_task(1.0, "task_clear_stage", victim + TASK_EVOLVE + 50)
	}
}

public task_clear_stage(taskid)
{
	new id = taskid - TASK_EVOLVE - 50

	if (!is_user_alive(id))
		reset_player(id)
}

// ---------- Final Blotter voice ----------

bool:in_list(Array:list, const sample[])
{
	new n = ArraySize(list)
	static item[64]

	for (new i = 0; i < n; i++)
	{
		ArrayGetString(list, i, item, charsmax(item))

		if (equal(sample, item))
			return true
	}

	return false
}

public fw_EmitSound(ent, channel, const sample[], Float:volume, Float:attn, flags, pitch)
{
	if (ent < 1 || ent > g_MaxPlayers || g_Stage[ent] != 4)
		return FMRES_IGNORED

	new kind = 0

	if (equal(sample, "player/bhit", 11))
		kind = 1
	else if (equal(sample, "player/die", 10) || equal(sample, "player/death", 12))
		kind = 2
	else if (in_list(g_ListPain, sample))
		kind = 1
	else if (in_list(g_ListDie, sample))
		kind = 2

	if (!kind)
		return FMRES_IGNORED

	new k = random_num(0, 1)

	if (kind == 1)
	{
		if (!g_FinPain[k])
			return FMRES_IGNORED

		// the engine sound and the ZP replacement can both arrive for one hit: play only one cry
		new Float:now = get_gametime()

		if (now - g_LastSnd[ent] < 0.12)
			return FMRES_SUPERCEDE

		g_LastSnd[ent] = now
		emit_sound(ent, channel, FV_PAIN[k], volume, attn, flags, pitch)
	}
	else
	{
		if (!g_FinDie[k])
			return FMRES_IGNORED

		emit_sound(ent, channel, FV_DIE[k], volume, attn, flags, pitch)
	}

	return FMRES_SUPERCEDE
}

// ---------- Keys ----------

public fw_PreThink(id)
{
	if (!is_user_alive(id))
		return FMRES_IGNORED

	static Float:now
	now = get_gametime()

	// shockwave slowing of humans
	if (g_SlowUntil[id] > now)
	{
		if (now >= g_SlowNext[id])
		{
			static Float:sv[3]
			new Float:f = get_pcvar_float(g_pcShSlow)

			g_SlowNext[id] = now + 0.1
			pev(id, pev_velocity, sv)
			sv[0] *= f
			sv[1] *= f
			set_pev(id, pev_velocity, sv)
		}
	}

	if (g_Stage[id] < 1)
		return FMRES_IGNORED

	static buttons, old, flags
	buttons = pev(id, pev_button)
	old = pev(id, pev_oldbuttons)
	flags = pev(id, pev_flags)

	if ((buttons & IN_RELOAD) && !(old & IN_RELOAD))
		try_heal(id)

	// shockwave: lands -> boom
	if (g_ShockAir[id])
	{
		if (now - g_ShockT[id] > 3.0)
			g_ShockAir[id] = false
		else if ((flags & FL_ONGROUND) && now - g_ShockT[id] > 0.2)
		{
			g_ShockAir[id] = false
			do_shock(id)
		}
	}

	// double jump (Final)
	if (g_Stage[id] == 4)
	{
		if (flags & FL_ONGROUND)
			g_DJ[id] = 0
		else if ((buttons & IN_JUMP) && !(old & IN_JUMP) && g_DJ[id] < 1)
		{
			static Float:dv[3]
			pev(id, pev_velocity, dv)
			dv[2] = get_pcvar_float(g_pcDJump)
			set_pev(id, pev_velocity, dv)
			g_DJ[id]++
		}
	}

	// leap (Final): duck + jump on the ground
	if (g_Stage[id] == 4 && (flags & FL_ONGROUND) && (buttons & (IN_JUMP | IN_DUCK)) == (IN_JUMP | IN_DUCK))
	{
		if (now >= g_NextLeap[id])
		{
			static Float:vel[3]
			velocity_by_aim(id, get_pcvar_num(g_pcLeapForce), vel)
			vel[2] = get_pcvar_float(g_pcLeapHeight)
			set_pev(id, pev_velocity, vel)

			g_NextLeap[id] = now + get_pcvar_float(g_pcLeapCd)
		}
	}

	return FMRES_IGNORED
}

// T key = spray impulse
public fw_CmdStart(id, uc_handle)
{
	if (g_Stage[id] < 2 || !is_user_alive(id))
		return FMRES_IGNORED

	if (get_uc(uc_handle, UC_Impulse) == 201)
	{
		set_uc(uc_handle, UC_Impulse, 0)
		try_shock(id)
		return FMRES_HANDLED
	}

	return FMRES_IGNORED
}

// ---------- R: heal ----------

try_heal(id)
{
	if (!cooldown_ok(id, g_NextHeal[id], "HEAL"))
		return

	new Float:cd = get_pcvar_float(g_pcHealCd)
	g_NextHeal[id] = get_gametime() + cd

	skill_anim(id)

	remove_task(id + TASK_HEAL)
	set_task(get_pcvar_float(g_pcDelay), "task_heal", id + TASK_HEAL)

	remove_task(id + TASK_HEALRDY)
	set_task(cd, "task_heal_ready", id + TASK_HEALRDY)
}

public task_heal_ready(taskid)
{
	new id = taskid - TASK_HEALRDY

	if (is_user_alive(id) && g_Stage[id] >= 1)
		hint(id, 150, 255, 150, "HEAL READY [R]")
}

heal_one(z, amount, bool:fx = true)
{
	static Float:hp
	pev(z, pev_health, hp)

	new cur = floatround(hp)
	new cap = g_MaxHp[z]

	if (cap < cur)
		cap = cur

	new nh = cur + amount
	if (nh > cap)
		nh = cap

	if (nh > cur)
		set_pev(z, pev_health, float(nh))

	if (fx && g_HasSprHeal)
	{
		static Float:o[3]
		pev(z, pev_origin, o)

		engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
		write_byte(TE_SPRITE)
		engfunc(EngFunc_WriteCoord, o[0])
		engfunc(EngFunc_WriteCoord, o[1])
		engfunc(EngFunc_WriteCoord, o[2] + 40.0)
		write_short(g_SprHeal)
		write_byte(10)
		write_byte(220)
		message_end()
	}
}

public task_heal(taskid)
{
	new id = taskid - TASK_HEAL

	if (!is_user_alive(id) || g_Stage[id] < 1)
		return

	static Float:o[3], Float:zo[3]
	pev(id, pev_origin, o)

	new Float:rad = get_pcvar_float(g_pcHealRad)
	if (g_Stage[id] == 4)
		rad = get_pcvar_float(g_pcHealRadF)
	new amount = get_pcvar_num(g_pcHealAmt)
	new n = 0

	for (new z = 1; z <= g_MaxPlayers; z++)
	{
		if (!is_user_alive(z) || !zp_core_is_zombie(z) || zp_class_nemesis_get(z))
			continue

		pev(z, pev_origin, zo)

		if (get_distance_f(o, zo) > rad)
			continue

		heal_one(z, amount)

		if (z != id)
			n++
	}

	if (g_Stage[id] == 4)
	{
		ring(id, rad, 8, 40, 80, 255, 120)
		ring(id, rad * 0.66, 7, 30, 120, 255, 140)
		ring(id, rad * 0.33, 6, 20, 160, 255, 160)
	}
	else
		ring(id, rad, 5, 20, 80, 255, 120)

	if (g_SndHeal)
		emit_sound(id, CHAN_ITEM, SND_HEAL, 1.0, ATTN_NORM, 0, PITCH_NORM)

	if (n)
		client_print(id, print_center, "Healed %d zombie(s)", n)
}

// Nerf Bomb: humans that were hit deal less damage. Zombies that hit a Shaman-line zombie are healed.
public fw_TakeDamage_Pre(victim, inflictor, attacker, Float:damage, damage_type)
{
	if (victim < 1 || victim > g_MaxPlayers || attacker < 1 || attacker > g_MaxPlayers || attacker == victim)
		return HAM_IGNORED

	if (!is_user_alive(attacker))
		return HAM_IGNORED

	new Float:now = get_gametime()

	if (g_NerfUntil[attacker] > now && !zp_core_is_zombie(attacker) && zp_core_is_zombie(victim))
	{
		new Float:dv = get_pcvar_float(g_pcNerfDiv)

		if (dv > 1.0)
		{
			SetHamParamFloat(4, damage / dv)
			return HAM_HANDLED
		}

		return HAM_IGNORED
	}

	if (g_Stage[victim] < 1 || !zp_core_is_zombie(attacker) || zp_class_nemesis_get(attacker))
		return HAM_IGNORED

	if (now < g_NextPassive[attacker])
		return HAM_IGNORED

	g_NextPassive[attacker] = now + 1.0
	heal_one(attacker, get_pcvar_num(g_pcPassive[g_Stage[victim] - 1]))
	return HAM_IGNORED
}

// constant regeneration of the Licker and later stages
public task_regen(taskid)
{
	new id = taskid - TASK_REGEN

	if (!is_user_alive(id) || g_Stage[id] < 2)
	{
		remove_task(taskid)
		return
	}

	heal_one(id, get_pcvar_num(g_pcRegen[g_Stage[id] - 2]), false)
}

// ---------- T: shockwave (Licker and later) ----------

try_shock(id)
{
	if (!(pev(id, pev_flags) & FL_ONGROUND))
	{
		hint(id, 255, 120, 120, "STAND ON THE GROUND FOR THE SHOCKWAVE")
		return
	}

	if (g_ShockAir[id] || !cooldown_ok(id, g_NextShock[id], "SHOCKWAVE"))
		return

	new Float:cd = get_pcvar_float(g_pcShCd)
	g_NextShock[id] = get_gametime() + cd

	skill_anim(id)

	static Float:vel[3]
	pev(id, pev_velocity, vel)
	vel[2] = get_pcvar_float(g_pcShJump)
	set_pev(id, pev_velocity, vel)

	g_ShockAir[id] = true
	g_ShockT[id] = get_gametime()

	remove_task(id + TASK_SHRDY)
	set_task(cd, "task_shock_ready", id + TASK_SHRDY)
}

public task_shock_ready(taskid)
{
	new id = taskid - TASK_SHRDY

	if (is_user_alive(id) && g_Stage[id] >= 2)
		hint(id, 150, 255, 150, "SHOCKWAVE READY [T]")
}

do_shock(id)
{
	static Float:o[3], Float:ho[3], Float:vel[3]
	pev(id, pev_origin, o)

	new Float:range = get_pcvar_float(g_pcShRange)
	new Float:hlim = get_pcvar_float(g_pcShHeight)
	new Float:force = get_pcvar_float(g_pcShForce)
	new Float:now = get_gametime()

	if (g_Stage[id] == 4)
	{
		range = get_pcvar_float(g_pcShRangeF)
		force = get_pcvar_float(g_pcShForceF)
	}

	new Float:k = range / 260.0

	ring_at(o, 400.0 * k, 4, 60, 100, 100, 100)
	ring_at(o, 300.0 * k, 4, 60, 100, 100, 100)
	ring_at(o, 200.0 * k, 4, 60, 100, 100, 100)

	if (g_SndStomp)
		emit_sound(id, CHAN_VOICE, SND_STOMP, 1.0, ATTN_NORM, 0, PITCH_NORM)

	shake(id, 10, 2, 10)

	for (new h = 1; h <= g_MaxPlayers; h++)
	{
		if (!is_user_alive(h) || zp_core_is_zombie(h) || get_user_godmode(h))
			continue

		pev(h, pev_origin, ho)

		if (get_distance_f(o, ho) > range || floatabs(ho[2] - o[2]) > hlim)
			continue

		if (pev(h, pev_iuser4) != 7710)
			shake(h, 10, 2, 10)

		vel[0] = ho[0] - o[0]
		vel[1] = ho[1] - o[1]
		vel[2] = 0.0

		new Float:len = vector_length(vel)
		if (len < 1.0)
			len = 1.0

		vel[0] = vel[0] / len * force
		vel[1] = vel[1] / len * force
		vel[2] = (g_Stage[id] == 4) ? 350.0 : 150.0
		set_pev(h, pev_velocity, vel)

		if (can_affect(h))
			drop_current(h)

		if (pev(h, pev_iuser4) != 7710)
		{
			g_SlowUntil[h] = now + get_pcvar_float(g_pcShTime)
			g_SlowNext[h] = 0.0
		}
	}
}

// ---------- Real grenades (key 4): HE = Zombie bomb, Flashbang = Heal bomb, Smoke = rotating bomb ----------
// Smoke rotation: Strip -> Drug -> Nerf -> (Final only) Infect. A thrown grenade comes back after a cooldown.

#define NADE_MARK 9100

fade_screen(h, Float:duration, Float:hold, r, g, b, a)
{
	message_begin(MSG_ONE_UNRELIABLE, g_MsgFade, _, h)
	write_short(floatround(4096.0 * duration))
	write_short(floatround(4096.0 * hold))
	write_short(0)
	write_byte(r)
	write_byte(g)
	write_byte(b)
	write_byte(a)
	message_end()
}

// damage that does not infect; a lethal hit is handed to ZP (it infects or kills)
hurt(victim, owner, Float:dmg)
{
	static Float:hp
	pev(victim, pev_health, hp)

	if (hp > dmg + 1.0)
	{
		set_pev(victim, pev_health, hp - dmg)
		return
	}

	if (owner < 1)
	{
		set_pev(victim, pev_health, 1.0)
		return
	}

	ExecuteHamB(Ham_TakeDamage, victim, owner, owner, hp + 5.0, DMG_BULLET)
}

drop_primary(h)
{
	static weapons[32], num, i, wid, wname[32]
	num = 0
	get_user_weapons(h, weapons, num)

	for (i = 0; i < num; i++)
	{
		wid = weapons[i]

		if ((1 << wid) & PRIMARY_BITS)
		{
			get_weaponname(wid, wname, charsmax(wname))
			engclient_cmd(h, "drop", wname)
		}
	}
}

next_smoke(cur, stage)
{
	new n = cur + 1

	if (n > 5 || (n == 5 && stage < 4))
		n = 2

	return n
}

give_bombs(id)
{
	if (g_SmokeType[id] < 2 || g_SmokeType[id] > 5 || (g_SmokeType[id] == 5 && g_Stage[id] < 4))
		g_SmokeType[id] = 2

	// zombies may carry knife and grenades
	cs_set_player_weap_restrict(id, true, ALLOWED_BITS, CSW_KNIFE)

	if (!user_has_weapon(id, CSW_HEGRENADE))
		give_item(id, "weapon_hegrenade")

	if (!user_has_weapon(id, CSW_FLASHBANG))
		give_item(id, "weapon_flashbang")

	if (!user_has_weapon(id, CSW_SMOKEGRENADE))
		give_item(id, "weapon_smokegrenade")
}

public task_grant(taskid)
{
	new id = taskid - TASK_GRANT

	if (!is_user_alive(id) || !zp_core_is_zombie(id) || g_Stage[id] < 3)
		return

	give_bombs(id)
	hint(id, 200, 255, 80, "BOMBS: press [4]^nHold attack to pull the pin, release to throw")
}

public task_regive(taskid)
{
	new w = (taskid - TASK_REGIVE) / 100
	new id = taskid - TASK_REGIVE - w * 100

	if (id < 1 || id > g_MaxPlayers || !is_user_alive(id) || !zp_core_is_zombie(id) || g_Stage[id] < 3)
		return

	switch (w)
	{
		case 0:
		{
			if (!user_has_weapon(id, CSW_HEGRENADE))
				give_item(id, "weapon_hegrenade")

			hint(id, BOMB_RGB[0][0], BOMB_RGB[0][1], BOMB_RGB[0][2], "ZOMBIE BOMB READY [4]")
		}
		case 1:
		{
			if (!user_has_weapon(id, CSW_FLASHBANG))
				give_item(id, "weapon_flashbang")

			hint(id, BOMB_RGB[1][0], BOMB_RGB[1][1], BOMB_RGB[1][2], "HEAL BOMB READY [4]")
		}
		case 2:
		{
			g_SmokeType[id] = g_SmokeNext[id]

			if (g_SmokeType[id] == 5 && g_Stage[id] < 4)
				g_SmokeType[id] = 2

			if (!user_has_weapon(id, CSW_SMOKEGRENADE))
				give_item(id, "weapon_smokegrenade")

			new text[48]
			new t = g_SmokeType[id]
			formatex(text, charsmax(text), "%s READY [4]", BOMB_NAME[t])
			hint(id, BOMB_RGB[t][0], BOMB_RGB[t][1], BOMB_RGB[t][2], text)
		}
	}
}

// the grenade in the hand gets the model of its bomb
public fw_DeployHE(ent)
{
	bomb_deploy(ent, 0)
}

public fw_DeployFL(ent)
{
	bomb_deploy(ent, 1)
}

public fw_DeploySM(ent)
{
	bomb_deploy(ent, -1)
}

bomb_deploy(ent, type)
{
	if (!pev_valid(ent))
		return

	new id = get_pdata_cbase(ent, 41, 4)

	if (id < 1 || id > g_MaxPlayers || !is_user_alive(id) || g_Stage[id] < 3)
		return

	if (type < 0)
		type = g_SmokeType[id]

	if (g_BombVOk[type])
		set_pev(id, pev_viewmodel2, BOMB_V[type])

	if (g_BombPOk[type])
		set_pev(id, pev_weaponmodel2, BOMB_P[type])

	hint(id, BOMB_RGB[type][0], BOMB_RGB[type][1], BOMB_RGB[type][2], BOMB_NAME[type])
}

// a thrown grenade of a Blotter becomes a bomb
public fw_SetModel_Post(ent, const model[])
{
	if (strlen(model) < 11)
		return

	if (model[7] != 'w' || model[8] != '_')
		return

	static Float:dmgtime
	pev(ent, pev_dmgtime, dmgtime)

	if (dmgtime == 0.0)
		return

	new owner = pev(ent, pev_owner)

	if (owner < 1 || owner > g_MaxPlayers || g_Stage[owner] < 3)
		return

	new type, w

	if (model[9] == 'h' && model[10] == 'e')
	{
		type = 0
		w = 0
	}
	else if (model[9] == 'f' && model[10] == 'l')
	{
		type = 1
		w = 1
	}
	else if (model[9] == 's' && model[10] == 'm')
	{
		type = g_SmokeType[owner]
		w = 2
		g_SmokeNext[owner] = next_smoke(type, g_Stage[owner])
	}
	else
		return

	new mi = (type == 5) ? 0 : type

	if (g_BombMdl[mi])
		engfunc(EngFunc_SetModel, ent, BOMB_MODEL[mi])

	// our own marker (it also overwrites the marker of the ZP infection bomb for HE)
	set_pev(ent, pev_flTimeStepSound, NADE_MARK + type)

	new Float:col[3]
	col[0] = float(BOMB_RGB[type][0])
	col[1] = float(BOMB_RGB[type][1])
	col[2] = float(BOMB_RGB[type][2])

	set_pev(ent, pev_rendercolor, col)
	set_pev(ent, pev_renderfx, kRenderFxGlowShell)
	set_pev(ent, pev_rendermode, kRenderNormal)
	set_pev(ent, pev_renderamt, 15.0)

	message_begin(MSG_BROADCAST, SVC_TEMPENTITY)
	write_byte(TE_BEAMFOLLOW)
	write_short(ent)
	write_short(g_Beam)
	write_byte(8)
	write_byte(4)
	write_byte(BOMB_RGB[type][0])
	write_byte(BOMB_RGB[type][1])
	write_byte(BOMB_RGB[type][2])
	write_byte(200)
	message_end()

	if (g_SndThrow)
		emit_sound(owner, CHAN_ITEM, SND_THROW, 1.0, ATTN_NORM, 0, PITCH_NORM)

	new Float:cd = (type == 5) ? get_pcvar_float(g_pcInfCd) : get_pcvar_float(g_pcBombCd)

	remove_task(owner + TASK_REGIVE + w * 100)
	set_task(cd, "task_regive", owner + TASK_REGIVE + w * 100)
}

public fw_ThinkGrenade(ent)
{
	if (!pev_valid(ent))
		return HAM_IGNORED

	static Float:dmgtime
	pev(ent, pev_dmgtime, dmgtime)

	if (dmgtime > get_gametime())
		return HAM_IGNORED

	new mark = pev(ent, pev_flTimeStepSound)

	if (mark < NADE_MARK || mark > NADE_MARK + 5)
		return HAM_IGNORED

	do_bomb(ent, mark - NADE_MARK)
	return HAM_SUPERCEDE
}

do_bomb(ent, type)
{
	new owner = pev(ent, pev_owner)
	static Float:o[3], Float:po[3], Float:vel[3]
	pev(ent, pev_origin, o)

	if (owner < 1 || owner > g_MaxPlayers || !is_user_connected(owner))
		owner = 0

	new Float:rad = get_pcvar_float(g_pcBombRad)
	new Float:now = get_gametime()

	if (g_SndBExpl)
		emit_sound(ent, CHAN_AUTO, SND_BEXPL, 1.0, ATTN_NORM, 0, PITCH_NORM)

	if (type == 5)
	{
		start_cloud(o, owner)
		engfunc(EngFunc_RemoveEntity, ent)
		return
	}

	ring_at(o, rad * 1.6, 5, 30, BOMB_RGB[type][0], BOMB_RGB[type][1], BOMB_RGB[type][2])

	if (type == 0)
	{
		engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
		write_byte(TE_EXPLOSION)
		engfunc(EngFunc_WriteCoord, o[0])
		engfunc(EngFunc_WriteCoord, o[1])
		engfunc(EngFunc_WriteCoord, o[2] + 20.0)
		write_short(g_HasSprBExpl ? g_SprBExpl : g_Explo)
		write_byte(30)
		write_byte(20)
		write_byte(TE_EXPLFLAG_NODLIGHTS | TE_EXPLFLAG_NOSOUND | TE_EXPLFLAG_NOPARTICLES)
		message_end()
	}

	for (new p = 1; p <= g_MaxPlayers; p++)
	{
		if (!is_user_alive(p))
			continue

		new bool:zm = bool:zp_core_is_zombie(p)

		pev(p, pev_origin, po)

		new Float:dist = get_distance_f(o, po)
		if (dist > rad)
			continue

		switch (type)
		{
			case 0:
			{
				// Zombie Bomb: throws everybody away, hurts humans
				if (p == owner || (zm && zp_class_nemesis_get(p)))
					continue

				vel[0] = po[0] - o[0]
				vel[1] = po[1] - o[1]
				vel[2] = 0.0

				new Float:len = vector_length(vel)
				if (len < 1.0)
					len = 1.0

				new Float:force = get_pcvar_float(g_pcZKnock) * (1.0 - 0.5 * dist / rad)

				vel[0] = vel[0] / len * force
				vel[1] = vel[1] / len * force
				vel[2] = 220.0
				set_pev(p, pev_velocity, vel)
				shake(p, 8, 1, 8)

				if (!zm && !get_user_godmode(p))
					hurt(p, owner, get_pcvar_float(g_pcZDmg))
			}
			case 1:
			{
				// Heal Bomb: heals zombies (also the thrower)
				if (zm && !zp_class_nemesis_get(p))
					heal_one(p, get_pcvar_num(g_pcHBomb))
			}
			case 2:
			{
				// Strip Bomb: humans drop the primary weapon and lose the armor
				if (!zm && can_affect(p))
				{
					drop_primary(p)
					set_user_armor(p, 0)
					hint(p, 255, 230, 60, "YOUR WEAPON AND ARMOR WERE STRIPPED!")
				}
			}
			case 3:
			{
				// Drug Bomb: the view goes crazy
				if (!zm && can_affect(p))
					drug_on(p, get_pcvar_float(g_pcDrugTime))
			}
			case 4:
			{
				// Nerf Bomb: the human deals much less damage for a while
				if (!zm && can_affect(p))
				{
					g_NerfUntil[p] = now + get_pcvar_float(g_pcNerfTime)
					fade_screen(p, 0.8, 0.3, 255, 150, 40, 90)
					hint(p, 255, 150, 40, "NERFED: YOUR DAMAGE IS REDUCED!")
				}
			}
		}
	}

	engfunc(EngFunc_RemoveEntity, ent)
}

drug_on(h, Float:t)
{
	fade_screen(h, t, t, 190, 80, 255, 150)
	shake(h, 20, floatround(t, floatround_ceil), 30)

	message_begin(MSG_ONE, g_MsgFov, _, h)
	write_byte(160)
	message_end()

	remove_task(h + TASK_DRUG)
	set_task(t, "task_drug_end", h + TASK_DRUG)
}

public task_drug_end(taskid)
{
	new h = taskid - TASK_DRUG

	if (!is_user_connected(h))
		return

	message_begin(MSG_ONE, g_MsgFov, _, h)
	write_byte(0)
	message_end()
}

// ---------- Poison cloud (Infect Bomb) ----------

start_cloud(Float:o[3], owner)
{
	new Float:now = get_gametime()
	new s = 0

	for (new i = 0; i < MAX_CLOUDS; i++)
	{
		if (!g_CloudOn[i] || g_CloudEnd[i] < now)
		{
			s = i
			break
		}
	}

	g_CloudOn[s] = true
	g_CloudOrg[s][0] = o[0]
	g_CloudOrg[s][1] = o[1]
	g_CloudOrg[s][2] = o[2]
	g_CloudEnd[s] = now + get_pcvar_float(g_pcInfTime)
	g_CloudOwner[s] = owner

	ring_at(o, get_pcvar_float(g_pcInfRad) * 1.5, 6, 40, 70, 130, 255)

	remove_task(s + TASK_CLOUD)
	set_task(0.5, "task_cloud", s + TASK_CLOUD, _, _, "b")
}

clear_clouds()
{
	for (new i = 0; i < MAX_CLOUDS; i++)
	{
		g_CloudOn[i] = false
		remove_task(i + TASK_CLOUD)
	}
}

public task_cloud(taskid)
{
	new s = taskid - TASK_CLOUD

	if (s < 0 || s >= MAX_CLOUDS || !g_CloudOn[s] || get_gametime() > g_CloudEnd[s])
	{
		if (s >= 0 && s < MAX_CLOUDS)
			g_CloudOn[s] = false

		remove_task(taskid)
		return
	}

	static Float:o[3], Float:pt[3], Float:po[3]
	o[0] = g_CloudOrg[s][0]
	o[1] = g_CloudOrg[s][1]
	o[2] = g_CloudOrg[s][2]

	new Float:rad = get_pcvar_float(g_pcInfRad)
	new owner = g_CloudOwner[s]

	if (owner < 1 || owner > g_MaxPlayers || !is_user_connected(owner))
		owner = 0

	// blue ring sprite on the ground and one above; steam puffs only if the sprite is missing
	if (g_HasInfSpr)
	{
		for (new k = 0; k < 2; k++)
		{
			pt[0] = o[0]
			pt[1] = o[1]
			pt[2] = o[2] + 15.0 + float(k) * 45.0

			engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, pt, 0)
			write_byte(TE_SPRITE)
			engfunc(EngFunc_WriteCoord, pt[0])
			engfunc(EngFunc_WriteCoord, pt[1])
			engfunc(EngFunc_WriteCoord, pt[2])
			write_short(g_SprInf)
			write_byte(get_pcvar_num(g_pcInfScale))
			write_byte(220)
			message_end()
		}
	}
	else
	{
		for (new i = 0; i < 7; i++)
		{
			new Float:a = random_float(0.0, 6.2832)
			new Float:r = random_float(0.0, rad * 0.8)

			pt[0] = o[0] + floatcos(a, radian) * r
			pt[1] = o[1] + floatsin(a, radian) * r
			pt[2] = o[2] + random_float(10.0, 70.0)

			engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, pt, 0)
			write_byte(TE_SMOKE)
			engfunc(EngFunc_WriteCoord, pt[0])
			engfunc(EngFunc_WriteCoord, pt[1])
			engfunc(EngFunc_WriteCoord, pt[2])
			write_short(g_Steam)
			write_byte(70)
			write_byte(6)
			message_end()
		}
	}

	// blue glow of the cloud
	engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, o, 0)
	write_byte(TE_DLIGHT)
	engfunc(EngFunc_WriteCoord, o[0])
	engfunc(EngFunc_WriteCoord, o[1])
	engfunc(EngFunc_WriteCoord, o[2] + 30.0)
	write_byte(floatround(rad / 10.0))
	write_byte(40)
	write_byte(100)
	write_byte(255)
	write_byte(6)
	write_byte(5)
	message_end()

	new Float:dmg = get_pcvar_float(g_pcInfDmg)
	new fade = get_pcvar_num(g_pcInfFade)

	for (new h = 1; h <= g_MaxPlayers; h++)
	{
		if (!is_user_alive(h) || zp_core_is_zombie(h) || get_user_godmode(h))
			continue

		pev(h, pev_origin, po)

		if (get_distance_f(o, po) > rad || floatabs(po[2] - o[2]) > 140.0)
			continue

		// the cloud hides the view
		fade_screen(h, 0.7, 0.4, 40, 90, 200, fade)

		hurt(h, owner, dmg)
	}
}

// ---------- Admin test commands ----------

public cmd_next(id, level, cid)
{
	if (!cmd_access(id, level, cid, 2))
		return PLUGIN_HANDLED

	new arg[32]
	read_argv(1, arg, charsmax(arg))

	new t = cmd_target(id, arg, CMDTARGET_ALLOW_SELF | CMDTARGET_ONLY_ALIVE)
	if (!t)
		return PLUGIN_HANDLED

	if (g_Stage[t] < 1 || g_Stage[t] > 3)
	{
		console_print(id, "Target is not in the Shaman line, or is already the final stage.")
		return PLUGIN_HANDLED
	}

	new stage = g_Stage[t] + 1

	if (do_evolve(t, stage))
		announce(t, stage)

	return PLUGIN_HANDLED
}

public cmd_set(id, level, cid)
{
	if (!cmd_access(id, level, cid, 3))
		return PLUGIN_HANDLED

	new arg[32], arg2[8]
	read_argv(1, arg, charsmax(arg))
	read_argv(2, arg2, charsmax(arg2))

	new t = cmd_target(id, arg, CMDTARGET_ALLOW_SELF | CMDTARGET_ONLY_ALIVE)
	if (!t)
		return PLUGIN_HANDLED

	new stage = str_to_num(arg2)

	if (stage < 1 || stage > 4)
	{
		console_print(id, "Stage must be 1-4.")
		return PLUGIN_HANDLED
	}

	if (do_evolve(t, stage))
		announce(t, stage)

	return PLUGIN_HANDLED
}

