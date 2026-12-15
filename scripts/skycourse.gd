extends Node3D
# Each roof is a separate collision platform. Only the current run is instantiated.
const THEMES := [
	"Крыши Мирадора",
	"Лазерный резерв",
	"Маятники",
	"Роторы Грани",
	"Подъём Авроры",
	"Солнечные террасы",
	"Каскад лагуны",
	"Орбита",
	"Две высоты",
	"Синкопа",
	"Крановый путь"
]
const HINT := {
	"B": "Прыжок и сразу подкат",
	"V": "Двойной барьер",
	"Z": "Зигзаг   ·   Сначала слева, затем справа",
	"J": "Прыжок",
	"C": "Ctrl   Скольжение",
	"L": "Проход слева",
	"R": "Проход справа",
	"P": "Пропусти маятник",
	"S": "Перепрыгни ротор",
	"G": "Разрыв   ·   Прыгай у края",
	"M": "Подвижная секция",
	"D": "Пол обрушится",
	"H": "Ступень   ·   Прыжок",
	"T": "Перейди на соседнюю дорожку",
	"F": "К выходу"
}
const PATTERNS := [
	"JGLRCG",
	"MLCJRJ",
	"PDGPCJ",
	"SCSLJR",
	"HJHGCH",
	"HSJDPG",
	"MGDMJC",
	"PSMGRD",
	"GHLGMR",
	"JCSJCL",
	"MDPHRG"
]
const ROWS := [2, 2, 3, 3, 3, 3, 3, 3, 3, 2, 3]
var limit := 0.
var pieces: Array[Dictionary] = []
var index := 0
var age := 0.
var previous := 0.
var world
var deck: Node3D
var person
var theme := 0
var layout := 0
var active := false
var finish_at: Vector3
var last_pad := -1
var fail_reason := ""
var anchor: Vector3


func add_floor(root3: Node3D, width: float, length: float) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 16
	body.collision_mask = 0
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Keep collider transforms rigid even on the short and narrow meshes.
	var dims := root3.scale.abs()
	body.scale = Vector3.ONE / dims
	box.size = Vector3(width * dims.x, .42, length * dims.z)
	shell.shape = box
	shell.position.y = -.21
	body.add_child(shell)
	root3.add_child(body)


