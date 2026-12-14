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
	if _shop.visible:
		return
	var game := Game.inst
	if game.phase == Game.Phase.OVER:
		if Input.is_action_just_pressed("restart"):
			get_tree().paused = false
			get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("pause"):
		get_tree().paused = not get_tree().paused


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
	get_tree().paused = true


func close_shop() -> void:
	if not _shop.visible:
		return
	_shop.visible = false
	if Game.inst.phase != Game.Phase.OVER:
		get_tree().paused = false
