extends Node3D
# Cinematic arcade combat. Slots from the old profile are kept as entitlements.
const MODELS := ["Riva", "Corsa", "Sierra"]
const NAMES := ["Пистолет Riva", "ПП Corsa", "Автомат Sierra"]
const DESC := ["Одиночный   •   12 патронов", "Серия   •   24 патрона", "Авто   •   30 патронов"]
const PRICE := [0, 3700, 7650]
const CAPACITY := [12, 24, 30]
const COOLDOWN := [.24, .104, .136]
const RELOAD := [1.05, 1.38, 1.66]
var g
var db: ConfigFile
var selected := 0
var armed := false
var active := false
var crew: Array[Dictionary] = []
var police: Array[Dictionary] = []
var models: Array[Node3D] = []
var shots: Array[Dictionary] = []
var age := 0.
var delay := 0.
var timer := 95.
var provoke := 0.
var incident := false
var auto_cast := false
var flash := 0.
var elapsed := 0.
var grazed := 0.
var cue: Array = []
var pivot := Node3D.new()
var ammo := [12, 24, 30]
var loading := 0.
var kick := 0.
var clicked := false
var series := 0
var heat := 0.
var last_chase := -1
var hand: Skeleton3D
var right_hand := -1
var hit_time := 0.
var signal_time := 0.
var fired := 0
var replies := 0


func setup(world) -> void:
	g = world
	db = g.heist.profile
	restore_inventory(db)
	setup_actors()


func restore_inventory(profile: ConfigFile) -> void:
	db = profile
	selected = clampi(db.get_value("street", "current", db.get_value("noir", "relic", 0)), 0, 2)
	for i in [1, 2]:
		if db.get_value("noir", "relic" + str(i), false):
			db.set_value("street", "slot" + str(i), true)
	if not owned(selected):
		selected = 0


func setup_actors() -> void:
	add_child(pivot)
	hand = g.person.body.find_children("*", "Skeleton3D", true, false)[0]
	right_hand = hand.find_bone("mixamorig_RightHand")
	var stance := preload("res://scripts/hero_pose.gd").new()
	stance.combat = self
	hand.add_child(stance)
	for i in 3:
		var model: Node3D = g.pit.part(MODELS[i], pivot, Vector3.ZERO)
		model.rotation.y = PI * .5
		models.append(model)
		var a: Dictionary = g.life.actors.actor([9, 8, 2][i], Vector3.ZERO, 1.08)
		a.m.hide()
		a.id = 100 + i
		g.pit.part("Carmine", a.j[0], Vector3(0, .347, 0))
		prepare(a, false, i)
		crew.append(a)
	for a in g.life.chase.cops + g.impact.watch + g.routine.dismounted:
		prepare(a, true, 0)
		police.append(a)
	for i in 22:
		var node := MeshInstance3D.new()
		node.mesh = BoxMesh.new()
		var pigment := StandardMaterial3D.new()
		pigment.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pigment.albedo_color = Color("ff8561") if i < 13 else Color("fff1a3")
		node.material_override = pigment
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.hide()
		shots.append({m = node, enemy = i < 13, life = 0.})
	for i in 4:
		var sound := AudioStreamPlayer.new()
		add_child(sound)
		sound.stream = load("res://assets/audio/noir%d.wav" % i)
		sound.volume_db = -10.
		sound.max_polyphony = 5
		cue.append(sound)
	pivot.hide()


func prepare(a: Dictionary, cop: bool, kind: int) -> void:
	a.cop = cop
	a.out = false
	a.hp = 100 if cop else 0
	a.chill = 0.
	a.recovery = 0.
	a.delay = 1.2 + randf()
	a.mark = g.pit.part(MODELS[kind], a.m, Vector3(.32, 1.16, .5))
	a.mark.rotation.y = -PI * .5
	a.mark.hide()


func owned(i: int) -> bool:
	return i == 0 or db.get_value("street", "slot" + str(i), false)


