class_name LevelObjectsView
extends Node2D
## Objetos del nivel dibujados con sus sprites originales (A21).
##
## SOLO DIBUJO: lee el estado de los objetos y del nivel y nunca escribe en
## ellos. Con o sin vista, la física, el orden de los ticks y los replays son
## idénticos. setup(level) arma los sprites; tick() se llama después de cada
## tick del nivel (level.ticked, como el parallax).
##
## Un Sprite2D por objeto (no un _draw por lotes): Godot solo vuelve a enviar
## lo que cambia, cada objeto lleva su propio z_index de capa y las pruebas
## pueden mirar cada sprite. Un _draw único tendría que redibujar todo cada vez
## que cambia un cuadro (los anillos cambian cada 7 ticks).
##
## Datos: animations.json y el manifiesto, con PlayerAnimationData (caché por
## object_handle, compartida). El object_handle y la capa de cada objeto salen
## del layout del nivel (level.layout_path), por id: los objetos del motor no
## necesitan guardarlos.
##
## Regla de visibilidad (docs/DECISIONES.md, A21). El layout y animations.json
## no traen la bandera "visible al inicio" del .mfa, así que sale del kind y de
## los eventos:
## - HIDDEN_KINDS no se dibujan nunca (disparadores, cambiadores de capa,
##   marcadores de inicio y agua); los anillos gigantes son kind "trigger" pero
##   se dibujan desde level.giant_rings.
## - De lo inerte (sin objeto en el motor) no se dibujan los enemigos y
##   peligros (jefes y cinemáticas sin portar), las plataformas que son
##   sensores (HIDDEN_BEHAVIORS) ni HIDDEN_OBJECTS.
## - Nada que no esté active y loaded.
##
## Posición: (x, y) del layout es el hotspot (como los Active de
## level_decor.gd). Los objetos del motor guardan el centro de la imagen del
## layout (convención de ObjectLoader); aquí se deshace esa cuenta.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd), como en player_animator.gd.

## Solo para leer las animaciones del resorte (nombres de estado).
const C = preload("res://engine/physics_constants.gd")
const MANIFEST := "res://assets/final_fall/images/manifest.json"
## Imágenes del .mfa sustituidas por arte propio (número de imagen -> PNG).
## A71: la caja Super (712) y su icono (107) muestran la esmeralda dorada del HUD.
const IMAGE_OVERRIDES := {
	712: "res://assets/ui/hud/caja_super.png",
	107: "res://assets/ui/hud/efecto_super.png",
}
## Explosiones, puntos, destellos y restos (A28).
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
## Efectos del jugador: boost, polvo, escudos, invencibilidad (A36).
const PLAYER_EFFECTS := preload("res://engine/presentation/player/player_effects.gd")

## kind del layout que nunca se dibuja.
const HIDDEN_KINDS := ["trigger", "layer_switcher", "start_marker", "water"]
## kind de lo inerte que no se dibuja (jefes y cinemáticas sin portar).
const HIDDEN_INERT_KINDS := ["enemy", "hazard"]
## params.behavior de plataformas que en el original son sensores sin dibujo
## (imágenes de máscara lisa: 1702, 2371, 4434, 4432 y el rombo 1381, que F9
## #1909 / F10 #1824 hacen invisible).
const HIDDEN_BEHAVIORS := ["speed_ramp", "speed_ramp_long", "speed_ramp_mirror",
	"corkscrew_collision", "rotate_hang"]
## Objetos ocultos al cargar: F10 #2137 los hace reaparecer.
const HIDDEN_OBJECTS := ["eggman chase big"]
## params.behavior de lo inerte que, con efectos, dibuja LevelEffects: el
## original tiene un solo 'Rotate Block', que #1910 (F10 #1825) lleva a las
## anclas, así que el del layout no se queda suelto.
const EFFECT_BEHAVIORS := ["rotate_block"]

## z de los objetos sin capa de LevelDecor (la del jugador).
# ESTIMADO: capa de los objetos creados en juego (DECISIONES.md, A21).
const DEFAULT_Z := 0
## Active 53 (F9 #2118 / F10 #2036: code=57, Bring to Front): mitad delantera
## del sacacorchos horizontal. Se dibuja en z = -1 (MiddleFront) aunque el
## layout (Acto 2 id 275) la ponga en capa 1, y después de PlayerEffects para
## tapar al jugador y sus escudos cuando su z_index pasa a -1 (A45).
const HANDLE_CORKSCREW_FRONT := 958
const CORKSCREW_FRONT_Z := -1

