extends RefCounted

const LANES := [-78.0, -26.0, 26.0, 78.0]
const WIDTH := 208.0
const START := 2

static func center(distance: float, route := 0) -> float:
	match route:
		1:
			return 180 + 26 * sin(distance / 142) + 6 * sin(distance / 65)
		2:
			return 180 + 21 * sin(distance / 100) - 10 * cos(distance / 160)
		3:
			return 180 + 30 * pow(sin(distance / 196), 3)
	return 180.0 + 19.0 * sin(distance / 175.0) + 10.0 * sin(distance / 87.0)

static func palm(canvas: Node2D, pos: Vector2, shade: bool = false) -> void:
	var dark := Color("#101631") if shade else Color("#104a50")
	var leaf := dark if shade else Color("#10816b")
	var tip := dark if shade else Color("#63bf70")
	canvas.draw_rect(Rect2(pos + Vector2(1, 4), Vector2(5, 23)), dark)
	for side in [-1, 1]:
		for branch in [-1, 0, 1]:
			for i in range(6):
				var x: int = side * i * (3 if branch == 0 else 2)
				var y: int = branch * i * 2 + i * (i - 4) / 2
				var p := pos + Vector2(x, y)
				canvas.draw_rect(Rect2(p, Vector2(5, 6)), dark)
				canvas.draw_rect(Rect2(p - Vector2(0, 2), Vector2(4, 4)), tip if i > 3 else leaf)

static func roadside(canvas: Node2D, p: Vector2, route: int, n: int) -> void:
	match route:
		0:
			palm(canvas, p)
		1:
			canvas.draw_rect(Rect2(p + Vector2(-9, 12), Vector2(26, 6)), Color("#9b482f"))
			canvas.draw_rect(Rect2(p + Vector2(-4, -18), Vector2(8, 32)), Color("#226955"))
			canvas.draw_rect(Rect2(p + Vector2(-3, -18), Vector2(3, 30)), Color("#98c75c"))
			for side in [-1, 1]:
				canvas.draw_rect(Rect2(p + Vector2(side * 10 - 3, -10 + side * 4), Vector2(6, 14)), Color("#387949"))
				canvas.draw_rect(Rect2(p + Vector2(side * 6 - 4, side * 4), Vector2(8, 5)), Color("#387949"))
		2:
			canvas.draw_rect(Rect2(p + Vector2(-3, 5), Vector2(6, 18)), Color("#543550"))
			for tier in range(3):
				for row in range(5):
					var w := 2 + row * 2 + tier * 2
					var color := Color("#faffff") if row < 3 else Color("#29767f")
					canvas.draw_rect(Rect2(p + Vector2(-w, -22 + tier * 10 + row * 3), Vector2(w * 2, 4)), color)
		3:
			canvas.draw_rect(Rect2(p - Vector2(16, 29), Vector2(32, 58)), Color("#342860"))
			canvas.draw_rect(Rect2(p - Vector2(13, 26), Vector2(26, 52)), Color("#111732"))
			for row in range(5):
				for col in range(3):
					var color := Color("#f458b9") if posmod(row + col + n, 3) == 0 else Color("#507aed")
					canvas.draw_rect(Rect2(p + Vector2(-10 + 8 * col, -20 + 9 * row), Vector2(4, 5)), color)

static func paint(canvas: Node2D, distance: float, bounds: Rect2, player_y: float, route := 0) -> void:
	var ground := Color(["107d9d", "a54933", "97bddc", "100f27"][route])
	var outer := Color(["30bdbe", "cf6041", "c4e7ef", "322456"][route])
	var rim := Color(["aff5da", "ffa861", "ffffff", "bd429b"][route])
	var inner := Color(["f1c382", "ef984c", "e0f3ff", "211c42"][route])
	var verge := Color(["639e58", "dd683b", "b3cfdd", "423e82"][route])
	var asphalt := Color(["41475a", "52454a", "536578", "22213b"][route])
	var tire := Color(["393f51", "493b40", "485e74", "191b34"][route])
	var stripe := Color(["ff694c", "f7bb40", "388fea", "ff47bc"][route])
	canvas.draw_rect(bounds, ground)
	var base := distance + player_y
	for y in range(floori(bounds.position.y), ceili(bounds.end.y), 3):
		var world := base - y
		var mid := roundf(center(world, route))
		var left := mid - WIDTH / 2
		var surf := roundf(143 + sin(world / 32) * 5 + sin(world / 11) * 3)
		canvas.draw_rect(Rect2(mid - surf - 10, y, surf * 2 + 20, 3), outer)
		canvas.draw_rect(Rect2(mid - surf - 2, y, surf * 2 + 4, 3), rim)
		canvas.draw_rect(Rect2(mid - surf, y, surf * 2, 3), inner)
		canvas.draw_rect(Rect2(left - 21, y, WIDTH + 42, 3), verge)
		canvas.draw_rect(Rect2(left - 12, y, WIDTH + 24, 3), Color("#23384a"))
		var curb := stripe if fposmod(world, 42) < 21 else Color("#fff1cc")
		canvas.draw_rect(Rect2(left - 7, y, WIDTH + 14, 3), curb)
		canvas.draw_rect(Rect2(left, y, WIDTH, 3), asphalt)
		for lane in LANES:
			canvas.draw_rect(Rect2(mid + lane - 16, y, 32, 3), tire)
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(mid + side * 101 - 1, y, 2, 3), Color("#e6e5d7"))
			canvas.draw_rect(Rect2(mid + side * 2 - 1, y, 2, 3), Color("#ffbf4a"))
			if fposmod(world, 49) < 19:
				canvas.draw_rect(Rect2(mid + side * 52 - 1, y, 2, 3), Color("#c4ced7"))
	for n in range(floori((base - bounds.end.y - 36) / 44), ceili((base - bounds.position.y + 36) / 44)):
		var world := n * 44.0
		var y := roundf(base - world)
		var side := 1 if n % 2 == 0 else -1
		var mid := roundf(center(world, route))
		roadside(canvas, Vector2(mid + side * 134, y), route, n)
		canvas.draw_rect(Rect2(mid - side * 168, y, 12, 2), rim)
		if n % 5 == 0:
			for lane in LANES:
				var p := Vector2(mid + lane, y)
				var direction := 1 if lane < 0 else -1
				for i in range(5):
					for sign_x in [-1, 1]:
						canvas.draw_rect(Rect2(p + Vector2(i * sign_x * 2, -i * direction * 2), Vector2(3, 4)), Color("#929cae"))
