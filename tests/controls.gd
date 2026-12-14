extends SceneTree
var g
var fails := 0
var folder := ""


func _initialize():
	run.call_deferred()


func frames(n):
	for i in n:
		await process_frame


func check(ok, msg):
	if not ok:
		print("FAIL ", msg)
		fails += 1


func key(k, down = true):
	var ev = InputEventKey.new()
	ev.pressed = down
	ev.keycode = k
	ev.physical_keycode = k
	Input.parse_input_event(ev)


func press(k):
	key(k)
	await frames(2)
	key(k, false)
	await frames(1)


func mouse(down):
	var ev = InputEventMouseButton.new()
	ev.pressed = down
	ev.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(ev)


func snap(id):
	if folder == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/" + id + ".png")


func run():
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			folder = s.substr(6) + "/controls"
			DirAccess.make_dir_recursive_absolute(folder)
	g = load("res://scenes/main.tscn").instantiate()
	g.use_profile = false
	root.add_child(g)
	await frames(4)
	var p = g.person
	var u = g.phone
	var m = g.motor
	var r = g.rivals
	var j = g.jobs
	var c = g.cam
	var a = p.body.get_meta("motion")
	g.enter_menu()
	u.open("main")
	await frames(18)
	await snap("intro")
	await press(KEY_ENTER)
	var pos = p.position
	for k in [
		KEY_1,
		KEY_2,
		KEY_3,
		KEY_9,
		KEY_0,
		KEY_F2,
		KEY_F3,
		KEY_F4,
		KEY_F5,
		KEY_F6,
		KEY_HOME,
		KEY_F,
		KEY_ENTER,
		KEY_LEFT,
		KEY_RIGHT,
		KEY_T,
		KEY_Y,
		KEY_R
	]:
		await press(k)
		check(
			(
				g.mode == 1
				and p.position.distance_to(pos) < .36
				and not g.life.demo
				and g.wanted.level == 1
			),
			"mode " + str(k)
		)
	await press(KEY_ESCAPE)
	check(u.page == "phone", "escape opens phone")
	u.command("menu")
	await frames(9)
	await snap("pause")
	u.command("dismiss")
	p.spawn(Vector3(-103, .15, 7.21), 0.)
	await press(KEY_E)
	check(u.page == "map" and g.mode == 1, "map no freecam")
	u.close()
	u.open("phone")
	u.command("arsenal")
	await frames(14)
	await snap("arsenal")
	u.command(":row2")
	u.command(":loadout")
	check(u.page == "market" and u.catalog.picked.market == 4, "arsenal link")
	u.command(":equip2")
	check(not r.owned(2), "locked remotely")
	u.close()
	g.heist.total = 160000
	for i in 3:
		p.spawn(m.points[i + 3], 0.)
		await press(KEY_P)
		await press(KEY_P)
		check(p.position.distance_to(m.property_spawns[i]) < .7, "door in " + str(i))
		await press(KEY_P)
		check(p.position.distance_to(m.points[i + 3]) < 1.6, "door out " + str(i))
		pos = p.position
		u.open("home")
		u.command("house" + str(i))
		check(p.position.distance_to(pos) < .01, "GPS no teleport")
	p.spawn(g.club.rooms.MARK + Vector3.BACK * 2.35, 0.)
	await frames(7)
	print("INFO market camera ", p.camera_reach, " body ", p.body.visible)
	await snap("shop")
	p.first_person = true
	p.pitch = .056
	await frames(7)
	await snap("dealer")
	p.first_person = false
	await press(KEY_E)
	check(u.page == "market", "dealer")
	for slot in [2, 3, 4]:
		u.command(":row" + str(slot))
		await frames(13)
		await snap("market" + str(slot))
		if slot > 2:
			for n in 2:
				u.command(":equip" + str(slot - 2))
	check(r.owned(1) and r.owned(2), "inventory")
	u.open("arsenal")
	u.command(":row1")
	u.command(":loadout")
	check(u.page == "" and r.selected == 1 and not r.armed, "select on base")
	u.open("arsenal")
	u.command("gear")
	u.command("back")
	check(u.page == "arsenal", "gear back")
	u.command(":row2")
	u.command(":loadout")
	u.close()
	g.home_base()
	r.provoke = 0.
	p.spawn(Vector3(-103, .16, 15.87), 0.)
	await frames(5)
	key(KEY_CTRL)
	await frames(10)
	check(p.crouched and a.assigned_animation == "crouch_hold", "hold")
	key(KEY_W)
	var lo = 100.
	var hi = -100.
	var rig = p.body.find_children("*", "Skeleton3D", true, false)[0]
	for i in 42:
		await process_frame
		var f = rig.get_bone_global_pose(3).origin.z
		if i >= 6:
			lo = minf(lo, f)
			hi = maxf(hi, f)
		if i in [8, 12, 16, 20, 24, 28]:
			c.position = p.position + Vector3(2.83, 1.08, -.36)
			c.look_at(p.position + Vector3.UP * .74)
			c.fov = 43.
			await snap("low" + str(i))
	print("INFO stride ", hi - lo, " ", a.assigned_animation, " ", p.position)
	check(hi - lo > .1 and p.crouched and a.assigned_animation == "sneak", "sneak loop")
	key(KEY_W, false)
	await frames(9)
	check(a.assigned_animation == "crouch_hold", "stop")
	key(KEY_CTRL, false)
	await frames(7)
	check(not p.crouched and a.assigned_animation == "idle", "stand")
	key(KEY_W)
	await frames(10)
	key(KEY_CTRL)
	await frames(8)
	check(p.slide == 0. and a.assigned_animation == "sneak", "walk then Ctrl")
	key(KEY_CTRL, false)
	key(KEY_W, false)
	await frames(8)
	key(KEY_W)
	key(KEY_SHIFT)
	await frames(10)
	key(KEY_CTRL)
	await frames(4)
	check(p.slide > 0. and a.assigned_animation == "knee_slide", "run then Ctrl")
	key(KEY_CTRL, false)
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	await frames(25)
	g.home_base()
	g.island.set_clock(1)
	p.spawn(Vector3(-43, .135, 28.67), -PI * .5)
	p.pitch = -.062
	p.aim(c)
	await frames(4)
	await press(KEY_B)
	check(r.armed and r.pivot.visible, "armed")
	await press(KEY_N)
	check(r.selected == 0, "switch")
	await frames(5)
	await snap("pistol")
	mouse(true)
	await frames(11)
	mouse(false)
	check(r.ammo[0] == 11, "single click")
	await press(KEY_R)
	check(r.loading > 0., "reload")
	await frames(33)
	check(r.ammo[0] == 12 and r.loading == 0., "reloaded")
	await press(KEY_N)
	mouse(true)
	await frames(13)
	mouse(false)
	check(r.ammo[1] == 21, "burst")
	await press(KEY_N)
	mouse(true)
	await frames(16)
	mouse(false)
	check(r.ammo[2] < 28, "auto")
	print(
		"INFO shots ",
		r.fired,
		" replies ",
		r.replies,
		" ",
		r.ammo,
		" HP ",
		p.health,
		" chase ",
		g.life.chase.on
	)
	check(g.life.chase.on, "police engaged")
	await snap("chase")
	g.dash.set_pin(Vector3.ZERO, "")
	g.active = false
	var cop = g.life.chase.cops[0]
	cop.m.position = p.position + Vector3(7, 0, 0)
	cop.m.show()
	cop.delay = .01
	g.life.chase.grace = 0.
	var old = r.replies
	r.opponent(cop, .02)
	r.flash = 0.
	check(r.replies > old, "cop responds")
	g.life.actors.face(cop, p.position, 1.)
	c.look_at(cop.m.position + Vector3.UP)
	r.present()
	await frames(1)
	await snap("police")
	for i in 6:
		if cop.out:
			break
		r.delay = 0.
		r.cast()
	check(cop.out and cop.hp == 0, "police hit")
	r.opponent(cop, 9.)
	check(not cop.out and cop.hp == 100, "police return")
	g.life.chase.reset()
	g.wanted.reset()
	r.clear()
	r.begin(2)
	r.present()
	for actor in g.life.crowd.residents:
		if actor.m.position.distance_to(p.position) < 5.:
			actor.m.hide()
	c.position = p.position + Vector3(.73, 1.51, 2.77)
	c.look_at(p.position + Vector3.UP * 1.04)
	await frames(6)
	await snap("side")
	p.first_person = true
	p.aim(c)
	r.present()
	await snap("fp")
	p.first_person = false
	p.camera_reach = 3.58
	for it in 18:
		p.aim(c)
	p.aim(c)
	r.present()
	for i in 19:
		r.step(.016)
	r.cast()
	await snap("mafia")
	r.clear()
	check(not r.pivot.visible and r.shots.all(func(x): return not x.m.visible), "cleanup")
	print("END STREET ", fails)
	g.shutdown(fails)
