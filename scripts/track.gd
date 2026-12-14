extends RefCounted

const LANES := [-78.0, -26.0, 26.0, 78.0]
const WIDTH := 208.0
const START := 2

static func center(distance: float) -> float:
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

static func paint(canvas: Node2D, distance: float, bounds: Rect2, player_y: float) -> void:
	canvas.draw_rect(bounds, Color("#107d9d"))
	var base := distance + player_y
	for y in range(floori(bounds.position.y), ceili(bounds.end.y), 3):
		var world := base - y
		var mid := roundf(center(world))
		var left := mid - WIDTH / 2
		var surf := roundf(143 + sin(world / 32) * 5 + sin(world / 11) * 3)
		canvas.draw_rect(Rect2(mid - surf - 10, y, surf * 2 + 20, 3), Color("#30bdbe"))
		canvas.draw_rect(Rect2(mid - surf - 2, y, surf * 2 + 4, 3), Color("#aff5da"))
		canvas.draw_rect(Rect2(mid - surf, y, surf * 2, 3), Color("#f1c382"))
		canvas.draw_rect(Rect2(left - 21, y, WIDTH + 42, 3), Color("#639e58"))
		canvas.draw_rect(Rect2(left - 12, y, WIDTH + 24, 3), Color("#23384a"))
		var curb := Color("#ff694c") if fposmod(world, 42) < 21 else Color("#fff1cc")
		canvas.draw_rect(Rect2(left - 7, y, WIDTH + 14, 3), curb)
		canvas.draw_rect(Rect2(left, y, WIDTH, 3), Color("#41475a"))
		for lane in LANES:
			canvas.draw_rect(Rect2(mid + lane - 16, y, 32, 3), Color("#393f51"))
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(mid + side * 101 - 1, y, 2, 3), Color("#e6e5d7"))
			canvas.draw_rect(Rect2(mid + side * 2 - 1, y, 2, 3), Color("#ffbf4a"))
			if fposmod(world, 49) < 19:
				canvas.draw_rect(Rect2(mid + side * 52 - 1, y, 2, 3), Color("#c4ced7"))
	for n in range(floori((base - bounds.end.y - 36) / 44), ceili((base - bounds.position.y + 36) / 44)):
		var world := n * 44.0
		var y := roundf(base - world)
		var side := 1 if n % 2 == 0 else -1
		var mid := roundf(center(world))
		palm(canvas, Vector2(mid + side * 134, y))
		canvas.draw_rect(Rect2(mid - side * 168, y, 12, 2), Color("#60d4da"))
		if n % 5 == 0:
			for lane in LANES:
				var p := Vector2(mid + lane, y)
				var direction := 1 if lane < 0 else -1
				for i in range(5):
					for sign_x in [-1, 1]:
						canvas.draw_rect(Rect2(p + Vector2(i * sign_x * 2, -i * direction * 2), Vector2(3, 4)), Color("#929cae"))
