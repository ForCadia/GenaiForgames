extends RefCounted
const GD := preload("res://game_data.gd")
const BOSS_RUSH_LEVEL := 3
const LEVELS := [
	{"name":"FRONTLINE","description":"第一关 · 前线突围｜四阶段与 Boss","tint":Color.WHITE},
	{"name":"SIGNAL BREACH","description":"第二关 · 信号封锁｜轻型火力、空袭与激光封锁","tint":Color(0.78,0.94,1.0),"backdrop":"signal"},
	{"name":"IRON CITADEL","description":"第三关 · 钢铁堡垒｜重甲阵地与空地协同","tint":Color(1.0,0.82,0.72),"backdrop":"ashfall"},
	{"name":"STORMFRONT","description":"第四关 · 风暴前线｜新兵种混编与上层轨道，终战裂空炮艇","tint":Color(0.84,0.86,1.0),"backdrop":"stormfront"},
	{"name":"TOXIC REFINERY","description":"第五关 · 毒雾炼厂｜装甲步行机、轰炸兵与蝎形攻城机","tint":Color(0.86,1.0,0.88),"backdrop":"toxic"},
]
const TOXIC_LEVEL := 4
# Level 04: four authored stages in the Level 02/03 format, then one Boss (RAZORWING).
# Extra tokens: C charger, M mortar trooper, B shield trooper, N sniper,
# K rocket trooper, W crawler pack, P/Q short/long upper rail (letters after it stand on the rail). Every new kind appears early in stage 1 and
# all later stages keep mixing them with the Level 02/03 roster.
# Threat points per authored second run 24 / 32 / 37 / 38 across the four stages
# (Level 02 is 24-28, Level 03 is 32-35); tests/pressure_report.gd prints them.
# Stage 1 also has a lower cap and a wider gap while the new kinds are introduced.
const BOSS_RUSH_ROUNDS := [
	{"title":"01 // SHOCK TROOPS","duration":22.5,"scroll":225.0,"cap":85,"gap":0.7,
	"hint":"UPPER RAIL: JUMP UP ONTO IT, DOUBLE-TAP S DOWN","keys":["SPACE","S"],"beats":[[1.0,"Q"],[1.6,"C"],[3.2,"W"],[4.6,"C"],[6.0,"K"],[7.4,"K"],[9.0,"C"],[10.2,"L"],
		[11.4,"PL"],[12.6,"W"],[14.0,"S"],[15.2,"C"],[16.6,"C"],[18.0,"K"],[19.2,"L"],[20.2,"W"],
		[21.2,"C"]]},
	{"title":"02 // BARRAGE LINE","duration":24.0,"scroll":230.0,
	"hint":"SHOOT DOWN MISSILES / DODGE THE MORTAR ARC","keys":["LMB","A","D"],"beats":[[1.0,"M"],[2.4,"K"],[3.6,"PK"],[4.8,"L"],[6.0,"K"],[6.8,"C"],[7.6,"G"],[9.0,"M"],
		[10.2,"W"],[11.4,"D"],[12.6,"K"],[13.6,"Q"],[14.4,"S"],[15.6,"M"],[16.8,"K"],[17.4,"L"],
		[18.0,"C"],[19.2,"D"],[20.6,"G"],[21.6,"K"],[22.6,"W"],[23.4,"L"]]},
	{"title":"03 // ARMORED PUSH","duration":25.0,"scroll":235.0,
	"hint":"SHOOT DOWN MISSILES / WATCH THE MORTAR ARC","keys":["2","1","R"],"beats":[[1.0,"M"],[2.1,"C"],[3.2,"C"],[4.0,"QL"],[4.6,"D"],[5.6,"W"],[7.0,"M"],[8.1,"M"],[9.2,"C"],[10.3,"M"],[11.4,"S"],[12.6,"K"],[13.7,"M"],[14.8,"K"],[15.9,"M"],[17.0,"G"],[18.8,"D"],[19.6,"M"],[20.6,"W"],[21.6,"PK"],[22.4,"K"],[23.6,"M"]]},
	{"title":"04 // LAST STAND","boss_kind":"gunship","duration":26.0,"scroll":240.0,
	"hint":"COMBINED ASSAULT / SAVE A GRENADE FOR THE PINCH","keys":["F","2","RMB"],"beats":[[0.9,"M"],[1.9,"C"],[2.9,"M"],[3.6,"QL"],[4.2,"D"],[5.2,"W"],[6.4,"D"],[7.4,"C"],
		[8.4,"K"],[9.4,"L"],[10.4,"K"],[11.4,"G"],[12.6,"S"],[13.6,"C"],[14.6,"M"],[15.6,"D"],
		[16.6,"W"],[17.4,"PL"],[18.6,"M"],[19.6,"C"],[20.6,"D"],[21.6,"K"],[22.6,"K"],[23.6,"C"],
		[24.8,"W"]]},
]
const TOKEN_TYPES := {"H":"heavy","D":"kamikaze","R":"aerial","C":"charger","M":"mortar",
	"B":"shield","N":"sniper","K":"rocket","W":"crawler","T":"walker","Y":"bomber"}
