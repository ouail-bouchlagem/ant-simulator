extends Node2D

var sites = []                    # positions (Vector2)
var values = {}                   # site_position -> value between -1 and 1

@onready var main: Node2D = $"../simulation/main"
@onready var cell_size = main.partition_size/2
@onready var ants: Node = $"../simulation/main/ants"
@onready var ants_number = main.ants_number
const factor := 2

var initialized := false



func recompute_values_from_ants():
	for site in sites:
		var total = 0.0
		var count = 0
		for ant in ants.get_children():
			if site in ant.knowledge:
				total += ant.knowledge[site]
		for i in range(ants_number - len(ants.get_children())) : 
			total += -1
			
		values[site] = total / ants_number


func set_sites(site_list):
	sites = site_list
	for s in sites:
		values[s] = 0.0   # unknown by default
	queue_redraw()          # redraw everything

func update_site(site: Vector2, v: float):
	values[site] = v
	queue_redraw()           # redraw (you can optimize later)

func value_to_color(v: float) -> Color:
	# -1 = blue, 0 = gray, 0.5 = yellow, 1 = red
	if v <= 0:
		return Color(0, 0, 1).lerp(Color(0.6,0.6,0.6), v + 1)
	if v <= 0.5:
		return Color(0.6,0.6,0.6).lerp(Color(0,1,0), v / 0.5)
	return Color(1,1,0).lerp(Color(1,0,0), (v - 0.5) / 0.5)



func _process(delta: float) -> void:
	if not initialized and main.sites.size() > 0:
		set_sites(main.sites)
		initialized = true
	recompute_values_from_ants()
	queue_redraw()

func _draw():
	for s in sites:
		var v = values.get(s, 0)
		var c = value_to_color(v)
		var rect = Rect2(s/2 - Vector2(cell_size/2, cell_size/2), Vector2(cell_size, cell_size))
		draw_rect(rect, c, true)
