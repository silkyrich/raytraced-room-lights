extends Node3D

var camera := Camera3D.new()
var udp := PacketPeerUDP.new()
var status := Label.new()
var frame := 0
var yaw := 0.0
var pitch := 0.0
var zones := ["AMBER   /   OVERHEAD", "CRIMSON   /   LEFT", "ICE   /   RIGHT", "WHITE   /   OVERHEAD", "BLACKOUT   /   ZERO"]
var sources: Array[Node]

func material(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.36
	m.metallic = 0.22
	if glow > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func shape(mesh: PrimitiveMesh, p: Vector3, m: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = p
	obj.material_override = m
	add_child(obj)
	return obj

func box(p: Vector3, size: Vector3, m: Material):
	var mesh := BoxMesh.new()
	mesh.size = size
	shape(mesh,p,m)

func _ready():
	udp.connect_to_host("127.0.0.1",39816)
	add_child(camera)
	camera.position = Vector3(0,1.65,3.5)
	camera.fov = 74
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("080b15")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7286ac")
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.fog_enabled = true
	env.fog_density = 0.018
	env.fog_light_color = Color("132035")
	env.ssr_enabled = true
	world.environment = env
	add_child(world)
	var tile := material(Color("566072"))
	var wall := material(Color("424c61"))
	var metal := material(Color("232838"))
	var guide := material(Color("8ab1c5"),0.65)
	box(Vector3(0,4.15,-14), Vector3(8,0.2,38),metal)
	for z in range(-32,5):
		for x in range(-4,4):
			box(Vector3(x+0.5,-0.11,z+0.5),Vector3(0.984,0.2,0.984),tile)
	for side in [-1,1]:
		box(Vector3(3.8*side,2,-14),Vector3(0.2,4.2,38),wall)
		box(Vector3(2.24*side,0,-14),Vector3(0.024,0.012,37),guide)
	for z in [5,-32]:
		box(Vector3(0,2,z),Vector3(8,4.2,0.12),wall)
	for n in range(6):
		var z := 3.5-7*n
		for side in [-1,1]:
			box(Vector3(3.1*side,2,z),Vector3(1.3,4,0.6),metal)
			box(Vector3(2.43*side,1.7,z),Vector3(0.03,3.4,0.04),guide)
		box(Vector3(0,3.72,z),Vector3(5,0.7,0.6),metal)
		box(Vector3(0,3.35,z),Vector3(4.9,0.03,0.04),guide)
	sources = $Sources.get_children()
	for l: OmniLight3D in sources:
		var lamp := material(l.light_color,5.0)
		var globe := SphereMesh.new()
		globe.radius = 0.28
		globe.height = 0.56
		shape(globe,l.position,lamp).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ring := TorusMesh.new()
		ring.inner_radius = 0.68
		ring.outer_radius = 0.72
		var halo := shape(ring,l.position,lamp)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if l.position.x != 0:
			halo.rotation.z = PI/2
		for side in [-1,1]:
			for i in range(-6,7):
				box(Vector3(3.58*side,2,l.position.z+i*0.42),Vector3(0.22,4,0.095),metal)
	add_child(status)
	status.position = Vector2(36,30)
	status.add_theme_font_size_override("font_size",22)
	var help := Label.new()
	add_child(help)
	help.position = Vector2(36,660)
	help.text = "WASD    Move      /      Click    Look      /      Arrows    Turn & walk      /      1 – 5    Stations      /      Esc    Release mouse or exit"
	help.modulate = Color("bed3e8")
	if "--tour" in OS.get_cmdline_user_args():
		for station in 5:
			camera.position = Vector3(0,1.65,-7*station)
			await get_tree().create_timer(1.15).timeout
		get_tree().quit()
	if "--capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://gallery.png")
		print(ProjectSettings.globalize_path("user://gallery.png"))
		get_tree().quit()

func _input(event):
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*0.0025
		pitch = clampf(pitch-event.relative.y*0.0025,-1.45,1.45)
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			camera.position = Vector3(0,1.65,-7*(event.keycode-KEY_1))
			yaw = 0
			pitch = 0

func _process(dt: float):
	var move := Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	yaw += dt*1.9*(float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))
	camera.rotation = Vector3(pitch,yaw,0)
	var pos := camera.position + move.normalized().rotated(Vector3.UP,yaw)*dt*4.0
	camera.position = Vector3(clampf(pos.x,-2.15,2.15),1.65,clampf(pos.z,-31,4.5))
	var station := clampi(roundi(-camera.position.z/7),0,4)
	status.text = "LIGHT LAB     /     0%d     %s" % [station+1,zones[station]]
	publish()

# Keep the listener level when the camera pitches. Convert Godot -Z forward to probe +Y.
func publish():
	var sh := PackedVector3Array()
	sh.resize(16)
	for l: OmniLight3D in sources:
		if not l.is_visible_in_tree():
			continue
		var v := (l.global_position-camera.global_position).rotated(Vector3.UP,-yaw)
		var r := v.length()
		if r >= l.omni_range:
			continue
		var d := v.normalized()
		var x := d.x
		var y := -d.z
		var z := d.y
		var b := [0.282095,0.488603*y,0.488603*z,0.488603*x,1.092548*x*y,1.092548*y*z,
			0.315392*(3*z*z-1),1.092548*x*z,0.546274*(x*x-y*y),
			0.590044*y*(3*x*x-y*y),2.890611*x*y*z,0.457046*y*(5*z*z-1),
			0.373176*z*(5*z*z-3),0.457046*x*(5*z*z-1),1.445306*z*(x*x-y*y),0.590044*x*(x*x-3*y*y)]
		var c := l.light_color.srgb_to_linear()
		var rgb := Vector3(c.r,c.g,c.b)*l.light_energy*pow(1.0-pow(r/l.omni_range,4),2)/maxf(0.5,r*r)
		for i in 16:
			sh[i] += rgb*b[i]
	frame += 1
	var buf := PackedByteArray()
	buf.resize(216)
	buf.encode_u32(0,frame)
	buf.encode_float(4,frame)
	for k in 3:
		buf.encode_float(8+4*k,sh[0][k]*0.282095)
	for i in 16:
		for k in 3:
			buf.encode_float(20+12*i+4*k,sh[i][k])
	udp.put_packet(buf)
