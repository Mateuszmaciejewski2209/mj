class_name HudDraw
extends Control
## Rysuje cały HUD poza sklepem i minimapą. Współrzędne w pikselach bazowych (960x540).

var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font


func _draw() -> void:
	var game := Game.inst
	if game == null or game.player == null:
		return
	var hud := game.hud
	var p := game.player
	var vs := get_viewport_rect().size
	var cx := vs.x * 0.5

	# --- lewy górny róg: HP i zasoby
	_panel(Rect2(8, 8, 272, 98))
	draw_rect(Rect2(18, 18, 160, 12), Color("3a1418"))
	draw_rect(Rect2(18, 18, 160.0 * p.hp / p.max_hp, 12), Color("d94848"))
	draw_rect(Rect2(18, 18, 160.0 * p.hp / p.max_hp, 2), Color("ff8a8a"))
	draw_rect(Rect2(18, 18, 160, 12), HumanoidArt.OUTLINE, false, 2.0)
	_text(Vector2(186, 30), "%d/%d" % [int(p.hp), int(p.max_hp)], 14)
	_icon("deski", Vector2(24, 64))
	_text(Vector2(36, 70), str(game.planks), 16)
	_icon("amunicja", Vector2(80, 64))
	_text(Vector2(92, 70), str(game.ammo), 16, Color("ff5a5a") if game.ammo == 0 else Color.WHITE)
	_icon("zlom", Vector2(144, 64))
	_text(Vector2(156, 70), str(game.scrap), 16)
	_icon("apteczka", Vector2(202, 64))
	_text(Vector2(214, 70), "%d" % game.medkits, 16)
	_weapon_bar(p, Vector2(18, 94))
	_text(Vector2(14, 126), game.house.floor_names[p.lvl], 14, Color("d6f1ff"))

	# --- coop: drużyna
	if Net.online():
		var y := 150.0
		var me: Player = game.player
		_text(Vector2(14, y), "%s (ty)" % _tag(me), 13, me.palette["shirt"].lightened(0.35))
		for mate: Player in game.players.values():
			if mate.is_local:
				continue
			y += 18.0
			var status := "nie żyje" if mate.dead else "%d/%d · %s" % [int(mate.hp), int(mate.max_hp),
				game.house.floor_names[mate.lvl]]
			_text(Vector2(14, y), "%s  %s" % [_tag(mate), status], 13,
				Color("9a9aa4") if mate.dead else mate.palette["shirt"].lightened(0.35))

	# --- środek góra: faza i czas
	var title := ""
	var big := ""
	var hint := ""
	var big_col := Color.WHITE
	match game.phase:
		Game.Phase.PREP:
			title = "PRZYGOTOWANIE"
			big = _fmt(game.time_left)
			hint = "[Enter] zacznij falę teraz"
			if game.time_left < 10.0:
				big_col = Color("ff5a5a")
		Game.Phase.WAVE:
			title = "FALA %d" % game.wave
			big = "Wrogowie: %d" % game.enemies_left()
			big_col = Color("ffb0a0")
		Game.Phase.BREAK:
			title = "PRZERWA"
			big = _fmt(game.time_left)
			hint = "Sklepikarz na parterze · [Enter] następna fala"
		Game.Phase.OVER:
			title = "KONIEC"
	_text_c(cx, 24, title, 16, Color("e3c26b"))
	if big != "":
		_text_c(cx, 54, big, 28 if game.phase != Game.Phase.WAVE else 20, big_col)
	if hint != "":
		_text_c(cx, 72, hint, 12, Color("b0b0b8"))

	# --- alarmy o atakowanych wejściach
	var attacked: Array[String] = []
	var now := Time.get_ticks_msec() / 1000.0
	for e in game.house.entrances:
		if now - e.last_hit < 0.6 and attacked.size() < 3 and not attacked.has(e.display_name()):
			attacked.append(e.display_name())
	if not attacked.is_empty():
		_text_c(cx, 96, "Atakują: " + ", ".join(PackedStringArray(attacked)), 14, Color("ff8a6a"))
	if hud.alert_t > 0.0:
		_text_c(cx, 120, hud.alert_text, 18, Color(1, 0.35, 0.3, minf(1.0, hud.alert_t)))

	# --- pasek HP bossa
	var boss := game.current_boss()
	if boss != null:
		var bw := 360.0
		var bar := Rect2(cx - bw * 0.5, 148, bw, 12)
		_text_c(cx, 142, EnemyTypes.display_name(boss.kind).to_upper(), 14, Color("ff9a8a"))
		draw_rect(bar.grow(2.0), HumanoidArt.OUTLINE)
		draw_rect(bar, Color(0.2, 0.05, 0.08, 0.9))
		var fill := bar
		fill.size.x = bw * clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		draw_rect(fill, Color("d8344a"))
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 3)), Color("ff7a86"))

	# --- zapowiedzi na środku ekranu
	if hud.announce_t > 0.0:
		var a := minf(1.0, hud.announce_t)
		_text_c(cx, vs.y * (0.42 if boss != null else 0.33), hud.announce_text, 24, Color(1, 1, 1, a))

	# --- dół: interakcja, brak amunicji, sterowanie
	if not p.interact.is_empty():
		var ok: bool = p.interact.get("ok", false)
		var hold: float = p.interact.get("hold", 0.0)
		var key := "[E przytrzymaj] " if hold > 0.0 else "[E] "
		_text_c(cx, vs.y - 56, (key if ok else "") + str(p.interact.get("text", "")), 16,
			Color.WHITE if ok else Color("c09090"))
	if game.ammo == 0 and game.phase == Game.Phase.WAVE and int(now * 3.0) % 2 == 0:
		_text_c(cx, vs.y - 84, "BRAK NABOI!", 20, Color("ff5a5a"))
	if game.phase == Game.Phase.PREP:
		_text(Vector2(12, vs.y - 12), "WASD ruch · mysz celuj · LPM/Spacja atak (trzymaj = seria) · 1–3/kółko broń · E akcja · Q apteczka · Esc pauza", 12, Color("b0b0b8"))
	_text(Vector2(vs.x - 150, 174), "Zabici: %d" % game.kills, 14)
	_crosshair(p)

	# --- coop: śmierć lokalnego gracza
	if p.dead and game.phase != Game.Phase.OVER:
		_text_c(cx, vs.y * 0.42, "NIE ŻYJESZ", 32, Color("ff5a5a"))
		_text_c(cx, vs.y * 0.42 + 30, "Wrócisz do gry w przerwie, jeśli drużyna przetrwa falę.", 16)

	# --- pauza i koniec gry
	if game.phase == Game.Phase.OVER:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.65))
		_text_c(cx, vs.y * 0.4, "WSZYSCY POLEGLI" if Net.online() else "NIE PRZETRWAŁEŚ", 36, Color("ff5a5a"))
		_text_c(cx, vs.y * 0.4 + 36, "Przetrwane fale: %d    Twoje zabójstwa: %d    Czas: %s" % [game.waves_done, game.run_kills, Stats.format_time(game.run_time)], 18)
		_text_c(cx, vs.y * 0.4 + 92, "Wynik zapisany – zobacz w menu: Statystyki", 13, Color("b0b0b8"))
		var again := "[R] Spróbuj ponownie" if game.net.is_host() else "Host może zacząć od nowa"
		_text_c(cx, vs.y * 0.4 + 68, again + "    [M] Menu", 16, Color("e3c26b"))
	elif hud.menu_open and not hud.is_shop_open():
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5))
		_text_c(cx, vs.y * 0.45, "MENU – gra trwa dalej!" if Net.online() else "PAUZA", 36)
		_text_c(cx, vs.y * 0.45 + 32, "[Esc] wróć do gry    [M] wyjdź do menu", 16, Color("b0b0b8"))


