extends RefCounted

const SHEET := preload("res://assets/ui/costa-icons.png")

const REGIONS := [
	Rect2(0, 5, 316, 326),
	Rect2(316, 81, 314, 229),
	Rect2(631, 8, 322, 321),
	Rect2(954, 60, 309, 269),
	Rect2(4, 340, 306, 301),
	Rect2(314, 335, 316, 298),
	Rect2(630, 336, 317, 306),
	Rect2(952, 335, 310, 309),
	Rect2(0, 642, 312, 296),
	Rect2(314, 644, 302, 296),
	Rect2(616, 654, 341, 274),
	Rect2(958, 646, 299, 290),
	Rect2(6, 940, 308, 300),
	Rect2(314, 960, 311, 282),
	Rect2(625, 952, 307, 279),
	Rect2(936, 940, 327, 296)
]
static var cache: Dictionary = {}


static func icon(id: int) -> Texture2D:
	if id not in cache:
		var cut := AtlasTexture.new()
		cut.atlas = SHEET
		cut.region = REGIONS[id]
		cut.filter_clip = true
		cache[id] = cut
	return cache[id]


const DEVICE = preload("res://assets/ui/handset.png")
const PLATES = preload("res://assets/ui/controls.png")
const EXTRA = preload("res://assets/ui/extras.png")
static var bars: Dictionary = {}
static var skins: Dictionary = {}


static func app(i: int) -> Texture2D:
	if i == 7:
		return preload("res://assets/ui/case24.svg")
	if i < 12:
		return icon(i)
	return extra(i - 12)


static func extra(i: int) -> Texture2D:
	var key := 100 + i
	if key not in cache:
		var cut := AtlasTexture.new()
		cut.atlas = EXTRA
		cut.region = Rect2(Vector2(i % 4, i / 4) * EXTRA.get_size() * .25, EXTRA.get_size() * .25)
		cut.filter_clip = true
		cache[key] = cut
	return cache[key]


const NOIR := preload("res://assets/ui/noir.png")


static func cover(index: int) -> Texture2D:
	if not cache.has(300 + index):
		var tex := AtlasTexture.new()
		tex.atlas = NOIR
		var unit := NOIR.get_size() * .5
		tex.region = Rect2(
			Vector2(index % 2, index / 2) * unit + Vector2(3, 3), unit - Vector2(6, 6)
		)
		tex.filter_clip = true
		cache[300 + index] = tex
	return cache[300 + index]


static func button(k: int, state := 0, small := false) -> StyleBoxTexture:
	var key := k + state * 10 + int(small) * 100
	if key not in skins:
		var colors: Array = [
			"263143", "44dbbc", "ffbd66", "3a2a4b", "293e50", "334458", "1c293c", "723450"
		]
		var c := Color(colors[k])
		if state == 1:
			c = c.lightened(.135)
		if state == 2:
			c = c.darkened(.21)
		var r := 8 if small else 14
		var outline := c.lightened(.14 if state == 0 else .22)
		var svg := (
			'<svg xmlns="http://www.w3.org/2000/svg" width="192" height="72" viewBox="0 0 192 72"><rect x="1" y="1" width="190" height="70" rx="%d" stroke="#%s" fill="#%s" stroke-width="1.25"/></svg>'
			% [r, outline.to_html(false), c.to_html(false)]
		)
		var data := Image.new()
		var skin := StyleBoxTexture.new()
		data.load_svg_from_string(svg, 1.)
		skin.texture = ImageTexture.create_from_image(data)
		for side in 4:
			skin.set_texture_margin(side, r + 2)
		skins[key] = skin
	return skins[key]