## Rana escondida (Mantis Badnik). #1624 (inicio del cuadro) hace code=61 [1] y
## code=57 (Bring to Front, como en player_effects.gd). HIPÓTESIS: code=61 es
## "Move to Layer" (ningún documento del repo lo confirma, pero [1] y [2]
## coinciden con las capas del layout). Los números de capa de Fusion empiezan
## en 1: [1] es la capa 0 (Level (Low), z -3), así que la rana queda delante
## del decorado Low y detrás del terreno Middle, metida en la tierra.
## #1650 la pasa a [2] (capa 1, Middle, z -2) con code=58 (Send to Back) solo
## cuando AltVal 0:A > -8; A empieza en -12 y sube 0.4 por tick, así que sigue
## escondida los primeros ticks del salto y sale del suelo a los 2/3 de la
## velocidad inicial. Desde ahí y al aterrizar se dibuja como el resto.
const FROG_HIDDEN_Z := -3
## ysp de la rana en Low: A > -8 con A = ysp * 3 / 256 da ysp > -682.67. El
## port sube 34 por tick desde -1024, así que sigue escondida con ysp = -684
## (11.º tick del salto, contando el del salto) y sale en el 12.º (ysp = -650).
const FROG_HIDDEN_YSP := -682
## z de la capa del layout: valor por defecto de _draw_entry.
const Z_FROM_LAYER := 1 << 30

## Culling: solo se muestran y actualizan los sprites cuyo hotspot está a menos
## de su alcance (lo más lejos del hotspot que llega alguna de sus imágenes)
## más CULL_MARGIN px de la vista. El alcance es por objeto porque hay imágenes
## muy altas (la barrera, 704 px).
const CULL_MARGIN := 32


# --- Estados con animación propia (DECISIONES.md, A21: tabla de citas) -------
## Fusion: dirección 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16

## Animación base de cualquier objeto.
const ANIM_BASE := 0
## Resorte disparado: F9 #1229 / #1238, F10 #1143 / #1152 / #1153.
const ANIM_SPRING_FIRED := 1
## Lamp Post encendido: F9 #1928 / F10 #1843.
const ANIM_LAMP_LIT := 12
## Motobug: #2182 parado, #2183 arranca, #2188 vuelve a 0 al acabar la 2.
const ANIM_MOTOBUG_STOPPED := 1
const ANIM_MOTOBUG_RESUME := 2
## Mantis: #1649 en el suelo, #1632 / #1648 ataque, #1645 / #1646 salto.
const ANIM_FROG_LANDED := 1
const ANIM_FROG_ATTACK := 2
const ANIM_FROG_JUMP := 5
## Buzzbomber: #1279 / #1281 vuelo, #1280 disparo.
const ANIM_BUZZ_FLY := 1
const ANIM_BUZZ_FIRE := 6
## Crabmeat: #1304 camina, #1305 pausa de disparo.
const ANIM_CRAB_WALK := 1
const ANIM_CRAB_FIRE := 6
## Shooter bot: #1705 dispara (#1706 vuelve a 0).
const ANIM_SHOOTER_FIRE := 6
## Asteron: #2191 armado.
const ANIM_ASTERON_ARMED := 1
## Butterfly: #1678 ataque (vertical, aguijón abajo).
const ANIM_BUTTERFLY_ATTACK := 6

## Objetos que crean los eventos (no están en el layout): object_handle.
## Destello del anillo: 'Active 24' (F9 #1058), animación 4.
const HANDLE_RING_SPARKLE := 306
const ANIM_RING_SPARKLE := 4
## 'Monitor_Broken' (F9 #1117-#1119).
const HANDLE_MONITOR_BROKEN := 406
## 'Object_MovingRing' (anillos perdidos).
const HANDLE_LOST_RING := 417
## BadnikProjectile.object_name -> object_handle.
const PROJECTILE_HANDLES := {
	"crabmeat_shot": 352,   # Badnik_Crabmeat_Bullet
	"buzzbomber_shot": 416, # Badnik_Buzzbomber_Bullet
	"shooter_bullet": 1142, # Shooterbullet
}
## Lengua de la Mantis: frogtongueleft / frogtongueright (#1633 / #1634).
const HANDLE_TONGUE_LEFT := 989
const HANDLE_TONGUE_RIGHT := 1033
## Flechas del Asteron, por signo de la velocidad: stararrowup, stararrowl,
## stararrowr, stararrowdl y stararrowdr.
const HANDLE_ARROW_UP := 1080
const HANDLE_ARROW_LEFT := 908
const HANDLE_ARROW_RIGHT := 912
const HANDLE_ARROW_DOWN_LEFT := 916
const HANDLE_ARROW_DOWN_RIGHT := 907


