extends RefCounted
## A206: gestos táctiles de un dedo y movimiento continuo para carruseles y
## listas verticales (sin dibujo, independientes de la frecuencia de fotogramas).

const POS_TOL := 0.5
const FPS_TOL := 0.25


static func _touch(pos: Vector2, pressed: bool, index: int = 0, device: int = 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = device
	return ev


static func _drag(pos: Vector2, index: int = 0, device: int = 0) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.index = index
	ev.device = device
	return ev


static func _run_for(obj: Object, total_sec: float, hz: int) -> void:
	var dt := 1.0 / float(hz)
	var steps := roundi(total_sec * float(hz))
	for i in steps:
		obj.call("advance", dt)


func test_toque_frente_a_arrastre_en_el_umbral() -> Variant:
	var g := TouchGesture.new()
	var events: Array[String] = []
	var deltas: Array[Vector2] = []
	g.pressed.connect(func(_p: Vector2) -> void: events.append("pressed"))
	g.tapped.connect(func(_p: Vector2) -> void: events.append("tapped"))
	g.drag_started.connect(func(_p: Vector2) -> void: events.append("drag_started"))
	g.dragged.connect(func(d: Vector2) -> void: deltas.append(d))
	g.drag_ended.connect(func(_v: Vector2) -> void: events.append("drag_ended"))

	# Movimiento de 7.9 px (< 8 px): debe seguir siendo toque.
	g.handle_event(_touch(Vector2(10.0, 20.0), true, 0))
	g.advance(0.016)
	g.handle_event(_drag(Vector2(17.9, 20.0), 0))
	var dragging_below := g.is_dragging()
	g.advance(0.016)
	g.handle_event(_touch(Vector2(17.9, 20.0), false, 0))
	if dragging_below:
		return "7.9 px no debería iniciar arrastre"
	if events != ["pressed", "tapped"]:
		return "toque bajo umbral emitió %s" % str(events)
	if not deltas.is_empty():
		return "toque bajo umbral no debería emitir dragged: %s" % str(deltas)

	# Movimiento exacto de 8.0 px (== umbral): debe pasar a arrastre.
	events.clear()
	deltas.clear()
	g.handle_event(_touch(Vector2(10.0, 20.0), true, 0))
	g.advance(0.016)
	g.handle_event(_drag(Vector2(18.0, 20.0), 0))
	var dragging_at := g.is_dragging()
	g.advance(0.016)
	g.handle_event(_drag(Vector2(24.0, 20.0), 0))
	g.advance(0.016)
	g.handle_event(_touch(Vector2(24.0, 20.0), false, 0))
	if not dragging_at:
		return "8.0 px debería iniciar arrastre"
	if events != ["pressed", "drag_started", "drag_ended"]:
		return "arrastre en umbral emitió %s" % str(events)
	var total_delta := Vector2.ZERO
	for d in deltas:
		total_delta += d
	if total_delta.distance_to(Vector2(14.0, 0.0)) > 1e-4:
		return "delta acumulado inesperado: %s != (14, 0)" % str(total_delta)
	return true


func test_segundo_dedo_y_eventos_emulados_ignorados() -> Variant:
	var g := TouchGesture.new()
	var events: Array[String] = []
	g.pressed.connect(func(p: Vector2) -> void: events.append("pressed:%d" % int(p.x)))
	g.tapped.connect(func(p: Vector2) -> void: events.append("tapped:%d" % int(p.x)))
	g.drag_started.connect(func(_p: Vector2) -> void: events.append("drag_started"))

	var emu_used := g.handle_event(_touch(Vector2(5.0, 5.0), true, 0, InputEvent.DEVICE_ID_EMULATION))
	if emu_used or g.is_active():
		return "no debe aceptar toque emulado"

	var first_ok := g.handle_event(_touch(Vector2(10.0, 10.0), true, 0))
	var second_press := g.handle_event(_touch(Vector2(80.0, 10.0), true, 1))
	var second_drag := g.handle_event(_drag(Vector2(120.0, 10.0), 1))
	var second_release := g.handle_event(_touch(Vector2(120.0, 10.0), false, 1))
	if not first_ok or second_press or second_drag or second_release:
		return "segundo dedo no ignorado: first=%s p=%s d=%s r=%s" % [
			str(first_ok), str(second_press), str(second_drag), str(second_release)
		]
	if g.active_finger_index() != 0 or g.is_dragging():
		return "estado alterado por segundo dedo"

	g.handle_event(_touch(Vector2(10.0, 10.0), false, 0))
	if events != ["pressed:10", "tapped:10"]:
		return "eventos inesperados tras ignorar segundo dedo: %s" % str(events)
	return true


func test_cancelacion_no_emite_toque_ni_arrastre_final() -> Variant:
	var g := TouchGesture.new()
	var events: Array[String] = []
	g.pressed.connect(func(_p: Vector2) -> void: events.append("pressed"))
	g.tapped.connect(func(_p: Vector2) -> void: events.append("tapped"))
	g.drag_ended.connect(func(_v: Vector2) -> void: events.append("drag_ended"))
	g.cancelled.connect(func() -> void: events.append("cancelled"))

	g.handle_event(_touch(Vector2(20.0, 20.0), true, 0))
	g.cancel()
	var release_after := g.handle_event(_touch(Vector2(20.0, 20.0), false, 0))
	if release_after:
		return "soltar tras cancel() no debe consumirse"
	if events != ["pressed", "cancelled"]:
		return "cancelación de toque emitió %s" % str(events)

	events.clear()
	g.handle_event(_touch(Vector2(20.0, 20.0), true, 0))
	g.advance(0.016)
	g.handle_event(_drag(Vector2(40.0, 20.0), 0))
	g.cancel()
	if g.is_active() or g.is_dragging():
		return "cancel() dejó el gesto activo"
	if events != ["pressed", "cancelled"]:
		return "cancelación de arrastre emitió %s" % str(events)
	return true


func test_velocidad_ventana_80ms() -> Variant:
	var g := TouchGesture.new()
	var speeds: Array[Vector2] = []
	g.drag_ended.connect(func(v: Vector2) -> void: speeds.append(v))

	# Movimiento lento antiguo seguido de movimiento rápido en los últimos 80 ms.
	g.handle_event(_touch(Vector2(0.0, 0.0), true, 0))
	g.advance(0.200)
	g.handle_event(_drag(Vector2(10.0, 0.0), 0))
	g.advance(0.040)
	g.handle_event(_drag(Vector2(26.0, 0.0), 0))
	g.advance(0.040)
	g.handle_event(_touch(Vector2(42.0, 0.0), false, 0))
	if speeds.size() != 1:
		return "esperaba 1 velocidad, recibí %d" % speeds.size()
	# 32 px en 0.08 s = 400 px/s.
	if absf(speeds[0].x - 400.0) > 1.0 or absf(speeds[0].y) > 1.0:
		return "velocidad inesperada: %s != (400, 0)" % str(speeds[0])
	return true


func test_carrusel_lanzamiento_extremos_y_cercania() -> Variant:
	var c := CarouselMotion.new()
	c.configure(4, 100.0, 0)

	# Extremo izquierdo: no da la vuelta y aplica resistencia.
	c.prev()
	if c.target_index() != 0:
		return "prev() en 0 dio la vuelta a %d" % c.target_index()
	c.begin_drag()
	c.drag(40.0)
	var overscroll_left := c.position()
	if overscroll_left >= 0.0 or overscroll_left <= -40.0:
		return "resistencia izquierda fuera de rango: %.3f" % overscroll_left
	c.end_drag(500.0)
	if c.target_index() != 0:
		return "lanzamiento a la derecha en 0 debe seguir en 0, dio %d" % c.target_index()
	_run_for(c, 0.5, 60)
	if not c.is_settled() or absf(c.position()) > 1e-4:
		return "no regresó al extremo 0: pos=%.3f settled=%s" % [c.position(), str(c.is_settled())]

	# Lanzamiento rápido hacia la izquierda avanza exactamente 1 por gesto.
	c.begin_drag()
	c.drag(-20.0)
	c.end_drag(-400.0)
	if c.target_index() != 1:
		return "lanzamiento rápido desde 0 debió ir a 1, fue a %d" % c.target_index()

	# Incluso arrastrando 90 px y lanzando rápido, sigue siendo 1 (no 2).
	c.configure(4, 100.0, 0)
	c.begin_drag()
	c.drag(-90.0)
	c.end_drag(-600.0)
	if c.target_index() != 1:
		return "un gesto no debe saltar dos elementos: dio %d" % c.target_index()

	# Llega en ~0,2 s sin pasarse.
	c.configure(4, 100.0, 0)
	c.next()
	var overshot := false
	for i in 12:
		c.advance(1.0 / 60.0)
		if c.position() > 100.0:
			overshot = true
	if overshot:
		return "el carrusel se pasó del destino"
	if c.position() < 95.0:
		return "a 0,2 s aún no llegó cerca del destino: %.3f" % c.position()

	# Cercanía al centro.
	c.configure(3, 100.0, 1)
	if absf(c.proximity(1) - 1.0) > 1e-4 or absf(c.proximity(0)) > 1e-4 or absf(c.proximity(2)) > 1e-4:
		return "cercanía en reposo inesperada: [%.2f, %.2f, %.2f]" % [c.proximity(0), c.proximity(1), c.proximity(2)]

	# Extremo derecho: no da la vuelta.
	c.go_to(2)
	c.next()
	if c.target_index() != 2:
		return "next() en el último elemento dio la vuelta a %d" % c.target_index()
	return true


func test_lista_corta_extremos_reveal_y_tocar_para_detener() -> Variant:
	# Lista corta: el contenido cabe y no se mueve.
	var short_list := ScrollMotion.new()
	short_list.configure(4, 20.0, 100.0)
	if short_list.can_scroll() or short_list.max_scroll() != 0.0:
		return "lista corta no debería poder desplazarse"
	short_list.begin_drag()
	short_list.drag(-50.0)
	short_list.end_drag(-500.0)
	_run_for(short_list, 0.2, 60)
	if short_list.position() != 0.0 or short_list.is_moving():
		return "lista corta se movió: pos=%.3f moving=%s" % [short_list.position(), str(short_list.is_moving())]

	# Lista larga: 20 filas de 20 px = 400 px en vista de 100 px (max = 300).
	var list := ScrollMotion.new()
	list.configure(20, 20.0, 100.0)
	if not list.can_scroll() or absf(list.max_scroll() - 300.0) > 1e-4:
		return "max_scroll inesperado: %.3f" % list.max_scroll()

	# Tope superior con resistencia.
	list.begin_drag()
	list.drag(40.0)
	if list.position() >= 0.0 or list.position() <= -40.0:
		return "resistencia superior fuera de rango: %.3f" % list.position()
	list.end_drag(0.0)
	_run_for(list, 0.5, 60)
	if absf(list.position()) > 1e-4:
		return "no volvió al tope superior: %.3f" % list.position()

	# Inercia y tocar para detener: press() devuelve true y anula el movimiento.
	list.begin_drag()
	list.drag(-20.0)
	list.end_drag(-600.0)
	list.advance(0.05)
	if not list.is_moving():
		return "la lista debería seguir moviéndose por inercia"
	var stopped_by_touch := list.press()
	var pos_at_stop := list.position()
	_run_for(list, 0.2, 60)
	if not stopped_by_touch:
		return "tocar una lista en movimiento debe devolver true"
	if list.is_moving() or absf(list.position() - pos_at_stop) > 1e-4:
		return "la lista siguió moviéndose tras press(): %.3f -> %.3f" % [pos_at_stop, list.position()]
	if list.press():
		return "tocar una lista quieta debe devolver false"

	# reveal(): lleva la fila 10 (y=200..220) a quedar visible en vista de 100 px.
	list.configure(20, 20.0, 100.0)
	list.reveal(10)
	_run_for(list, 0.5, 60)
	var top := list.position()
	if 200.0 < top - 1e-3 or 220.0 > top + 100.0 + 1e-3:
		return "reveal(10) no dejó visible la fila 10: vista=[%.2f, %.2f]" % [top, top + 100.0]
	return true


func test_mismo_recorrido_final_a_30_60_y_120_hz() -> Variant:
	var carousel_positions: Array[float] = []
	var scroll_positions: Array[float] = []
	var reveal_positions: Array[float] = []
	for hz in [30, 60, 120]:
		var c := CarouselMotion.new()
		c.configure(5, 100.0, 0)
		c.go_to(2)
		_run_for(c, 0.1, hz)
		carousel_positions.append(c.position())

		var s := ScrollMotion.new()
		s.configure(30, 20.0, 100.0)
		s.begin_drag()
		s.drag(-10.0)
		s.end_drag(-500.0)
		_run_for(s, 0.5, hz)
		scroll_positions.append(s.position())

		var r := ScrollMotion.new()
		r.configure(30, 20.0, 100.0)
		r.reveal(12)
		_run_for(r, 0.1, hz)
		reveal_positions.append(r.position())

	for i in [1, 2]:
		if absf(carousel_positions[i] - carousel_positions[0]) > FPS_TOL:
			return "carrusel difiere por Hz: %s" % str(carousel_positions)
		if absf(scroll_positions[i] - scroll_positions[0]) > FPS_TOL:
			return "scroll con inercia difiere por Hz: %s" % str(scroll_positions)
		if absf(reveal_positions[i] - reveal_positions[0]) > FPS_TOL:
			return "reveal difiere por Hz: %s" % str(reveal_positions)
	return true


func test_evento_canceled_no_emite_toque_ni_drag_ended() -> Variant:
	var g := TouchGesture.new()
	var events: Array[String] = []
	g.pressed.connect(func(_p: Vector2) -> void: events.append("pressed"))
	g.tapped.connect(func(_p: Vector2) -> void: events.append("tapped"))
	g.drag_ended.connect(func(_v: Vector2) -> void: events.append("drag_ended"))
	g.cancelled.connect(func() -> void: events.append("cancelled"))

	# Cancelación del sistema durante un toque.
	g.handle_event(_touch(Vector2(20.0, 20.0), true, 0))
	var cancel_tap := _touch(Vector2(20.0, 20.0), false, 0)
	cancel_tap.canceled = true
	var consumed_tap := g.handle_event(cancel_tap)
	if not consumed_tap or g.is_active():
		return "toque con canceled debe consumirse y reiniciar estado"
	if events != ["pressed", "cancelled"]:
		return "toque con canceled emitió %s" % str(events)

	# Cancelación del sistema durante un arrastre.
	events.clear()
	g.handle_event(_touch(Vector2(20.0, 20.0), true, 0))
	g.advance(0.016)
	g.handle_event(_drag(Vector2(40.0, 20.0), 0))
	var cancel_drag := _touch(Vector2(40.0, 20.0), false, 0)
	cancel_drag.canceled = true
	var consumed_drag := g.handle_event(cancel_drag)
	if not consumed_drag or g.is_active() or g.is_dragging():
		return "arrastre con canceled debe consumirse y reiniciar estado"
	if events != ["pressed", "cancelled"]:
		return "arrastre con canceled emitió %s" % str(events)
	return true


func test_begin_drag_fuera_de_limites_no_salta() -> Variant:
	var tol := 1e-4

	# Carrusel fuera del extremo izquierdo.
	var c := CarouselMotion.new()
	c.configure(3, 100.0, 0)
	c.begin_drag()
	c.drag(40.0)
	c.end_drag(0.0)
	var c_left_before := c.position()
	c.begin_drag()
	c.drag(0.0)
	if absf(c.position() - c_left_before) > tol:
		return "carrusel saltó en extremo izquierdo: %.4f -> %.4f" % [c_left_before, c.position()]

	# Carrusel fuera del extremo derecho.
	c.configure(3, 100.0, 2)
	c.begin_drag()
	c.drag(-40.0)
	c.end_drag(0.0)
	var c_right_before := c.position()
	c.begin_drag()
	c.drag(0.0)
	if absf(c.position() - c_right_before) > tol:
		return "carrusel saltó en extremo derecho: %.4f -> %.4f" % [c_right_before, c.position()]

	# Scroll fuera del extremo superior.
	var s := ScrollMotion.new()
	s.configure(20, 20.0, 100.0)
	s.begin_drag()
	s.drag(40.0)
	s.end_drag(0.0)
	var s_top_before := s.position()
	s.begin_drag()
	s.drag(0.0)
	if absf(s.position() - s_top_before) > tol:
		return "scroll saltó en extremo superior: %.4f -> %.4f" % [s_top_before, s.position()]

	# Scroll fuera del extremo inferior.
	s.begin_drag()
	s.drag(-400.0)
	s.end_drag(0.0)
	var s_bot_before := s.position()
	s.begin_drag()
	s.drag(0.0)
	if absf(s.position() - s_bot_before) > tol:
		return "scroll saltó en extremo inferior: %.4f -> %.4f" % [s_bot_before, s.position()]
	return true
