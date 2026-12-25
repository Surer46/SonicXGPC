extends RefCounted
## Utilidades compartidas por las pruebas del motor (no empieza con test_,
## el runner no lo ejecuta). Los valores esperados NO se calculan aquí.

const PLAYER_SCENE := preload("res://engine/presentation/player/player.tscn")
const FF_RULES := preload("res://levels/final_fall/common/final_fall_rules.gd")


const BOSS_2 := preload("res://levels/final_fall/act_2/boss/act2_boss.gd")


## Level con acceso directo a cada jefe de Final Fall, para las pruebas que los
## arman o los miran uno a uno (el motor solo conoce level.bosses).
class BossLevel:
	extends Level
	var fang: FangBoss:
		get:
			return preload("res://engine/tests/helpers.gd").fang(self)
		set(v):
			preload("res://engine/tests/helpers.gd").set_boss(self, FangBoss, v)
	var eggman: EggmanBoss:
		get:
			return preload("res://engine/tests/helpers.gd").eggman(self)
		set(v):
			preload("res://engine/tests/helpers.gd").set_boss(self, EggmanBoss, v)
	var zone_boss: FinalFallAct2Boss:
		get:
			return preload("res://engine/tests/helpers.gd").zone_boss(self)
		set(v):
			preload("res://engine/tests/helpers.gd").set_boss(self, preload("res://engine/tests/helpers.gd").BOSS_2, v)


static func _boss_of(lv: Level, script: Script) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == script:
			return b
	return null


static func fang(lv: Level) -> FangBoss:
	return _boss_of(lv, FangBoss)


static func eggman(lv: Level) -> EggmanBoss:
	return _boss_of(lv, EggmanBoss)


## El jefe final del Acto 2.
static func zone_boss(lv: Level) -> FinalFallAct2Boss:
	return _boss_of(lv, BOSS_2)


## Pone (o quita, con null) el jefe de esa clase, respetando el orden de tick y
## de dibujo.
static func set_boss(lv: Level, script: Script, boss: BossActor) -> void:
	var list: Array = []
	for s: Script in [FangBoss, EggmanBoss, BOSS_2]:
		var b: BossActor = boss if s == script else _boss_of(lv, s)
		if b != null:
			list.append(b)
	lv.bosses = list


## Reglas de Final Fall para el acto indicado (1 o 2).
static func ff_rules(act := 1) -> ZoneRules:
	return FF_RULES.create(act)


## Asigna las reglas de Final Fall al nivel y devuelve su punto de inicio.
static func apply_ff_zone(lv: Level, act := 1) -> Vector2i:
	lv.zone = FF_RULES.create(act)
	return lv.zone.start_position


## Fang es solo de Knuckles. Para las pruebas que miran su pelea o su dibujo con
## la física de Sonic: deja que las reglas del Acto 1 lo creen también con él.
## Antes de cargar el nivel.
static func allow_fang_for_sonic(rules: ZoneRules) -> void:
	rules.fang_characters.append(PhysicsConstants.CHARACTER_SONIC)


## Lo mismo para una escena de acto todavía sin montar.
static func allow_fang_in_scene(scene: Node) -> void:
	scene._read_rules()
	allow_fang_for_sonic(scene._rules)


## Mapa de 128x16 celdas con suelo lleno (altura 16) en las filas 10..15.
## La superficie del suelo queda en y = 160 px.
static func flat_floor_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 10, 128, 6, full)
	return m


## Jugador de pie sobre flat_floor_map(), en x = 64 px, y = 140 px.
static func make_player(map: LevelCollisionMap, source: InputSource) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	p.collision_map = map
	p.input_source = source
	p.set_pixel_position(64, 140)
	return p


static func hold(right: bool, left: bool, frames: int) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(left, right), frames)


## Celda con las alturas dadas (por columna) y su ángulo. Los anchos se
## derivan contando, por fila, las columnas sólidas (válido para celdas cuyo
## sólido parte del borde derecho, como "/"). Desde A3 TileCollision acepta
## alturas y anchos con signo; las pruebas que los necesitan los arman a mano.
static func make_tile(h: Array, angle: int, derive_widths := true) -> TileCollision:
	var t := TileCollision.new()
	for c in 16:
		t.heights[c] = h[c]
	for r in 16:
		var n := 0
		if derive_widths:
			for c in 16:
				if h[c] >= 16 - r:
					n += 1
		t.widths[r] = n
	t.angle = angle
	return t