## Estado de dibujo de un sprite.
class Entry:
	extends RefCounted
	var sprite: Sprite2D = null
	var handle := -1
	## Id del layout (-1 = creado en tiempo de ejecución): orden de dibujo.
	var order := -1
	var data: PlayerAnimationData = null
	## Alcance de sus imágenes desde el hotspot, en px.
	var reach := 0
	var anim := -1
	var direction := -1
	var frame := 0
	var accumulator := 0
	var loops := 0
	var finished := false
	## true = se debe dibujar (aunque el culling lo oculte).
	var shown := false
	## Pasada en la que se avanzó la animación por última vez.
	var advanced_at := 0
	## Última pasada de tick() que lo vio.
	var seen := 0


## Número de imagen -> textura sustituta ya cargada (caché compartida).
static var _override_textures := {}


## Textura final de una imagen: la sustituta de IMAGE_OVERRIDES si existe, o
## fallback si se usa la original del .mfa.
static func texture_for_image(image_id: int, fallback: Texture2D) -> Texture2D:
	if not IMAGE_OVERRIDES.has(image_id):
		return fallback
	if not _override_textures.has(image_id):
		var path: String = IMAGE_OVERRIDES[image_id]
		var tex: Texture2D = load(path)
		if tex == null:
			push_error("LevelObjectsView: no se pudo cargar %s" % path)
			return fallback
		_override_textures[image_id] = tex
	return _override_textures[image_id]


## false = sin culling por cámara (pruebas y mediciones).
var culling := true
## Cuántos sprites hay creados (visibles o no), sin contar los efectos.
var sprite_count := 0
## false = sin efectos (A28). Se lee en setup().
var effects_enabled := true
## Nodo de los efectos (null si no hay).
var effects: EFFECTS = null
## Nodo de los efectos del jugador (null si no hay).
var player_effects: PLAYER_EFFECTS = null

var _level: Level = null
## id del layout -> entrada de "objects".
var _layout := {}
## índice de capa del layout -> z_index.
var _layer_z := {}
var _images := {}
## object_handle -> PlayerAnimationData (null si no está en animations.json).
var _data := {}
## clave -> Entry.
var _entries := {}
var _pass := 0
## params.part / enemy_type / hazard_type -> ids del layout, en orden.
var _ids_by_part := {}
## clave del destello -> {x, y, layer} de los anillos recién recogidos.
var _sparkles := {}
## Contador para dar clave única a cada destello de anillo perdido.
var _sparkle_seq := 0
## id del layout de lo inerte -> si se dibuja (se decide una vez).
var _inert_ok := {}
## object_handle -> alcance de sus imágenes.
var _reach := {}
## Rectángulo de la vista ampliado con CULL_MARGIN.
var _near_rect := Rect2i()


## Arma los sprites del nivel cargado y deja la vista en su estado inicial.
## Devuelve false (con push_error) si el nivel no tiene un layout cargado.
func setup(level: Level) -> bool:
	clear()
	if level == null or not level.loaded or not level.has_layout:
		push_error("LevelObjectsView.setup: el nivel no está cargado con layout")
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(level.layout_path))
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if typeof(data) != TYPE_DICTIONARY or typeof(manifest) != TYPE_DICTIONARY:
		push_error("LevelObjectsView.setup: no se pudo leer %s o %s" % [level.layout_path, MANIFEST])
		return false
	_level = level
	if not level.lost_ring_collected.is_connected(_on_lost_ring_collected):
		level.lost_ring_collected.connect(_on_lost_ring_collected)
	_images = manifest["images"]
	for l: Dictionary in data.get("layers", []):
		var spec: Variant = LevelDecor.LAYER_SPEC.get(str(l.get("name", "")))
		if spec != null:
			_layer_z[int(l["index"])] = int(spec["z"])
	for e: Dictionary in data.get("objects", []):
		_layout[int(e["id"])] = e
		var params: Dictionary = e["params"]
		for k in ["part", "enemy_type", "hazard_type"]:
			if params.has(k):
				var part := str(params[k])
				if not _ids_by_part.has(part):
					_ids_by_part[part] = []
				_ids_by_part[part].append(int(e["id"]))
	if effects_enabled:
		effects = EFFECTS.new()
		effects.name = "Effects"
		add_child(effects)
		effects.setup(level, _hotspot_of, _handle_of, texture_for_image)
		player_effects = PLAYER_EFFECTS.new()
		player_effects.name = "PlayerEffects"
		add_child(player_effects)
		player_effects.setup(level)
	tick()
	_sort_children()
	return true


