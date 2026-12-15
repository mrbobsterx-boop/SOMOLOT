extends Node
## Все данные игры: детали, точки крепления, пилоты, NPC и их разговоры,
## прокачки, зоны карты, враги. Новую деталь можно добавить одной строкой в PARTS.

## Категории деталей. weapon — то, что ставится в точки крепления.
const CATEGORIES = ["fuselage", "section", "wings", "engine", "battery", "weapon"]
const CATEGORY_TITLES = {
	"fuselage": "Корпуса", "section": "Секции корпуса", "wings": "Крылья", "engine": "Двигатели",
	"battery": "Аккумуляторы", "weapon": "Оружие", "upgrade": "Прокачки",
}
const MAX_SECTIONS = 3

## Точки крепления оружия и какие виды оружия туда можно ставить.
const MOUNTS = [
	{"id": "nose", "name": "Нос", "kinds": ["gun"]},
	{"id": "wing_l", "name": "Левое крыло", "kinds": ["gun", "rocket"]},
	{"id": "wing_r", "name": "Правое крыло", "kinds": ["gun", "rocket"]},
	{"id": "top", "name": "Спина", "kinds": ["gun", "turret"]},
	{"id": "belly", "name": "Брюхо", "kinds": ["gun", "rocket"]},
	{"id": "tail", "name": "Хвост", "kinds": ["turret"]},
]
const WING_POSITIONS = {"front": "Впереди", "mid": "По центру", "back": "Сзади"}

