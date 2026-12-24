extends Control

signal selection_changed
signal scale_changed

# Display labels only. IDs, dependencies, prices and ranks belong to UpgradeManager.
const LABELS := {
	"RingDamage": "Pulso", "ClickDamage": "Dano ×3", "ClickRadius": "Raio",
	"AutoClickRate": "Rapidez", "PlanetHealth": "Planeta", "BarrierAmount": "Barreiras",
	"RotatingBarrierAmount": "Rotação", "AllyShipAmount": "Frota", "GridExpansion": "Expansão",
	"TurretDamage": "Canhão", "TurretAttackSpeed": "Cadência", "TurretAmount": "Torres",
	"TurretRange": "Alcance", "UnlockLaserTurret": "Laser", "LaserCooldownReduction": "Recarga",
	"UnlockTurretMiner": "Granada", "MinerRadius": "Explosão",
}
const SYMBOLS := {
	"RingDamage": "M12 1v6m0 10v6M1 12h6m10 0h6M12 3a9 9 0 1 0 .01 0M12 11v2",
	"TurretDamage": "M3 19h18v3H3zM6 19v-5l4-4h5l3 4v5M12 10l8-8 3 3-7 7M3 11l6-6",
	"TurretRange": "M3 20V5m0 7h18m-4-4 4 4-4 4M8 8l-4 4 4 4M21 20V5",
	"TurretAttackSpeed": "M2 5l7 7-7 7m7-14 7 7-7 7m7-14 7 7-7 7",
	"UnlockLaserTurret": "M4 16l4 4-3 3-4-4zM6 17 18 5m0-4v8m-4-4h8m-1 7 2 2M9 2l2 2",
	"LaserCooldownReduction": "M8 2h8m-4 0v3m0 0a8.5 8.5 0 1 0 .01 0M12 9v5l4 2M19 7l2-2",
	"UnlockTurretMiner": "M11 7a8 8 0 1 0 .1 0M14 7l2-3 4 3-2 3M18 4l1-3m2 4 2-1M6 14l3-3",
	"MinerRadius": "M13 1l2 7 7-4-4 8 5 4-8 1-3 6-3-6-8-1 5-5-3-7 7 4z",
	"PlanetHealth": "M12 2 3 6v6q0 6 9 10 9-4 9-10V6zM8 12h8m-4-4v8",
	"TurretAmount": "M4 12V3h4v9m8 0V3h4v9M2 21v-8h20v8zM9 17h6",
	"BarrierAmount": "M2 4h20v16H2zM2 9h20M2 15h20M8 4v5m8 6v5m-4-11v6",
	"RotatingBarrierAmount": "M4 9a8 8 0 0 1 15-2l2 3m0-6v6h-6M20 15a8 8 0 0 1-15 2l-2-3m0 6v-6h6",
	"AllyShipAmount": "M12 2l10 18-10-4-10 4zM12 8v8m-2 4h4",
	"GridExpansion": "M2 9V2h7m6 0h7v7m0 6v7h-7m-6 0H2v-7m5-8h10v10H7z",
	"ClickRadius": "M12 2a10 10 0 1 0 .01 0M12 7a5 5 0 1 0 .01 0M12 12l8-8",
	"AutoClickRate": "M14 1 4 14h7l-1 9 10-14h-7z",
	"ClickDamage": "M3 7l10 10M3 17 13 7M16 6h5v12h-5m1-6h4",
	"lock": "M5 10h14v12H5zM8 10V6a4 4 0 0 1 8 0v4m-4 5v3"
}
const BLACK := Color.BLACK
const WHITE := Color.WHITE
const TILE := Rect2(-54,-39,108,96)
const DRAG_THRESHOLD := 6.0

var font: Font
var nodes: Array[SkillTreeNodeData] = []
var centers: Array[Vector2] = []
var by_id: Dictionary[String, int] = {}
var symbols: Dictionary[String, Texture2D] = {}
var selected := 0
var matches: Array[int] = []
var zoom := 1.0
var offset := Vector2.ZERO
var bounds := Rect2()
var drag_button := 0
var drag_origin := Vector2.ZERO
var drag_offset := Vector2.ZERO
var moved := false
var pulse_id := ""
var pulse := 1.0
var pulse_tween: Tween