func start(game, job: Dictionary) -> void:
	clear()
	world = game
	person = game.person
	theme = int(job.get("theme", int(job.id) - 1))
	layout = job.get("layout", 0)
	index = 0
	age = 0.
	previous = 0.
	fail_reason = ""
	active = true
	deck = Node3D.new()
	add_child(deck)
	var site: Vector3 = job.plinth.position
	var rows: int = ROWS[theme] + int(game.jobs.rarity == 2)
	limit = rows * 21.85 + 2.7
	anchor = Vector3(clampf(site.x - rows * 3.6, -55., 3.), 60., clampf(site.z + 30., -21., 71.))
	var h := 0.
	for r in rows:
		var sign_: float = 1. if r % 2 == 0 else -1.
		var yaw := 0. if sign_ > 0 else PI
		var pattern: String = "SMCDPJ" if r >= ROWS[theme] else PATTERNS[theme]
		for j in 6:
			var num := (j + r * 5) % 6
			var kind := pattern[num]
			if r % 2 and kind in ["L", "R"]:
				kind = "L" if kind == "R" else "R"
			if r > 1 and j == 4:
				kind = ["G", "L", "P", "R", "S", "C"][(r + theme) % 6]
			if j == 2:
				kind = "Z"
			if j == 4 and (r + theme) % 2 == 0:
				kind = "M"
			if r == 0 and j == 5 and kind == "H":
				kind = "G"
			if layout > 0:
				kind = ["JZMLCP", "PMZSGC", "CJZPSG"][layout - 1][(j + r * 2) % 6]
			if j == 3 and kind not in ["H", "M"]:
				kind = "B" if (r + theme + layout) % 2 == 0 else "V"
			elif j == 1 and kind in ["J", "L", "R"]:
				kind = "V"
			if j > 0 and kind == "M" and pieces.back().kind in ["M", "G"]:
				kind = "V"
			var dz := (-5. - 10. * j) if sign_ > 0 else (-55. + 10. * j)
			var origin := anchor + Vector3(r * 8, h, dz)
			var span: Node3D = world.props.make("Runway" + str(theme), deck, origin)
			span.rotation.y = yaw
			var length := 10.
			if kind == "H" and j > 0 and pieces.back().kind == "G":
				kind = "J"
			if kind == "G":
				length = 7.8
				span.position += span.basis.z * 1.10
				span.scale.z = length * .1
			if kind == "M":
				span.scale.x = .38
			if kind == "H":
				h += .5
				span.position.y += .5
			add_floor(span, 4., 10.)
			var obj: Node3D
			if kind in ["J", "L", "R", "C", "P", "S"]:
				var model: String = {
					"J": "Vault",
					"L": "Block",
					"R": "Block",
					"C": "Duck",
					"P": "Pendulum",
					"S": "Spinner"
				}[kind]
				obj = world.props.make(model, deck, origin)
				obj.rotation.y = yaw
				if kind == "S":
					obj.scale.x = .84
				if kind == "J":
					obj.scale.y = 1.63
				if kind in ["L", "R"]:
					obj.position += span.basis.x * (.37 if kind == "L" else -.37)
			if kind in ["V", "B"]:
				for k in 2:
					var second: bool = k == 1 and kind == "B"
					var ledge: Vector3 = origin + span.basis.z * (2.06 if k == 0 else -2.06)
					var part: Node3D = world.props.make("Duck" if second else "Vault", deck, ledge)
					part.rotation.y = yaw
					if not second:
						part.scale.y = 1.61
					var cue: Node3D = world.props.arrow(
						deck, ledge + span.basis.z * 1.19 + Vector3.UP * .064, yaw
					)
					cue.scale = Vector3(1., .9, .45)
			if kind == "Z":
				for sign_side in [1., -1.]:
					var place: Vector3 = (
						origin
						+ span.basis.x * (.52 * sign_side)
						+ span.basis.z * (2.15 * sign_side)
					)
					var post: Node3D = world.props.make("Block", deck, place)
					post.rotation.y = yaw
					post.scale.x = 1.08
			if kind in ["J", "H", "G", "S", "C"]:
				var offset: float = {"J": 1.2, "H": 5.68, "G": -2.69, "S": 1.19, "C": 1.13}[kind]
				var landing := origin + span.basis.z.normalized() * offset + Vector3.UP * .064
				var marker: Node3D = world.props.arrow(deck, landing, yaw)
				marker.scale = Vector3(1.34, .9, .58)
			var center := origin + Vector3.UP * (.5 if kind == "H" else 0.)
			pieces.append(
				{
					kind = kind,
					at = center,
					fwd = -span.basis.z.normalized(),
					right = span.basis.x.normalized(),
					span = span,
					obj = obj,
					start = -1.,
					row = r
				}
			)
		var at := anchor + Vector3(r * 8, h, -62. if r % 2 == 0 else 2.)
		var end: bool = r == rows - 1
		var turn: Node3D = world.props.make(
			"Launch" if end else "Link" + str(theme), deck, at if end else at + Vector3.RIGHT * 4
		)
		if not end:
			turn.rotation.y = -PI * .5
			turn.scale.z = 1.2
		else:
			turn.rotation.y = yaw
		add_floor(turn, 4., 4. if end else 10.)
		pieces.append(
			{
				kind = "F" if end else "T",
				at = at,
				fwd = Vector3.RIGHT,
				right = Vector3.BACK,
				span = turn,
				obj = null,
				start = -1.,
				row = r
			}
		)
		if not end:
			for k in [0, 4, 8]:
				var arrow = world.props.arrow(
					deck, at + Vector3(k, .06, 0), -PI * .5 if k < 8 else yaw + PI
				)
		finish_at = at
	var start_pad: Node3D = world.props.make("Runway" + str(theme), deck, anchor + Vector3.BACK * 5)
	add_floor(start_pad, 4., 10.)
	person.course = true
	person.platform_floor_layers = 0
	person.spawn(anchor + Vector3(0, .1, 2.4), 0.)
	person.pitch = -.46
	person.stamina = 100.
	update_objects(0.)


func update_objects(dt: float) -> void:
	if not active:
		return
	age += dt
	for i in pieces.size():
		var p := pieces[i]
		var phase := age * 1.78 + i * 2.087
		match p.kind:
			"M":
				p.span.position = p.at + p.right * (sin(phase) * 1.23)
			"P":
				var a: float = sin(phase) * .58
				p.obj.rotation.z = a
				p.obj.position = p.at + Vector3.UP * 4.16 - p.obj.basis.y * 4.16
			"S":
				p.obj.rotation.y = phase * 1.12
			"D":
				if p.start >= 0.:
					var cut: float = maxf(0., age - p.start - 2.78)
					p.span.position.y = p.at.y - minf(12., cut * cut * 7.)