var PARTS = {
	"fuselage": [
		{"id": "fus_scout", "name": "Корпус «Разведчик»", "price": 0, "desc": "Лёгкий и быстрый, но хрупкий.",
			"stats": {"hp": 80, "mass": 0.8, "speed": 8}, "model": {"len": 6.0, "rad": 0.55, "color": Color("5fa8d3"), "shape": "round"}},
		{"id": "fus_fighter", "name": "Корпус «Истребитель»", "price": 400, "desc": "Баланс скорости и прочности.",
			"stats": {"hp": 130, "mass": 1.0, "speed": 4}, "model": {"len": 7.0, "rad": 0.7, "color": Color("8aa35a"), "shape": "round"}},
		{"id": "fus_boat", "name": "Летающая лодка", "price": 900, "desc": "Корпус-лодка с поплавками: можно садиться на воду и не разбиться!",
			"stats": {"hp": 160, "mass": 1.2, "speed": -2, "water": 1}, "model": {"len": 7.5, "rad": 0.85, "color": Color("e0e0d8"), "shape": "boat"}},
		{"id": "fus_heavy", "name": "Корпус «Штурмовик»", "price": 1100, "desc": "Толстая броня, но медленный.",
			"stats": {"hp": 220, "mass": 1.45, "speed": -6}, "model": {"len": 8.0, "rad": 0.95, "color": Color("8c7b6b"), "shape": "round"}},
		{"id": "fus_jet", "name": "Корпус «Стрела»", "price": 1700, "desc": "Острый нос как у реактивного истребителя. Быстрый.",
			"stats": {"hp": 140, "mass": 0.95, "speed": 14}, "model": {"len": 8.5, "rad": 0.65, "color": Color("6c7a89"), "shape": "jet"}},
	],
	"section": [
		{"id": "sec", "name": "Секция корпуса", "price": 350, "desc": "Удлиняет корпус: +30% прочности, но самолёт тяжелее. Можно поставить до 3 штук.",
			"stats": {"hp_pct": 0.3, "mass": 0.12}},
	],
	"wings": [
		{"id": "w_straight", "name": "Прямые крылья", "price": 0, "desc": "Надёжные, средний поворот.",
			"stats": {"turn": 1.0, "lift": 1.0}, "model": {"span": 9.0, "chord": 1.6, "sweep": 0.0}},
		{"id": "w_swept", "name": "Стреловидные крылья", "price": 500, "desc": "Резкие повороты и плюс к скорости.",
			"stats": {"turn": 1.3, "lift": 0.9, "speed": 6}, "model": {"span": 8.0, "chord": 1.8, "sweep": 1.6}},
		{"id": "w_wide", "name": "Широкие крылья", "price": 650, "desc": "Большая подъёмная сила, экономят батарею.",
			"stats": {"turn": 0.9, "lift": 1.4, "drain": -0.15}, "model": {"span": 12.0, "chord": 2.0, "sweep": 0.3}},
		{"id": "w_delta", "name": "Дельта-крылья", "price": 1500, "desc": "Лучшие повороты, но тратят больше энергии.",
			"stats": {"turn": 1.55, "lift": 1.05, "speed": 10, "drain": 0.15}, "model": {"span": 8.5, "chord": 3.6, "sweep": 3.2}},
	],
	"engine": [
		{"id": "p_2", "name": "Винт, 2 лопасти", "price": 0, "desc": "Базовый винт.",
			"stats": {"speed": 0, "accel": 1.0}, "model": {"blades": 2, "count": 1}},
		{"id": "p_3", "name": "Винт, 3 лопасти", "price": 350, "desc": "Разгоняется быстрее.",
			"stats": {"speed": 6, "accel": 1.25}, "model": {"blades": 3, "count": 1}},
		{"id": "p_4", "name": "Винт, 4 лопасти", "price": 800, "desc": "Сильная тяга.",
			"stats": {"speed": 12, "accel": 1.45, "drain": 0.1}, "model": {"blades": 4, "count": 1}},
		{"id": "p_twin", "name": "Два мотора на крыльях", "price": 1800, "desc": "Два винта. Очень мощно, но много тратят.",
			"stats": {"speed": 20, "accel": 1.8, "drain": 0.3}, "model": {"blades": 3, "count": 2}},
		{"id": "j_jet", "name": "Реактивный двигатель", "price": 2600, "desc": "Без винта! Огонь из сопла, огромная скорость, но жрёт батарею.",
			"stats": {"speed": 34, "accel": 2.1, "drain": 0.55}, "model": {"jet": true, "count": 1}},
	],
	"battery": [
		{"id": "b_s", "name": "Аккумулятор малый (100)", "price": 0, "desc": "Хватает на короткий бой.", "stats": {"battery": 100}},
		{"id": "b_m", "name": "Аккумулятор средний (170)", "price": 450, "desc": "Дольше в воздухе.", "stats": {"battery": 170, "mass": 0.05}},
		{"id": "b_l", "name": "Аккумулятор большой (260)", "price": 1200, "desc": "Очень долго в воздухе.", "stats": {"battery": 260, "mass": 0.12}},
	],
	"weapon": [
		{"id": "g_mg", "name": "Пулемёт", "price": 0, "desc": "Быстро стреляет, слабый урон. Ставится в нос, крылья, спину, брюхо.", "stats": {"mass": 0.05},
			"weapon": {"kind": "gun", "dmg": 6.0, "rate": 11.0, "mag": 60, "reserve": 360, "reload": 2.2, "speed": 420.0, "spread": 0.012, "big": false}},
		{"id": "g_twin", "name": "Спаренный пулемёт", "price": 600, "desc": "Два ствола — вдвое больше пуль.", "stats": {"mass": 0.08},
			"weapon": {"kind": "gun", "dmg": 6.0, "rate": 20.0, "mag": 100, "reserve": 600, "reload": 2.6, "speed": 420.0, "spread": 0.016, "big": false}},
		{"id": "g_cannon", "name": "Автопушка", "price": 1400, "desc": "Медленно, но очень больно.", "stats": {"mass": 0.12},
			"weapon": {"kind": "gun", "dmg": 22.0, "rate": 4.5, "mag": 24, "reserve": 144, "reload": 3.0, "speed": 380.0, "spread": 0.006, "big": true}},
		{"id": "r_pod", "name": "Блок ракет x4", "price": 500, "desc": "4 ракеты, сами летят в цель под прицелом. Крылья или брюхо.", "stats": {"mass": 0.08},
			"weapon": {"kind": "rocket", "dmg": 55.0, "rate": 3.0, "mag": 4, "reserve": 12, "reload": 3.5, "speed": 170.0, "homing": 1.6}},
		{"id": "r_homing", "name": "Умные ракеты x2", "price": 1600, "desc": "Сильное наведение и большой урон.", "stats": {"mass": 0.1},
			"weapon": {"kind": "rocket", "dmg": 70.0, "rate": 1.5, "mag": 2, "reserve": 8, "reload": 4.5, "speed": 180.0, "homing": 3.2}},
		{"id": "t_turret", "name": "Турель", "price": 900, "desc": "Сама стреляет по врагам. Ставится на спину или хвост.", "stats": {"mass": 0.1},
			"weapon": {"kind": "turret", "dmg": 5.0, "rate": 7.0, "mag": 40, "reserve": 240, "reload": 3.0, "speed": 380.0, "spread": 0.03, "range": 260.0}},
		{"id": "t_heavy", "name": "Тяжёлая турель", "price": 2200, "desc": "Дальнобойная и мощная турель.", "stats": {"mass": 0.15},
			"weapon": {"kind": "turret", "dmg": 8.0, "rate": 8.0, "mag": 60, "reserve": 360, "reload": 2.8, "speed": 400.0, "spread": 0.025, "range": 340.0}},
	],
}

