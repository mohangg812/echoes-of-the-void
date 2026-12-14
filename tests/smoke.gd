extends SceneTree
var fails := 0


func _initialize():
	run.call_deferred()


func check(ok, msg):
	if not ok:
		print("FAIL ", msg)
		fails += 1


func run():
	var g = load("res://scenes/main.tscn").instantiate()
	g.use_profile = false
	root.add_child(g)
	await physics_frame
	g.home_base()
	g.active = false
	var e = g.estate
	var r = g.rivals
	var legacy := ConfigFile.new()
	legacy.set_value("noir", "relic", 2)
	legacy.set_value("noir", "relic1", true)
	legacy.set_value("noir", "relic2", true)
	r.restore_inventory(legacy)
	check(r.selected == 2 and r.owned(1) and r.owned(2), "2.3 migration")
	legacy.set_value("street", "current", 1)
	r.restore_inventory(legacy)
	check(r.selected == 1, "prefer current save")
	r.restore_inventory(g.heist.profile)
	check(r.selected == 0 and not r.owned(2), "fresh profile")
	var p = g.person
	var j = g.jobs
	var h = g.heist
	var ui = g.phone
	var m = g.motor
	p.spawn(g.club.rooms.MARK + Vector3.BACK * 2.35, 0.)
	p.aim(g.cam)
	check(g.cam.position.z < 1.78, "camera stays outside hologram")
	var parked = m.car
	parked.position = Vector3(-29, .06, 29.7)
	parked.rotation.y = PI * .5
	parked.collision_layer = 4
	m.box.size = Vector3(1.97, .985, 4.35)
	m.seat_hull(0., 0.)
	await physics_frame
	p.spawn(parked.position + Vector3(0, .1, -2.), 0.)
	p.aim(g.cam)
	check(p.camera_reach < 1.1, "camera avoids parked roof")
	parked.collision_layer = 0
	h.total = 240000
	for i in 3:
		p.spawn(m.points[3 + i], 0.)
		m.key(KEY_P)
		m.key(KEY_P)
		check(m.owned(i + 3), "deed " + str(i))
		check(p.position.distance_to(m.property_spawns[i]) < .1, "entry")
		ui.open("home")
		ui.command(":row" + str(i))
		var cost = h.total
		ui.command(":place" + str(i))
		check(cost == h.total, "confirmation")
		ui.command(":place" + str(i))
		await physics_frame
		print("home ", i, " ", p.position, " station ", e.points.get(i), " ", ui.toast.text)
		check(
			e.installed(i) and e.points.has(i) and h.total == cost - e.COST[i], "station " + str(i)
		)
		ui.close()
		if not e.points.has(i):
			continue
		for f in 38:
			p.move(1. / 60., Vector2.ZERO, 3.55)
		check(p.is_on_floor() and e.nearest() == i, "can use " + str(i) + " " + str(e.nearest()))
		p.health = 18.
		e.key(KEY_R)
		check(p.health == 100 and e.bed == i, "sleep")
		var cash = h.total
		e.key(KEY_Q)
		check(h.total == 0 and j.savings == cash, "vault")
		e.key(KEY_Q)
		check(h.total == cash and j.savings == 0, "vault out")
		if i == 1:
			m.selected = 0
			g.tuning.hp[0] = 42.
		e.key(KEY_E)
		check(e.remaining(i) > 0, "station used " + str(i))
		if i == 0:
			check(e.clinic_ready, "clinic")
			p.health = 30.
			e.recover()
			check(p.health == 72. and not e.clinic_ready, "auto health")
		if i == 1:
			check(g.tuning.hp[0] == 100, "workshop")
		if i == 2:
			check(e.priced, "appraiser")
			j.rarity = 0
			j.carry(2, "gold", 1650, 56.)
			j.hand_in()
			check(h.total == cash + 1848 and not e.priced, "sale")
	g.home_base()
	for i in [3, 4, 5]:
		ui.open("basekit")
		ui.command(":row" + str(i))
		for tap in 2:
			ui.command(":place" + str(i))
		check(e.installed(i), "base install " + str(i))
		ui.close()
		p.spawn(e.BASE[i - 3] + (Vector3.RIGHT if i == 5 else Vector3.BACK) * 1.12, 0.)
		for k in 20:
			p.move(.016, Vector2.ZERO, 3.55)
		print("base ", i, " ", p.position)
		check(e.nearest() == i, "base reachable " + str(i))
	p.spawn(g.club.rooms.MARK + Vector3.BACK * 1.6, 0.)
	ui.open("market")
	for slot in [3, 4]:
		ui.command(":row" + str(slot))
		for tap in 2:
			ui.command(":equip" + str(slot - 2))
		check(r.owned(slot - 2) and r.selected == slot - 2, "cast purchase")
	var balance = h.total
	ui.command(":equip2")
	check(h.total == balance, "no duplicate")
	for i in ui.catalog.available_lots():
		for tap in 2:
			ui.command("!buy" + str(i))
		check(m.owned_car(i) and m.selected == i, "lot " + str(i))
	ui.close()
	for i in [9, 10]:
		p.spawn(g.pit.HUB + Vector3.BACK, 0.)
		g.pit.show_car(i)
		for t in 2:
			ui.command("pit:pick")
		ui.close()
		check(m.selected == i and m.owned_car(i), "new car")
		ui.open("cars")
		ui.command("auto" + str(i))
		check(m.selected == i and ui.page == "", "fleet " + str(i))
		m.enter()
		for f in 13:
			m.step(.016, Vector2.UP)
		check(m.driving and m.speed > 0., "can drive")
		m.leave()
	m.selected = 9
	m.enter()
	m.car.position = Vector3(-29, .06, 29.7)
	m.car.rotation.y = PI * .5
	m.speed = 14.
	for f in 18:
		m.step(.016, Vector2(-1., -1.), true)
	print("drift ", g.tuning.drift, " lateral ", g.tuning.slip, " score ", g.tuning.drift_length)
	check(
		g.tuning.drift > .86 and absf(g.tuning.slip) > 3. and g.tuning.drift_length > 1.,
		"handbrake"
	)
	for f in 40:
		g.tuning.swing(.016, false)
	check(g.tuning.drift == 0., "recover grip")
	m.leave()
	g.home_base()
	for f in 20:
		p.move(.016, Vector2.UP, 5.)
	p.begin_slide()
	p.move(.016, Vector2.UP, 5.)
	check(
		(
			p.crouched
			and p.slide > 0.
			and p.body.get_meta("motion").assigned_animation == "knee_slide"
		),
		"slide"
	)
	for f in 59:
		p.move(.016, Vector2.ZERO, 3.55)
	check(not p.crouched and p.slide <= 0., "release")
	p.spawn(Vector3(-43, .135, 28.46), -PI * .5)
	p.pitch = -.11
	p.aim(g.cam)
	r.begin(2)
	r.selected = 2
	check(r.active, "start encounter")
	for f in 1500:
		if not r.active:
			break
		for a in r.crew:
			if a.hp > 0:
				g.cam.look_at(a.m.position + Vector3.UP)
				break
		r.step(.016)
		if r.active:
			r.cast()
		if f % 15 == 0:
			await physics_frame
	check(not r.active and not j.busy(), "win encounter")
	print("duel won ", not r.active, " health ", p.health)
	p.health = 100.
	g.life.chase.reset()
	g.wanted.reset()
	r.timer = 95.
	j.carry(1, "Тестовый груз", 720, 0.)
	for f in 250:
		r.step(.016)
	check(r.active and not g.club.available() and not g.pit.allowed(), "early ambush on delivery")
	for f in 1800:
		r.step(.016)
		if j.busy():
			break
		if f % 15 == 0:
			await physics_frame
	check(j.dead > 0. and "Кармин" in j.reason, "defeat by syndicate " + str(p.health))
	check(j.lost_item == "Тестовый груз" and j.bag.is_empty(), "lost on defeat")
	for f in 242:
		j.step(.016)
	check(not j.busy() and p.position.distance_to(m.property_spawns[2]) < .2, "residence respawn")
	check(r.shots.all(func(s): return not s.m.visible), "cleanup")
	print("END NOIR ", fails)
	g.shutdown(fails)
