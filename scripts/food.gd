extends Node2D

const unit_scale = 0.005
@export var count = 100 ; 
@onready var sprite: Sprite2D = $Food
var size : float  
var nearest_site : Vector2
var max_count := 200

func update_size(initial_scale = unit_scale, max_scale_factor = 15.0, max_count = max_count) :
	if count <= 1:
		return initial_scale
	var n = log(max_count) / log(max_scale_factor)  # log is natural log in Godot
	size = initial_scale * pow(count, 1.0 / n)
	return size


func _ready() -> void:
	update_size()
	sprite.scale = Vector2(size,size)

func picked_up() :
	count -=1 ;
	update_size()
	sprite.scale = Vector2(size,size)
	if count == 0:
		self.queue_free()