func setup(typeface: Font) -> void:
	font = typeface
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var config := UpgradeManager.skill_tree_config
	if not config:
		return
	for entry in config.nodes:
		if not entry or not entry.upgrade:
			continue
		by_id[entry.upgrade.upgrade_id] = nodes.size()
		var point := config.grid_to_canvas(entry.grid_position)
		bounds = Rect2(point,Vector2.ZERO) if nodes.is_empty() else bounds.expand(point)
		nodes.append(entry)
		centers.append(point)
	for category: String in SYMBOLS:
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="white" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/></svg>'
		if image.load_svg_from_string(svg % SYMBOLS[category]) == OK:
			symbols[category] = ImageTexture.create_from_image(image)
	UpgradeManager.upgrade_purchased.connect(_purchased)
	reset_view()

func reset_view() -> void:
	if pulse_tween and pulse_tween.is_valid():
		pulse_tween.kill()
	pulse_id = ""
	pulse = 1.0
	drag_button = 0
	selected = 0
	if not nodes.is_empty():
		var config := UpgradeManager.skill_tree_config
		for i in nodes.size():
			if nodes[i].upgrade.default_unlocked:
				selected = i
				break
		# Show the entry module and its first branches together on a fresh save.
		var root := centers[selected]
		var spread := 0.0
		for child in config.get_children_of(current()):
			spread = maxf(spread, absf(config.grid_to_canvas(child.grid_position).x - root.x))
		zoom = clampf((size.x*0.5-12.0)/(spread+60.0),0.25,1.0)
		_pan(Vector2(size.x*0.5, 49.0) - root*zoom)
		scale_changed.emit()

func current() -> UpgradeData:
	return nodes[selected].upgrade if not nodes.is_empty() else null

func label(data: UpgradeData) -> String:
	return LABELS.get(data.category, data.upgrade_name)

func symbol(category: String) -> Texture2D:
	return symbols.get(category, symbols.get("RingDamage"))

func _pan(to: Vector2) -> void:
	# Permit centering every module, but never pan past the last column or row.
	var margin := (Vector2(63,66)*zoom).min(size * 0.5)
	offset = to.clamp(margin - bounds.end * zoom, size - margin - bounds.position * zoom)
	queue_redraw()

func zoom_at(value: float, anchor: Vector2) -> void:
	if drag_button or nodes.is_empty():
		return
	var world := (anchor - offset) / zoom
	zoom = clampf(value, 0.25, 2.0)
	_pan(anchor - world * zoom)
	scale_changed.emit()

func reset_zoom() -> void:
	if nodes.is_empty():
		return
	zoom = 1.0
	_pan(size*0.5 - centers[selected])
	scale_changed.emit()

func fit_all() -> void:
	var extent := bounds.size + TILE.size + Vector2(30,54)
	zoom_at(minf(size.x / extent.x, size.y / extent.y), size*0.5)
	_pan(size*0.5 - bounds.get_center()*zoom)

func select(index: int, center := true) -> void:
	if index < 0 or index >= nodes.size():
		return
	selected = index
	if center:
		_pan(size*0.5 - centers[selected]*zoom)
	queue_redraw()
	selection_changed.emit()

func step(direction: int) -> void:
	if not nodes.is_empty():
		select(wrapi(selected+direction,0,nodes.size()))

func navigate(direction: Vector2) -> void:
	var best := -1
	var distance := INF
	for i in centers.size():
		var delta := centers[i] - centers[selected]
		if delta.dot(direction) <= 0.0:
			continue
		var score := delta.length() + absf(delta.cross(direction))*1.6
		if score < distance:
			distance = score
			best = i
	if best >= 0:
		select(best)
	elif not nodes.is_empty():
		step(-1 if direction.x+direction.y < 0 else 1)

func begin_drag(point: Vector2, button: int) -> void:
	if drag_button:
		return
	drag_button = button
	drag_origin = point
	drag_offset = offset
	moved = false

