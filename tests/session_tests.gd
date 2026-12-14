extends SceneTree
var fails := 0
var g


func check(ok, msg):
	if not ok:
		print("FAIL ", msg)
		fails += 1


func _initialize():
	run.call_deferred()


func run():
	g = load("res://scenes/main.tscn").instantiate()
	g.use_profile = false
	root.add_child(g)
	await physics_frame
	g.home_base()
	var c = g.club
	var e = g.events
	var h = g.heist
	var m = g.motor
	var u = g.phone
	var p = g.person
	var db = h.profile
	var r = c.rooms
	var w = c.water
	var st = c.street
	h.total = 96000
	g.jobs.xp = 780
	g.active = false
	var start = h.total
	p.spawn(r.MARK + Vector3.BACK * 1.72, 0.)
	check(c.key(KEY_E) and u.page == "market", "market E")
	var id = c.market_id()
	u.command("!buy" + str(id))
	check(h.total == start, "confirmation")
	u.command("!buy" + str(id))
	check(m.owned_car(id) and m.selected == id and h.total == start - g.pit.cost(id), "deal")
	u.open("basekit")
	for i in 3:
		for j in 2:
			u.command("!kit" + str(i))
		check(c.has_room(i), "decor " + str(i))
	u.command("!slot1")
	check(c.slots[1] == id, "slot")
	u.command("!slot4")
	check(
		c.slots[1] == 4 and c.slots[4] == id and db.get_value("clubs", "slots") == c.slots, "swap"
	)
	u.close()
	await physics_frame
	p.spawn(r.EXT + Vector3.BACK * 1.53, 0.)
	check(c.key(KEY_E) and r.inside == 2, "loft")
	for i in 40:
		p.move(.016, Vector2.ZERO, 3.55)
		if i % 7 == 0:
			await physics_frame
	check(p.position.y >= 154.95 and p.is_on_floor(), "loft floor " + str(p.position))
	check(c.key(KEY_E) and r.inside == 0, "loft exit")
	p.spawn(r.DOOR + Vector3.BACK * .77, 0.)
	for i in 27:
		p.move(.016, Vector2.ZERO, 3.55)
	check(c.key(KEY_E) and r.inside == 1, "door " + str(p.position))
	for i in 162:
		p.move(.016, Vector2.UP, 3.55)
		if i % 10 == 0:
			await physics_frame
	check(p.position.z < -2. and p.position.y > 154.9, "casino walkway " + str(p.position))
	r.leave()
	p.spawn(w.PIER + Vector3.FORWARD * .93, PI)
	for i in 72:
		p.move(.016, Vector2.UP, 3.48)
		if i % 9 == 0:
			await physics_frame
	print("pier ", p.position)
	check(p.position.y >= -.2 and w.near(), "boarding")
	for i in 2:
		c.key(KEY_E)
		check(u.page == "boats", "marina E")
		for j in 3:
			u.command("!boat" + str(i))
		check(w.riding == i and g.tuning.driver.visible and not p.visible, "boat " + str(i))
		var laps = 0
		for f in 4800:
			var hull = w.fleet[i]
			var delta = w.COURSE[w.next] - hull.position
			var heading = atan2(-delta.x, -delta.z)
			var steer = angle_difference(heading, hull.rotation.y)
			var input = Vector2(
				clampf(steer * 3., -1., 1.),
				-1. if absf(steer) < .46 and delta.length() > 6.2 else -.28
			)
			g.jobs.step(.016)
			w.sail(.016, input)
			if f % 45 == 0:
				await physics_frame
			if c.rep[2] > i * 12:
				laps += 1
				break
		check(
			laps == 1, "buoy course " + str(i) + " next " + str(w.next) + " pos " + str(p.position)
		)
		c.key(KEY_C)
		check(
			(
				w.riding == -1
				and p.visible
				and not g.tuning.driver.visible
				and g.tuning.driver.get_parent() == m.car
			),
			"land " + str(i)
		)
	p.spawn(g.pit.HUB + Vector3.BACK, 0.)
	g.pit.show_car(8)
	for j in 2:
		u.command("pit:pick")
	check(m.owned_car(8), "bike")
	u.close()
	for i in [6, 7, 8]:
		m.selected = i
		m.enter()
		for k in 5:
			m.step(.016, Vector2.UP)
		check(m.driving and g.tuning.driver.visible == (i == 8), "ride " + str(i))
		m.leave()
		check(not g.tuning.driver.visible and p.visible, "ghost " + str(i))
	m.selected = 8
	for i in [1, 2, 3]:
		e.reset()
		var before = h.total
		u.open("races")
		for j in 2:
			u.command("!race" + str(i))
		check(
			st.tier == i and e.active == 5 and e.joined and h.total == before - st.BETS[i], "wager"
		)
		m.enter()
		for j in 10:
			p.position = e.road[j]
			e.step(.016)
			st.step(.016)
			if j == 0:
				check(st.live and st.racers[0].m.visible, "AI")
				if i == 2:
					for tick in 2300:
						if not st.live:
							break
						st.step(.016)
					break
				if i == 3:
					m.leave()
					st.step(.016)
					break
		if m.driving:
			m.leave()
		check(st.tier == 0 and not st.racers[0].m.visible, "finish")
		check(h.total == before + st.BETS[i] * (1 if i == 1 else -1), "race payout " + str(i))
	e.reset()
	e.equipped = 4
	e.use_item()
	e.step(.016)
	check(p.gliding and e.items[4].visible, "glide")
	g.jobs.bag = {id = 11}
	e.step(.016)
	check(not p.gliding, "locked")
	g.jobs.bag = {}
	var money = h.total
	c.credit(1, 50)
	check(h.total == money + 240, "rank award")
	print("END CLUB ", fails, " rep=", c.rep)
	g.shutdown(fails)
