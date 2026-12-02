extends SceneTree
## Debug helper: traces one bot run around a distance.  -- seed world from to
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var seed_value := int(a[0]); var world := int(a[1]); var from := float(a[2]); var to := float(a[3])
	var sim := RunSim.new(seed_value, world, seed_value % 7 == 0)
	sim.running = true
	sim.upgrades = {magnet = 2, glider = 2, dash = 2, double = 2, time = 2}
	var bot := Bot.new(sim, seed_value, false)
	var dt := 1.0 / 60.0
	while sim.alive and sim.dp < to:
		var ins := bot.inputs()
		sim.step(dt * sim.time_scale(), ins)
		if sim.dp >= from:
			var ev := []
			for e in sim.events: ev.append(e.t)
			print("t=%.3f dp=%.2f v=%.1f lane=%d x=%.2f y=%.2f vy=%.1f g=%s roll=%.2f in=%s ev=%s pw=%s" % [sim.time, sim.dp, sim.v, sim.lane, sim.x, sim.y, sim.vy, sim.grounded, sim.roll_left, ins, ev, sim.powers.keys()])
	quit()
