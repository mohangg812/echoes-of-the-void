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
	check_movement(g)
	check_patrol(g)
	check_rail(g)
	check_trial_and_sale(g)
	check_release_regressions(g)
	print("END PENALTY ", failures)
	g.shutdown(failures)


func check_trial_and_sale(g):
	g.home_base()
	var u = g.phone
	var j = g.jobs
	g.hud.hide()
	u.open("phone")
	u.open("map")
	u.close()
	check(not g.hud.visible, "hidden HUD survives navigation")
	g.hud.show()
	g.heist.introduce(3)
	g.heist.interact()
	for key in [KEY_ESCAPE, KEY_TAB]:
		g._handle_key(key)
		check(u.page == "pause" and not j.busy(), "pause trial safely")
		u.command("back")
		check(u.page.is_empty() and g.heist.busy(), "resume trial")
	g.home_base()
	g.estate.priced = true
	j.rarity = 0
	g.club.rep[1] = 0  # Isolate the sale from the club level-up bonus.
	j.carry(3, "test", 1000, 25.)
	g.person.spawn(g.props.counter + Vector3.BACK * 1.3, 0.)
	check(j.tip().contains("1120") and g.estate.priced, "appraised quote")
	for item in [2, 3, 4]:
		g.events.equipped = item
		g.events.use_item()
		check(g.events.wait == 0., "no cooldown for blocked item")
	var cash = g.heist.total
	j.hand_in()
	check(g.heist.total == cash + 1120 and not g.estate.priced, "appraised payment")
	g.heist.repository.failed.emit(ERR_FILE_CANT_WRITE)
	j.toast("test")
	check(g.save_warning.visible, "save error survives toasts")
	g.heist.repository.saved.emit()
	check(not g.save_warning.visible, "successful retry clears error")


func check_release_regressions(g):
	var c = g.club
	var m = g.motor
	var u = g.phone
	var p = g.person
	var h = g.heist
	g.home_base()
	check(g.sound.turf.instantiate_playback() != null, "outdoor footsteps")
	check(c.restore_slots([0, 1, 2]) == [0, 1, 2, 3, 4, 5], "short garage")
	check(c.restore_slots([9, 9, -1, 40, 4, 2]) == [9, 0, 1, 3, 4, 2], "invalid garage")
	h.profile.set_value("arcade", "item", 99)
	check(g.events.saved_index("item", 5) == 0, "invalid gear")
	h.profile.set_value("garage", "owned_0", true)
	m.selected = 0
	p.spawn(g.props.display_cars[1].position, 0.)
	u.open("parking")
	u.command("!slot1")
	check(c.slots[1] == 1, "do not spawn car on player")
	u.close()
	h.profile.set_value("garage", "owned_3", true)
	p.spawn(m.property_spawns[0], 0.)
	g._handle_key(KEY_C)
	check(not m.driving, "leave home before driving")
	g.home_base()
	g.events.launch(0)
	g.events.join()
	var cash = h.total
	u.open("races")
	for i in 2:
		u.command("!race1")
	check(g.events.active == 0 and h.total == cash, "preserve accepted event")
	g.events.reset()
	for i in 2:
		u.command("!race1")
	m.enter()
	p.position = g.events.road[0]
	g.events.step(1. / 60.)
	c.street.step(1. / 60.)
	g._handle_key(KEY_ESCAPE)
	check(m.driving and u.page == "phone" and c.street.live, "Esc pauses paid race")
	u.close()
	check(h.total == cash - 300, "single wager")
	g.home_base()


func check_movement(g):
	var p = g.person
	for counter in [g.props.counter, g.club.rooms.MARK]:
		p.spawn(counter + Vector3.BACK * 2., 0.)
		for i in 60:
			p.move(1. / 60., Vector2.UP, 3.48)
		check(p.position.z - counter.z > .9, "clear of countertop")
	p.stamina = 100.
	for i in 180:
		p.move(1. / 60., Vector2.UP, 6.14)
	check(p.stamina > 99., "blocked sprint costs no stamina")
	p.spawn(Vector3(-32., .1, 29.), 0.)
	for i in 600:
		if i % 20 == 0:
			p.position = Vector3(-32., .1, 29.)
		p.move(1. / 60., Vector2.UP, 6.14)
	check(p.exhausted and p.stamina < .01, "ten seconds to fatigue")
	for i in 120:
		p.move(1. / 60., Vector2.UP, 6.14)
	check(p.exhausted and p.stamina > 4. and p.stamina < 7., "held sprint recovery delay")
	for i in 90:
		p.move(1. / 60., Vector2.ZERO, 3.48)
	check(not p.exhausted and p.stamina > 25., "rest restores sprint")


func check_patrol(g):
	var officer = g.impact.watch[0]
	var p = g.person
	p.spawn(Vector3(-32., .1, 29.), 0.)
	g.impact.calm = 0.
	g.life.chase.recovery = 0.
	officer.m.position = p.position + Vector3.RIGHT
	g.impact.patrol(.1)
	check(g.impact.worry == 0., "walking is legal")
	g.jobs.rarity = 0
	g.jobs.carry(2, "test", 100, 1.)
	officer.m.position = p.position + Vector3.RIGHT * 5.
	g.impact.patrol(.1)
	check(g.impact.worry == 0., "no remote inspection")
	officer.m.position = p.position + Vector3.RIGHT * 1.5
	for i in 29:
		g.impact.patrol(.1)
	check(g.impact.worry > .9 and g.wanted.level == 0, "inspection warning")
	g.impact.patrol(.11)
	check(g.wanted.level == 1, "inspection starts pursuit")
	g.jobs.bag = {}
	g.life.chase.step(.01, 0., true, false)
	check(g.life.chase.cops[0].m.visible and not g.life.chase.units[0].m.visible, "first patrol")
	g.life.chase.cops[0].m.position = p.position + Vector3.RIGHT * 35.
	for i in 51:
		g.life.chase.step(.1, i * .1, true, false)
	check(g.wanted.level == 0, "escape after five seconds")


func check_rail(g):
	var train = g.transit.rail
	var p = g.person
	train.cycle = 45.
	train.update(.016, p, false, false)
	p.spawn(train.world_pos(Vector3(19.65, .1, 0.)), 0.)
	train.update(.016, p, false, true)
	check(p.health == 0. and train.cycle > 45.02, "front impact keeps train moving")
	p.health = 100.
	train.contact = false
	for i in 2:
		p.spawn(train.world_pos(Vector3(0., .1, 1.96)), 0.)
		train.update(.016, p, false, true)
	check(p.health == 75., "single side impact")
	train.cycle = 4.
	train.place(train.station)
	p.spawn(train.world_pos(Vector3(19.65, .1, 0.)), 0.)
	train.update(.016, p, false, true)
	check(p.health == 75., "stationary train is safe")