var PILOTS = [
	{"id": "pl_max", "name": "Макс", "role": "Ас", "price": 0, "color": Color("f2c14e"), "perk": "+10% к повороту", "mods": {"turn": 0.1}},
	{"id": "pl_ira", "name": "Ира", "role": "Механик", "price": 700, "color": Color("e07a5f"), "perk": "Перезарядка на 35% быстрее", "mods": {"reload": -0.35}},
	{"id": "pl_bor", "name": "Борис", "role": "Танк", "price": 900, "color": Color("81b29a"), "perk": "+25% прочности", "mods": {"hp": 0.25}},
	{"id": "pl_lena", "name": "Лена", "role": "Снайпер", "price": 1100, "color": Color("a78bfa"), "perk": "+20% урона", "mods": {"dmg": 0.2}},
	{"id": "pl_tim", "name": "Тим", "role": "Инженер", "price": 1300, "color": Color("5fa8d3"), "perk": "Батарея тратится на 25% медленнее", "mods": {"drain": -0.25}},
]

const MAX_UPGRADE = 5
var UPGRADES = [
	{"id": "u_engine", "name": "Тюнинг мотора", "desc": "+5 к скорости за уровень", "base": 250, "per": {"speed": 5.0}},
	{"id": "u_armor", "name": "Бронеплиты", "desc": "+12% прочности за уровень", "base": 300, "per": {"hp": 0.12}},
	{"id": "u_cells", "name": "Ячейки батареи", "desc": "+10% ёмкости за уровень", "base": 280, "per": {"battery": 0.1}},
	{"id": "u_ammo", "name": "Боезапас", "desc": "+15% патронов и ракет за уровень", "base": 220, "per": {"ammo": 0.15}},
	{"id": "u_loader", "name": "Быстрый заряжающий", "desc": "-8% времени перезарядки за уровень", "base": 260, "per": {"reload": -0.08}},
	{"id": "u_ailerons", "name": "Элероны", "desc": "+6% манёвренности за уровень", "base": 240, "per": {"turn": 0.06}},
]

## Зоны на карте мира. Враги появляются случайно (spawn — вес каждого типа).
var ZONES = [
	{"id": "z_coast", "name": "Тихая бухта", "diff": 1, "desc": "Дроны и редкие истребители. Для разминки.", "reward": 1.0,
		"islands": 7, "seed": 11, "storm": false, "unlock": "", "pos": Vector2(0.2, 0.66),
		"max_enemies": 4, "allies": 2, "goal": 8, "spawn": {"drone": 6, "fighter": 4}},
	{"id": "z_arch", "name": "Архипелаг", "diff": 2, "desc": "Много островов, истребители и штурмовики.", "reward": 1.5,
		"islands": 20, "seed": 23, "storm": false, "unlock": "z_coast", "pos": Vector2(0.5, 0.36),
		"max_enemies": 6, "allies": 3, "goal": 12, "spawn": {"drone": 2, "fighter": 6, "gunship": 2}},
	{"id": "z_storm", "name": "Штормовой океан", "diff": 3, "desc": "Тяжёлые штурмовики с турелями и вражеские асы.", "reward": 2.2,
		"islands": 6, "seed": 37, "storm": true, "unlock": "z_arch", "pos": Vector2(0.8, 0.6),
		"max_enemies": 8, "allies": 4, "goal": 0, "spawn": {"fighter": 4, "gunship": 3, "ace": 3}},
]