# Level 05: walkers (T) need piercer and are crouched under; bombers (Y) mark the
# track. Each stage introduces or recombines one idea, then mixes everything.
const LEVEL_FIVE := [
	{"title":"01 // SPILLWAY","duration":24.0,"scroll":230.0,"cap":90,"gap":0.7,
	"hint":"WALKERS: PIERCER, CROUCH UNDER THE BURST","keys":["2","S"],"beats":[[1.2,"T"],[2.6,"L"],[5.2,"W"],[6.6,"T"],[9.4,"L"],[12.2,"T"],[13.6,"W"],[16.6,"W"],
		[19.4,"T"],[21.0,"W"]]},
	{"title":"02 // FUME STACKS","duration":25.0,"scroll":235.0,
	"hint":"BOMBERS DROP AHEAD / KEEP MOVING","keys":["A","D","LMB"],"beats":[[1.0,"Y"],[2.2,"L"],[3.4,"W"],[5.6,"PK"],[8.0,"T"],[9.2,"Y"],[11.6,"M"],[12.8,"S"],
		[15.2,"W"],[16.4,"T"],[18.8,"Y"],[21.4,"K"]]},
	{"title":"03 // PIPE BRIDGES","duration":26.0,"scroll":240.0,
	"hint":"RAILS: JUMP UP, DOUBLE-TAP S DOWN","keys":["SPACE","S","2"],"beats":[[0.9,"QL"],[1.8,"T"],[2.8,"Y"],[4.8,"T"],[5.8,"M"],[7.0,"PK"],[9.0,"Y"],[10.0,"T"],
		[11.0,"G"],[14.4,"QK"],[15.4,"Y"],[17.4,"T"],[19.6,"W"],[22.0,"Y"]]},
	{"title":"04 // REACTOR CORE","boss_kind":"scorpion","duration":27.0,"scroll":245.0,
	"hint":"FULL MIX / KEEP A GRENADE FOR THE SCORPION","keys":["F","2","RMB"],"beats":[[0.9,"T"],[1.8,"Y"],[2.7,"W"],[3.6,"QLK"],[4.5,"W"],[7.4,"T"],[8.4,"D"],[9.4,"T"],
		[11.4,"G"],[13.6,"Y"],[14.6,"W"],[16.6,"T"],[17.6,"Y"],[19.6,"S"],[21.6,"W"],[23.6,"Y"]]},
]
# Hand-authored phase rosters. Tokens: L light turret, H heavy turret,
# D kamikaze, R aerial rifleman (Level03 only), G laser gate, S spikes.
const LEVEL_TWO := [
	{"title":"01 // AIRSPACE BREACH","duration":24.0,"scroll":220.0,
	"hint":"CLEAR THE AIR / SLIDE THE LASER GATES","keys":["1","S"],"beats":[
		[1.2,"L"],[2.4,"D"],[3.6,"L"],[5.0,"G"],[6.8,"L"],[8.0,"D"],
		[9.2,"H"],[10.6,"L"],[12.0,"G"],[13.8,"D"],[15.0,"L"],[16.2,"L"],
		[18.0,"G"],[19.5,"D"],[21.0,"H"],[22.5,"L"]]},
	{"title":"02 // HUNTER SWARM","duration":25.0,"scroll":225.0,
	"hint":"READ THE ORBIT / JUMP THEN REPOSITION","keys":["SPACE","A","D"],"beats":[
		[1.0,"D"],[2.1,"L"],[3.2,"D"],[4.0,"S"],[5.1,"L"],[6.2,"L"],
		[7.5,"D"],[9.0,"G"],[10.4,"L"],[11.6,"H"],[12.8,"D"],[14.0,"L"],
		[15.0,"S"],[16.4,"L"],[18.0,"G"],[19.6,"D"],[21.2,"L"],[23.0,"G"]]},
	{"title":"03 // RELAY CROSSFIRE","duration":26.0,"scroll":235.0,
	"hint":"BREAK THE ANCHOR / WATCH THE AIRSPACE","keys":["2","1","R"],"beats":[
		[1.0,"H"],[2.5,"L"],[3.7,"D"],[5.0,"G"],[6.5,"L"],[7.7,"D"],
		[9.0,"H"],[10.5,"L"],[12.0,"G"],[13.2,"D"],[14.5,"L"],[15.8,"D"],
		[17.0,"S"],[18.3,"H"],[19.6,"L"],[21.0,"D"],[22.3,"G"],[24.0,"L"]]},
	{"title":"04 // SIGNAL BLACKOUT","duration":27.0,"scroll":240.0,
	"hint":"AIR RAID / SAVE A GRENADE FOR THE PINCH","keys":["F","2","S"],"beats":[
		[1.0,"L"],[2.1,"D"],[3.2,"G"],[4.4,"L"],[5.6,"H"],[6.8,"D"],
		[8.0,"L"],[9.2,"D"],[10.5,"G"],[11.8,"L"],[13.0,"H"],[14.2,"D"],
		[15.4,"L"],[16.8,"S"],[18.0,"D"],[19.3,"G"],[20.7,"L"],[22.1,"H"],
		[23.5,"D"],[25.0,"L"]]},
]
const LEVEL_THREE := [
	{"title":"01 // ARMOR SPEARHEAD","duration":25.0,"scroll":230.0,
	"hint":"SHIELDS AND HEAVY ARMOR NEED PIERCER","keys":["2","1","R"],"beats":[[1.0,"H"],[2.0,"L"],[3.1,"B"],[4.2,"R"],[5.3,"R"],[6.4,"G"],[7.7,"H"],[8.8,"L"],[9.9,"B"],[11.0,"D"],[12.1,"D"],[13.2,"S"],[14.6,"L"],[15.7,"H"],[16.8,"B"],[18.0,"G"],[19.4,"R"],[20.6,"R"],[21.8,"L"],[23.0,"L"]]},
	{"title":"02 // FORTRESS BATTERIES","duration":26.0,"scroll":235.0,
	"hint":"RELOAD BETWEEN BATTERIES / KEEP YOUR SHIELD","keys":["R","RMB","2"],"beats":[[0.9,"H"],[1.9,"L"],[3.0,"B"],[4.0,"G"],[5.2,"R"],[6.3,"PN"],[7.4,"L"],[8.5,"L"],[9.6,"B"],[10.7,"S"],[12.0,"D"],[13.1,"QLN"],[14.2,"L"],[15.3,"G"],[16.6,"L"],[17.7,"L"],[18.8,"B"],[19.9,"D"],[21.0,"G"],[22.3,"N"],[23.4,"L"],[24.6,"L"]]},
	{"title":"03 // COMBINED ARMS","duration":27.0,"scroll":240.0,
	"hint":"SPLIT YOUR AIM / AIR RAID ABOVE THE ARMOR","keys":["1","2","F"],"beats":[[1.0,"H"],[2.1,"R"],[3.2,"L"],[4.3,"B"],[5.4,"R"],[6.5,"G"],[7.8,"H"],[8.9,"PN"],[10.0,"L"],[11.1,"D"],[12.2,"S"],[13.6,"B"],[14.7,"L"],[15.8,"QL"],[16.9,"L"],[18.0,"G"],[19.3,"B"],[20.4,"L"],[21.5,"D"],[22.6,"N"],[23.7,"L"],[25.0,"PN"]]},
	{"title":"04 // CITADEL LOCKDOWN","duration":28.0,"scroll":245.0,
	"hint":"SIEGE LINE / CLEAR THE COLLAPSE WITH A GRENADE","keys":["2","F","RMB"],"beats":[[0.8,"H"],[1.8,"L"],[2.8,"B"],[3.8,"R"],[4.8,"R"],[5.8,"G"],[7.0,"H"],[8.0,"L"],[9.0,"QLN"],[10.0,"B"],[11.0,"D"],[12.0,"S"],[13.3,"L"],[14.3,"R"],[15.3,"L"],[16.3,"B"],[17.3,"R"],[18.3,"G"],[19.6,"L"],[20.6,"N"],[21.6,"L"],[22.6,"PN"],[23.6,"B"],[25.0,"L"]]},
]

