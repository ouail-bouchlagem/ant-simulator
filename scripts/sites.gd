extends Node2D

var sites ;
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	queue_redraw()

func _draw() :
	if sites :
		for site in sites : 
			draw_arc(site, 2, 0, TAU, 64, Color(1,0,0,0.5))

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