## Боты. Награды снижены на 15% относительно прошлой версии.
var ENEMIES = {
	"drone": {"name": "Дрон", "hp": 40.0, "speed": 70.0, "turn": 1.1, "dmg": 3.0, "rate": 4.0, "range": 260.0, "reward": 85, "color": Color("9a9a9a"), "turret": false,
		"build": {"fuselage": "fus_scout", "wings": "w_straight", "engine": "p_2", "mounts": {"nose": "g_mg"}}},
	"fighter": {"name": "Истребитель", "hp": 80.0, "speed": 88.0, "turn": 1.4, "dmg": 4.0, "rate": 7.0, "range": 320.0, "reward": 170, "color": Color("b3261e"), "turret": false,
		"build": {"fuselage": "fus_fighter", "wings": "w_swept", "engine": "p_3", "mounts": {"nose": "g_mg", "wing_l": "g_mg", "wing_r": "g_mg"}}},
	"gunship": {"name": "Штурмовик", "hp": 220.0, "speed": 66.0, "turn": 0.8, "dmg": 5.0, "rate": 6.0, "range": 340.0, "reward": 340, "color": Color("4a4e57"), "turret": true,
		"build": {"fuselage": "fus_heavy", "length": 1, "wings": "w_wide", "engine": "p_twin", "mounts": {"nose": "g_cannon", "wing_l": "r_pod", "wing_r": "r_pod", "top": "t_heavy", "tail": "t_turret"}}},
	"ace": {"name": "Вражеский ас", "hp": 160.0, "speed": 104.0, "turn": 1.8, "dmg": 6.0, "rate": 9.0, "range": 360.0, "reward": 640, "color": Color("1d1d1d"), "turret": false,
		"build": {"fuselage": "fus_jet", "wings": "w_delta", "engine": "j_jet", "mounts": {"nose": "g_twin", "wing_l": "g_mg", "wing_r": "g_mg"}}},
	"ally": {"name": "Союзник", "hp": 120.0, "speed": 90.0, "turn": 1.4, "dmg": 5.0, "rate": 7.0, "range": 330.0, "reward": 0, "color": Color("2f6fd6"), "turret": false,
		"build": {"fuselage": "fus_fighter", "wings": "w_swept", "engine": "p_3", "mounts": {"nose": "g_mg", "wing_l": "g_mg", "wing_r": "g_mg"}}},
}

# --- NPC в ангаре и разговоры ----------------------------------------------

var JOKES = [
	"Летит самолёт, а в нём бортпроводница объявляет: «Уважаемые пассажиры, у нас две новости. Хорошая — мы прилетим на час раньше. Плохая — без шасси».",
	"Пилот спрашивает механика: «Ты двигатель проверил?» — «Проверил. Он есть».",
	"Почему самолёты никогда не опаздывают на работу? Потому что они всегда взлетают по расписанию... ну, почти всегда.",
	"Новичок спрашивает аса: «Как стать хорошим пилотом?» — «Летай много». — «А как летать много?» — «Не падай».",
	"Инструктор: «Что делать, если отказал двигатель?» Курсант: «Перестать его слушать и начать молиться батарее».",
	"Купил я как-то парашют на распродаже в КрутоМаркете. Говорят, его даже ни разу не открывали. Ни разу!",
	"Дрон влюбился в истребитель. Но у них ничего не вышло — он всё время улетал от разговора.",
	"Встречаются две ракеты. Одна: «Ты куда?» — Вторая: «Не знаю, куда наведут».",
	"Механик говорит пилоту: «Я починил тормоза, но гудок сделал громче». Пилот: «Это самолёт...» — «Ну вот, теперь хоть все услышат».",
	"Как называется самолёт, который рассказывает анекдоты? Шутребитель.",
	"Пилот после посадки: «Это была самая мягкая посадка в моей жизни!» Диспетчер: «Ты сел на воду». Пилот: «Ну я же говорю — мягкая».",
	"Учитель спрашивает: «Почему птицы летят на юг?» Ученик: «Потому что пешком далеко». А мы — на самолётах!",
	"Что сказал аккумулятор, когда сел? «Всё, я больше не заряжен на успех».",
	"Штурман говорит: «Кажется, мы заблудились». Пилот: «Отлично, значит, мы первооткрыватели!»",
]

