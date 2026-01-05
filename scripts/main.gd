extends Node2D


@onready var ants: Node = $ants
@onready var food_units: Node = $"food units"
@onready var nest: Node2D = $nest
@onready var sites_node: Node2D = $Sites_node
@onready var nest_label: Label = $nest/count
@onready var obstacles: Node = $obstacles
@onready var background: Sprite2D = $"../background"

@onready var popup: AcceptDialog = $EndPopup
@onready var popup_msg: Label = $EndPopup/popup_msg

var initialized :=false
var elapsed_time := 0.0

const MIN_DISTANCE := 10.0

var sites_trail := {}  # Dictionary: key = Vector2(site_x, site_y), value = count

@export var food_units_number:=5.0
@export var max_food_size := 100.0 
@export var partition_size := 20
@export var ants_number :=50
@export var ants_average_speed :=300
@export_enum("NONE", "CONTACT", "GLOBAL") var sharing_mode := "CONTACT"
@export var communication_raduis_factor := 1

@export var draw_trail :=false 

@onready var screen_size = get_viewport().size
var total_food_collected :=0
var Food := preload("res://Scenes/food.tscn")
var Ant :=preload("res://Scenes/ant.tscn")
var nearest_food
var current_distance_to_food
var current_direction
var done :=false
var self_knowledge := 0
var shared_knowledge := 0

var finished_shown := false
var sites := []
var adjacency := {}

var trail = []


func is_valid_site(pos: Vector2) -> bool:
	return pos in sites
	
func is_there_a_collision(space_state: PhysicsDirectSpaceState2D, pos: Vector2, size: float = 1.0) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.collide_with_bodies = true
	query.collide_with_areas = true

	# Test center
	query.position = pos
	if space_state.intersect_point(query).size() > 0:
		return true

	# Right
	query.position = pos + Vector2(size, 0)
	if space_state.intersect_point(query).size() > 0:
		return true

	# Left
	query.position = pos + Vector2(-size, 0)
	if space_state.intersect_point(query).size() > 0:
		return true

	# Down
	query.position = pos + Vector2(0, size)
	if space_state.intersect_point(query).size() > 0:
		return true

	# Up
	query.position = pos + Vector2(0, -size)
	if space_state.intersect_point(query).size() > 0:
		return true

	return false

func choose_biased_site(ant: Node2D, near_sites: Array) :
	if near_sites.is_empty():	
		return null

	# Ant's facing direction 
	var ant_dir = Vector2.UP.rotated(ant.rotation)

	# --- Find the most aligned site ---
	var best_site = null
	var best_alignment = -1.0

	for site in near_sites:
		var dir_to_site = (site - ant.position).normalized()
		var alignment = ant_dir.dot(dir_to_site) # -1 to 1

		if alignment > best_alignment:
			best_alignment = alignment
			best_site = site

	# --- Compute weights ---
	var weights = []
	var n = near_sites.size()

	for site in near_sites:
		if site == best_site:
			weights.append(0.8)  # 80%
		else:
			weights.append(0.2 / (n - 1))  # split 20%

	# --- Weighted random pick ---
	var r = randf()
	var accum = 0.0

	for i in range(n):
		accum += weights[i]
		if r <= accum:
			return near_sites[i]

	return best_site  # fallback


func is_blocked(space_state: PhysicsDirectSpaceState2D, a: Vector2, b: Vector2) -> bool:
	var query = PhysicsRayQueryParameters2D.new()
	query.from = a
	query.to = b
	query.collide_with_bodies = true
	query.collide_with_areas = true

	var result = space_state.intersect_ray(query)

	if result.size()==0:
		return false

	var collider = result.get("collider")
	while collider != null:
		# Check if this collider is a StaticBody2D and in your obstacles node
		if collider is CollisionShape2D or collider is StaticObstacle  :
			return true
		collider = collider.get_parent()

	return false



	
	
		