func _fmt(t: float) -> String:
	var s := int(ceil(maxf(t, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


## Bronie gracza: klawisz, nazwa i poziom; ta w ręku na złoto, podkreślona.
func _weapon_bar(p: Player, pos: Vector2) -> void:
	const ROMAN := ["I", "II", "III", "IV", "V"]
	var x := pos.x
	for i in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		var s := "%d %s %s" % [i + 1, Weapons.name_of(w["id"]), ROMAN[clampi(w["level"], 1, 5) - 1]]
		var on := i == p.active
		var col := Color("e3c26b") if on else Color("8a8a94")
		_text(Vector2(x, pos.y), s, 12, col)
		var wd := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		if on:
			draw_rect(Rect2(x, pos.y + 3, wd, 2), col)
		x += wd + 10.0


## Celownik w miejscu kursora (kursor systemowy jest wtedy ukryty – patrz Hud).
## Łuk wokół pokazuje przeładowanie broni w ręku; czerwony = broń palna bez naboi.
func _crosshair(p: Player) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN or p.weapons.is_empty():
		return
	var m := get_local_mouse_position()
	var w: Dictionary = p.weapons[p.active]
	var s := Weapons.stats(w["id"], w["level"])
	var empty: bool = s["type"] == "gun" and Game.inst.ammo <= 0
	var col := Color("ff5a5a") if empty else Color(1, 1, 1, 0.92)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(m + d * 5.0, m + d * 13.0, Color(0, 0, 0, 0.75), 4.0)
		draw_line(m + d * 5.0, m + d * 13.0, col, 2.0)
	draw_rect(Rect2(m - Vector2.ONE, Vector2(2, 2)), col)
	var ready := 1.0 - clampf(float(w["cd"]) / maxf(0.01, s["interval"] * p.rate_mult), 0.0, 1.0)
	if ready < 1.0:
		draw_arc(m, 17.0, -PI * 0.5, -PI * 0.5 + TAU * ready, 24, Color(col, 0.75), 2.0)


func _panel(r: Rect2) -> void:
	draw_rect(r, Color(0.08, 0.06, 0.1, 0.8))
	draw_rect(r, Color("5a4a66"), false, 2.0)


func _text(pos: Vector2, s: String, size: int, col := Color.WHITE) -> void:
	draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85 * col.a))
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _text_c(center_x: float, y: float, s: String, size: int, col := Color.WHITE) -> void:
	var width := 920.0
	var pos := Vector2(center_x - width * 0.5, y)
	draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, 5, Color(0, 0, 0, 0.85 * col.a))
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


## Ikonki rysowane w siatce 16 px i powiększane x2 (placeholder).
func _icon(kind: String, at: Vector2) -> void:
	draw_set_transform(at, 0.0, Vector2(2, 2))
	match kind:
		"deski":
			draw_rect(Rect2(-4, -3, 8, 2), Color("b07a3e"))
			draw_rect(Rect2(-4, 0, 8, 2), Color("9a6532"))
		"amunicja":
			draw_rect(Rect2(-3, -3, 6, 5), Color("c9a227"))
			draw_rect(Rect2(-3, -1, 6, 1), Color("7d6418"))
		"zlom":
			draw_rect(Rect2(-2, -3, 4, 4), Color("b8c0c8"))
			draw_rect(Rect2(-1, -4, 2, 6), Color("b8c0c8"))
		"apteczka":
			draw_rect(Rect2(-3, -4, 7, 6), Color("f0f0f0"))
			draw_rect(Rect2(0, -3, 1, 4), Color("d02c2c"))
			draw_rect(Rect2(-1, -2, 3, 2), Color("d02c2c"))
	draw_set_transform(Vector2.ZERO)


func _tag(p: Player) -> String:
	return p.nick if p.nick != "" else "G%d" % (p.slot + 1)