func clear() -> void:
	if _level != null and is_instance_valid(_level) \
			and _level.lost_ring_collected.is_connected(_on_lost_ring_collected):
		_level.lost_ring_collected.disconnect(_on_lost_ring_collected)
	for c in get_children():
		remove_child(c)
		c.free()
	_entries.clear()
	_layout.clear()
	_layer_z.clear()
	_data.clear()
	_ids_by_part.clear()
	_sparkles.clear()
	_sparkle_seq = 0
	_inert_ok.clear()
	_reach.clear()
	_level = null
	sprite_count = 0
	effects = null
	player_effects = null


## Un tick de dibujo: lee el nivel y actualiza los sprites.
func tick() -> void:
	if _level == null or not is_instance_valid(_level):
		return
	_pass += 1
	var cam := _level.camera
	_near_rect = Rect2i(Vector2i(cam.cam_x, cam.view_y()), cam.screen_size()).grow(CULL_MARGIN)
	for r: Ring in _level.rings:
		_put_ring(r)
	for list: Array in [_level.spikes, _level.spiked_rams, _level.knux_rocks, _level.platforms]:
		for o: LevelObject in list:
			_put_object(o, o.active and o.loaded)
	for s: Spring in _level.springs:
		_put_object(s, s.active and s.loaded, _spring_anim(s))
	for m: Monitor in _level.monitors:
		_put_object(m, m.active and m.loaded, ANIM_BASE, DIR_RIGHT,
			HANDLE_MONITOR_BROKEN if m.broken else -1)
	for b: Badnik in _level.badniks:
		_put_object(b, b.active and b.loaded, _badnik_anim(b),
			DIR_LEFT if b.facing_left else DIR_RIGHT, -1, _badnik_z(b))
	for lp: LampPost in _level.lamp_posts:
		_put_object(lp, lp.active and lp.loaded, ANIM_LAMP_LIT if _is_lit(lp) else ANIM_BASE)
	for bp: BossPlatform in _level.boss_platforms:
		# F9 #5: reaparecen al activarse el grupo 214 (empieza el jefe).
		_put_object(bp, _level.act_end != null and _level.act_end._boss_requested)
	for r: GiantRing in _level.giant_rings:
		_put_at_hotspot(r.get_instance_id(), r.id, r.x, r.y, r.active)
	for e: Dictionary in _level.inert_objects:
		var id := int(e["id"])
		if not _inert_ok.has(id):
			_inert_ok[id] = _inert_visible(id)
		if _inert_ok[id]:
			_put_at_hotspot("inert%d" % id, id, int(e["x"]), int(e["y"]), true)
	_put_fang()
	_put_eggman()
	_put_act_end()
	for r: LostRing in _level.lost_rings:
		_put_centered(r.get_instance_id(), HANDLE_LOST_RING, r.x, r.y, r.active)
	for p: BadnikProjectile in _level.projectiles:
		_put_centered(p.get_instance_id(), _projectile_handle(p), p.x, p.y, p.active)
	_put_sparkles()
	_drop_unseen()
	if effects != null:
		effects.tick(_near_rect, culling)
	if player_effects != null:
		player_effects.tick(_near_rect, culling)


## Sprite de la clave (para pruebas): instance_id del objeto, "inertN", ...
func sprite_of(key: Variant) -> Sprite2D:
	var e: Entry = _entries.get(key)
	return e.sprite if e != null else null


## Sprites que se están mostrando (tras el culling).
func visible_count() -> int:
	var n := 0
	for e: Entry in _entries.values():
		if e.sprite.visible:
			n += 1
	return n


func _inert_visible(id: int) -> bool:
	var e: Variant = _layout.get(id)
	if e == null:
		return false
	var kind := str(e["kind"])
	if kind in HIDDEN_KINDS or kind in HIDDEN_INERT_KINDS or str(e["object"]) in HIDDEN_OBJECTS:
		return false
	var behavior := str((e["params"] as Dictionary).get("behavior", ""))
	if effects != null and behavior in EFFECT_BEHAVIORS:
		return false
	return not behavior in HIDDEN_BEHAVIORS


## Anillo: al pasar de dibujado a recogido deja un destello.
func _put_ring(r: Ring) -> void:
	var key := r.get_instance_id()
	var e: Entry = _entries.get(key)
	if not r.active and e != null and e.shown:
		var le: Dictionary = _layout[r.id]
		_sparkles["spark%d" % key] = {"x": r.x, "y": r.y, "layer": int(le["layer"])}
	_put_object(r, r.active and r.loaded)


