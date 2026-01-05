extends Node2D

@export var graph_width := 1170
@export var graph_height := 660
@export var max_points := 1000.0      # max samples stored (constant)
@export var minimize_points :=false 
var samples := []                    # each sample = {t: float, v: float}
var elapsed_time := 0.0

@onready var main = $"../simulation/main"
@onready var ants = main.get_node("ants")
@onready var cell_size = main.partition_size

var sites = []
var ants_number := 0

@export var time_marks := 5          # time labels under the graph


# ----------------------------------------------------
# SETUP
# ----------------------------------------------------
func _ready():
	sites = main.sites
	ants_number = main.ants_number

var saved := false

# ----------------------------------------------------
# UPDATE LOOP
# ----------------------------------------------------
func _process(delta: float) -> void:
	elapsed_time += delta

	var score = compute_true_knowledge()
	if not is_nan(score):
		add_sample(elapsed_time, score)

	queue_redraw()
	if score >= 1.0 and not saved:
		saved = true
		save_graph_image()
func save_graph_image():
	var dir =  DirAccess.open("user://")
	dir.make_dir("screenshots")
	await get_tree().process_frame  # ensure drawing is updated

	var img: Image = get_viewport().get_texture().get_image()
	print(img.save_png("user://"))



# ----------------------------------------------------
# ADD SAMPLE WITH SIZE LIMIT ENFORCEMENT
# ----------------------------------------------------
func add_sample(t: float, v: float) -> void:
	samples.append({ "t": t, "v": v })

	# limit size
	
	if minimize_points and samples.size() > max_points:
		merge_closest_time_neighbors()


# ----------------------------------------------------
# MERGE TWO NEAREST-IN-TIME NEIGHBORS
# ----------------------------------------------------
func merge_closest_time_neighbors() -> void:
	if samples.size() < 3:
		samples.pop_front()
		return

	var min_dt = samples[1].t - samples[0].t
	var min_index = 0

	for i in range(samples.size() - 1):
		var dt = samples[i+1].t - samples[i].t
		if dt < min_dt:
			min_dt = dt
			min_index = i

	var a = samples[min_index]
	var b = samples[min_index + 1]

	var merged = {
		"t": (a.t + b.t) / 2.0,
		"v": (a.v + b.v) / 2.0
	}

	samples[min_index] = merged
	samples.remove_at(min_index + 1)


# ----------------------------------------------------
# COMPUTE TRUE KNOWLEDGE SCORE
# ----------------------------------------------------
func compute_true_knowledge() -> float:
	var correct = 0
	var S = sites.size()

	for s in sites:
		for ant in ants.get_children():
			if s in ant.knowledge:
				var ant_value = ant.knowledge[s]
				if ant_value == 1 or ant_value == -1:
					correct += 1

		# missing ants treated as correct
		for i in range(ants_number - ants.get_children().size()):
			correct += 1

	var total = ants_number * S
	return float(correct) / total


# ----------------------------------------------------
# DRAW GRAPH
# ----------------------------------------------------
func _draw():
	if samples.size() < 2:
		return

	var font = ThemeDB.fallback_font
	var font_size = 40

	# TIME RANGE
	var t0 = samples[0].t
	var t1 = samples[-1].t
	var T = max(t1 - t0, 0.0001) # avoid divide by zero

	# ---------------------------------------
	# BUILD FILLED POLYGON
	# ---------------------------------------
	var poly := PackedVector2Array()
	poly.append(Vector2(0, graph_height))

	for s in samples:
		var x = graph_width * ((s.t - t0) / T)
		var y = graph_height * (1.0 - s.v)
		poly.append(Vector2(x, y))

	poly.append(Vector2(graph_width, graph_height))

	draw_colored_polygon(poly, Color(0, 1, 0, 0.25))

	# ---------------------------------------
	# DRAW LINE
	# ---------------------------------------
	var prev = Vector2(
		0,
		graph_height * (1.0 - samples[0].v)
	)

	for s in samples:
		var x = graph_width * ((s.t - t0) / T)
		var y = graph_height * (1.0 - s.v)
		var current = Vector2(x, y)
		draw_line(prev, current, Color(0, 1, 0), 2)
		prev = current

	# ---------------------------------------
	# DRAW AXES
	# ---------------------------------------

	draw_rect(Rect2(0, 0, graph_width, graph_height), Color.WHITE, false, 4)


	# ---------------------------------------
	# TIME LABELS UNDER GRAPH
	# ---------------------------------------
	var y = graph_height + font_size
	for i in range(time_marks):
		var t = t0 + T * float(i)/(time_marks - 1)
		var x = graph_width * float(i)/(time_marks - 1)

		var align = HORIZONTAL_ALIGNMENT_CENTER
		if i == 0: align = HORIZONTAL_ALIGNMENT_LEFT
		elif i == time_marks-1: align = HORIZONTAL_ALIGNMENT_RIGHT

		draw_string(font, Vector2(x, y), String.num(t, 1) + "s",
			align, -1, font_size, Color.WHITE)

	# ---------------------------------------
	# Y-AXIS PERCENT LABELS
	# ---------------------------------------
	var y_marks = 5
	var x_offset = -font_size * 3

	for i in range(y_marks):
		var t2 = float(i) / float(y_marks - 1)
		var y_pos = graph_height * (1.0 - t2)
		var txt = str(int(t2 * 100.0)) + "%"

		draw_string(font,
			Vector2(x_offset, y_pos + font_size * 0.4),
			txt,
			HORIZONTAL_ALIGNMENT_RIGHT,
			-1,
			font_size,
			Color.WHITE)
