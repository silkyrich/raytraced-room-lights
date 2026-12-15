extends Node3D

var camera := Camera3D.new()
var udp := PacketPeerUDP.new()
var status := Label.new()
var frame := 0
var yaw := 0.0
var pitch := 0.0
var zones := ["AMBER   /   OVERHEAD", "CRIMSON   /   LEFT", "ICE   /   RIGHT", "WHITE   /   OVERHEAD", "BLACKOUT   /   ZERO"]
var sources: Array[Node]
var fx := preload("res://effects.gd").new()
var help := Label.new()
var feedback := Label.new()
var pulse := ColorRect.new()
var pad := -1
var pressed := [false,false]
const BUTTONS := {JOY_BUTTON_A:"paint",JOY_BUTTON_B:"clear",JOY_BUTTON_X:"beam",JOY_BUTTON_Y:"mix",JOY_BUTTON_LEFT_SHOULDER:"fire",JOY_BUTTON_RIGHT_SHOULDER:"health"}
const KEYS := {KEY_F:"flash",KEY_G:"burst",KEY_P:"paint",KEY_L:"beam",KEY_V:"fire",KEY_M:"mix",KEY_H:"health",KEY_C:"clear"}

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
	add_child(fx)
	sources.append_array(fx.lights)
	add_child(pulse)
	pulse.size = Vector2(1280,720)
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pulse.color = Color(1,0,0,0)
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
	add_child(feedback)
	feedback.position = Vector2(36,68)
	feedback.modulate = Color("ffc491")
	var shade := ColorRect.new()
	shade.position = Vector2(0,626)
	shade.size = Vector2(1280,94)
	shade.color = Color(0.012,0.02,0.04,0.86)
	add_child(shade)
	add_child(help)
	help.position = Vector2(36,646)
	update_pad()
	Input.joy_connection_changed.connect(func(_id,_connected): update_pad.call_deferred())
	help.modulate = Color("bed3e8")
	if "--showcase" in OS.get_cmdline_user_args():
		jump(4)
		for action in ["flash","burst","beam","paint","fire","mix","health","clear"]:
			fx.trigger(action,camera.position,yaw)
			print(action)
			await get_tree().create_timer(2.0).timeout
		get_tree().quit()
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

func update_pad():
	var pads := Input.get_connected_joypads()
	pad = -1 if pads.is_empty() else pads[0]
	pressed = [false,false]
	guide(pad >= 0)

func guide(controller: bool):
	if controller:
		help.text = "LS   Move     RS   Look     D-pad left / right   Stations     RT   Flash     LT   Rear burst     A   Paint     X   Beam\nY   Orbit     LB   Flame     RB   Heartbeat     B   Clear effects     Menu   Exit"
	else:
		help.text = "WASD   Move     Click   Look     1 – 5   Stations     F   Flash     G   Rear burst     P   Paint     L   Beam\nM   Orbit     V   Flame     H   Heartbeat     C   Clear effects     Esc   Release mouse or exit"

func jump(station: int):
	fx.clear()
	camera.position = Vector3(0,1.65,-7*posmod(station,5))
	yaw = 0
	pitch = 0

func stick(x: JoyAxis,y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad,x),Input.get_joy_axis(pad,y))
	return v.normalized()*clampf((v.length()-0.18)/0.82,0,1)

func _input(event):
	if event is InputEventJoypadButton and event.pressed and event.device == pad:
		guide(true)
		if BUTTONS.has(event.button_index):
			fx.trigger(BUTTONS[event.button_index],camera.position,yaw)
		elif event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			jump(clampi(roundi(-camera.position.z/7),0,4)+(1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1))
		elif event.button_index == JOY_BUTTON_START:
			get_tree().quit()
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*0.0025
		pitch = clampf(pitch-event.relative.y*0.0025,-1.45,1.45)
	if event is InputEventKey and event.pressed and not event.echo:
		guide(false)
		if KEYS.has(event.keycode):
			fx.trigger(KEYS[event.keycode],camera.position,yaw)
		if event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			jump(event.keycode-KEY_1)

func _process(dt: float):
	var move := Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	yaw += dt*1.9*(float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))
	if pad >= 0:
		var left := stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
		var right := stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		move += Vector3(left.x,0,left.y)
		yaw -= right.x*dt*2.6
		pitch = clampf(pitch-right.y*dt*1.9,-1.45,1.45)
		for i in 2:
			var pressure := Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT if i==0 else JOY_AXIS_TRIGGER_RIGHT)
			if pressure>0.55 and not pressed[i]:
				pressed[i] = true
				fx.trigger("burst" if i==0 else "flash",camera.position,yaw)
				guide(true)
			elif pressure<0.25:
				pressed[i] = false
	camera.rotation = Vector3(pitch,yaw,0)
	var pos := camera.position + move.limit_length().rotated(Vector3.UP,yaw)*dt*4.0
	camera.position = Vector3(clampf(pos.x,-2.15,2.15),1.65,clampf(pos.z,-31,4.5))
	var station := clampi(roundi(-camera.position.z/7),0,4)
	status.text = "LIGHT LAB     /     0%d     %s" % [station+1,zones[station]]
	fx.tick(dt,camera.position)
	pulse.color.a = fx.heart*0.22
	feedback.text = fx.describe()
	publish()

# Keep the listener level when the camera pitches. Convert Godot -Z forward to probe +Y.
func publish():
	var sh := PackedVector3Array()
	sh.resize(16)
	sh[0] = Vector3(fx.heart*0.95,0,0)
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
