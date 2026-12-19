extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var enemies: Array[CharacterBody3D] = []
var health := 100.0
var ammo := 90
var kills := 0
var radius := 65.0
var yaw := 0.0
var pitch := -0.25
var move := Vector2.ZERO
var move_id := -1
var look_id := -1
var fire_id := -1
var origin := Vector2.ZERO
var cooldown := 0.0
var hud: Label
var zone: MeshInstance3D
var ended := false
var rng := RandomNumberGenerator.new()

func material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, solid := false):
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material(color)
	parent.add_child(mesh)
	mesh.position = pos
	if solid:
		var body := StaticBody3D.new()
		mesh.add_child(body)
		var collision := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = size
		collision.shape = bounds
		body.add_child(collision)
	return mesh

func soldier(pos: Vector3, color: Color) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	add_child(body)
	body.position = pos
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.35
	collider.shape = capsule
	collider.position.y = 0.9
	body.add_child(collider)
	box(body, Vector3(0,1.15,0), Vector3(0.65,0.7,0.35),color)
	box(body, Vector3(0,1.72,0),Vector3(0.36,0.36,0.36),Color(0.75,0.59,0.43))
	box(body, Vector3(0,1.94,0),Vector3(0.43,0.17,0.43),color.darkened(0.4))
	for side in [-1,1]:
		box(body,Vector3(side*0.18,0.38,0),Vector3(0.24,0.75,0.27),color.darkened(0.35))
		box(body,Vector3(side*0.43,1.12,-0.12),Vector3(0.2,0.25,0.55),color)
	box(body,Vector3(0.35,1.13,-0.55),Vector3(0.15,0.16,0.85),Color(0.12,0.14,0.15))
	body.set_meta("hp",60.0)
	return body

func _ready():
	rng.randomize()
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-50,-35,0)
	sun.shadow_enabled = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45,0.72,0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8,0.86,1)
	e.ambient_light_energy = 0.65
	env.environment = e
	add_child(env)
	box(self,Vector3(0,-0.5,0),Vector3(160,1,160),Color(0.32,0.48,0.23),true)
	box(self,Vector3(0,0.01,0),Vector3(7,0.04,150),Color(0.32,0.32,0.31))
	for i in range(12):
		var x := float((i%3)*18+12) * (-1 if i%2==0 else 1)
		var z := float(i/3)*20-32
		box(self,Vector3(x,1.6,z),Vector3(7,3.2,6),Color(0.72,0.64,0.49),true)
		box(self,Vector3(x,3.35,z),Vector3(7.5,0.35,6.5),Color(0.42,0.19,0.13),true)
		box(self,Vector3(x,1.1,z+3.02),Vector3(1.1,2.1,0.05),Color(0.22,0.16,0.1))
	for i in range(85):
		var x := rng.randf_range(-75,75)
		var z := rng.randf_range(-75,75)
		if abs(x)<9 or Vector2(x,z).length()<8: continue
		box(self,Vector3(x,1.5,z),Vector3(0.5,3,0.5),Color(0.32,0.2,0.1),true)
		var tree := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0
		cone.bottom_radius = 2.0
		cone.height = 4
		tree.mesh = cone
		tree.material_override = material(Color(0.16,0.36,0.14))
		add_child(tree)
		tree.position = Vector3(x,4,z)
	player = soldier(Vector3(0,0,0),Color(0.22,0.37,0.28))
	for i in range(12):
		var a := float(i)*TAU/12
		enemies.append(soldier(Vector3(cos(a)*35,0,sin(a)*35),Color(0.65,0.25,0.18)))
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	layer.add_child(hud)
	hud.position = Vector2(16,12)
	hud.add_theme_font_size_override("font_size",22)
	var controls := Label.new()
	layer.add_child(controls)
	controls.position = Vector2(20,465)
	controls.text = "MOVE: drag left side     |     AIM: drag right side     |     FIRE: bottom right"
	var fire := Label.new()
	layer.add_child(fire)
	fire.position = Vector2(830,405)
	fire.text = "[ FIRE ]"
	fire.add_theme_font_size_override("font_size",30)
	zone = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.97
	ring.outer_radius = 1.0
	zone.mesh = ring
	zone.material_override = material(Color(0.2,0.7,1))
	add_child(zone)
	zone.position.y = 0.1

func _input(event):
	if event is InputEventScreenTouch:
		if ended and event.pressed:
			get_tree().reload_current_scene()
			return
		if event.pressed:
			if event.position.x < 400 and move_id == -1:
				move_id = event.index
				origin = event.position
			elif event.position.x > 780 and event.position.y > 350:
				fire_id = event.index
			elif look_id == -1:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				move = Vector2.ZERO
			if event.index == look_id: look_id = -1
			if event.index == fire_id: fire_id = -1
	if event is InputEventScreenDrag:
		if event.index == move_id:
			move = ((event.position-origin)/65).limit_length()
		elif event.index == look_id:
			yaw -= event.relative.x*0.008
			pitch = clampf(pitch-event.relative.y*0.006,-0.8,0.5)

func _physics_process(dt):
	if ended: return
	radius = maxf(8,radius-dt*0.35)
	zone.scale = Vector3(radius,0.2,radius)
	var forward := Vector3(-sin(yaw),0,-cos(yaw))
	var right := Vector3(cos(yaw),0,-sin(yaw))
	var motion := right*move.x-forward*move.y
	if Input.is_physical_key_pressed(KEY_W): motion += forward
	if Input.is_physical_key_pressed(KEY_S): motion -= forward
	if Input.is_physical_key_pressed(KEY_A): motion -= right
	if Input.is_physical_key_pressed(KEY_D): motion += right
	player.velocity = motion.limit_length()*7
	player.velocity.y = -4
	player.rotation.y = yaw
	player.move_and_slide()
	var aim := player.position+Vector3(0,1.5,0)
	camera.position = aim-forward*5+Vector3(0,2.0-pitch*4,0)+right*0.7
	camera.look_at(aim+forward*8+Vector3(0,pitch*8,0))
	cooldown -= dt
	if (fire_id!=-1 or Input.is_physical_key_pressed(KEY_SPACE)) and cooldown<=0 and ammo>0:
		ammo -= 1
		cooldown = 0.18
		var from := camera.position
		var to := from-camera.global_basis.z*100
		var query := PhysicsRayQueryParameters3D.create(from,to)
		query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider in enemies:
			var enemy: CharacterBody3D = hit.collider
			enemy.set_meta("hp",float(enemy.get_meta("hp"))-30)
			if float(enemy.get_meta("hp"))<=0:
				enemies.erase(enemy)
				enemy.queue_free()
				kills += 1
				ammo += 12
	for enemy in enemies:
		var delta := player.position-enemy.position
		var distance := delta.length()
		if distance>7:
			enemy.velocity = delta.normalized()*2.6
			enemy.velocity.y = -4
			enemy.move_and_slide()
		enemy.rotation.y = atan2(-delta.x,-delta.z)
		if distance<15:
			var q := PhysicsRayQueryParameters3D.create(enemy.position+Vector3.UP,player.position+Vector3.UP)
			q.exclude = [enemy.get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider == player: health -= dt*3
	if Vector2(player.position.x,player.position.z).length()>radius: health -= dt*8
	hud.text = "HP %d   AMMO %d   ALIVE %d   KILLS %d   ZONE %dm                         +" % [maxf(0,health),ammo,enemies.size()+1,kills,radius]
	if health<=0 or enemies.is_empty():
		ended = true
		hud.text = ("VICTORY" if health>0 else "ELIMINATED")+" — Tap to restart"
