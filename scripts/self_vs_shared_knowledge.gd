extends Node2D

@onready var main = $"../simulation/main"

var data := []        # stores dictionaries: { value: float, time: float }
var max_points := 100

var graph_width := 1170
var graph_height := 500

var elapsed_time := 0.0
@export var time_marks := 5   # number of time labels to show under graph


func _process(delta):
	elapsed_time += delta
	
	var self_k = float(main.self_knowledge)
	var shared_k = float(main.shared_knowledge)
	var total = max(self_k + shared_k, 0.0001)

	var ratio = self_k / total   # between 0 and 1

	# Store both the value and the timestamp
	data.append({ "value": ratio, "time": elapsed_time })
	if data.size() > max_points:
		data.pop_front()

	queue_redraw()


func _draw():
	if data.size() < 2:
		return

	var step = graph_width / float(max(data.size() - 1, 1))

	# --- BLUE AREA UNDER THE LINE ---
	var blue_poly := PackedVector2Array()
	blue_poly.append(Vector2(0, graph_height)) # bottom-left

	for i in range(data.size()):
		var x = i * step
		var y = graph_height * (1 - data[i].value)
		blue_poly.append(Vector2(x, y))

	var last_x = (data.size() - 1) * step
	blue_poly.append(Vector2(last_x, graph_height))
	draw_colored_polygon(blue_poly, Color(0, 0.4, 1, 0.25))

	# --- RED AREA ABOVE THE LINE ---
	var red_poly := PackedVector2Array()
	red_poly.append(Vector2(0, 0)) # top-left

	for i in range(data.size()):
		var x = i * step
		var y = graph_height * (1 - data[i].value)
		red_poly.append(Vector2(x, y))

	red_poly.append(Vector2(last_x, 0))
	draw_colored_polygon(red_poly, Color(1, 0, 0, 0.25))

	# --- WHITE LINE ---
	var prev = Vector2(0, graph_height * (1 - data[0].value))
	for i in range(1, data.size()):
		var x = i * step
		var y = graph_height * (1 - data[i].value)
		draw_line(prev, Vector2(x, y), Color.WHITE, 2)
		prev = Vector2(x, y)

	# Border
	draw_rect(Rect2(0, 0, graph_width, graph_height), Color.WHITE, false, 4)


	# ============================================================
	#               CORRECT TIME LABELS (MOVING WINDOW)
	# ============================================================

	var font = ThemeDB.fallback_font
	var font_size = 40
	var y = graph_height + font_size

	var left_time = data[0].time
	var right_time = data[data.size() - 1].time
	var span = max(right_time - left_time, 0.0001)

	for i in range(time_marks):
		var x = graph_width * float(i) / float(time_marks - 1)
		var t = left_time + span * float(i) / float(time_marks - 1)

		var align = HORIZONTAL_ALIGNMENT_CENTER
		if i == 0:
			align = HORIZONTAL_ALIGNMENT_LEFT
		elif i == time_marks - 1:
			align = HORIZONTAL_ALIGNMENT_RIGHT

		draw_string(
			font,
			Vector2(x, y),
			String.num(t, 1) + "s",
			align,
			-1,
			font_size,
			Color.WHITE
		)
		
		# ============================================================
	#                       Y AXIS LABELS (PERCENTAGE)
	# ============================================================

	var y_marks := 5  # number of Y labels
	var x_offset = -font_size *3 # how far left the text appears from border

	for i in range(y_marks):
		var t = float(i) / float(y_marks - 1)  # 0 → 1
		var y_pos = graph_height * (1 - t) + font_size/2

		var percent = int(t * 100.0)

		# Align text to the left
		draw_string(
			font,
			Vector2(x_offset, y_pos),
			str(percent) + "%",
			HORIZONTAL_ALIGNMENT_RIGHT,
			-1,
			font_size,
			Color.WHITE
		)