static func _make_stage(spec: Dictionary, include_drones := true) -> Dictionary:
	var events: Array = [{"at":0.7,"kind":"grenade"}]
	for beat in spec.beats:
		var token: String = beat[1]
		if token in ["D","R"] and not include_drones: continue
		if token[0] in ["P","Q"]:
			# Upper rail: P short, Q long; any following letters are enemies standing on it.
			var riders: Array = []
			for index in range(1,token.length()): riders.append(str(TOKEN_TYPES.get(token[index],"light")))
			events.append({"at":float(beat[0]),"kind":"platform","long":token[0] == "Q","riders":riders})
			continue
		var event := {"at":float(beat[0])}
		match token:
			"G": event.kind = "high_barrage"
			"S": event.kind = "low_obstacle"
			_:
				event.kind = "enemy"
				event.type = str(TOKEN_TYPES.get(token,"light"))
		events.append(event)
	var stage := {"title":spec.title,"duration":spec.duration,"scroll":spec.scroll,
		"hint":spec.hint,"keys":spec.keys.duplicate(),"events":events}
	# Optional threat-point settings for this stage (see threat_budget.gd).
	for key in ["cap","gap","boss_kind"]:
		if spec.has(key): stage[key] = spec[key]
	return stage

static func segments(level: int, include_drones := true) -> Array:
	var result: Array = []
	if level <= 0: result = GD.SEGMENTS.slice(0,GD.CAMPAIGN_SEGMENT_COUNT).duplicate(true)
	elif level == BOSS_RUSH_LEVEL:
		for round_spec in BOSS_RUSH_ROUNDS: result.append(_make_stage(round_spec,true))
	else:
		var specs: Array = LEVEL_TWO if level == 1 else (LEVEL_FIVE if level == TOXIC_LEVEL else LEVEL_THREE)
		for spec in specs: result.append(_make_stage(spec,include_drones))
	# Every mission gets upper rails regularly (empty extra rails: no added threat).
	# Level 01 stage 1 stays flat so the first steps are only run, jump and shoot.
	for index in range(result.size()):
		if level <= 0 and index == 0: continue
		preload("res://endless_data.gd").add_rails(result[index].events,float(result[index].duration))
	return result

static func endless_wave(wave: int, difficulty := "normal") -> Dictionary:
	return preload("res://endless_data.gd").generate_wave(wave,difficulty)