func drag(point: Vector2) -> void:
	var delta := point - drag_origin
	if moved or delta.length() >= DRAG_THRESHOLD:
		moved = true
		_pan(drag_offset + delta)

func end_drag(point: Vector2) -> void:
	drag(point)
	var click := not moved and drag_button == MOUSE_BUTTON_LEFT
	drag_button = 0
	if click and Rect2(Vector2.ZERO,size).has_point(point):
		var world := (point - offset) / zoom
		for i in centers.size():
			if TILE.has_point(world-centers[i]):
				select(i,false)
				return

func _purchased(id: String, _rank: int) -> void:
	if pulse_tween and pulse_tween.is_valid():
		pulse_tween.kill()
	pulse_id = id
	pulse_tween = create_tween()
	pulse_tween.tween_method(_set_pulse,0.0,1.0,0.48)

func _set_pulse(value: float) -> void:
	pulse = value
	queue_redraw()

func _wire(parent: UpgradeData, child: int) -> void:
	if not by_id.has(parent.upgrade_id):
		return
	var a := centers[by_id[parent.upgrade_id]]
	var b := centers[child]
	var mid := (a+b)*0.5
	var path := PackedVector2Array([a])
	if a.x != b.x and a.y != b.y:
		path.append(Vector2(a.x,mid.y))
		path.append(Vector2(b.x,mid.y))
	path.append(b)
	var live := UpgradeManager.get_upgrade_level(parent.upgrade_id) > 0
	if live:
		draw_polyline(path,BLACK,4.0)
	else:
		for i in range(1,path.size()):
			draw_dashed_line(path[i-1],path[i],BLACK,2.0,6.0)
	if pulse < 1.0 and parent.upgrade_id == pulse_id:
		var length := absf(a.x-b.x) + absf(a.y-b.y)
		var travel := pulse * length
		for i in range(1,path.size()):
			var segment := path[i-1].distance_to(path[i])
			if travel <= segment:
				var cursor := path[i-1].move_toward(path[i],travel)
				draw_circle(cursor,10,WHITE)
				draw_circle(cursor,7,BLACK)
				break
			travel -= segment

func _draw() -> void:
	draw_set_transform(offset,0.0,Vector2.ONE*zoom)
	for i in nodes.size():
		for parent in nodes[i].prerequisites:
			if parent:
				_wire(parent,i)
	for i in nodes.size():
		var data := nodes[i].upgrade
		var pos := centers[i]
		var tile := Rect2(pos-Vector2(39,34),Vector2(78,68))
		var rank := UpgradeManager.get_upgrade_level(data.upgrade_id)
		var available := UpgradeManager.is_upgrade_visible(data)
		var ink := WHITE if rank else BLACK
		draw_rect(tile, BLACK if rank else WHITE)
		draw_rect(tile, BLACK, false, 3)
		var glyph := symbol(data.category if available else "lock")
		draw_texture_rect(glyph,Rect2(pos-Vector2(24,24),Vector2(48,48)),false,ink)
		if rank:
			draw_string(font,pos+Vector2(20,-11),str(rank),HORIZONTAL_ALIGNMENT_LEFT,20,17,WHITE)
		if i == selected:
			var outer := tile.grow(8)
			for x in [-1,1]:
				for y in [-1,1]:
					var corner := pos + outer.size * 0.5 * Vector2(x,y)
					draw_line(corner,corner-Vector2(x*15,0),BLACK,5)
					draw_line(corner,corner-Vector2(0,y*15),BLACK,5)
		if matches.has(i):
			draw_rect(tile.grow(4),BLACK,false,2)
		if zoom >= 0.5:
			var caption := label(data).to_upper()
			var pixels := clampi(floori(180.0/maxi(1,caption.length())),14,20)
			var width := minf(114,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x+5)
			draw_rect(Rect2(pos+Vector2(-width/2,43),Vector2(width,24)),WHITE)
			draw_string(font,pos+Vector2(-width/2,62),caption,HORIZONTAL_ALIGNMENT_CENTER,width,pixels,BLACK)