var TIPS = [
	"Наведи прицел на врага и подержи — появится «ЗАХВАТ». Тогда пушка сама берёт упреждение.",
	"Зелёное кольцо над авианосцем чинит самолёт, заряжает батарею и даёт патроны.",
	"На верстаке можно поставить пушки в крылья и на брюхо. Больше стволов — больше урона, но самолёт тяжелее.",
	"Летающая лодка может садиться на воду. Удобно, если батарея села далеко от базы!",
	"Секции корпуса добавляют прочности. Но тяжёлый самолёт хуже поворачивает.",
	"Чем сильнее твой самолёт, тем злее враги. Так что прокачивайся с умом!",
	"Сбей врага ракетой или издалека — получишь суперудар и бонус монет.",
	"В КрутоМаркете на ноутбуке продаётся всё: детали, оружие и прокачки.",
]

## Персонажи в ангаре. pilot — кого можно взять в кабину.
var NPCS = [
	{"id": "pl_max", "name": "Макс", "pilot": "pl_max", "pos": Vector3(-6, 0, 12), "pitch": 1.0,
		"greet": ["О, привет! Готов к вылету?", "Здорово, напарник!", "Небо сегодня отличное, полетели?"],
		"talk": ["Я налетал уже тысячу часов. Ну, почти. Ну, сто. Ладно, десять.", "Главное в бою — не паниковать. И стрелять. Но в основном не паниковать."]},
	{"id": "pl_ira", "name": "Ира", "pilot": "pl_ira", "pos": Vector3(-17, 0, 4), "pitch": 1.35,
		"greet": ["Привет! Только не трогай мой ключ на 13.", "Хей! Опять что-то сломал?", "Привет-привет! Перезарядку ускорить?"],
		"talk": ["Я могу перезарядить пулемёт быстрее, чем ты скажешь «перезарядка».", "Каждый винтик тут я знаю по имени. Вот этого зовут Гоша."]},
	{"id": "pl_bor", "name": "Борис", "pilot": "pl_bor", "pos": Vector3(18, 0, 2), "pitch": 0.75,
		"greet": ["Здравствуй.", "О. Ты. Привет.", "Борис рад тебя видеть. Борис всегда рад."],
		"talk": ["Борис не боится пуль. Пули боятся Бориса.", "Броня — это как одеяло. Только для самолёта. И от пуль."]},
	{"id": "pl_lena", "name": "Лена", "pilot": "pl_lena", "pos": Vector3(9, 0, -12), "pitch": 1.25,
		"greet": ["Привет. Я тебя заметила ещё за километр.", "Хай! Видишь вон ту муху? Я в неё попаду.", "Привет! Целься в нос, а не в хвост."],
		"talk": ["Я попадаю в цель с двух километров. Иногда даже в нужную.", "Терпение — главное оружие снайпера. Второе главное — патроны."]},
	{"id": "pl_tim", "name": "Тим", "pilot": "pl_tim", "pos": Vector3(22, 0, 16), "pitch": 1.15,
		"greet": ["О, привет! Хочешь, расскажу про ампер-часы?", "Привет! Я тут батарейки считаю.", "Здорово! Батарея — это жизнь."],
		"talk": ["Если правильно лететь, батареи хватит до луны. Ну, до соседнего острова точно.", "Я придумал вечный двигатель. Он работал вечно... целых пять секунд."]},
	{"id": "vasya", "name": "Дядя Вася", "pilot": "", "pos": Vector3(-24, 0, 16), "pitch": 0.85,
		"greet": ["Здорово, молодёжь!", "О, пилот пришёл. Ну, рассказывай.", "Привет! Чайку хочешь? Нет? Ну и ладно."],
		"talk": ["Я этот ангар ещё при прошлом начальнике строил.", "Видишь картину на стене? Странная она. Говорят, кто-то в ней живёт..."]},
]