func is_path_clear(space_state, a: Vector2, b: Vector2) -> bool:
	return not is_blocked(space_state, a, b)


func get_nearest_site_to_pos(pos: Vector2, sites = sites) -> Vector2:
	var nearest = null
	var best = INF
	for s in sites:
		var d = pos.distance_to(s)
		if d < best:
			best = d
			nearest = s
	return nearest

	
func get_nearest_site(ant: Node2D, sites: Array) :
	var space_state = ant.get_world_2d().direct_space_state

	var nearest_site = null
	var best_dist = INF

	for site in sites:
		# Ignore blocked sites
		if is_blocked(space_state, ant.global_position, site):
			continue

		var dist = ant.global_position.distance_to(site)
		if dist < best_dist:
			best_dist = dist
			nearest_site = site
	if nearest_site == null  :
		pass
		#print("yo its null")
	return nearest_site





func find_path(adj, start, goal):
	if start == null or goal == null:
		return []

	var queue = [start]
	var came_from = {start: null}

	while queue.size() > 0:
		var current = queue.pop_front()

		if current == goal:
			break

		for nxt in adj.get(current, []):
			if nxt not in came_from:
				came_from[nxt] = current
				queue.append(nxt)

	if goal not in came_from:
		return []

	# Reconstruct
	var path = []
	var cur = goal
	while cur != null:
		path.append(cur)
		cur = came_from[cur]

	path.reverse()
	return path

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame	
	var width = background.get_rect().size.x * background.scale.x
	var height = background.get_rect().size.y *background.scale.y
	var space_state = get_world_2d().direct_space_state
	


	for i in range(0, width, partition_size):
		for j in range(0, height, partition_size):
			var site_pos = Vector2(i, j)


			# returns an array of dictionaries
			var collision = is_there_a_collision(space_state,site_pos)
			if not collision:
				sites.append(site_pos)



	# setting up sites 
	sites_node.sites = sites
	sites_node.queue_redraw()
	for site in sites  :
		var posibiliteis := [
			Vector2(site.x-partition_size,site.y),
			Vector2(site.x+partition_size,site.y),
			Vector2(site.x,site.y-partition_size),
			Vector2(site.x,site.y+partition_size),
			Vector2(site.x-partition_size,site.y-partition_size),
			Vector2(site.x+partition_size,site.y+partition_size),
			Vector2(site.x-partition_size,site.y+partition_size),
			Vector2(site.x+partition_size,site.y-partition_size),
		]
		for posibility in posibiliteis : 
			if is_valid_site(posibility):	
				if not is_blocked(space_state, site, posibility):
					adjacency[site] = adjacency.get(site, []) + [posibility]

	for site in sites:
		sites_trail[site] = 0
	
	
	#spawn some food
	for i in range(food_units_number):
		var instance = Food.instantiate()
		instance.count = randi_range(1,max(1,max_food_size/food_units_number))*food_units_number
		var pos = Vector2(randi_range(0,width), randi_range(0,height))
		while is_there_a_collision(space_state,pos,instance.update_size()) or pos.distance_to(nest.global_position) <= Vector2.ZERO.distance_to(Vector2(width,height))/4 :
			pos = Vector2(randi_range(0,width), randi_range(0,height))
		instance.global_position = pos
		instance.max_count = max_food_size
		# Find nearest site
		var nearest = null
		var nearest_dist = INF
		
		for site in sites:   # your list of Vector2s
			var d = pos.distance_to(site)
			if d < nearest_dist:
				nearest_dist = d
				nearest = site

		instance.nearest_site = nearest
		food_units.add_child(instance)   # put it in the scene first

	for food in food_units.get_children():
		# Find nearest site
		var nearest = null
		var nearest_dist = INF
		
		for site in sites:   # your list of Vector2s
			var d = food.global_position.distance_to(site)
			if d < nearest_dist:
				nearest_dist = d
				nearest = site

		food.nearest_site = nearest

	
			
	
	
		#sopne some ants
	
	for i in range(ants_number) : 
		var instance = Ant.instantiate()
		instance.rotation =  randf_range(0,2*PI)
		instance.speed = ants_average_speed
		instance.speed = round(randf_range(instance.speed*0.75,instance.speed*1.25)/3)*3
		instance.detection_radius = partition_size*1.1
		instance.global_position = Vector2(randi_range(nest.global_position.x-100,nest.global_position.x+100), randi_range(nest.global_position.y-100,nest.global_position.y+100))  # desired position
		while is_there_a_collision(space_state,instance.global_position) :
			instance.global_position = Vector2(randi_range(nest.global_position.x-100,nest.global_position.x+100), randi_range(nest.global_position.y-100,nest.global_position.y+100))
		for site in sites :
			instance.knowledge[site] = 0
		ants.add_child(instance)
		
	initialized = true
	
	