## Anillo perdido recogido: destello en su posición, en la capa de los anillos
## caídos (-1, la misma que usa _put_centered con HANDLE_LOST_RING). Un mismo
## tick puede traer varios: cada uno lleva su clave.
func _on_lost_ring_collected(px: int, py: int) -> void:
	if _level == null:
		return
	_sparkle_seq += 1
	_sparkles["lspark%d" % _sparkle_seq] = {"x": px, "y": py, "layer": -1}


## Destellos vivos: se borran el tick siguiente a terminar la animación.
func _put_sparkles() -> void:
	var done: Array = []
	for key: String in _sparkles:
		var old: Entry = _entries.get(key)
		if old != null and old.finished:
			done.append(key)
			continue
		var s: Dictionary = _sparkles[key]
		var e := _draw_entry(key, -1, HANDLE_RING_SPARKLE, s["layer"], s["x"], s["y"], true,
			ANIM_RING_SPARKLE, DIR_RIGHT)
		_center(e)
		# Fuera de la vista no avanzaría nunca hasta su fin: se descarta.
		if not e.sprite.visible:
			done.append(key)
	for key: String in done:
		_sparkles.erase(key)


func _spring_anim(s: Spring) -> int:
	# ESTIMADO: resortes horizontales y hacia abajo y duración del disparo
	# (DECISIONES.md, A21).
	# El resorte dice si está disparado con su animación de Obj41.
	var fired := s.anim == C.SPRING_ANIM_V_FIRE or s.anim == C.SPRING_ANIM_H_FIRE \
		or s.anim == C.SPRING_ANIM_D_FIRE
	return ANIM_SPRING_FIRED if fired else ANIM_BASE


## z de un badnik: la rana sigue en Low (#1624) hasta que el salto la saca del
## suelo (#1650, ysp > FROG_HIDDEN_YSP); después vuelve a su capa del layout.
func _badnik_z(b: Badnik) -> int:
	if b is Frog:
		var f := b as Frog
		if not f.jumped or f.ysp <= FROG_HIDDEN_YSP:
			return FROG_HIDDEN_Z
	return Z_FROM_LAYER


func _badnik_anim(b: Badnik) -> int:
	if b is Motobug:
		if (b as Motobug).stopped():
			return ANIM_MOTOBUG_STOPPED
		# #2183 / #2188: la 2 solo al arrancar; se recuerda en la vista.
		var e: Entry = _entries.get(b.get_instance_id())
		if e != null and (e.anim == ANIM_MOTOBUG_STOPPED or (e.anim == ANIM_MOTOBUG_RESUME and not e.finished)):
			return ANIM_MOTOBUG_RESUME
		return ANIM_BASE
	if b is Frog:
		var f := b as Frog
		if not f.jumped:
			return ANIM_BASE
		if not f.landed:
			return ANIM_FROG_JUMP
		return ANIM_FROG_ATTACK if f.attacking else ANIM_FROG_LANDED
	if b is Buzzbomber:
		return ANIM_BUZZ_FIRE if (b as Buzzbomber).state == Buzzbomber.State.FIRING else ANIM_BUZZ_FLY
	if b is Crabmeat:
		return ANIM_CRAB_FIRE if (b as Crabmeat).paused() else ANIM_CRAB_WALK
	if b is ShooterBot:
		return ANIM_SHOOTER_FIRE if (b as ShooterBot).firing else ANIM_BASE
	if b is Asteron:
		return ANIM_ASTERON_ARMED if (b as Asteron).armed else ANIM_BASE
	if b is Butterfly:
		return ANIM_BUTTERFLY_ATTACK if (b as Butterfly).attacking else ANIM_BASE
	return ANIM_BASE


## Encendido por cualquier jugador (en el original solo hay uno).
func _is_lit(lp: LampPost) -> bool:
	for p: Player in _level.players:
		if lp.is_lit(p):
			return true
	return false


func _projectile_handle(p: BadnikProjectile) -> int:
	if p is Frog.Tongue:
		return HANDLE_TONGUE_LEFT if (p as Frog.Tongue).pull_xsp > 0 else HANDLE_TONGUE_RIGHT
	if p.object_name == "asteron_arrow":
		if p.ysp < 0:
			return HANDLE_ARROW_UP
		if p.ysp == 0:
			return HANDLE_ARROW_LEFT if p.xsp < 0 else HANDLE_ARROW_RIGHT
		return HANDLE_ARROW_DOWN_LEFT if p.xsp < 0 else HANDLE_ARROW_DOWN_RIGHT
	return PROJECTILE_HANDLES.get(p.object_name, -1)