## Женя — человек из картины.
var JENYA = {
	"name": "Женя", "pitch": 1.05,
	"greet": "О, гость! Привет! Я Женя. Сижу тут в картине за компьютером и, кажется, пишу код для всего этого мира.",
	"topics": [
		{"q": "Ты кто такой?", "a": "Я Женя. Программист. Однажды я сел поработать, моргнул — и оказался внутри картины в ангаре. С тех пор пишу код. Вон, видишь, на мониторе?"},
		{"q": "Что ты делаешь?", "a": "Делаю облака пушистее и волны мокрее. А ещё вчера случайно сделал так, что ракеты летят сами. Оставил — прикольно же."},
		{"q": "Расскажи анекдот", "a": ""},
		{"q": "Можно мне монет?", "a": ""},
		{"q": "Как отсюда выйти?", "a": "Подойди к картине на стене и нажми E. Это как дверь, только красивее."},
	],
}


func _ready() -> void:
	_setup_input()


func all_items() -> Array:
	var list = []
	for cat in CATEGORIES:
		for p in PARTS[cat]:
			list.append(p)
	return list


func category_of(id: String) -> String:
	for cat in CATEGORIES:
		for p in PARTS[cat]:
			if p["id"] == id:
				return cat
	return ""


func find_item(id: String) -> Dictionary:
	for cat in CATEGORIES:
		for p in PARTS[cat]:
			if p["id"] == id:
				return p
	return {}


func find_part(cat: String, id: String) -> Dictionary:
	for p in PARTS[cat]:
		if p["id"] == id:
			return p
	return PARTS[cat][0]


func mount_info(id: String) -> Dictionary:
	for m in MOUNTS:
		if m["id"] == id:
			return m
	return {}


func find_pilot(id: String) -> Dictionary:
	for p in PILOTS:
		if p["id"] == id:
			return p
	return PILOTS[0]


func find_zone(id: String) -> Dictionary:
	for z in ZONES:
		if z["id"] == id:
			return z
	return ZONES[0]


func upgrade_price(u: Dictionary, lvl: int) -> int:
	return int(round(u["base"] * pow(1.6, lvl)))


# --- Управление -------------------------------------------------------------

func _setup_input() -> void:
	var keys = {
		"throttle_up": [KEY_W],
		"throttle_down": [KEY_S],
		"turn_left": [KEY_A],
		"turn_right": [KEY_D],
		"move_forward": [KEY_W],
		"move_back": [KEY_S],
		"move_left": [KEY_A],
		"move_right": [KEY_D],
		"run": [KEY_SHIFT],
		"jump": [KEY_SPACE],
		"interact": [KEY_E],
		"reload": [KEY_R],
		"map": [KEY_M, KEY_TAB],
		"pause": [KEY_ESCAPE],
		"fullscreen": [KEY_F11],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev = InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for a in ["fire_gun", "fire_rocket", "look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
	_add_mouse("fire_gun", MOUSE_BUTTON_LEFT)
	_add_mouse("fire_rocket", MOUSE_BUTTON_RIGHT)
	_add_mouse("interact", MOUSE_BUTTON_RIGHT)
	# Геймпад / Steam Deck
	_add_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_add_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_add_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_add_axis("throttle_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("throttle_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("turn_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("turn_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("fire_gun", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_axis("fire_rocket", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy("interact", JOY_BUTTON_A)
	_add_joy("jump", JOY_BUTTON_B)
	_add_joy("run", JOY_BUTTON_LEFT_STICK)
	_add_joy("reload", JOY_BUTTON_X)
	_add_joy("map", JOY_BUTTON_BACK)
	_add_joy("pause", JOY_BUTTON_START)


func _add_mouse(action: String, button: int) -> void:
	var ev = InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: int, value: float) -> void:
	var ev = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_joy(action: String, button: int) -> void:
	var ev = InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
