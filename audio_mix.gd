extends RefCounted

# Offline active-segment RMS calibration; preserve source files and timing.
# Every firing sound (guns, cannons, launchers) is 6 dB under its calibrated level:
# half loudness, per user 2026-11-29.
const GAINS_DB := {
	"untitled_loop60.ogg": -6.71,
	"factory_loops.mp3": -7.75, # user's Suno track, matched to untitled_loop60

	"chase_mode_loop60.ogg": -4.96,
	"boss_melee_sword.wav": 2.95,
	"iron_missile_fire.wav": -13.76,
	"iron_cannon_fire.wav": -2.53,

	"coin_pickup.wav": -0.24,
	"ui_click.wav": 0.12,
	"ui_error.wav": -4.12,
	"armor_ricochet.wav": -8.43,
	"boss_bomb_countdown.wav": 28.13,
	# Its high crest factor needs extra gain; the Master limiter catches peaks.
	"boss_bomb_explode.wav": 0.00,
	"enemy_explode.wav": -1.12,
	"heavy_turret_charge.wav": -10.5,
	"heavy_turret_fire.wav": -9.06,
	"item_pickup.wav": 4.0,
	"laser_gate_hover.wav": -6.08,
	"light_turret_fire.wav": -16.50,
	"piercer_fire.wav": -13.27,
	"piercer_reload.wav": -10.59,
	"rifle_fire.wav": -4.76,
	"shield_open.wav": -16.41,
	"weapon_switch.wav": -0.45,
	"rifle_reload.mp3": -0.05,
	"chase_mode.mp3": -4.96,
	"untitled.mp3": -6.71,
	# CC0 enemy sounds matched to the median combat one-shot (-20 dB active RMS after gain).
	"acid_fire.ogg": -9.13,
	"acid_splash.ogg": 5.00,
	"bomb_explode.ogg": -3.00,
	"crawler_pop.ogg": -0.82,
	"gatling_fire.ogg": -11.16,
	"machine_explode.ogg": -7.36,
	"mortar_fire.ogg": -6.29,
	"mortar_impact.ogg": -6.48,
	"plasma_fire.ogg": -13.17,
	"rocket_fire.ogg": -1.50,
	"shield_clang.ogg": 1.81,
	"sniper_fire.ogg": -9.04,
	"sniper_lock.ogg": 3.09,
	"trooper_fire.ogg": 0.00,
	"walker_fire.ogg": -8.34,
}

static func gain(path: String) -> float:
	return float(GAINS_DB.get(path.get_file(), -10.0))
