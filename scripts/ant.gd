extends CharacterBody2D


@onready var food: Sprite2D = $food
@export var speed :=100
@onready var detection_area_shape: CollisionShape2D = $detection_area/shape
@onready var detection_area: Area2D = $detection_area

@export var detection_radius := 100

var locked_site = null
var site_lock_distance := 10  # tweakable
var knowledge := {}
var current_direction = {"site":null,"vector":null} ; 
var explore = true

func _ready():
	self.detection_area_shape.scale = Vector2(detection_radius/30,detection_radius/30)
	queue_redraw()  # trigger first draw

func get_no_food_sites() -> Array :
	var result = [] 
	for site in knowledge : 
		if knowledge[site] == -1 :
			result.append(site)
	return result
	
func get_food_sites() :
	var result = [] 
	for site in knowledge : 
		if knowledge[site] == 1 :
			result.append(site)
	return result
	
func get_suspected_food_sites() :
	var result = [] 
	for site in knowledge : 
		if knowledge[site] == 0.5 :
			result.append(site)
	return result
	

	

func get_no_knowledge_sites() :
	var result = [] 
	for site in knowledge : 
		if knowledge[site] == 0 :
			result.append(site)
	return result
	
	
func there_is_food_nearby() -> bool:
	var bodies = $DetectionArea.get_overlapping_bodies()
	for b in bodies:
		if b.is_in_group("food"):
			return true
	return false




func _process(delta: float) -> void:
	pass
		

func is_carrying_food() :
	return self.food.visible

func pickup_food(food) :
	food.picked_up()
	self.food.visible  = true
	
func drop_food() :
	self.food.visible  = false