## Rampa "/" a 45° (ángulo 0xE0) sobre celdas (cx, cy) con cx + cy = 20 y
## cx en [cx_from, cx_to]; debajo, celdas llenas. Superficie: T(x) = 335 - x.
static func add_ramp_45(m: LevelCollisionMap, cx_from: int, cx_to: int) -> void:
	var h := []
	for c in 16:
		h.append(c + 1)
	var ramp := m.add_tile(make_tile(h, 0xE0))
	var full := m.add_tile(TileCollision.make_full())
	for cx in range(cx_from, cx_to + 1):
		var cy := 20 - cx
		if cy < 0 or cy > 15:
			continue
		m.set_cell(LevelCollisionMap.Layer.A, cx, cy, ramp)
		m.set_cell(LevelCollisionMap.Layer.B, cx, cy, ramp)
		if cy < 15:
			m.fill_rect(cx, cy + 1, 1, 15 - cy, full)


## Mapa de 64x16 vacío salvo la rampa de 45° en cx = 5..20.
static func ramp_45_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 16)
	add_ramp_45(m, 5, 20)
	return m


## Mapa de 64x16 con rampa "/" a ~22.5° (ángulo 0xF0): pares de celdas
## (alturas 1,1,2,2,..,8,8 y 9,9,..,16,16) que suben 16 px cada 32 px.
## El par k ocupa cx = 2k, 2k+1 en la fila cy = 15 - k (k = 0..15).
## Superficie: T(x) = 255 - floor(x / 2) (primer píxel sólido de la columna x).
static func ramp_22_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 16)
	var ha := []
	var hb := []
	for c in 16:
		ha.append(c / 2 + 1)
		hb.append(c / 2 + 9)
	var ta := m.add_tile(make_tile(ha, 0xF0))
	var tb := m.add_tile(make_tile(hb, 0xF0))
	var full := m.add_tile(TileCollision.make_full())
	for k in 16:
		var cy := 15 - k
		m.set_cell(LevelCollisionMap.Layer.A, 2 * k, cy, ta)
		m.set_cell(LevelCollisionMap.Layer.B, 2 * k, cy, ta)
		m.set_cell(LevelCollisionMap.Layer.A, 2 * k + 1, cy, tb)
		m.set_cell(LevelCollisionMap.Layer.B, 2 * k + 1, cy, tb)
		if cy < 15:
			m.fill_rect(2 * k, cy + 1, 2, 15 - cy, full)
	return m


## Jugador en el aire, con radios de rodar (como tras un salto), en subpíxeles.
static func make_air_player(map: LevelCollisionMap, source: InputSource, x_sub: int, y_sub: int, xsp: int, ysp: int) -> Player:
	var p := make_player(map, source)
	p.x_sub = x_sub
	p.y_sub = y_sub
	p.xsp = xsp
	p.ysp = ysp
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.width_radius = 7
	p.height_radius = 14
	return p


## Entrada: salto presionado en el frame 1 y sostenido hasta el frame held
## (inclusive); después nada. right/left se sostienen todo el tiempo.
static func jump_input(held: int, total: int, right := false, left := false) -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(left, right, false, false, true, true), 1)
	if held > 1:
		r.add(InputState.make(left, right, false, false, false, true), held - 1)
	r.add(InputState.make(left, right), maxi(total - held, 0))
	return r


## Avanza un tick de nivel: primero el agua (si hay) y después cada jugador,
## en el orden de la lista (como hará el nivel: WaterLevel.update antes de la
## física). Repite frames veces.
static func step_level(wl: WaterLevel, players: Array, frames := 1) -> void:
	for i in frames:
		if wl != null:
			wl.update(players)
		for p in players:
			p.step()


## Jugador con agua asignada (referencia compartida, como collision_map).
static func make_water_player(map: LevelCollisionMap, source: InputSource, wl: WaterLevel) -> Player:
	var p := make_player(map, source)
	p.water_level = wl
	return p
