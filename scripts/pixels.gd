extends RefCounted

const CAR := [
	"...OOOOOO...", "..OHHHHHHO..", ".OHHBBBBHHO.", ".OLHBBBBHLO.",
	"OOLWWWWWWLOO", "OOLWWWWWWLOO", ".OLCCCCCCLO.", ".OLCCHCCLLO.",
	".OLCCHCCLLO.", ".OLCCCCCCLO.", "OOLWWWWWWLOO", "OOLWWWWWWLOO",
	".ORCCCCCCRO.", ".OROOOOOORO.", "..OOOOOOOO..",
]
const COIN := [
	"..OOOO..", ".OHHHHO.", "OHBYBBLO", "OHYYBBLO",
	"OHBYBBLO", "OHBYBBLO", ".OLLLLO.", "..OOOO..",
]
const CONE := [
	"...OO...", "...HL...", "..OHLO..", "..OYYO..",
	".OHHLLO.", ".OYYLLO.", "OOLLLLOO", "OOOOOOOO",
]
const BLAST := [
	".....R.....", "..R..Y..R..", "...RHYHR...", "....YYY....",
	".R.YHHHY.R.", "RYHYHHHYHYR", ".R.YHHHY.R.", "....YYY....",
	"...RHYHR...", "..R..Y..R..", ".....R.....",
]

static func sprite(rows: Array, palette: Dictionary) -> ImageTexture:
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if palette.has(row[x]):
				image.set_pixel(x, y, Color(palette[row[x]]))
	return ImageTexture.create_from_image(image)

static func car(light: String, body: String, dark: String) -> ImageTexture:
	return sprite(CAR, {
		"O": "#080d19", "H": light, "C": body, "L": dark,
		"W": "#203956", "B": "#e6f7ff", "R": "#ff5277",
	})

# Five bits per row, most significant bit at the left of the glyph.
const TITLE_GLYPHS := {
	"Y": [17,17,10,4,4,4,4], "O": [14,17,17,17,17,17,14],
	"D": [30,17,17,17,17,17,30], "A": [14,17,17,31,17,17,17],
	"S": [15,16,16,14,1,1,30], "C": [14,17,16,16,16,17,14],
	"R": [30,17,17,30,20,18,17],
	"Н": [17, 17, 17, 31, 17, 17, 17],
	"Е": [31, 16, 16, 30, 16, 16, 31],
	"О": [14, 17, 17, 17, 17, 17, 14],
	"В": [30, 17, 17, 30, 17, 17, 30],
	"Ы": [17, 17, 17, 29, 21, 21, 29],
	"Й": [10, 4, 17, 19, 21, 25, 17],
	"И": [17, 17, 19, 21, 25, 17, 17],
	"Р": [30, 17, 17, 30, 16, 16, 16],
	"А": [14, 17, 17, 31, 17, 17, 17],
	"Ж": [21, 21, 14, 4, 14, 21, 21],
}

static func title(canvas: Node2D, value: String, y: int, unit: int, color: Color) -> void:
	var left := floori((360 - (value.length() * 6 - 1) * unit) / 2.0)
	for i in range(value.length()):
		var rows: Array = TITLE_GLYPHS[value[i]]
		for row in range(rows.size()):
			for col in range(5):
				if rows[row] & (1 << (4 - col)):
					var p := Vector2(left + (i * 6 + col) * unit, y + row * unit)
					var pixel := Vector2(unit, unit)
					canvas.draw_rect(Rect2(p + Vector2(0, 3), pixel), Color("#483350"))
					canvas.draw_rect(Rect2(p, pixel), color)
