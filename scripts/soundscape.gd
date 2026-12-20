extends Node
var g
var bank: Dictionary = {}
var layers: Dictionary = {}
var phrase := AudioStreamPlayer3D.new()
var sample := AudioStreamPlayer.new()
var feet := AudioStreamPlayer.new()
var freight := AudioStreamPlayer3D.new()
var passing: Array[AudioStreamPlayer3D] = []
var step_left := 0.
var last_floor := false
var next_bird := 12.
var last_horn := -12.
var voices := false
var beat := -1
var variations: Array[AudioStreamPlayer] = []
var next_sample := 0
var echo := AudioEffectReverb.new()
var indoor_bus := -1
var music_room := AudioStreamPlayer3D.new()
var turf: AudioStreamWAV
var tick := 0.
var silence := 0.


func setup(world) -> void:
	g = world
	var names := [
		"crash",
		"thud",
		"wood",
		"sole1",
		"sole2",
		"timber1",
		"timber2",
		"deck1",
		"deck2",
		"cash",
		"gull",
		"timber",
		"sole",
		"deck",
		"land",
		"knock",
		"horn",
		"storm"
	]
	var looping := [
		"swell",
		"avenue",
		"wind",
		"crater",
		"wheels",
		"rain",
		"rotor",
		"motor",
		"skid",
		"chase1",
		"chase2",
		"chase3"
	]
	for i in 12:
		names.append("phrase" + str(i))
	for k in names + looping:
		bank[k] = load("res://assets/audio/" + k + ".wav")
	for k in looping:
		var p := AudioStreamPlayer.new()
		p.stream = bank[k]
		p.volume_db = -65.
		layers[k] = p
		add_child(p)
	for p in [phrase, sample, feet, freight, music_room]:
		add_child(p)
	for i in 5:
		var effect := AudioStreamPlayer.new()
		add_child(effect)
		variations.append(effect)
	music_room.position = Vector3(-42., 1.61, 21.4)
	music_room.stream = preload("res://assets/Coastline.wav")
	music_room.max_distance = 9.4
	music_room.unit_size = 3.
	music_room.volume_db = -18.
	indoor_bus = AudioServer.bus_count
	AudioServer.add_bus(indoor_bus)
	AudioServer.set_bus_name(indoor_bus, "Caldera")
	echo.wet = 0.
	echo.dry = 1.
	echo.room_size = .82
	echo.damping = .58
	AudioServer.add_bus_effect(indoor_bus, echo)
	for p in [feet, phrase, sample]:
		p.bus = "Caldera"
	for effect in variations:
		effect.bus = "Caldera"
	turf = bank.sole.duplicate()
	# Only filter raw PCM. Never rewrite a compressed stream's header.
	var buf := turf.data if turf.format == AudioStreamWAV.FORMAT_16_BITS else PackedByteArray()
	var prev := 0.
	for i in range(0, buf.size() - 1, 2):
		prev = lerpf(prev, float(buf.decode_s16(i)), .21)
		buf.encode_s16(i, roundi(clampf(prev * 1.6, -32767., 32767.)))
	if not buf.is_empty():
		turf.data = buf
	phrase.max_distance = 13.
	phrase.unit_size = 3.6
	phrase.volume_db = -10.
	freight.max_distance = 86.
	freight.unit_size = 14.
	freight.stream = bank.horn
	freight.volume_db = -8.
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.stream = bank.motor
		p.max_distance = 19.
		p.unit_size = 3.2
		p.volume_db = -17.
		add_child(p)
		passing.append(p)


func voice(id: int, pos: Vector3) -> void:
	if not voices or (silence > 0. and id >= 10):
		return
	phrase.position = pos + Vector3.UP * 1.35
	phrase.pitch_scale = [1.06, 1.04, 1.17, .92, .89, 1.03, 1.14, .98, .92, .95, 1.12, 1.04][id]
	phrase.stream = bank["phrase" + str(id)]
	phrase.play()
	silence = 3.8


func fx(id: String, db: float) -> void:
	var effect := variations[next_sample]
	next_sample = (next_sample + 1) % variations.size()
	effect.volume_db = db - 2.
	effect.pitch_scale = randf_range(.94, 1.04)
	effect.stream = bank[id]
	effect.play()


func mix_layer(id: String, target: float, dt: float) -> void:
	var p: AudioStreamPlayer = layers[id]
	p.volume_db = move_toward(p.volume_db, target, dt * 61.)
	if target > -55 and not p.playing:
		p.play()
	if target <= -55 and p.volume_db < -54 and p.playing:
		p.stop()


