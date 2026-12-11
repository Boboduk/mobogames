extends RefCounted

const WIDTH := 228.0
const LANES := [-76.0, 0.0, 76.0]
const PLAYER_Y := 514.0
const ASPHALT := Color("#202940")

static func center(distance: float) -> float:
	return 180.0 + 26.0 * sin(distance / 175.0) + 13.0 * sin(distance / 87.0)

static func paint(canvas: Node2D, distance: float) -> void:
	canvas.draw_rect(Rect2(0, 0, 360, 640), Color("#10182a"))
	for y in range(0, 640, 4):
		var world := distance + PLAYER_Y - y
		var middle := roundf(center(world))
		var left := middle - WIDTH / 2.0
		var stripe := posmod(floori(world / 20.0), 2)
		var grid_color := Color("#142137") if stripe == 0 else Color("#16253b")
		canvas.draw_rect(Rect2(9, y, 342, 4), grid_color)
		canvas.draw_rect(Rect2(left - 13, y, WIDTH + 26, 4), Color("#101322"))
		canvas.draw_rect(Rect2(left, y, WIDTH, 4), ASPHALT)
		var curb := Color("#f55c90") if stripe == 0 else Color("#773d74")
		canvas.draw_rect(Rect2(left - 7, y, 7, 4), curb)
		canvas.draw_rect(Rect2(left + WIDTH, y, 7, 4), curb)
		canvas.draw_rect(Rect2(left, y, 2, 4), Color("#ff9ab1"))
		canvas.draw_rect(Rect2(left + WIDTH - 2, y, 2, 4), Color("#ff9ab1"))
		canvas.draw_rect(Rect2(middle - 40, y, 2, 4), Color("#e8af65"))
		canvas.draw_rect(Rect2(middle - 36, y, 2, 4), Color("#e8af65"))
		if fposmod(world, 62.0) < 21.0:
			canvas.draw_rect(Rect2(middle + 38, y, 2, 4), Color("#566584"))
		if fposmod(world, 47.0) < 4.0:
			canvas.draw_rect(Rect2(middle + posmod(floori(world) * 13, 184) - 92, y, 3, 1), Color("#313c56"))
	for segment in range(floori((distance - 145) / 56), ceili((distance + 520) / 56)):
		var world := segment * 56.0
		var y := floorf(PLAYER_Y + distance - world)
		var middle := center(world)
		for side in [-1, 1]:
			var x := roundf(middle + side * (131.0 + posmod(segment * 17 + side, 22)))
			var trim := Color("#58f5d6") if posmod(segment + side, 4) == 0 else Color("#334e68")
			canvas.draw_rect(Rect2(x - 5, y - 4, 12, 12), Color("#0d1729"))
			canvas.draw_rect(Rect2(x - 4, y - 5, 9, 9), Color("#25435a"))
			canvas.draw_rect(Rect2(x - 4, y - 5, 9, 2), trim)
			canvas.draw_rect(Rect2(x - 1, y - 1, 2, 2), Color("#738ba0"))