func pick_random(list,weight=3) :
	var randoms = []
	for i in range(weight) :
		randoms.append(randf())
	var biased = randoms.min() * list.size()
	var index = int(biased)
	return list[index]




func get_valid_adjacent_sites(ant, sites, adjacency, start_site = null):
	# 1. Pick nearest site if needed
	if start_site == null:
		var nearest = null
		var best_dist = INF
		for site in sites:
			var dist = ant.global_position.distance_to(site)
			if dist < best_dist:
				best_dist = dist
				nearest = site
		start_site = nearest

	if start_site == null:
		return []

	# BFS setup
	var queue = [start_site]
	var visited = {}

	while queue.size() > 0:
		var current = queue.pop_front()

		if current in visited:
			continue
		visited[current] = true

		var neighbors = adjacency.get(current, [])
		if neighbors.size() == 0:
			continue

		# Filter by knowledge
		var valid = []
		for n in neighbors:
			if ant.knowledge.get(n, 0) != -1:
				valid.append(n)

		# Found usable neighbors
		if valid.size() > 0:
			return valid

		# No valid neighbors → enqueue neighbors for next layer
		for n in neighbors:
			if n not in visited:
				queue.append(n)

	# No valid neighbors anywhere in connected graph
	return []

func _physics_process(delta: float) -> void:
	elapsed_time += delta	

		
	#seperating the ants into lists
	var non_carrying_food_ants  = []
	var carrying_food_ants = []

	for ant in ants.get_children() : 
		if ant.is_carrying_food()  :
			carrying_food_ants.append(ant)
		else : 
			non_carrying_food_ants.append(ant)
	#non carrying food ants should go for food if its near 
	
		
		

			
			
	#carrying food ants should go back to the nest
	var ants_to_return = carrying_food_ants
	for ant in ants.get_children() :
		if ant.explore == false:
			ants_to_return.append(ant)
	for ant in ants_to_return:  
		var nest_direction = (nest.global_transform.origin - ant.global_transform.origin)
		if nest_direction.length() < 30 :
			ant.drop_food()
			if not ant.explore :
				ant.queue_free()
		else:
			var space_state = get_world_2d().direct_space_state
		
			if is_path_clear(space_state, ant.global_position, nest.global_position):
				# direct is safe → go straight
				nest_direction = nest_direction.normalized()
				ant.rotation = nest_direction.angle() + PI/2
				ant.position += nest_direction * ant.speed * delta*randf_range(0.9,1.1)
			else :
				var start = get_nearest_site(ant, sites)
				var goal = get_nearest_site_to_pos(nest.global_position, sites)
				var path = find_path(adjacency, start, goal)

				if path.size() > 1:
					# Next waypoint
					var next_pos = path[1]
					var dir = (next_pos - ant.global_position)

					if dir.length() < 10:
						# reached waypoint → do nothing, next frame will continue
						pass
					else:
						dir = dir.normalized()
						ant.rotation = dir.angle() + PI/2
						ant.position += dir * ant.speed * delta*randf_range(0.9,1.1)
				else:
					# fallback: random jitter to prevent getting stuck
					ant.position += Vector2(randf_range(-1,1), randf_range(-1,1)) * 10



	var free_ants = []
	for ant in non_carrying_food_ants: 
			current_distance_to_food=  INF
			current_direction = null
			nearest_food = null
			for food in food_units.get_children():
				var food_direction = (food.global_transform.origin - ant.global_transform.origin)
				
				if food_direction.length() <=food.size*1400/2 :
					if ant.knowledge[food.nearest_site] !=1  :
									ant.knowledge[food.nearest_site] = 1
									self_knowledge+=1
					if food.count ==1 :
						if ant.knowledge[food.nearest_site] !=-1  :
									ant.knowledge[food.nearest_site] = -1
									self_knowledge+=1
					total_food_collected+=1
					nest_label.text = str(total_food_collected)
					ant.pickup_food(food)
					
					break

				if food_direction.length() <= ant.detection_radius and current_distance_to_food >food_direction.length()  :
					nearest_food = food
					current_distance_to_food=  food_direction.length() 
					current_direction = food_direction.normalized()
			if nearest_food :
				ant.rotation =current_direction.angle()+PI/2 
				ant.position += current_direction * ant.speed * delta
			else :
				free_ants.append(ant)

	# add repultion	
	var push_radius = 10
	var communicating_radius = partition_size  * communication_raduis_factor
	var push_strength = 10  # tweak for how hard they push
	var obstacle_push_radius := 25
	var obstacle_push_strength := 25
	if sharing_mode != "NONE"  :
		for ant in ants.get_children():
			var repulsion = Vector2.ZERO
			for other_ant in ants.get_children():
				if other_ant == ant:
					continue
				#share knwoldge
				var offset = ant.global_position - other_ant.global_position
				var dist = offset.length()
				if dist < push_radius and dist > 0:

					repulsion += offset.normalized() * (push_radius - dist) * push_strength

				if sharing_mode == "GLOBAL" or (dist <= communicating_radius and dist > 0)  :
					var food_sites =  ant.get_food_sites()
					var no_food_sites =  ant.get_no_food_sites()
					for site in food_sites : 
						if  other_ant.knowledge[site] !=-1	 : 
							if other_ant.knowledge[site] !=1  :
									other_ant.knowledge[site] = 1
									shared_knowledge+=1
					for site in no_food_sites : 
						if other_ant.knowledge[site] !=-1  :
									other_ant.knowledge[site] = -1
									shared_knowledge+=1
						if other_ant.current_direction["site"] ==site : 
							other_ant.current_direction["site"] = null
						
			# add repulsion to movement
			ant.position += repulsion * delta
		

	for ant in free_ants : 
		var food_sites =  ant.get_food_sites()
		food_sites.sort_custom(func(a, b):
			return nest.global_position.distance_to(a) < nest.global_position.distance_to(b)
		)
		var suspected_food_sites =  ant.get_suspected_food_sites()
		suspected_food_sites.sort_custom(func(a, b):
			return ant.global_position.distance_to(a) < ant.global_position.distance_to(b)
		)
		if food_sites : 
			if not ant.current_direction["site"] :
				ant.current_direction["site"]=  pick_random(food_sites)
			var picked = ant.current_direction["site"]
			var desired_direction = (picked - ant.global_transform.origin)
			if desired_direction.length() <10 :
				if ant.knowledge[picked] != -1  :
									ant.knowledge[picked] = -1
									self_knowledge+=1
				if ant.current_direction["site"] == picked : 
					ant.current_direction["site"] = null
			else:
				var space_state = get_world_2d().direct_space_state
				var target_pos = picked   # The food site the ant is heading toward
				var direct_vec = target_pos - ant.global_position

				# --- 1. Check if the straight path is clear ---
				if is_path_clear(space_state, ant.global_position, target_pos):
					# Go directly
					var dir = direct_vec.normalized()
					ant.rotation = dir.angle() + PI/2
					ant.position += dir * ant.speed * delta
				else:
					# --- 2. Path is blocked → use graph navigation ---
					var start = get_nearest_site(ant, sites)
					var goal = target_pos

					# Prevent nil cases
					if start != null and goal != null:
						var path = find_path(adjacency, start, goal)

						if path.size() > 1:
							var next_pos = path[1]
							var dir2 = (next_pos - ant.global_position)

							if dir2.length() > 5:  # avoid jitter
								dir2 = dir2.normalized()
								ant.rotation = dir2.angle() + PI/2
								ant.position += dir2 * ant.speed * delta
						else:
							# Fallback small jitter so ants never get stuck
							ant.position += Vector2(randf_range(-1,1), randf_range(-1,1)) * 5

		elif suspected_food_sites : 
			var picked = pick_random(suspected_food_sites)
			var desired_direction = (picked - ant.global_transform.origin)
			if desired_direction.length() <10   :
				if ant.knowledge[picked] != -1  :
									ant.knowledge[picked] = -1
									self_knowledge+=1
				if ant.current_direction["site"] == picked : 
					ant.current_direction["site"] = null
			else:
				var space_state = get_world_2d().direct_space_state
				var target_pos = picked  # suspected food site
				var direct_vec = target_pos - ant.global_position

				# --- 1. Direct path check ---
				if is_path_clear(space_state, ant.global_position, target_pos):
					var dir = direct_vec.normalized()
					ant.rotation = dir.angle() + PI/2
					ant.position += dir * ant.speed * delta
				else:
					# --- 2. Use site graph path ---
					var start = get_nearest_site(ant, sites)
					var goal = target_pos

					if start != null and goal != null:
						var path = find_path(adjacency, start, goal)

						if path.size() > 1:
							var next_pos = path[1]
							var dir2 = (next_pos - ant.global_position)

							if dir2.length() > 5:
								dir2 = dir2.normalized()
								ant.rotation = dir2.angle() + PI/2
								ant.position += dir2 * ant.speed * delta
						else:
							pass
							ant.position += Vector2(randf_range(-1,1), randf_range(-1,1)) * 5

		else :
		
			var near_sites=  get_valid_adjacent_sites(ant,sites,adjacency);		
			if near_sites:
				var chosen = choose_biased_site(ant, near_sites)
				ant.knowledge[chosen] = 0.5
			else :
				ant.explore = false
				

	if not finished_shown:
		var all_food_collected := food_units.get_children().size()==0

		var all_home := ants.get_children().size() ==0


		if all_food_collected and all_home and initialized:
			finished_shown = true
			popup_msg.text = "All ants collected all the food and returned home!\nTime: " + str(round(elapsed_time*10)/10) + " seconds"

			popup.popup_centered()

	if draw_trail : 
		for ant in ants.get_children():
			_update_site(ant.global_position)
		queue_redraw()

func _update_site(pos: Vector2):
	# Find the nearest site from sites_list (or if grid, compute site coords)
	var closest_site = _get_closest_site(pos)
	if closest_site != null:
		sites_trail[closest_site] += 1
		


func _get_closest_site(pos: Vector2) -> Vector2:
	var best_site = null
	var min_dist = INF
	for site in sites:
		var dist = site.distance_to(pos)
		if dist < min_dist:
			min_dist = dist
			best_site = site
	return best_site
	
	
func get_total_count() -> int:
	var total := 0
	for count in sites_trail.values():
		total += count
	return float(total)
	
func get_max_count() -> int:
	var max := 0
	for count in sites_trail.values():
		max = max(count,max)
	return float(max)
	
	

func _draw():
	var total := get_total_count() 
	var max := get_max_count()
	for site in sites_trail.keys():
		var count = float(sites_trail[site])
		# draw a circle proportional to count
		draw_circle(site , min(partition_size,partition_size*sqrt(sites.size())*count/total), Color(0,0,1,0.1+0.5*count/max))

		
