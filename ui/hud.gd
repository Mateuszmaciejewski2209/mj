class_name Hud
extends CanvasLayer
## Interfejs: pasek HP i zasobów, faza i czas, minimapa, podpowiedzi, sklep, pauza, koniec gry.

var _draw_layer: HudDraw
var _minimap: Minimap
var _shop: ShopPanel
var announce_text := ""
var announce_t := 0.0
var alert_text := ""
var alert_t := 0.0
## Nakładka pauzy (w coopie bez zatrzymywania gry).
var menu_open := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_draw_layer = HudDraw.new()
	_draw_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw_layer)
	_minimap = Minimap.new()
	add_child(_minimap)
	_shop = ShopPanel.new()
	_shop.visible = false
	add_child(_shop)


func _process(delta: float) -> void:
	announce_t = maxf(0.0, announce_t - delta)
	alert_t = maxf(0.0, alert_t - delta)
	_draw_layer.queue_redraw()
	_minimap.queue_redraw()
	if Input.is_action_just_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	# w trakcie gry kursor zastępuje celownik (HudDraw); w sklepie, pauzie i po śmierci – zwykły
	var g := Game.inst
	var aiming: bool = g != null and g.player != null and not g.player.dead \
		and g.phase != Game.Phase.OVER and not _shop.visible and not menu_open
	var mode := Input.MOUSE_MODE_HIDDEN if aiming else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	if _shop.visible:
		return
	var game := Game.inst
	if game.phase == Game.Phase.OVER:
		if Input.is_action_just_pressed("restart"):
			if Net.online():
				game.restart()
			else:
				get_tree().paused = false
				get_tree().reload_current_scene()
		elif Input.is_action_just_pressed("to_menu"):
			game.net.leave_to_menu()
		return
	if Input.is_action_just_pressed("pause"):
		# w coopie świat się nie zatrzymuje – tylko nakładka z menu
		if Net.online():
			menu_open = not menu_open
		else:
			get_tree().paused = not get_tree().paused
			menu_open = get_tree().paused
	elif menu_open and Input.is_action_just_pressed("to_menu"):
		game.net.leave_to_menu()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func announce(text: String) -> void:
	announce_text = text
	announce_t = 3.0


func alert(text: String) -> void:
	alert_text = text
	alert_t = 2.5


func is_shop_open() -> bool:
	return _shop.visible


func open_shop() -> void:
	_shop.open()
	if not Net.online():
		get_tree().paused = true


func close_shop() -> void:
	if not _shop.visible:
		return
	_shop.visible = false
	if Game.inst.phase != Game.Phase.OVER and not Net.online():
		get_tree().paused = false