func guide() -> String:
	if index >= pieces.size():
		return ""
	var p := pieces[index]
	var d: Vector3 = person.position - p.at
	var along: float = d.dot(p.fwd)
	var remain: float = (
		3.55 - along if p.kind == "G" else -4.85 - along if p.kind == "H" else -along
	)
	if p.kind == "B":
		return "Барьер    /    Прыжок, затем подкат" if along < 0. else "Ctrl    Под низкой балкой"
	if p.kind == "V":
		return "Два барьера    /    Прыгай дважды"
	if p.kind == "Z":
		return "Зигзаг   ·   Обойди слева" if along < -1.7 else "Зигзаг   ·   Сместись вправо"
	if p.kind == "M":
		return "Держись в центре подвижной плиты"
	if p.kind == "D" and p.start >= 0.:
		return "Беги!  Пол обрушится через %.1f с" % maxf(0., 2.78 + p.start - age)
	if p.kind == "T":
		return "Поворот    ·    Следуй за стрелками"
	if remain < -.5 and index + 1 < pieces.size():
		var next: Dictionary = pieces[index + 1]
		if next.kind == "H":
			return "Ступень   ·   Прыжок перед стыком"
		return HINT[next.kind]
	if p.kind in ["J", "S", "G"]:
		return HINT[p.kind] + "   ·   Ориентир на полу"

	return "%s    ·    %.1f м" % [HINT[p.kind], maxf(0., remain)]


func evaluate() -> int:
	if not active:
		return 0
	var p := pieces[index]
	var rel: Vector3 = person.position - p.at
	var x: float = rel.dot(p.right)
	var z: float = rel.dot(p.fwd)
	var y: float = rel.y
	if world.heist.timer >= limit:
		fail_reason = "Время истекло"
		return -1
	if y < -1.05:
		fail_reason = "Срыв с крыши"
		return -1
	if p.kind == "F":
		if rel.length() < 1.81:
			return 1
		return 0
	if p.kind == "T":
		if z > 6.05:
			index += 1
			if absf(angle_difference(person.yaw, pi_target(p.row))) < .035:
				person.yaw = pi_target(p.row + 1)
		return 0
	if absf(x) > 2.49 and z > -4.6:
		fail_reason = "За краем маршрута"
		return -1
	var hit := false
	match p.kind:
		"Z":
			hit = (absf(z + 2.15) < .44 and x > -1.01) or (absf(z - 2.15) < .44 and x < 1.01)
		"M":
			var center: float = (p.span.position - p.at).dot(p.right)
			if absf(z) < 4.4 and absf(x - center) > .88 and y < .18:
				fail_reason = "Срыв с подвижной платформы"
				return -1
		"B", "V":
			hit = absf(z + 2.06) < .34 and y < .776
			if absf(z - 2.06) < .34:
				hit = y < .776 if p.kind == "V" else not person.crouched or y > .16
		"J":
			hit = absf(z) < .34 and y < .79
		"C":
			hit = absf(z) < .33 and (not person.crouched or y > .16)
		"L":
			hit = absf(z) < .44 and x > -1.085
		"R":
			hit = absf(z) < .44 and x < 1.085
		"D":
			if z >= -4.9 and p.start < 0.:
				p.start = age
		"P":
			var center: Vector3 = p.obj.to_global(Vector3(0, .92, 0))
			hit = (
				Vector2(center.x - person.position.x, center.z - person.position.z).length() < .96
				and y < 1.6
			)
		"S":
			var local: Vector3 = p.obj.to_local(person.position)
			hit = absf(local.z) < .235 and absf(local.x) < 2.25 and y < .54
	if hit:
		fail_reason = "Касание препятствия"
		return -1
	if z > 4.94:
		index += 1
		return 2
	return 0


func pi_target(row: int) -> float:
	return 0. if row % 2 == 0 else PI


func clear() -> void:
	active = false
	pieces.clear()
	if person != null:
		person.course = false
		person.platform_floor_layers = 0xffffffff
	if is_instance_valid(deck):
		remove_child(deck)
		deck.queue_free()
		deck = null
