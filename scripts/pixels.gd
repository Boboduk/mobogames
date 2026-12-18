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

static func car(light: String, body: String, dark: String, model := 0) -> ImageTexture:
	var rows := CAR.duplicate()
	match model:
		1:
			rows[2] = ".OHHCCCCHHO."
			rows[7] = ".OLCBCCBCLO."
			rows[8] = rows[7]
			rows[12] = ".ORHHHHHHRO."
		2:
			rows[0] = "..OOOOOOOO.."
			rows[1] = ".OHHHHHHHHO."
			rows[5] = "OOLCCCCCCLOO"
			rows[9] = ".OLWWWWWWLO."
			rows[12] = "ORRLLLLLLRRO"
		3:
			rows[1] = "...OHBBHO..."
			rows[2] = "..OHCBBCHO.."
			rows[6] = ".OLCHBBHCLO."
			rows[7] = ".OLCHBBHCLO."
			rows[8] = ".OLCHBBHCLO."
			rows[12] = "ORRHHHHHHRRO"
			rows[13] = "OHHHHHHHHHHO"
		4: # Pickup with an open cargo bed
			rows = [
				".OOOOOOOOOO.", ".OBBHHHHBBO.", "OOHCCCCCCHOO",
				"OOLCCCCCCLOO", "OOLWWWWWWLOO", ".OHWWWWWWHO.",
				".OHCCCCCCHO.", ".OHCCCCCCHO.", ".OLWWWWWWLO.",
				"OOHOOOOOOHOO", "OOHOWWWWOHOO", "OOHOWWWWOHOO",
				".OHOOOOOOHO.", ".ORHHHHHHRO.", ".OOOOOOOOOO.",
			]
		5: # Buggy with exposed wheels and roll cage
			rows = [
				"....OOOO....", "OO.OHHHHO.OO", "OOOHBBBBHOOO",
				"OOOLCCCCLOOO", "...HWWWWH...", "..OHWCCWHO..",
				"..OHWCCWHO..", "..OHCWWCHO..", "..OHWCCWHO..",
				"OOOHWWWWHOOO", "OOOLHHHHLOOO", "OOOLCCCCLOOO",
				"OOOROOOOROOO", "...OHHHHO...", "....OOOO....",
			]
		6: # Open-wheel racer
			rows = [
				"..OOOOOOOO..", "..OHHHHHHO..", "OO...BB...OO",
				"OOOOCBBCOOOO", "OO..HBBH..OO", "...OHCCHO...",
				"..OHWWWWHO..", "..OHWWWWHO..", "..OLHCCHLO..",
				"OO.OHCCHO.OO", "OOOOCBBCOOOO", "OO..HBBH..OO",
				".OOOOOOOOOO.", ".ORHHHHHHRO.", ".OOOOOOOOOO.",
			]
	return sprite(rows, {
		"O": "#080d19", "H": light, "C": body, "L": dark,
		"W": "#203956", "B": "#e6f7ff", "R": "#ff5277",
	})

# Box truck with a ribbed trailer, side lights and two rear axles.
const TRUCK := [
	".OOOOOOOOOO.", ".OBBHHHHBBO.", ".OHCCCCCCHO.", "OOHWWWWWWHOO",
	"OOHWWWWWWHOO", ".OHCCCCCCHO.", ".OHLLLLLLHO.", ".OOOOOOOOOO.",
	"ODDDDDDDDDDO", "ODSSSSSSSSDO", "ODSLSSSSLSKO", "ODSLSSSSLSKO",
	"ODSSSSSSSSKO", "ODKKKKKKKKKO", "ODSSSSSSSSKO", "ODSLSSSSLSKO",
	"ODSLSSSSLSKO", "ODSSSSSSSSKO", "ODKKKKKKKKKO", "ODSSSSSSSSKO",
	"ODSLSSSSLSKO", "ODSLSSSSLSKO", "ODSSSSSSSSKO", "ODKKKKKKKKKO",
	"ORRBBBBBBRRO", ".OOOOOOOOOO.",
]

static func truck(cab: String, cargo: String, shade: String) -> ImageTexture:
	return sprite(TRUCK, {
		"O": "#080d19", "B": "#fff6b8", "W": "#183357", "R": "#ff375d",
		"H": "#fff4d8", "L": shade, "C": cab, "S": cargo, "D": "#ddf7ff", "K": shade,
	})