func safe() -> bool:
	var player: Vector3 = g.person.position
	return (
		g.mode != g.Mode.WALK
		or g.jobs.busy()
		or g.heist.busy()
		or g.transit.busy()
		or g.life.demo
		or g.club.water.riding >= 0
		or g.club.rooms.inside > 0
		or player.y > 14.2
		or (player.x < -80. and player.z > -13. and player.z < 38.)
		or g.estate.home_here() >= 0
		or g.events.timer > 0.
	)


func trigger(down: bool) -> void:
	auto_cast = down and armed and not g.motor.driving
	clicked = auto_cast
	if not armed:
		series = 0


func stand(a: Dictionary) -> void:
	a.out = false
	a.recovery = 0.
	a.hp = 100
	a.delay = 1.2 + randf()
	a.chill = 0.
	a.m.rotation.z = 0.
	a.mark.hide()


func end_crew() -> void:
	active = false
	for a in crew:
		a.m.hide()
		a.hp = 0
		a.out = false
		a.recovery = 0.


func clear() -> void:
	if g == null:
		return
	end_crew()
	armed = false
	trigger(false)
	loading = 0.
	pivot.hide()
	g.person.shoulder = false
	for a in police:
		if a.out:
			stand(a)
		a.mark.hide()
	for ball in shots:
		ball.m.hide()
		ball.life = 0.
	heat = 0.
	hit_time = 0.
	flash = 0.
	delay = 0.
	kick = 0.


func equip(i: int) -> void:
	if not owned(i):
		return
	selected = i
	series = 0
	db.set_value("street", "current", i)
	g.jobs.save()
	trigger(false)
	loading = 0.
	armed = not safe() and not g.motor.driving


func reload_slot() -> void:
	if loading > 0. or ammo[selected] == CAPACITY[selected]:
		return
	loading = RELOAD[selected]
	series = 0
	cue[3].play()


func key(k: Key) -> bool:
	if (
		g.mode != g.Mode.WALK
		or g.motor.driving
		or g.jobs.busy()
		or g.heist.busy()
		or g.transit.busy()
		or g.club.water.riding >= 0
		or g.club.rooms.inside > 0
	):
		return false
	if k == KEY_R and armed:
		reload_slot()
		return true
	if k not in [KEY_B, KEY_N]:
		return false
	if safe():
		g.jobs.toast("Оружие доступно на улицах города")
		return true
	if k == KEY_B:
		armed = not armed
		trigger(false)
		loading = 0.
	else:
		for i in range(1, 4):
			var index := (selected + i) % 3
			if owned(index):
				equip(index)
				break
	return true


func begin(count: int) -> void:
	var net = g.life.streets
	var p: Vector3 = g.person.position
	var front: Vector3 = -g.cam.basis.z
	front.y = 0.
	front = front.normalized()
	if front.length_squared() < .3:
		front = Vector3.FORWARD
	var taken: Array[Vector3] = []
	end_crew()
	for i in count:
		var a := crew[i]
		var best := Vector3.ZERO
		var score := INF
		for j in 17:
			var delta: float = (
				(float(i) - .5 * (count - 1)) * .68 + j * .477 * (-1. if j % 2 == 1 else 1.)
			)
			var trial: Vector3 = p + front.rotated(Vector3.UP, delta) * (10. + i * 1.6)
			var hit: Vector3 = net.at(net.nearest(trial))
			var dist: float = p.distance_to(hit)
			if dist < 6. or dist > 21. or absf(hit.y - p.y) > 2.1:
				continue
			var cost: float = j + absf(dist - 11.)
			for prev in taken:
				if prev.distance_to(hit) < 2.8:
					cost += 42.
			if not g.motor.ray(p + Vector3.UP, hit + Vector3.UP).is_empty():
				cost += 30.
			if net.on_road.has(net.cell_at(hit)):
				cost += 3.
			if cost < score:
				best = hit
				score = cost
		if score > 36.:
			continue
		taken.append(best)
		a.m.position = best
		a.m.rotation = Vector3.ZERO
		a.m.show()
		a.hp = 80 + i * 14
		a.tick = 0.
		a.delay = 1.95 + i * .78
		a.pulse = 0.
		a.chill = 0.
		a.moving = false
		g.life.actors.face(a, p, 1.)
	active = not taken.is_empty()
	if not active:
		timer = 6.
		return
	elapsed = 0.
	timer = 102.
	armed = true
	g.sound.fx("thud", -14.)
	g.jobs.toast("Мафия Кармин    •    На тебя объявлена охота", 3.)


