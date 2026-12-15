extends SceneTree
var g
var h
var p
var course
var errors = 0


func _initialize():
	test.call_deferred()


func check(ok, msg):
	if not ok:
		print("FAIL ", msg)
		errors += 1


func test():
	g = load("res://scenes/main.tscn").instantiate()
	g.use_profile = false
	root.add_child(g)
	await physics_frame
	g.active = false
	h = g.heist
	p = g.person
	course = g.jobs.course
	var casino := OS.get_cmdline_user_args().has("--casino")
	var count: int = 3 if casino else g.Locations.SITES.size()
	for n in range(1, count + 1):
		g.home_base()
		if casino:
			_start_casino(n)
		else:
			h.introduce(n)
			check(h.interact(), "boot " + str(n))
		g.jobs.rarity = 2 if OS.get_cmdline_user_args().has("--legend") else 0
		course.start(g, h.run)
		await physics_frame
		await physics_frame
		var last = -1
		var rotor = -1
		var jump = -1
		var wait = 0.
		var start = h.total
		var z = 0.
		for f in 16000:
			var dt = 1. / 60.
			var step = course.index
			var tile = course.pieces[step]
			course.update_objects(dt)
			var relative = p.position - tile.at
			z = relative.dot(tile.fwd)
			var x = relative.dot(tile.right)
			var aim = 0.
			p.down = false
			var forward = 1.
			if tile.kind == "T":
				# Z component of the return link centres the corner before turning.
				p.yaw = -PI * .5
				if z > 5.9:
					p.yaw = PI if tile.row % 2 == 0 else 0.
				x = relative.z
				aim = 0.
			elif tile.kind == "F":
				p.yaw = 0. if tile.row % 2 == 0 else PI
				x = 0.
			else:
				p.yaw = 0. if tile.row % 2 == 0 else PI
				if tile.kind in ["L", "R"]:
					aim = -1.36 if tile.kind == "L" else 1.36
				if tile.kind == "Z":
					aim = -1.35 if z < -1.63 else 1.35
					if z < -2.95 and x > -.9:
						forward = .63
					if z > -.5 and z < 1.6 and x < .85:
						forward = .63
				if tile.kind in ["B", "V"]:
					if z >= -3.28 and z < -2.5 and p.is_on_floor():
						p.jumping = true
					if tile.kind == "B" and z > .84 and z < 2.77:
						p.down = true
					if tile.kind == "V" and z > .84 and z < 1.6 and p.is_on_floor():
						p.jumping = true
				if tile.kind == "M":
					aim = 1.23 * sin((course.age + .19) * 1.78 + step * 2.087)
					if z < -4.46 and abs(aim - x) > .52:
						forward = 0.
				if tile.kind == "D":
					aim = 0.
				if tile.kind == "C" and absf(z) < 1.02:
					p.down = true
				if tile.kind in ["G", "J", "S", "H"] and step != jump:
					var at = {"G": 2.78, "J": -1.22, "S": -1.22, "H": -5.77}[tile.kind]
					if z >= at and p.is_on_floor():
						jump = step
						p.jumping = true
				if tile.kind == "P" and z >= -1.6 and z < -.94:
					var future = course.age * 1.78 + step * 2.087 + .58
					if absf(sin(future)) < .87:
						forward = 0.
				if tile.kind == "S" and z >= -2.8 and z < -2.0 and step != rotor:
					var ang = (
						(course.age * 1.78 + step * 2.087) * 1.12 + (-z / 3.55 + .045) * 1.9936
					)
					if absf(cos(ang)) < .997:
						forward = 0.
					else:
						rotor = step
				if (
					step + 1 < course.pieces.size()
					and course.pieces[step + 1].kind == "H"
					and z > 4.33
					and jump != step + 1
					and p.is_on_floor()
				):
					jump = step + 1
					p.jumping = true
			if tile.kind == "T":
				var vec = Vector2(clampf(7.98 - z, -1., 1.), clampf(-x * 3., -1., 1.))
				p.yaw = 0.
				p.move(dt, vec.normalized(), 3.55)
			else:
				p.move(
					dt, Vector2(clampf((aim - x) * 5., -1., 1.), -forward).limit_length(1.), 3.55
				)
			h.advance(dt)
			if f % 18 == 0:
				await physics_frame
			if g.jobs.dead > 0. or f == 15999:
				print(
					"FAIL run ",
					n,
					" ",
					step,
					" ",
					tile.kind,
					" rel ",
					relative,
					" along ",
					z,
					" xy ",
					x,
					" cause ",
					course.fail_reason
				)
				errors += 1
				break
			if not h.busy():
				break
		print(
			"route ",
			n,
			" time ",
			snappedf(h.timer, .1),
			" cash ",
			h.total,
			" bag ",
			g.jobs.bag.get("id", 0)
		)
		check(h.total == start, "early")
		if g.jobs.dead > 0.:
			for i in 152:
				g.jobs.step(1. / 60.)
			await physics_frame
		check(not g.jobs.bag.is_empty(), "route finished with loot")
		if not g.jobs.bag.is_empty():
			p.spawn(g.props.counter + Vector3.BACK * 1.32, 0.)
			g.jobs.key(KEY_E)
			check(
				(
					h.total > start
					and g.jobs.bag.is_empty()
					and not g.jobs.available(14 if casino else n)
				),
				"delivery"
			)
	print("END ROUTES ", errors)
	g.shutdown(errors)


func _start_casino(n: int) -> void:
	g.jobs.blocked.erase(14)
	p.spawn(g.club.rooms.DOOR, 0.)
	g.club.key(KEY_E)
	check(g.club.rooms.inside == 1, "door")
	p.spawn(g.club.rooms.VEL + Vector3(0, .1, -4.), 0.)
	g.club.key(KEY_E)
	check(h.busy() and h.run.id == 14, "ruby")
	h.run.layout = n
	g.life.step(.02, true)