## Minijefe: cuerpo, bala y huida (x, y son hotspots). La animación ya la
## calcula FangBoss (#121, #122, #135, #136).
func _put_fang() -> void:
	var f := _level.fang
	if f == null:
		return
	_put_at_hotspot(f.get_instance_id(), f.id, f.x, f.y, f.active and f.visible, f.anim,
		DIR_LEFT if f.facing_left else DIR_RIGHT)
	for id: int in _ids_by_part.get("fang_projectile", []):
		_put_at_hotspot("fang_bullet", id, f.bullet_x, f.bullet_y, f.bullet_active, ANIM_BASE,
			DIR_LEFT if f.bullet_left else DIR_RIGHT)
	for id: int in _ids_by_part.get("fang_escape", []):
		_put_at_hotspot("fang_escape", id, f.escape_x, f.escape_y, f.escape_active)


## A39: cuerpo, cañones y huida de Eggman (x, y son hotspots). La animación y la
## dirección las calcula EggmanBoss. 'Fire Ball' (#153) y 'Active 65' (#158) se
## ocultan cada tick; su fuego visible ('Active 81' y 'Active 82') lo pinta
## LevelEffects detrás del cuerpo y los cañones (A39c).
func _put_eggman() -> void:
	var boss := _level.eggman
	if boss == null or not boss.started:
		return
	_put_at_hotspot(boss.get_instance_id(), boss.id, boss.x, boss.y, boss.visible, boss.anim,
		DIR_LEFT if boss.facing_left else DIR_RIGHT)
	for id: int in _ids_by_part.get("cannon_right", []):
		_put_at_hotspot("cannon_r", id, boss.cannon_r.x, boss.cannon_r.y, boss.visible, boss.anim)
	for id: int in _ids_by_part.get("cannon_left", []):
		_put_at_hotspot("cannon_l", id, boss.cannon_l.x, boss.cannon_l.y, boss.visible, boss.anim)
	# 'Active object 12' (#2025): su única animación mira a la derecha.
	for id: int in _ids_by_part.get("eggman_body", []):
		_put_at_hotspot("eggman_escape", id, boss.escape_x, boss.escape_y, boss.escape_active)
	if boss.visible:
		_order_eggman(boss)


## #1989 / #1990: con E en (90, 270] el cañón R va delante del cuerpo y el L
## detrás; en el resto, al revés.
func _order_eggman(boss: EggmanBoss) -> void:
	var r_front := boss.spin_angle > 900 and boss.spin_angle <= 2700
	var keys: Array = ["cannon_l", boss.get_instance_id(), "cannon_r"]
	if not r_front:
		keys.reverse()
	for key: Variant in keys:
		var e: Entry = _entries.get(key)
		if e != null:
			move_child(e.sprite, -1)


## Letrero (anim de Signpost, #2049-#2054) y cápsula (#2062, #2077-#2082).
func _put_act_end() -> void:
	var end := _level.act_end
	if end == null:
		return
	var s := end.signpost
	if s != null:
		for id: int in _ids_by_part.get("signpost", []):
			_put_at_hotspot(s.get_instance_id(), id, s.x, s.y, true, s.anim)
	var cap := end.capsule
	if cap == null:
		return
	for id: int in _ids_by_part.get("capsule_base", []):
		_put_layout_entry(id)
	_put_at_hotspot(cap.get_instance_id(), cap.id, cap.x, cap.y, true, cap.anim)
	for id: int in _ids_by_part.get("capsule_button", []):
		_put_layout_entry(id)
	var animal_ids: Array = _ids_by_part.get("capsule_animal", [])
	for i in mini(animal_ids.size(), cap.animals.size()):
		var an: Dictionary = cap.animals[i]
		_put_at_hotspot("animal%d" % i, animal_ids[i], int(an["x"]), int(an["y"]), an["alive"],
			int(an["anim"]), DIR_LEFT if int(an["dir"]) < 0 else DIR_RIGHT)
	# #2065: las puertas del layout no existen; las que caen las crea el botón.
	var door_parts := ["capsule_door_left", "capsule_door_right"]
	for i in mini(cap.doors.size(), door_parts.size()):
		var door: Dictionary = cap.doors[i]
		for id: int in _ids_by_part.get(door_parts[i], []):
			_put_at_hotspot("door%d" % i, id, int(door["x"]), int(door["y"]), true)


## Pieza fija en su posición del layout.
func _put_layout_entry(id: int) -> void:
	var le: Dictionary = _layout[id]
	_put_at_hotspot("part%d" % id, id, int(le["x"]), int(le["y"]), true)