func can_play(a: Dictionary) -> bool:
	return a.m.visible and a.hp > 0 and not a.out and not a.get("down", false)


func target() -> Dictionary:
	var best: Dictionary = {}
	var rating := .989
	for a in crew + police:
		if not can_play(a):
			continue
		var p: Vector3 = a.m.position + Vector3.UP
		if p.distance_to(g.person.position) > 35.:
			continue
		var score: float = -g.cam.basis.z.dot(g.cam.position.direction_to(p))
		if score > rating and g.motor.ray(pivot.position, p).is_empty():
			best = a
			rating = score
	return best


func streak_fx(at: Vector3, end: Vector3, other: bool) -> void:
	var v := end - at
	if v.length_squared() < .001:
		return
	for s in shots:
		if s.enemy != other or s.life > 0.:
			continue
		var node: MeshInstance3D = s.m
		node.position = at.lerp(end, .48)
		node.scale = Vector3.ONE
		node.look_at(end, Vector3.UP if absf(v.normalized().y) < .99 else Vector3.RIGHT)
		node.scale = Vector3(.021, .021, v.length() * .78)
		s.life = .066
		node.show()
		return


func cast() -> void:
	if delay > 0. or loading > 0. or not armed or g.motor.driving or safe():
		return
	if ammo[selected] <= 0:
		reload_slot()
		return
	fired += 1
	ammo[selected] -= 1
	delay = COOLDOWN[selected]
	kick = .115
	var picked := target()
	var to: Vector3 = g.cam.position - g.cam.basis.z * 30.
	if not picked.is_empty():
		to = picked.m.position + Vector3.UP
	var hit: Dictionary = g.motor.ray(pivot.position, to)
	streak_fx(pivot.position, hit.position if hit else to, false)
	cue[selected].play()
	if not picked.is_empty() and not hit:
		hit_time = .128
		picked.hp = maxi(0, picked.hp - [34, 17, 28][selected])
		picked.chill = .17
		if picked.cop and heat <= 0.:
			g.wanted.alert(4700)
			heat = 4.
		if picked.hp <= 0:
			picked.out = true
			picked.moving = false
			picked.recovery = 8. if picked.cop else 2.
			picked.mark.hide()
	if g.wanted.level == 0:
		g.wanted.alert(0)
		g.impact.worry = 0.
	if ammo[selected] == 0:
		reload_slot()


