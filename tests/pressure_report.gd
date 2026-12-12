extends SceneTree
# Stage pressure report from the threat-point system (threat_budget.gd). Pure
# arithmetic on the authored event lists: nothing is simulated or timed in frames.
# Use it to compare stages and to keep a new stage inside the range of the others.
# Run: godot --headless --path . --script res://tests/pressure_report.gd

const CAMPAIGNS := preload("res://campaign_data.gd")
const BUDGET := preload("res://threat_budget.gd")
const OPENING := 8.0 # authored seconds
const WINDOW := 6.0

func _initialize() -> void:
	print("Threat points per stage (authored seconds; cap and gap are what the scheduler enforces)")
	print("level stage                  beats  total  pts/s  open8  open/s  peak6  peak/s  cap  gap")
	for level in range(1,CAMPAIGNS.LEVELS.size()):
		var stages: Array = CAMPAIGNS.segments(level)
		for data in stages:
			var total := 0
			var opening := 0
			var beats := 0
			var timeline: Array = []
			for event in data.events:
				var cost: int = BUDGET.event_cost(event)
				# Enemies standing on an upper rail arrive with it and count too.
				for rider in event.get("riders",[]): cost += int(BUDGET.COSTS.get(rider,25))
				if cost <= 0: continue
				beats += 1
				total += cost
				if float(event.at) <= OPENING: opening += cost
				timeline.append([float(event.at),cost])
			var peak := 0
			for start in timeline:
				var window := 0
				for other in timeline:
					if other[0] >= start[0] and other[0] < start[0]+WINDOW: window += int(other[1])
				peak = maxi(peak,window)
			print("L%02d   %-22s %5d  %5d  %5.1f  %5d  %6.1f  %5d  %6.1f  %3d  %.1f" % [level+1,str(data.title),beats,total,
				total/float(data.duration),opening,opening/OPENING,peak,peak/WINDOW,
				int(data.get("cap",BUDGET.LIMIT)),float(data.get("gap",BUDGET.SPAWN_GAP))])
	quit()