func step(dt: float) -> void:
	tick += dt
	if tick < .15:
		return
	silence -= dt
	var p = g.person
	var at: Vector3 = g.cam.position
	var edge: float = clampf(maxf((absf(at.x) - 41.) / 26., (absf(at.z) - 68.) / 32.), 0., 1.)
	var volcano := clampf(1. - Vector2(at.x + 103., at.z - 4.).length() / 39., 0., 1.)
	echo.wet = volcano * .37 if not g.island.outside else 0.
	if at.distance_squared_to(music_room.position) < 88. and not g.life.crowd.music.playing:
		if not music_room.playing:
			music_room.play()
	elif music_room.playing:
		music_room.stop()
	var weather = g.island
	var outside := 0. if weather.outside else -14.
	var tr = g.transit.rail
	var near: float = at.distance_to(tr.cars[1].position)
	var drive: bool = g.motor.driving
	var pursuit: bool = g.life.chase.on and g.mode == g.Mode.WALK and not g.jobs.busy()
	var level: int = g.wanted.level
	var urgent := mini(3, maxi(1, level - 2)) if pursuit else 0
	var phone: bool = g.phone.page != "" and g.phone.page != "main"
	for i in range(1, 4):
		mix_layer("chase" + str(i), -18. if urgent == i and not phone else -65., dt)
	mix_layer("rotor", -12. if pursuit and level == 5 else -65., dt)
	mix_layer("swell", -38. + edge * 22. - volcano * 32. + outside, dt)
	mix_layer("avenue", -21. + outside - edge * 13. - volcano * 23., dt)
	mix_layer("wind", -28. + outside + weather.rainfall * 8., dt)
	mix_layer("crater", -62. + volcano * 47., dt)
	mix_layer("rain", -65. + weather.rainfall * 51. + outside, dt)
	mix_layer("wheels", -12. - minf(57., near * .9) if not tr.docked() else -65., dt)
	mix_layer("motor", -12. if drive else -65., dt)
	layers.motor.pitch_scale = clampf(g.tuning.sound_pitch, .51, 2.38)
	mix_layer("skid", -11. if drive and absf(g.tuning.slip) > 1.46 else -65., dt)
	if (tr.warning or (tr.cycle > 10.9 and tr.cycle < 11.1)) and tick - last_horn > 5.:
		freight.position = g.person.position if tr.warning else tr.cars[2].position
		freight.play()
		last_horn = tick
	if tick > next_bird and edge > .33 and weather.outside:
		next_bird = tick + randf_range(22., 44.)
		fx("gull", -34.)
	if fmod(tick, .3) < dt:
		var count := 0
		for c in g.life.cars.cars:
			if at.distance_squared_to(c.m.position) > 320. or c.speed < 1.:
				continue
			var snd := passing[count]
			snd.position = c.m.position
			snd.pitch_scale = .64 + c.speed * .086
			if not snd.playing:
				snd.play()
			count += 1
			if count >= 3:
				break
		for i in range(count, 3):
			passing[i].stop()
	if g.mode != g.Mode.WALK or drive or phone or g.jobs.busy():
		return
	step_left -= dt
	var ground: bool = p.is_on_floor()
	var v: float = p.velocity.length()
	if ground and not last_floor and p.hit_ground > 0.:
		fx("land", -8.)
	last_floor = ground
	if ground and v > .46 and step_left <= 0.:
		step_left = .232 if v > 4.5 else .332 if v > 2. else .43
		beat = (beat + 1 + randi_range(0, 1)) % 3
		var kit := (
			"deck" if g.transit.busy() or p.course else "timber" if not weather.outside else "sole"
		)
		feet.stream = bank[kit + ("" if beat == 0 else str(beat))]
		if (
			weather.outside
			and not p.course
			and not g.transit.busy()
			and (at.x < -64. or at.z < -98. or at.x > 57.)
		):
			feet.stream = turf
		feet.pitch_scale = randf_range(.95, 1.06)
		feet.volume_db = -19.
		feet.play()


func _exit_tree() -> void:
	if (
		indoor_bus >= 1
		and indoor_bus < AudioServer.bus_count
		and AudioServer.get_bus_name(indoor_bus) == "Caldera"
	):
		AudioServer.remove_bus(indoor_bus)