func opponent(a: Dictionary, dt: float) -> void:
	var cop: bool = a.cop
	if a.out:
		a.recovery -= dt
		var total := 8. if cop else 2.
		a.m.rotation.z = (
			1.48 * smoothstep(0., .32, total - a.recovery) * smoothstep(0., .46, a.recovery)
		)
		if a.recovery <= 0.:
			if cop:
				stand(a)
			else:
				a.m.hide()
				a.out = false
		return
	var attack: bool = not cop or g.life.chase.on and (heat > 0. or g.wanted.level >= 3 or armed)
	a.mark.visible = can_play(a) and attack
	if not a.mark.visible:
		return
	a.chill = maxf(0., a.chill - dt)
	a.mark.position.y = 1.16 + .044 * sin(age * 4. + a.id)
	var d: float = a.m.position.distance_to(g.person.position)
	if (
		d > 19.
		or not g.motor.ray(a.m.position + Vector3.UP, g.person.position + Vector3.UP).is_empty()
	):
		return
	a.delay -= dt
	g.life.actors.face(a, g.person.position, dt)
	a.j[7].rotation.x = -1.38 + a.chill
	a.j[8].rotation.x = -.19
	if a.delay > 0. or a.chill > 0.:
		return
	a.delay = (2.65 if cop else 2.26) + randf_range(-.17, .49)
	if cop and g.life.chase.grace > 0.:
		a.delay = .38 + randf() * .81
		return
	var p: Vector3 = g.person.position + Vector3.UP * (.67 if g.person.crouched else .94)
	var miss: bool = (
		randf() < (.62 if g.person.slide > 0. else .34 if g.person.velocity.length() > 3. else .13)
	)
	streak_fx(a.mark.global_position, p + g.cam.basis.x * (1.3 if miss else 0.), true)
	replies += 1
	if signal_time <= 0.:
		cue[0].play()
		signal_time = .09
	if miss:
		return
	if g.motor.driving:
		g.tuning.hit(4.5)
		return
	g.person.health = maxf(0., g.person.health - (8. if cop else 14.))
	g.estate.recover()
	flash = .32
	if g.person.health <= 0.:
		g.jobs.fail("Перестрелка с полицией" if cop else "Тебя настигла мафия Кармин")


func present() -> void:
	pivot.visible = armed and not g.motor.driving and not g.jobs.busy() and not g.person.fallen
	g.person.shoulder = pivot.visible
	if not pivot.visible:
		return
	for i in 3:
		models[i].visible = i == selected
	var bounce := maxf(0., kick / .115)
	var phase := sin(PI * loading / RELOAD[selected])
	if not g.person.body.visible:
		pivot.global_position = g.cam.to_global(Vector3(.26, -.21, -.51))
		pivot.scale = Vector3.ONE * .66
	else:
		pivot.scale = Vector3.ONE
		pivot.global_position = hand.global_transform * hand.get_bone_global_pose(right_hand).origin
	pivot.rotation = g.cam.rotation
	pivot.rotate_object_local(Vector3.RIGHT, bounce * .21 - phase * .64)
	pivot.rotate_object_local(Vector3.FORWARD, phase * .55)


func step(dt: float) -> void:
	if g == null:
		return
	age += dt
	delay = maxf(0., delay - dt)
	flash = maxf(0., flash - dt)
	kick = maxf(0., kick - dt)
	heat = maxf(0., heat - dt)
	hit_time = maxf(0., hit_time - dt)
	signal_time = maxf(0., signal_time - dt)
	for s in shots:
		if s.life <= 0.:
			continue
		s.life -= dt
		if s.life <= 0.:
			s.m.hide()
	if last_chase != g.life.chase.chase_id:
		last_chase = g.life.chase.chase_id
		for a in police:
			if not a.out:
				stand(a)
	if safe():
		if armed or active or pivot.visible:
			clear()
		for a in police:
			a.mark.hide()
			if a.out:
				stand(a)
		return
	if g.motor.driving:
		pivot.hide()
		g.person.shoulder = false
		trigger(false)
		armed = false
		loading = 0.
	if loading > 0.:
		loading = maxf(0., loading - dt)
		if loading <= 0.:
			ammo[selected] = CAPACITY[selected]
	if not active:
		timer -= dt
		if g.jobs.bag.is_empty():
			incident = false
		elif not incident:
			timer = minf(timer, 3.8)
			incident = true
		if provoke > 0.:
			timer = minf(timer, 7.)
			provoke = 0.
		if timer <= 0. and not g.motor.driving:
			begin(3 if g.jobs.rarity == 2 or g.jobs.level() >= 4 else 2)
	if armed:
		present()
		if clicked and selected == 1:
			series = 3
		if (
			Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			and (clicked or series > 0 or auto_cast and selected == 2)
		):
			var before := fired
			cast()
			if fired != before:
				series = maxi(0, series - 1)
		clicked = false
	for a in police:
		opponent(a, dt)
		if g.jobs.busy():
			return
	if not active:
		return
	elapsed += dt
	var nearest := 1000.
	var p: Vector3 = g.person.position
	var survivors := 0
	var falling := false
	for a in crew:
		if a.out:
			opponent(a, dt)
			falling = true
			continue
		if not can_play(a):
			continue
		survivors += 1
		var at: Vector3 = a.m.position
		var d := at.distance_to(p)
		nearest = minf(nearest, d)
		a.tick -= dt
		if d > 9.2 or not g.motor.ray(at + Vector3.UP, p + Vector3.UP).is_empty():
			if a.tick <= 0.:
				g.life.actors.route(a, g.life.streets.walk(at, p))
				a.tick = .61
			g.life.actors.advance(a, 3.52, dt)
		else:
			a.moving = false
			g.life.actors.face(a, p, 1.)
		g.life.actors.animate(a, dt, age, g.cam)
		a.m.rotation.x = -a.chill * 1.9
		opponent(a, dt)
		if g.jobs.busy():
			return
	if survivors == 0 and falling:
		return
	if nearest > 38. or elapsed > 57.:
		end_crew()
		g.jobs.toast("Мафия отступила", 2.4)


