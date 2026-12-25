extends RefCounted
## A316: el replay guarda el botón de cambio y el botón táctil enseña a Tails
## hecho bola con sus colas.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const TMP := "user://test_a316_%d.sxr"


static func _state_list(s: InputState) -> Array:
	return [s.left, s.right, s.up, s.down, s.jump_pressed, s.jump_held, s.swap_pressed]


func test_a_mascaras() -> Variant:
	if ReplayFile.MASK_MAX != 127:
		return "MASK_MAX %d" % ReplayFile.MASK_MAX
	for mask in 128:
		var bits: Array = []
		for bit in 7:
			bits.append(mask & (1 << bit) != 0)
		var s := ReplayFile.state_of(mask)
		if _state_list(s) != bits or ReplayFile.mask_of(s) != mask:
			return "máscara %d: %s, de vuelta %d" % [mask, str(_state_list(s)), ReplayFile.mask_of(s)]
	return true


static func _text(body: String, ticks: int) -> String:
	return ("SXR 1\nframe 9\nrng_seed 1\nscreen 320 224\ngodot x\nticks %d\nbody\n%s"
			+ "checks\nhash 0\npos 0 0\nend\n") % [ticks, body]


## Un archivo de antes (máscaras de 6 bits) se lee igual; 128 se rechaza.
func test_b_archivo_antiguo_y_fuera_de_rango() -> Variant:
	var old := _text("2 2\n63 1\n", 3)
	var f := ReplayFile.new()
	if not f.from_text(old):
		return f.error_message
	var got: Array = f.frames.map(func(s: InputState) -> Array: return _state_list(s))
	var right := [false, true, false, false, false, false, false]
	var all := [true, true, true, true, true, true, false]
	if got != [right, right, all] or f.to_text() != old:
		return "archivo antiguo: %s" % str(got)
	if not ReplayFile.new().from_text(_text("127 1\n", 1)):
		return "la máscara 127 no carga"
	if ReplayFile.new().from_text(_text("128 1\n", 1)):
		return "la máscara 128 cargó"
	return true


static func _input() -> ReplayInput:
	var r := ReplayInput.new()
	var jump := InputState.make(false, false, false, false, true, true)
	r.add(InputState.make(), 30)
	r.add(jump, 1)
	r.add(InputState.make(false, false, false, false, false, true), 10)
	r.add(InputState.make(), 2)
	r.add(jump, 1)
	r.add(InputState.make(), 20)
	r.add(InputState.make(false, false, false, false, false, false, true), 1)
	r.add(InputState.make(), 30)
	return r


## Tails en un suelo plano: [hash, estado final, voló, canceló].
static func _play(source: InputSource, ticks: int) -> Array:
	var map := LevelCollisionMap.create(200, 200)
	var solid := map.add_tile(TileCollision.make_full())
	map.fill_rect(0, 70, 200, 4, solid)
	var p := H.make_player(map, source)
	p.character = TailsMoves.new()
	p.set_stand_radii()
	p.set_pixel_position(1000, 70 * C.TILE_SIZE - p.height_radius - 1)
	p.camera_top = 0
	var flight := (p.character as TailsMoves).flight
	var h := 0
	var flew := false
	var cancelled := false
	for i in ticks:
		var was := flight.active
		p.step()
		h = ReplayFile.hash_step(h, p)
		flew = flew or flight.active
		cancelled = cancelled or (was and not flight.active and not p.grounded)
	var out := [h, [p.x_sub, p.y_sub, p.ysp, p.rolling, p.grounded, flight.active], flew, cancelled]
	p.free()
	return out


func test_c_grabar_vuelo_cancelado() -> Variant:
	var ticks := _input().frames.size()
	var rec := RecordingInput.new(_input())
	var recorded := _play(rec, ticks)
	if not recorded[2] or not recorded[3]:
		return "el recorrido no vuela y cancela: %s" % str(recorded)
	var f := ReplayFile.new()
	f.frame = 9
	f.screen = Vector2i(320, 224)
	f.frames = rec.frames
	var path := TMP % OS.get_process_id()
	if not f.save(path):
		return f.error_message
	var loaded := ReplayFile.new()
	var ok := loaded.load(path)
	DirAccess.remove_absolute(path)
	if not ok:
		return loaded.error_message
	var played := _play(ReplayInput.new(loaded.frames), ticks)
	return true if played == recorded else "grabado %s, reproducido %s" % [str(recorded), str(played)]


func test_d_imagenes() -> Variant:
	var hd_side := 0
	for suffix: String in ["", "_pulsado"]:
		var file := "cambio_bola_tails%s.png" % suffix
		for dir: String in [TouchLayout.TEXTURE_DIR, TouchLayout.HD_DIR]:
			if not ResourceLoader.exists(dir + file):
				return "falta %s" % (dir + file)
		var size := (load(TouchLayout.TEXTURE_DIR + file) as Texture2D).get_size()
		if size != Vector2(32, 32):
			return "%s mide %s" % [file, str(size)]
		# La HD mide como la del botón de cambio normal, con su margen.
		var hd := (load(TouchLayout.HD_DIR + file) as Texture2D).get_size()
		var normal := (load(TouchLayout.HD_DIR + "cambio%s.png" % suffix) as Texture2D).get_size()
		if hd != normal:
			return "HD %s mide %s, esperado %s" % [file, str(hd), str(normal)]
		hd_side = int(hd.x)
	return true if hd_side > 32 else "HD sin ampliar: %d" % hd_side


func test_e_boton_en_vuelo() -> Variant:
	var moves := TailsMoves.new()
	moves.flight.active = true
	var tc := TouchControls.new()
	tc.setup(Vector2i(427, 240), UserSettings.new())
	tc.set_swap_use(moves.swap_use())
	var sprite := tc.button_sprite("cambio")
	var icon := sprite.texture.resource_path.get_file()
	var hd := TouchLayout.hd_piece(sprite)
	var hd_file := "" if hd.is_empty() else str((hd["texture"] as Texture2D).resource_path)
	tc.free()
	var got := [icon, hd_file]
	var want := ["cambio_bola_tails.png", TouchLayout.HD_DIR + "cambio_bola_tails.png"]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]
