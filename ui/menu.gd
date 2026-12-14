extends Control
## Menu startowe: gra solo albo coop przez GD-Sync (LAN bez kluczy, online z kluczami API).
## Argumenty do szybkich testów (Debug -> Customize Run Instances w edytorze):
##   --host [--autostart=2] [--lobby=nazwa]   --join [--lobby=nazwa]   --solo   --online

const GAME_SCENE := "res://game/main.tscn"
const MAX_PLAYERS := 4
## Klucze API GD-Sync: addons/GD-Sync/keys.cfg albo zmienne GDSYNC_PUBLIC_KEY / GDSYNC_PRIVATE_KEY.
const KeyStore = preload("res://addons/GD-Sync/Scripts/KeyStore.gd")

var _lobby_edit: LineEdit
var _status: Label
var _players: Label
var _buttons: VBoxContainer
var _start_btn: Button
var _leave_btn: Button
var _hosting := false
var _autostart := 0


func _ready() -> void:
	Game._bind("fullscreen", [KEY_F11])
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("1b1722")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(360, 0)
	center.add_child(box)

	box.add_child(_label("MJ – prototyp", 36, Color("e3c26b")))
	box.add_child(_label("Przetrwaj w domu. Sam albo w drużynie do 4 osób.", 14, Color("b0b0b8")))
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	box.add_child(_buttons)
	_buttons.add_child(_button("Graj sam", _play_solo))
	var row := HBoxContainer.new()
	row.add_child(_label("Lobby:", 16, Color.WHITE))
	_lobby_edit = LineEdit.new()
	_lobby_edit.text = Net.lobby_name
	_lobby_edit.max_length = 32
	_lobby_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_edit.add_theme_font_size_override("font_size", 16)
	row.add_child(_lobby_edit)
	_buttons.add_child(row)
	_buttons.add_child(_button("Hostuj w sieci lokalnej (LAN)", _host.bind(Net.Mode.LAN)))
	_buttons.add_child(_button("Dołącz w sieci lokalnej (LAN)", _join.bind(Net.Mode.LAN)))
	var host_online := _button("Hostuj online", _host.bind(Net.Mode.ONLINE))
	var join_online := _button("Dołącz online", _join.bind(Net.Mode.ONLINE))
	_buttons.add_child(host_online)
	_buttons.add_child(join_online)
	if not KeyStore.has_keys():
		host_online.disabled = true
		join_online.disabled = true
		var hint := _label("Online wymaga kluczy GD-Sync: uruchom tools/ustaw-klucze-gdsync.bat, potem zrestartuj Steam i Godota.",
			13, Color("b0b0b8"))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(360, 0)
		_buttons.add_child(hint)

	_status = _label(Net.menu_message, 16, Color("ffb0a0"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	Net.menu_message = ""
	_players = _label("", 16, Color("d6f1ff"))
	box.add_child(_players)
	_start_btn = _button("Start gry", _start_game)
	_start_btn.visible = false
	box.add_child(_start_btn)
	_leave_btn = _button("Wróć", _leave)
	_leave_btn.visible = false
	box.add_child(_leave_btn)

	GDSync.connected.connect(_on_connected)
	GDSync.connection_failed.connect(_on_connection_failed)
	GDSync.lobby_created.connect(_on_lobby_created)
	GDSync.lobby_creation_failed.connect(_on_lobby_creation_failed)
	GDSync.lobby_joined.connect(_on_lobby_joined)
	GDSync.lobby_join_failed.connect(_on_lobby_join_failed)
	GDSync.client_joined.connect(_on_clients_changed)
	GDSync.client_left.connect(_on_clients_changed)
	_handle_args()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _handle_args() -> void:
	var mode := Net.Mode.LAN
	for a in OS.get_cmdline_user_args():
		if a == "--online":
			mode = Net.Mode.ONLINE
		elif a.begins_with("--lobby="):
			_lobby_edit.text = a.trim_prefix("--lobby=")
		elif a.begins_with("--autostart="):
			_autostart = int(a.trim_prefix("--autostart="))
	var args := OS.get_cmdline_user_args()
	if args.has("--solo"):
		_play_solo.call_deferred()
	elif args.has("--host"):
		_host.call_deferred(mode)
	elif args.has("--join"):
		_join.call_deferred(mode)


func _play_solo() -> void:
	Net.mode = Net.Mode.SOLO
	get_tree().change_scene_to_file(GAME_SCENE)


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
			_fail("Brak lub złe klucze API GD-Sync. Wpisz je w edytorze: Projekt → Narzędzia → GD-Sync.")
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
	_set_status("Host: czekaj na graczy i naciśnij Start." if GDSync.is_host() else "W lobby. Czekaj, aż host zacznie grę.")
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
	if _autostart > 0 and GDSync.is_host() and ids.size() >= _autostart:
		_autostart = 0
		_start_game.call_deferred()


func _start_game() -> void:
	if not GDSync.is_host():
		return
	_start_btn.disabled = true
	_set_status("Start!")
	GDSync.lobby_close()
	GDSync.change_scene(GAME_SCENE)


func _leave() -> void:
	if GDSync.is_active():
		GDSync.lobby_leave()
		GDSync.stop_multiplayer()
	Net.mode = Net.Mode.SOLO
	_buttons.visible = true
	_leave_btn.visible = false
	_start_btn.visible = false
	_start_btn.disabled = false
	_players.text = ""
	_set_status("")


func _fail(text: String) -> void:
	_leave()
	_set_status(text)


func _set_status(text: String) -> void:
	_status.text = text


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	return b