func draw(ui) -> void:
	if g == null or g.jobs.busy() or (not armed and not active and not g.life.chase.on):
		return
	var size_: Vector2 = ui.size
	if flash > .0:
		ui.draw_rect(Rect2(Vector2.ZERO, size_), Color(1., .04, .2, flash * .55))
	var picked := target() if pivot.visible else {}
	var labels: Array[Vector2] = []
	for a in crew + police:
		if not can_play(a) or not a.mark.visible:
			continue
		var p: Vector3 = a.m.position + Vector3.UP * 2.15
		if not g.cam.is_position_in_frustum(p) or p.distance_to(g.cam.position) > 26.:
			continue
		var pos: Vector2 = g.cam.unproject_position(p)
		for row in 4:
			var busy := false
			for other in labels:
				if absf(pos.x - other.x) < 95. and absf(pos.y - other.y) < 32.:
					busy = true
					break
			if not busy:
				break
			pos.y -= 33.
		if pos.y < 54.:
			continue
		labels.append(pos)
		var tint: Color = Color("89ccff") if a.cop else ui.RED
		ui.panel(Rect2(pos.x - 46, pos.y - 26, 92, 29), 9, Color("0c1721da"))
		ui.mid("ПОЛИЦИЯ" if a.cop else "КАРМИН", pos.x, pos.y - 9, 13, tint)
		ui.bar(pos.x - 37, pos.y - 5, 74, a.hp / 100., tint, 4.)
	if not pivot.visible:
		return
	var center := size_ * .5
	var cross := Color.WHITE if picked.is_empty() else Color("ffaf61")
	ui.draw_circle(center, 2., cross)
	for i in 4:
		var v := Vector2.from_angle(PI * i * .5 + (.785 if hit_time > 0. else 0.))
		var offset := 6. + kick * 43.
		ui.draw_line(center + v * offset, center + v * (offset + 6.), cross, 2., true)
	var posx := size_.x - 332.
	var y := size_.y - 149.
	ui.panel(Rect2(posx, y, 297., 112.), 16)
	ui.txt(NAMES[selected], posx + 16, y + 33, 19, ui.MINT)
	ui.txt("%02d / %02d" % [ammo[selected], CAPACITY[selected]], posx + 187, y + 33, 21, ui.MILK)
	ui.bar(
		posx + 16,
		y + 48,
		265,
		(
			1. - loading / RELOAD[selected]
			if loading > 0.
			else float(ammo[selected]) / CAPACITY[selected]
		),
		ui.SUN if loading > 0. else ui.MINT,
		5.
	)
	ui.txt(
		"Перезарядка…" if loading > 0. else "ЛКМ   Огонь      R   Перезарядка",
		posx + 16,
		y + 78,
		15,
		ui.MILK
	)
	ui.txt("N   Сменить       B   Убрать", posx + 16, y + 99, 14, ui.GRAY)
