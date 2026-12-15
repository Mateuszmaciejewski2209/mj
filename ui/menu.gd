extends Control
## Menu główne: gra solo, coop przez GD-Sync (LAN bez kluczy, online z kluczami API),
## kreator postaci (wygląd, nick, broń startowa – zapis w Profile) i statystyki gier (Stats).
## Argumenty do szybkich testów (Debug -> Customize Run Instances w edytorze):
##   --host [--autostart=2] [--lobby=nazwa]   --join [--lobby=nazwa]   --solo   --online
##   --page=postac|statystyki|coop   (otwiera od razu daną stronę menu)

const GAME_SCENE := "res://game/main.tscn"
const MAX_PLAYERS := 4
## Klucze API GD-Sync: addons/GD-Sync/keys.cfg albo zmienne GDSYNC_PUBLIC_KEY / GDSYNC_PRIVATE_KEY.
const KeyStore = preload("res://addons/GD-Sync/Scripts/KeyStore.gd")

var _look: Dictionary
var _backdrop: MenuBackdrop
var _dim: ColorRect
var _title_box: VBoxContainer
var _pages := {}
## Przycisk, który dostaje fokus po wejściu na stronę (domyślnie pierwszy).
var _focus := {}
var _page := ""
var _who: Label
var _main_status: Label

# coop
var _lobby_edit: LineEdit
var _status: Label
var _players: Label
var _buttons: VBoxContainer
var _start_btn: Button
var _leave_btn: Button
var _back_btn: Button
var _hosting := false
var _autostart := 0

# kreator
var _preview_box: VBoxContainer
var _preview: CharacterPreview
var _name_edit: LineEdit
var _cyclers := {}
var _swatches := {}

# statystyki
var _stats_body: VBoxContainer
var _reset_btn: Button
var _reset_armed := false


func _ready() -> void:
	Game._bind("fullscreen", [KEY_F11])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	_look = Profile.look().duplicate()

	_backdrop = MenuBackdrop.new()
	_backdrop.look = _look
	add_child(_backdrop)
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.02, 0.06, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	var left := VBoxContainer.new()
	left.position = Vector2(34, 18)
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	_title_box = VBoxContainer.new()
	_title_box.add_theme_constant_override("separation", -6)
	var title := UiTheme.label("MJ", 72, UiTheme.GOLD)
	title.add_theme_constant_override("outline_size", 12)
	_title_box.add_child(title)
	_title_box.add_child(UiTheme.label("Przetrwaj noc w domu", 16, UiTheme.MUTED))
	left.add_child(_title_box)
	var panel := PanelContainer.new()
	left.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	_pages["main"] = _build_main()
	_pages["solo"] = _build_solo()
	_pages["coop"] = _build_coop()
	_pages["postac"] = _build_creator()
	_pages["statystyki"] = _build_stats()
	for p: Control in _pages.values():
		stack.add_child(p)

	_preview_box = _build_preview()
	add_child(_preview_box)
	var foot := UiTheme.label("F11 – pełny ekran   ·   prototyp", 12, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	foot.position -= Vector2(16, 10)
	foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(foot)

	_show("main")
	GDSync.connected.connect(_on_connected)
	GDSync.connection_failed.connect(_on_connection_failed)
	GDSync.lobby_created.connect(_on_lobby_created)
	GDSync.lobby_creation_failed.connect(_on_lobby_creation_failed)
	GDSync.lobby_joined.connect(_on_lobby_joined)
	GDSync.lobby_join_failed.connect(_on_lobby_join_failed)
	GDSync.client_joined.connect(_on_clients_changed)
	GDSync.client_left.connect(_on_clients_changed)
	GDSync.expose_func(rpc_location)
	Net.host_location = ""
	_handle_args()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != "main" and not GDSync.is_active():
		_show("main")


func _show(page: String) -> void:
	_page = page
	for k in _pages:
		(_pages[k] as Control).visible = k == page
	var wide := page == "postac" or page == "statystyki"
	_title_box.visible = not wide and page != "coop"
	_dim.visible = wide
	_preview_box.visible = page == "postac"
	_backdrop.look = {} if wide else _look
	match page:
		"main":
			_who.text = "Grasz jako: %s" % _look["name"]
		"postac":
			_refresh_creator()
		"statystyki":
			_reset_armed = false
			_refresh_stats()
	var first: Button = _focus.get(page, _first_button(_pages[page]))
	if first != null:
		first.grab_focus.call_deferred()


func _first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).visible and not (c as Button).disabled:
			return c
		var b := _first_button(c)
		if b != null:
			return b
	return null


