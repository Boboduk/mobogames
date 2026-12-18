extends RefCounted

const MODELS := [
	{"name": "Mint", "price": 0, "max_speed": 225, "cruise": 145, "accel": 75, "turn": 210},
	{"name": "Volt", "price": 150, "max_speed": 270, "cruise": 160, "accel": 105, "turn": 240},
	{"name": "Comet", "price": 400, "max_speed": 315, "cruise": 185, "accel": 125, "turn": 230},
	{"name": "Apex", "price": 900, "max_speed": 360, "cruise": 200, "accel": 140, "turn": 255},
	{"name": "Bison", "price": 280, "max_speed": 285, "cruise": 170, "accel": 115, "turn": 215},
	{"name": "Dune", "price": 580, "max_speed": 305, "cruise": 180, "accel": 150, "turn": 285},
	{"name": "Viper", "price": 1250, "max_speed": 380, "cruise": 210, "accel": 155, "turn": 280},
]
const MAPS := [
	{"name": "Побережье", "price": 0},
	{"name": "Красный каньон", "price": 200},
	{"name": "Северный перевал", "price": 450},
	{"name": "Ночной город", "price": 800},
	{"name": "Казуальный", "price": 0},
]
const CASUAL := 4
var active_map := 0
var unlocked := [true, false, false, false, false]
const PRICES := [50, 100, 200]
var balance := 0
var active := 0
# A negative level means the car has not been purchased.
var levels := [0, -1, -1, -1, -1, -1, -1]

func unlock_all() -> void:
	levels.fill(PRICES.size())
	unlocked.fill(true)

func load_from(config: ConfigFile) -> void:
	# The old logo shortcut saved map 4. It now belongs to the temporary profile.
	unlocked[CASUAL] = false
	balance = maxi(0, int(config.get_value("garage", "balance", 0)))
	for i in range(MODELS.size()):
		var level := int(config.get_value("garage", MODELS[i].name, levels[i]))
		levels[i] = clampi(level, 0 if i == 0 else -1, PRICES.size())
	for i in range(1, CASUAL):
		unlocked[i] = config.get_value("maps", str(i), false) == true
	var route := int(config.get_value("maps", "active", 0))
	if route >= 0 and route < MAPS.size() and unlocked[route]:
		active_map = route
	var selected := int(config.get_value("garage", "active", 0))
	if selected >= 0 and selected < levels.size() and levels[selected] >= 0:
		active = selected

func store(config: ConfigFile) -> void:
	config.set_value("maps", "active", active_map)
	for i in range(1, CASUAL):
		config.set_value("maps", str(i), unlocked[i])
	config.set_value("garage", "balance", balance)
	config.set_value("garage", "active", active)
	for i in range(levels.size()):
		config.set_value("garage", MODELS[i].name, levels[i])

func max_speed(index: int) -> float:
	return MODELS[index].max_speed + maxi(levels[index], 0) * 15

func acceleration(index: int) -> float:
	return MODELS[index].accel + maxi(levels[index], 0) * 10

func select(index: int) -> bool:
	if levels[index] < 0:
		var price: int = MODELS[index].price
		if balance < price:
			return false
		balance -= price
		levels[index] = 0
	active = index
	return true

func upgrade(index: int) -> bool:
	var level: int = levels[index]
	if level < 0 or level >= PRICES.size() or balance < PRICES[level]:
		return false
	balance -= PRICES[level]
	levels[index] += 1
	return true

func select_map(index: int) -> bool:
	if not unlocked[index]:
		var price: int = MAPS[index].price
		if price == 0 or balance < price:
			return false
		balance -= price
		unlocked[index] = true
	active_map = index
	return true
