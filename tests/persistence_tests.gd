extends SceneTree
var failures := 0


func _initialize():
	test.call_deferred()


func check(ok, msg):
	if not ok:
		print("FAIL ", msg)
		failures += 1


func test():
	var g = load("res://scenes/main.tscn").instantiate()
	g.use_profile = false
	root.add_child(g)
	await physics_frame
	g.active = false
	g.home_base()
	var jobs = g.jobs
	var p = g.person
	var h = g.heist
	h.total = 9600
	p.spawn(g.props.vault + Vector3.BACK * 1.35, 0.)
	jobs.key(KEY_E)
	check(jobs.savings == 9600 and h.total == 0, "safe")
	h.total = 4890
	h.introduce(1)
	h.interact()
	await physics_frame
	for i in 190:
		jobs.step(1. / 60.)
		p.move(1. / 60., Vector2.UP, 3.55)
		h.advance(1. / 60.)
		await physics_frame
		if jobs.dead > 0.:
			break
	check(jobs.dead > 0. and p.health == 0 and jobs.bag.is_empty(), "fall")
	for i in 230:
		jobs.step(1. / 60.)
		await physics_frame
	check(
		not jobs.busy() and p.position.x < -100 and p.health == 100 and h.total == 4890, "respawn"
	)
	jobs.carry(2, "gold", 4500, 119.)
	check(jobs.key(KEY_F4) and jobs.key(KEY_HOME) and jobs.key(KEY_R), "warp")
	g.life.chase.finish(true)
	check(
		jobs.jail > 0. and jobs.bag.is_empty() and jobs.savings == 9600 and h.total == 0, "arrest"
	)
	for i in 370:
		jobs.step(1. / 60.)
	check(not jobs.busy() and p.position.x < -100, "release")
	p.spawn(g.props.vault + Vector3.BACK, 0.)
	jobs.key(KEY_Q)
	check(h.total == 9600 and jobs.savings == 0, "withdraw")
	jobs.carry(1, "watch", 1800, 90.)
	jobs.hand_in(true)
	check(h.profile.get_value("museum", "1", false) and h.total == 9600, "collect")
	print("END PENALTY ", failures)
	g.shutdown(failures)