## Objeto creado en juego, con la imagen centrada en (px, py) (el centro de su
## caja de contacto).
# ESTIMADO: centrado de proyectiles, anillos perdidos y destellos
# (DECISIONES.md, A21).
func _put_centered(key: Variant, handle: int, px: int, py: int, show: bool) -> void:
	_center(_draw_entry(key, -1, handle, -1, px, py, show, ANIM_BASE, DIR_RIGHT))


func _center(e: Entry) -> void:
	if e.sprite.visible:
		e.sprite.offset = -(e.sprite.texture.get_size() / 2.0).floor()


## Objeto del motor con (x, y) = centro de la imagen del layout. handle >= 0
## cambia el objeto que se dibuja (monitor roto), en la misma posición.
## z_override cambia el z_index por defecto (el de la capa del layout).
func _put_object(o: LevelObject, show: bool, anim := ANIM_BASE, direction := DIR_RIGHT,
		handle := -1, z_override := Z_FROM_LAYER) -> void:
	var le: Variant = _layout.get(o.id)
	if le == null:
		return
	var drawn_handle := handle if handle >= 0 else int(le["object_handle"])
	var z := _z_of(int(le["layer"]), drawn_handle, z_override)
	# Atajo para lo que ya está montado y fuera de la vista.
	if culling and show:
		var e: Entry = _entries.get(o.get_instance_id())
		if e != null and e.shown and e.anim == anim and e.handle == drawn_handle \
				and not _near(o.x, o.y, 2 * e.reach):
			e.sprite.visible = false
			e.sprite.z_index = z
			e.seen = _pass
			return
	var off := _center_offset(int(le["image"]))
	_draw_entry(o.get_instance_id(), o.id, drawn_handle,
		int(le["layer"]), o.x - off.x, o.y - off.y, show, anim, direction, z_override)


## Objeto del layout id con su hotspot en (px, py).
func _put_at_hotspot(key: Variant, id: int, px: int, py: int, show: bool, anim := 0, direction := 0) -> void:
	var le: Variant = _layout.get(id)
	if le == null:
		return
	_draw_entry(key, id, int(le["object_handle"]), int(le["layer"]), px, py, show, anim, direction)


## Hotspot de un objeto del motor (que guarda el centro de su imagen del layout).
func _hotspot_of(o: LevelObject) -> Vector2i:
	var le: Variant = _layout.get(o.id)
	if le == null:
		return Vector2i(o.x, o.y)
	return Vector2i(o.x, o.y) - _center_offset(int(le["image"]))


## object_handle del objeto id del layout (-1 si no está).
func _handle_of(id: int) -> int:
	var le: Variant = _layout.get(id)
	return -1 if le == null else int(le["object_handle"])


## Hotspot -> centro, como ObjectLoader: c = p - h + (tamaño + 1) / 2.
func _center_offset(image: int) -> Vector2i:
	var img: Variant = _images.get(str(image))
	if img == null:
		return Vector2i.ZERO
	return Vector2i((int(img["width"]) + 1) / 2 - int(img["hotspot"][0]),
		(int(img["height"]) + 1) / 2 - int(img["hotspot"][1]))


## z_index de un sprite: la mitad delantera del sacacorchos manda; después el
## override (rana escondida) y, si no hay, el de la capa del layout.
func _z_of(layer: int, handle: int, z_override: int) -> int:
	if handle == HANDLE_CORKSCREW_FRONT:
		return CORKSCREW_FRONT_Z
	if z_override != Z_FROM_LAYER:
		return z_override
	return int(_layer_z.get(layer, DEFAULT_Z))


## Crea o actualiza el sprite de key y avanza su animación.
func _draw_entry(key: Variant, order: int, handle: int, layer: int, px: int, py: int, show: bool,
		anim: int, direction: int, z_override := Z_FROM_LAYER) -> Entry:
	var e: Entry = _entries.get(key)
	if e == null:
		e = Entry.new()
		e.order = order
		e.sprite = Sprite2D.new()
		e.sprite.centered = false
		e.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		e.sprite.z_index = _z_of(layer, handle, z_override)
		add_child(e.sprite)
		_entries[key] = e
		sprite_count += 1
	e.seen = _pass
	if handle != e.handle:
		e.handle = handle
		e.sprite.z_index = _z_of(layer, handle, z_override)
		BlendTable.apply_blend(e.sprite, handle)
		e.data = _data_for(handle)
		e.reach = _reach.get(handle, 0)
		e.anim = -1
	else:
		e.sprite.z_index = _z_of(layer, handle, z_override)
	e.shown = show and e.data != null
	if not e.shown:
		# Al volver a mostrarse empieza de nuevo, como un objeto recargado.
		e.sprite.visible = false
		e.anim = -1
		return e
	if culling and not _near(px, py, e.reach):
		# Fuera de la vista no se avanza, pero se anota cuándo empezó cada
		# animación para que al volver tenga la misma fase que sin culling.
		e.sprite.visible = false
		if anim != e.anim:
			_start(e, anim)
		return e
	e.sprite.visible = true
	_animate(e, anim, direction)
	e.sprite.position = Vector2(px, py)
	return e