# --- strona główna -----------------------------------------------------------------

func _build_main() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(300, 0)
	box.add_theme_constant_override("separation", 8)

	box.add_child(UiTheme.button("Graj sam", _show.bind("solo"), 20, 44))
	box.add_child(UiTheme.button("Graj z innymi (do 4 osób)", _show.bind("coop")))
	box.add_child(UiTheme.button("Postać", _show.bind("postac")))
	box.add_child(UiTheme.button("Statystyki", _show.bind("statystyki")))
	box.add_child(UiTheme.button("Wyjdź", get_tree().quit))
	_who = UiTheme.label("", 13, UiTheme.MUTED)
	box.add_child(_who)
	_main_status = UiTheme.label(Net.menu_message, 14, Color("ffb0a0"))
	_main_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_main_status.custom_minimum_size = Vector2(300, 0)
	_main_status.visible = Net.menu_message != ""
	box.add_child(_main_status)
	Net.menu_message = ""
	return box


func _play_solo() -> void:
	Net.mode = Net.Mode.SOLO
	get_tree().change_scene_to_file(GAME_SCENE)


# --- coop ----------------------------------------------------------------------------

func _build_coop() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiTheme.label("Gra z innymi", 22, UiTheme.GOLD))
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	box.add_child(_buttons)
	var row := HBoxContainer.new()
	row.add_child(UiTheme.label("Lobby:", 16))
	_lobby_edit = LineEdit.new()
	_lobby_edit.text = Net.lobby_name
	_lobby_edit.max_length = 32
	_lobby_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_lobby_edit)
	_buttons.add_child(row)
	_buttons.add_child(UiTheme.button("Hostuj w sieci lokalnej (LAN)", _host.bind(Net.Mode.LAN), 16))
	_buttons.add_child(UiTheme.button("Dołącz w sieci lokalnej (LAN)", _join.bind(Net.Mode.LAN), 16))
	var host_online := UiTheme.button("Hostuj online", _host.bind(Net.Mode.ONLINE), 16)
	var join_online := UiTheme.button("Dołącz online", _join.bind(Net.Mode.ONLINE), 16)
	_buttons.add_child(host_online)
	_buttons.add_child(join_online)
	if not KeyStore.has_keys():
		host_online.disabled = true
		join_online.disabled = true
		var hint := UiTheme.label("Online wymaga kluczy GD-Sync: uruchom tools/ustaw-klucze-gdsync.bat, potem zrestartuj Steam i Godota.",
			13, UiTheme.MUTED)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(340, 0)
		_buttons.add_child(hint)
	_status = UiTheme.label("", 15, Color("ffb0a0"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(340, 0)
	box.add_child(_status)
	_players = UiTheme.label("", 15, Color("d6f1ff"))
	box.add_child(_players)
	box.add_child(_build_lobby_setup())
	_start_btn = UiTheme.button("Start gry", _start_game, 20, 44)
	_start_btn.visible = false
	box.add_child(_start_btn)
	_leave_btn = UiTheme.button("Rozłącz", _leave)
	_leave_btn.visible = false
	box.add_child(_leave_btn)
	_back_btn = UiTheme.button("Wróć", _show.bind("main"))
	box.add_child(_back_btn)
	return box


func _handle_args() -> void:
	var mode := Net.Mode.LAN
	for a in OS.get_cmdline_user_args():
		if a == "--online":
			mode = Net.Mode.ONLINE
		elif a.begins_with("--lobby="):
			_lobby_edit.text = a.trim_prefix("--lobby=")
		elif a.begins_with("--autostart="):
			_autostart = int(a.trim_prefix("--autostart="))
		elif a.begins_with("--page=") and _pages.has(a.trim_prefix("--page=")):
			_show(a.trim_prefix("--page="))
	var args := OS.get_cmdline_user_args()
	if args.has("--solo"):
		_play_solo.call_deferred()
	elif args.has("--host"):
		_show("coop")
		_host.call_deferred(mode)
	elif args.has("--join"):
		_show("coop")
		_join.call_deferred(mode)


func _host(mode: Net.Mode) -> void:
	_hosting = true
	_connect(mode)


func _join(mode: Net.Mode) -> void:
	_hosting = false
	_connect(mode)


func _connect(mode: Net.Mode) -> void:
	if mode == Net.Mode.ONLINE and not KeyStore.has_keys():
		_set_status("Brak kluczy GD-Sync – uruchom tools/ustaw-klucze-gdsync.bat.")
		return
	Net.mode = mode
	Net.lobby_name = _lobby_edit.text.strip_edges()
	if Net.lobby_name.length() < 3:
		_set_status("Nazwa lobby musi mieć co najmniej 3 znaki.")
		return
	_buttons.visible = false
	_back_btn.visible = false
	_leave_btn.visible = true
	_set_status("Łączenie…")
	if GDSync.is_active():
		_on_connected()
	elif mode == Net.Mode.LAN:
		GDSync.start_local_multiplayer()
	else:
		GDSync.start_multiplayer()


func _on_connected() -> void:
	if _hosting:
		_set_status("Tworzę lobby „%s”…" % Net.lobby_name)
		GDSync.lobby_create(Net.lobby_name, "", true, MAX_PLAYERS)
	else:
		_set_status("Szukam lobby „%s”…" % Net.lobby_name)
		GDSync.lobby_join(Net.lobby_name)


func _on_connection_failed(error: int) -> void:
	match error:
		ENUMS.CONNECTION_FAILED.INVALID_PUBLIC_KEY:
			_fail("Brak lub złe klucze API GD-Sync – uruchom tools/ustaw-klucze-gdsync.bat.")
		ENUMS.CONNECTION_FAILED.TIMEOUT:
			_fail("Serwer GD-Sync nie odpowiada.")
		ENUMS.CONNECTION_FAILED.LOCAL_PORT_ERROR:
			_fail("Port sieci lokalnej zajęty.")
		_:
			_fail("Nie udało się połączyć (błąd %d)." % error)


func _on_lobby_created(lobby: String) -> void:
	GDSync.lobby_join(lobby)


func _on_lobby_creation_failed(_lobby: String, error: int) -> void:
	if error == ENUMS.LOBBY_CREATION_ERROR.LOBBY_ALREADY_EXISTS:
		_fail("Lobby o tej nazwie już istnieje – wybierz inną albo dołącz.")
	else:
		_fail("Nie udało się utworzyć lobby (błąd %d)." % error)


func _on_lobby_joined(_lobby: String) -> void:
	var host := GDSync.is_host()
	if host:
		Net.host_location = Profile.location()
	_set_status("Wybierz miejsce, poczekaj na graczy i naciśnij Start." if host else "W lobby. Czekaj, aż host zacznie grę.")
	_lobby_setup.visible = true
	_lobby_setup.get_node("HostPicker").visible = host
	_host_map_label.visible = not host
	_on_clients_changed()


func _on_lobby_join_failed(_lobby: String, error: int) -> void:
	match error:
		ENUMS.LOBBY_JOIN_ERROR.LOBBY_DOES_NOT_EXIST:
			_fail("Nie znaleziono lobby „%s”." % Net.lobby_name)
		ENUMS.LOBBY_JOIN_ERROR.LOBBY_IS_FULL:
			_fail("Lobby jest pełne.")
		ENUMS.LOBBY_JOIN_ERROR.LOBBY_IS_CLOSED:
			_fail("Gra w tym lobby już trwa.")
		_:
			_fail("Nie udało się dołączyć (błąd %d)." % error)


func _on_clients_changed(_id := 0) -> void:
	if GDSync.lobby_get_name() == "":
		return
	if GDSync.is_host():
		# nowy gracz w lobby: wyślij mu lokację (dostają ją wszyscy, to nic nie szkodzi)
		GDSync.call_func(rpc_location, Profile.location())
	var ids: Array = GDSync.lobby_get_all_clients()
	var lines: Array[String] = ["Gracze w lobby (%d/%d):" % [ids.size(), MAX_PLAYERS]]
	for id in ids:
		var tags := PackedStringArray()
		if id == GDSync.get_host():
			tags.append("host")
		if id == GDSync.get_client_id():
			tags.append("ty")
		lines.append("• gracz %d %s" % [id % 10000, "(" + ", ".join(tags) + ")" if not tags.is_empty() else ""])
	_players.text = "\n".join(lines)
	_start_btn.visible = GDSync.is_host()
	_refresh_pickers()
	if _autostart > 0 and GDSync.is_host() and ids.size() >= _autostart:
		_autostart = 0
		_start_game.call_deferred()


func _start_game() -> void:
	if not GDSync.is_host():
		return
	_start_btn.disabled = true
	_set_status("Start!")
	GDSync.lobby_close()
	GDSync.call_func(rpc_location, Profile.location())
	GDSync.change_scene(GAME_SCENE)


func _leave() -> void:
	if GDSync.is_active():
		GDSync.lobby_leave()
		GDSync.stop_multiplayer()
	Net.mode = Net.Mode.SOLO
	_buttons.visible = true
	_back_btn.visible = true
	_leave_btn.visible = false
	_start_btn.visible = false
	_start_btn.disabled = false
	_lobby_setup.visible = false
	Net.host_location = ""
	_players.text = ""
	_set_status("")


func _fail(text: String) -> void:
	_leave()
	_set_status(text)


func _set_status(text: String) -> void:
	_status.text = text


# --- kreator postaci ----------------------------------------------------------------

func _build_creator() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiTheme.label("Twoja postać", 22, UiTheme.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)

	_name_edit = LineEdit.new()
	_name_edit.max_length = Profile.MAX_NAME
	_name_edit.placeholder_text = "Nick"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(_on_name_changed)
	_row(grid, "Nick", _name_edit)
	_row(grid, "Skóra", _swatch_row("skin", Profile.SKINS))
	_row(grid, "Fryzura", _cycler("hair_style", HumanoidArt.HAIR_STYLES))
	_row(grid, "", _swatch_row("hair", Profile.HAIR_COLORS))
	_row(grid, "Góra", _cycler("top_style", HumanoidArt.TOP_STYLES))
	_row(grid, "", _swatch_row("top", Profile.CLOTH_COLORS))
	_row(grid, "Dół", _cycler("pants_style", HumanoidArt.PANTS_STYLES))
	_row(grid, "", _swatch_row("pants", Profile.CLOTH_COLORS))
	_row(grid, "Buty", _swatch_row("shoes", Profile.SHOE_COLORS))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	var rnd := UiTheme.button("Losuj wygląd", _randomize, 16)
	rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var done := UiTheme.button("Gotowe", _show.bind("main"), 16)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(rnd)
	buttons.add_child(done)
	box.add_child(buttons)
	return box


func _row(grid: GridContainer, text: String, control: Control) -> void:
	var l := UiTheme.label(text, 15, UiTheme.MUTED)
	l.custom_minimum_size = Vector2(64, 0)
	grid.add_child(l)
	grid.add_child(control)


func _cycler(key: String, options: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var prev := UiTheme.button("<", _cycle.bind(key, options, -1), 16, 28)
	prev.custom_minimum_size.x = 32
	var value := UiTheme.label("", 16, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	value.custom_minimum_size = Vector2(180, 0)
	var next := UiTheme.button(">", _cycle.bind(key, options, 1), 16, 28)
	next.custom_minimum_size.x = 32
	row.add_child(prev)
	row.add_child(value)
	row.add_child(next)
	_cyclers[key] = value
	return row


func _cycle(key: String, options: Array, step: int) -> void:
	var i := options.find(_look[key])
	_look[key] = options[posmod(i + step, options.size())]
	_changed()


func _swatch_row(key: String, colors: Array) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 3)
	flow.custom_minimum_size = Vector2(300, 0)
	var list: Array[Button] = []
	for hex in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(20, 20)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "#" + hex
		b.set_meta("hex", hex)
		b.pressed.connect(_pick.bind(key, hex))
		flow.add_child(b)
		list.append(b)
	_swatches[key] = list
	return flow


func _pick(key: String, hex: String) -> void:
	_look[key] = hex
	_changed()


func _on_name_changed(text: String) -> void:
	_look["name"] = text
	Profile.set_look(_look)
	_preview.look = _look


func _randomize() -> void:
	_look = Profile.random_look(_look["name"])
	_changed()


func _changed() -> void:
	Profile.set_look(_look)
	var keep_name: String = _look["name"]
	_look = Profile.look().duplicate()
	if _name_edit.text.strip_edges() == "":
		_look["name"] = keep_name
	_refresh_creator()


func _refresh_creator() -> void:
	if _name_edit.text != _look["name"]:
		_name_edit.text = _look["name"]
	for key in _cyclers:
		var v: String = _look[key]
		(_cyclers[key] as Label).text = HumanoidArt.NAMES.get(v, v)
	for key in _swatches:
		for b: Button in _swatches[key]:
			var hex: String = b.get_meta("hex")
			var chosen: bool = hex == _look[key]
			var col := Color(hex)
			b.add_theme_stylebox_override("normal", UiTheme.box(col, Color.WHITE if chosen else HumanoidArt.OUTLINE, 3 if chosen else 2, 0))
			b.add_theme_stylebox_override("hover", UiTheme.box(col, UiTheme.GOLD, 3, 0))
			b.add_theme_stylebox_override("pressed", UiTheme.box(col, Color.WHITE, 3, 0))
	_preview.look = _look
	_backdrop.look = {} if _page == "postac" else _look


func _build_preview() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_left = 480
	box.offset_right = -24
	box.offset_top = 24
	box.offset_bottom = -40
	_preview = CharacterPreview.new()
	_preview.look = _look
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_preview)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var left := UiTheme.button("< Obróć", func(): _preview.turn(-1), 15, 30)
	var walk := UiTheme.button("Chodzi / stoi", func(): _preview.walking = not _preview.walking, 15, 30)
	var right := UiTheme.button("Obróć >", func(): _preview.turn(1), 15, 30)
	for b in [left, walk, right]:
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
	box.add_child(row)
	return box


# --- statystyki --------------------------------------------------------------------

func _build_stats() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiTheme.label("Statystyki", 22, UiTheme.GOLD))
	_stats_body = VBoxContainer.new()
	_stats_body.add_theme_constant_override("separation", 8)
	box.add_child(_stats_body)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_reset_btn = UiTheme.button("Wyczyść statystyki", _reset_stats, 15)
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := UiTheme.button("Wróć", _show.bind("main"), 15)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(back)
	buttons.add_child(_reset_btn)
	box.add_child(buttons)
	return box


func _refresh_stats() -> void:
	for c in _stats_body.get_children():
		c.queue_free()
	_reset_btn.text = "Wyczyść statystyki"
	var s := Stats.load_all()
	if s["games"] == 0:
		var none := UiTheme.label("Nie rozegrałeś jeszcze żadnej gry. Wynik zapisuje się po każdej grze.", 15, UiTheme.MUTED)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(540, 0)
		_stats_body.add_child(none)
		return
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	_stats_body.add_child(cols)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 2)
	cols.add_child(grid)
	for pair in [["Rozegrane gry", str(s["games"])], ["Najdalej: fala", str(s["best_wave"])],
			["Przetrwane fale", str(s["waves"])], ["Zabici wrogowie", str(s["kills"])],
			["Najwięcej w jednej grze", str(s["best_kills"])], ["Pokonani bossowie", str(s["bosses"])],
			["Czas gry", Stats.format_time(s["time"])], ["Najdłuższa gra", Stats.format_time(s["best_time"])],
			["Porażki", str(s["deaths"])]]:
		grid.add_child(UiTheme.label(pair[0], 14, UiTheme.MUTED))
		grid.add_child(UiTheme.label(pair[1], 15, UiTheme.TEXT))
	var weap := VBoxContainer.new()
	weap.add_theme_constant_override("separation", 2)
	weap.add_child(UiTheme.label("Zabójstwa bronią", 15, UiTheme.GOLD))
	var wk: Dictionary = s["weapon_kills"]
	var ids := wk.keys()
	ids.sort_custom(func(a, b): return int(wk[a]) > int(wk[b]))
	for id in ids:
		var n: String = Weapons.name_of(id) if Weapons.DATA.has(id) else str(id)
		weap.add_child(UiTheme.label("%s: %d" % [n, int(wk[id])], 14))
	if ids.is_empty():
		weap.add_child(UiTheme.label("—", 14, UiTheme.MUTED))
	cols.add_child(weap)

	_stats_body.add_child(UiTheme.label("Ostatnie gry", 15, UiTheme.GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	scroll.add_child(list)
	_stats_body.add_child(scroll)
	for g: Dictionary in s["history"]:
		var date: String = str(g.get("date", ""))
		var short := date
		if date.length() >= 16:
			short = "%s.%s %s" % [date.substr(8, 2), date.substr(5, 2), date.substr(11, 5)]
		var line := "%s · %s · %s · fala %d · %d zab. · %s%s" % [short, g.get("mode", "solo"), g.get("place", "dom"), int(g.get("wave", 0)),
			int(g.get("kills", 0)), Stats.format_time(float(g.get("time", 0.0))),
			" · polegli" if g.get("died", false) else ""]
		var l := UiTheme.label(line, 13)
		l.tooltip_text = str(g.get("weapons", ""))
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(l)


func _reset_stats() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "Na pewno? Kliknij jeszcze raz"
		return
	Stats.reset()
	_reset_armed = false
	_refresh_stats()


# --- wybór mapy (gra solo i lobby hosta) ----------------------------------------------

## Każdy wybierak: {"buttons": {lokacja: Button}, "desc": {lokacja: Label}, "players": Callable}
var _pickers: Array = []
var _lobby_setup: VBoxContainer
var _host_map_label: Label


func _build_solo() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiTheme.label("Nowa gra – solo", 22, UiTheme.GOLD))
	box.add_child(UiTheme.label("Miejsce", 15, UiTheme.MUTED))
	box.add_child(_map_picker(func() -> int: return 1))
	box.add_child(UiTheme.label("Startujesz z pistoletem – inne bronie kupisz u sklepikarza.\nKlasa postaci – wkrótce", 13, UiTheme.MUTED))
	var start := UiTheme.button("Start", _play_solo, 20, 44)
	box.add_child(start)
	_focus["solo"] = start
	box.add_child(UiTheme.button("Wróć", _show.bind("main")))
	return box


## Część lobby pokazywana po wejściu: host wybiera mapę, reszta widzi jego wybór.
func _build_lobby_setup() -> VBoxContainer:
	_lobby_setup = VBoxContainer.new()
	_lobby_setup.add_theme_constant_override("separation", 6)
	_lobby_setup.visible = false
	_lobby_setup.add_child(UiTheme.label("Miejsce", 15, UiTheme.MUTED))
	var picker := _map_picker(func() -> int: return maxi(1, GDSync.lobby_get_all_clients().size()) if GDSync.is_active() else 1)
	picker.name = "HostPicker"
	_lobby_setup.add_child(picker)
	_host_map_label = UiTheme.label("", 15, UiTheme.GOLD)
	_host_map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_host_map_label.custom_minimum_size = Vector2(340, 0)
	_lobby_setup.add_child(_host_map_label)
	return _lobby_setup


## Karty lokacji (jedna zaznaczona). players: ilu graczy – od tego zależy rozmiar mapy.
func _map_picker(players: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	var entry := {"buttons": {}, "title": {}, "desc": {}, "players": players}
	for loc in HouseLayout.LOCATIONS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(340, 58)
		b.pressed.connect(_pick_location.bind(loc))
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_left = 14
		col.offset_top = 7
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := UiTheme.label(HouseLayout.LOCATION_NAMES[loc], 17)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var desc := UiTheme.label("", 13, UiTheme.MUTED)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(title)
		col.add_child(desc)
		b.add_child(col)
		box.add_child(b)
		entry["buttons"][loc] = b
		entry["desc"][loc] = desc
		entry["title"][loc] = title
	_pickers.append(entry)
	_refresh_pickers()
	return box


func _pick_location(loc: String) -> void:
	Profile.set_location(loc)
	if Net.online() and GDSync.is_host():
		Net.host_location = loc
		GDSync.call_func(rpc_location, loc)
	_refresh_pickers()


func _refresh_pickers() -> void:
	var current := Profile.location()
	for p: Dictionary in _pickers:
		var n: int = p["players"].call()
		for loc in p["buttons"]:
			(p["buttons"][loc] as Button).set_pressed_no_signal(loc == current)
			(p["title"][loc] as Label).add_theme_color_override("font_color", UiTheme.GOLD if loc == current else UiTheme.TEXT)
			var who := "1 gracz" if n == 1 else "%d graczy" % n
			(p["desc"][loc] as Label).text = "%s: %s" % [who, HouseLayout.describe(HouseLayout.pick(loc, n))]
	if _host_map_label != null:
		var loc := Net.host_location
		var n := maxi(1, GDSync.lobby_get_all_clients().size()) if GDSync.is_active() else 1
		_host_map_label.text = "%s – %s (wybiera host)" % [HouseLayout.LOCATION_NAMES[loc], HouseLayout.describe(HouseLayout.pick(loc, n))] \
			if HouseLayout.LOCATIONS.has(loc) else "Czekam, aż host wybierze miejsce…"


## Klient: lokacja wybrana przez hosta (z niej powstanie mapa po starcie gry).
func rpc_location(loc: String) -> void:
	if not HouseLayout.LOCATIONS.has(loc):
		return
	Net.host_location = loc
	_refresh_pickers()
