extends RefCounted

# Independent Endless encounter pool. No campaign stages or timelines are read.
const TYPES := ["unarmored", "light", "heavy", "kamikaze", "aerial", "gate", "spikes",
	"charger", "mortar", "shield", "sniper", "rocket", "crawler", "walker", "bomber"]
# Weights follow TYPES. Every profile draws on every type, so each wave is a mix
# and the profile only sets its flavour.
const PROFILES := [
	{"name":"MIXED ASSAULT", "weights":[9.0,17.0,15.0,12.0,9.0,8.0,5.0,9.0,7.0,6.0,5.0,6.0,7.0,5.0,5.0]},
	{"name":"AIR RAID", "weights":[6.0,12.0,9.0,23.0,18.0,8.0,4.0,5.0,4.0,3.0,4.0,9.0,5.0,5.0,5.0]},
	{"name":"ARMORED SIEGE", "weights":[5.0,13.0,28.0,8.0,7.0,8.0,4.0,6.0,6.0,12.0,4.0,5.0,4.0,5.0,5.0]},
	{"name":"FIRELINE", "weights":[10.0,20.0,11.0,7.0,11.0,8.0,4.0,5.0,10.0,4.0,9.0,9.0,4.0,5.0,5.0]},
	{"name":"INFANTRY RUSH", "weights":[5.0,9.0,6.0,6.0,6.0,6.0,4.0,20.0,9.0,12.0,7.0,8.0,14.0,5.0,5.0]},
]

static func generate_wave(wave: int, difficulty: String = "normal") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var profile: Dictionary = PROFILES[rng.randi_range(0,PROFILES.size()-1)]
	# Roll a fresh ratio, then turn it into quotas so small waves retain variety.
	var weights: Array[float] = []
	var weight_sum := 0.0
	for weight in profile.weights:
		var rolled := float(weight)*rng.randf_range(0.7,1.3)
		weights.append(rolled)
		weight_sum += rolled
	var normal_count := int({"easy":18,"normal":22,"hard":28}.get(difficulty,22)) + mini(10,int(maxi(0,wave-1)/5)*2)
	var quotas: Array[int] = []
	var assigned := 0
	for weight in weights:
		var count := int(floor(weight/weight_sum*normal_count))
		quotas.append(count)
		assigned += count
	while assigned < normal_count:
		var roll := rng.randf()*weight_sum
		for index in range(weights.size()):
			roll -= weights[index]
			if roll <= 0.0:
				quotas[index] += 1
				assigned += 1
				break
	var roster: Array[String] = []
	for index in range(TYPES.size()):
		var count: int = quotas[index]
		for unused in range(count): roster.append(TYPES[index])
	# Local RNG also controls order; do not consume gameplay's global RNG.
	for index in range(roster.size()-1,0,-1):
		var other := rng.randi_range(0,index)
		var previous: String = roster[index]
		roster[index] = roster[other]
		roster[other] = previous
	var spacing := maxf(0.7,1.0-float(maxi(0,wave-1))*0.025)
	var duration := 28.0*spacing*float({"easy":1.25,"normal":1.0,"hard":0.75}.get(difficulty,1.0))
	var events: Array = [{"at":0.7,"kind":"grenade"}]
	var interval := (duration-3.0)/float(roster.size())
	for index in range(roster.size()):
		var at := 1.4+(float(index)+rng.randf_range(0.1,0.9))*interval
		var enemy_type: String = roster[index]
		if enemy_type == "gate": events.append({"at":at,"kind":"high_barrage"})
		elif enemy_type == "spikes": events.append({"at":at,"kind":"low_obstacle"})
		else: events.append({"at":at,"kind":"enemy","type":enemy_type})
	add_rails(events,duration)
	return {"title":"WAVE %02d // %s" % [wave,profile.name],
		"duration":duration,"scroll":230.0,"events":events,
		"hint":"READ THE WAVE / ADAPT YOUR WEAPON","keys":["1","2","F"]}

# Upper rails about every RAIL_EVERY seconds. Added rails carry no riders, so they add
# a second track without adding threat points. They keep clear of laser gates
# (the two never share the screen) and of rails already in the stage.
const RAIL_EVERY := 7.0
static func add_rails(events: Array, duration: float) -> void:
	var rails: Array[float] = []
	var gates: Array[float] = []
	for event in events:
		if event.kind == "platform": rails.append(float(event.at))
		elif event.kind == "high_barrage": gates.append(float(event.at))
	var wanted: int = maxi(2,int(duration/RAIL_EVERY))
	var slot := 0
	while rails.size() < wanted and slot < 8:
		var goal: float = 2.0+(duration-6.0)*(float(slot)+0.5)/float(wanted+1)
		slot += 1
		var best := -1.0
		for step in range(-16,17):
			var at: float = goal+float(step)*0.25
			if at < 1.5 or at > duration-4.0: continue
			var clear := true
			for other in rails: if absf(other-at) < 4.0: clear = false
			for gate in gates: if absf(gate-at) < 3.0: clear = false
			if clear and (best < 0.0 or absf(at-goal) < absf(best-goal)): best = at
		if best < 0.0: continue
		rails.append(best)
		events.append({"at":best,"kind":"platform","long":slot%2 == 0,"riders":[]})
	events.sort_custom(func(a, b): return float(a.at) < float(b.at))

# After each completed five-wave block, bosses gain HP and reduce downtime.
const BOSS_HEALTH_GROWTH := 0.25
const BOSS_WAIT_DECAY := 0.9
const BOSS_MIN_WAIT_SCALE := 0.5

static func boss_growth(wave: int) -> Dictionary:
	var tier: int = maxi(0,int((wave-1)/5))
	return {"health_multiplier":1.0+BOSS_HEALTH_GROWTH*tier,
		"wait_multiplier":maxf(BOSS_MIN_WAIT_SCALE,pow(BOSS_WAIT_DECAY,tier))}