## Primera imagen de la animación anim.
func _start(e: Entry, anim: int) -> void:
	e.anim = anim
	e.frame = 0
	e.accumulator = 0
	e.loops = 0
	e.finished = false
	e.advanced_at = _pass


## Elige animación y dirección, avanza la imagen y pone textura y hotspot.
func _animate(e: Entry, anim: int, direction: int) -> void:
	var index := anim if e.data.has_animation(anim) else int(e.data.animation_indices()[0])
	var d := e.data.get_direction(index, direction)
	if d == null:
		d = e.data.get_direction(index, e.data.directions(index)[0])
	if anim != e.anim:
		# Como PlayerAnimator: en el tick del cambio no se avanza.
		_start(e, anim)
	elif not e.finished:
		# Los ticks que pasó fuera de la vista se recuperan de una vez, para
		# que, por ejemplo, los anillos sigan en fase entre sí.
		_advance(e, d, _pass - e.advanced_at)
	e.advanced_at = _pass
	e.direction = d.direction
	var f := mini(e.frame, d.frame_count() - 1)
	e.sprite.texture = texture_for_image(d.images[f], d.textures[f])
	e.sprite.offset = Vector2(-d.hotspots[f])


## Acumulador de imágenes de PlayerAnimator (ESTIMADO allí: B7, sección 2),
## para ticks ticks de una vez.
func _advance(e: Entry, d: PlayerAnimationData.Direction, ticks: int) -> void:
	var count := d.frame_count()
	e.accumulator += clampi(d.speed, 0, PlayerAnimator.SPEED_MAX) * ticks
	var steps := e.accumulator / PlayerAnimator.FRAME_STEP
	e.accumulator %= PlayerAnimator.FRAME_STEP
	if steps == 0:
		return
	var back := clampi(d.repeat_frame, 0, count - 1)
	var target := e.frame + steps
	if target < count:
		e.frame = target
		return
	# Pasó la última imagen: cuántas veces y en cuál quedó.
	var over := target - count
	var cycle := count - back
	if d.repeat > 0:
		e.loops += 1 + over / cycle
		if e.loops >= d.repeat:
			e.finished = true
			e.accumulator = 0
			e.frame = count - 1
			return
	e.frame = back + over % cycle


func _data_for(handle: int) -> PlayerAnimationData:
	if not _data.has(handle):
		_data[handle] = PlayerAnimationData.for_object(handle)
		_reach[handle] = _reach_of(_data[handle])
	return _data[handle]


static func _reach_of(data: PlayerAnimationData) -> int:
	var reach := 0
	if data == null:
		return reach
	for anim: int in data.animation_indices():
		for direction: int in data.directions(anim):
			var d := data.get_direction(anim, direction)
			for i in d.frame_count():
				var h := d.hotspots[i]
				var size := Vector2i(texture_for_image(d.images[i], d.textures[i]).get_size())
				reach = maxi(reach, maxi(maxi(absi(h.x), absi(size.x - h.x)), maxi(absi(h.y), absi(size.y - h.y))))
	return reach


## (px, py) a menos de reach px del rectángulo de la vista ampliado.
func _near(px: int, py: int, reach: int) -> bool:
	return px >= _near_rect.position.x - reach and px < _near_rect.end.x + reach \
		and py >= _near_rect.position.y - reach and py < _near_rect.end.y + reach


## Borra los sprites de lo que ya no está en el nivel.
func _drop_unseen() -> void:
	var gone: Array = []
	for key: Variant in _entries:
		if (_entries[key] as Entry).seen != _pass:
			gone.append(key)
	for key: Variant in gone:
		var e: Entry = _entries[key]
		remove_child(e.sprite)
		e.sprite.free()
		_entries.erase(key)
		sprite_count -= 1


## Dentro de una capa, Fusion dibuja en orden de instancia (id del layout).
func _sort_children() -> void:
	var list := _entries.values()
	list.sort_custom(func(a: Entry, b: Entry) -> bool: return a.order < b.order)
	for i in list.size():
		move_child((list[i] as Entry).sprite, i)
	# Active 53 va tras PlayerEffects para tapar escudos cuando el jugador está detrás.
	for e: Entry in list:
		if e.handle == HANDLE_CORKSCREW_FRONT:
			move_child(e.sprite, -1)
