extends Node3D

var camera := Camera3D.new()
var udp := PacketPeerUDP.new()
var port := 39816
var status := Label.new()
var frame := 0
var yaw := 0.0
var pitch := 0.0
const Stage = preload("res://stage.gd")
var stage
var current := -1
var hint := Label.new()
var action_label := Label.new()
var detail := Label.new()
var player_pad := false
var aim := Label.new()
var inspect := false
var meter := Control.new()
var swatches: Array[ColorRect] = []
var capture_only := false
var shade_layer: TextureRect
var sources: Array[Node]
var fx := preload("res://effects.gd").new()
var help := Label.new()
var feedback := Label.new()
var pulse := ColorRect.new()
var pad := -1
var pressed := [false,false]
const BUTTONS := {JOY_BUTTON_A:"paint",JOY_BUTTON_B:"clear",JOY_BUTTON_X:"beam",JOY_BUTTON_Y:"mix",JOY_BUTTON_LEFT_SHOULDER:"fire",JOY_BUTTON_RIGHT_SHOULDER:"health"}
const KEYS := {KEY_F:"flash",KEY_G:"burst",KEY_P:"paint",KEY_L:"beam",KEY_V:"fire",KEY_M:"mix",KEY_H:"health",KEY_C:"clear"}

func _ready():
	capture_only = "--plates" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args()
	if not capture_only:
		udp.connect_to_host("127.0.0.1",port)
	add_child(camera)
	camera.fov = 67
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070b18")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("abbadb")
	env.ambient_light_energy = 0.29
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.95
	env.ssr_enabled = false
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.013
	env.volumetric_fog_albedo = Color("a4b1cc")
	env.volumetric_fog_ambient_inject = 0.1
	world.environment=env
	add_child(world)
	add_child(fx)
	fx.lead = clampf(float(ProjectSettings.get_setting("room_lights/heartbeat_lead_ms",80))/1000.0,0.0,0.35)
	shade_hud()
	for node in [pulse, status, hint, feedback, action_label, detail, help, aim]:
		add_child(node)
		if node is Label:
			node.add_theme_color_override("font_shadow_color",Color(0,0,0,0.95))
			node.add_theme_constant_override("shadow_outline_size",2)
			node.add_theme_font_size_override("font_size",17)
	pulse.size=Vector2(1280,720)
	pulse.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pulse.color=Color(1,0,0,0)
	detail.position=Vector2(36,26)
	detail.add_theme_font_size_override("font_size",14)
	status.position=Vector2(34,46)
	status.add_theme_font_size_override("font_size",35)
	hint.position=Vector2(36,100)
	feedback.position=Vector2(36,134)
	feedback.modulate=Color("ffe099")
	action_label.position=Vector2(36,626)
	help.position=Vector2(36,666)
	help.modulate=Color("dce8f7")
	aim.text="·"
	aim.position=Vector2(636,343)
	aim.add_theme_font_size_override("font_size",24)
	jump(0)
	fit_hud()
	get_viewport().size_changed.connect(fit_hud)
	update_pad()
	Input.joy_connection_changed.connect(func(_id,_connected): update_pad.call_deferred())
	if "--optics" in OS.get_cmdline_user_args():
		capture_only=true
		meter.visible=true
		for n in 5:
			if n==4:jump(1)
			camera.position=[Vector3(0,1.75,0),Vector3(0,1.75,0),Vector3(8.2,1.75,-1.4),Vector3(0,1.75,-4),Vector3(0,1.75,4.2)][n]
			yaw=[0.,PI,1.92,0.,0.][n]
			pitch=[0.135,0.,0.04,0.,0.135][n]
			await get_tree().create_timer(0.65).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://room%d.png"%(10+n))
		get_tree().quit()
		return
	if "--plates" in OS.get_cmdline_user_args():
		meter.visible=true
		for n in 10:
			jump(n)
			await get_tree().create_timer(1.16 if n==3 else 0.7).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://room%d.png"%n)
		get_tree().quit()
		return
	if "--pulse-test" in OS.get_cmdline_user_args():
		jump(9)
		await get_tree().create_timer(12.5).timeout
		get_tree().quit()
	if "--showcase" in OS.get_cmdline_user_args():
		jump(4)
		await get_tree().process_frame
		for action in ["flash","burst","beam","paint","fire","mix","health","clear"]:
			fx.trigger(action,camera.position,yaw)
			print(action)
			await get_tree().create_timer(2.0).timeout
		get_tree().quit()
	if "--tour" in OS.get_cmdline_user_args():
		for station in 10:
			jump(station)
			await get_tree().create_timer(5.0).timeout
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
	player_pad=controller
	help.text = "LS   Walk      RS   Look      D-pad ‹  ›   Rooms      ↓   Controls      View   Light meter      B   Clear      Menu   Exit" if controller else "WASD   Walk      Click   Look      1–0   Rooms      Tab   Controls      Q   Light meter      C   Clear      Esc   Exit"
	if inspect:
		help.text="RT   Flash      LT   Burst      A   Paint      X   Beam      Y   Orbit      LB   Flame      RB   Pulse      RS click   Fullscreen      ↓   Back" if controller else "F   Flash      G   Burst      P   Paint      L   Beam      M   Orbit      V   Flame      H   Pulse      F11   Fullscreen      Tab   Back"

func jump(station: int):
	current=posmod(station,10)
	if stage:
		remove_child(stage)
		stage.queue_free()
	stage=Stage.new()
	add_child(stage)
	stage.build(current)
	camera.position = Vector3(0,1.75,5.7)
	if current==0: camera.position.z=0.0
	if current==2 or current==6: camera.position.z=1.
	if current==3:camera.position.z=7.7
	if current==5: camera.position.z=6.8
	yaw=0
	pitch=0.135 if current<=1 else (-0.21 if current in [3,8] else 0.0)
	camera.rotation=Vector3(pitch,yaw,0)
	fx.enter(current)
	sources.assign(fx.lights)
	sources.append_array(stage.lights)
	detail.text = "LIGHT LAB      /      %02d    OF    10" % [current+1]
	detail.modulate = stage.accent.lightened(0.48)
	status.text = Stage.TITLES[current]
	hint.text=Stage.NOTES[current]

func control(name: String):
	if name=="clear":
		if current==4:
			stage.guide.hide()
			stage.delay=0
			stage.fly.light_energy=0
			stage.extra=""
	fx.trigger(name,camera.position,yaw)

func stick(x: JoyAxis,y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad,x),Input.get_joy_axis(pad,y))
	return v.normalized()*clampf((v.length()-0.18)/0.82,0,1)

func _input(event):
	if capture_only:return
	if event is InputEventJoypadButton and event.pressed and event.device == pad:
		guide(true)
		if BUTTONS.has(event.button_index):
			control(BUTTONS[event.button_index])
		elif event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			jump(current+(1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1))
		elif event.button_index == JOY_BUTTON_DPAD_UP:
			stage.action(camera.position,yaw)
		elif event.button_index == JOY_BUTTON_DPAD_DOWN:
			inspect = not inspect
			guide(true)
		elif event.button_index == JOY_BUTTON_BACK:
			meter.visible = not meter.visible
		elif event.button_index == JOY_BUTTON_RIGHT_STICK:
			toggle_display()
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
			control(KEYS[event.keycode])
		if event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()
		if event.keycode == KEY_E: stage.action(camera.position,yaw)
		if event.keycode == KEY_TAB:
			inspect = not inspect
			guide(false)
		if event.keycode == KEY_F11:toggle_display()
		if event.keycode == KEY_Q:meter.visible = not meter.visible
		if event.keycode == KEY_0: jump(9)
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			jump(event.keycode-KEY_1)

func _process(dt: float):
	var move := Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	yaw += dt*1.9*(float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))
	if pad >= 0 and not capture_only:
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
	for block in stage.blocks:
		var away := Vector2(pos.x-block.x,pos.z-block.y)
		if away.length() < block.z:
			var edge: Vector2 = away.normalized()*block.z
			pos.x=block.x+edge.x
			pos.z=block.y+edge.y
	camera.position = Vector3(clampf(pos.x,-10.93,10.93),1.75,clampf(pos.z,-7.44,12.9))
	if camera.position.z < -7.25 and absf(absf(camera.position.x)-9.7)<1.1:
		jump(current+int(sign(camera.position.x)))
	fx.tick(dt,camera.position)
	stage.tick(dt,camera.position,-camera.basis.z,yaw,fx)
	action_label.text=(("↑     " if player_pad else "E     ")+stage.cue+"        " if stage.cue else "")+stage.extra
	pulse.color.a = fx.heart*0.22
	feedback.text = fx.describe()
	publish()

# Keep the listener level when the camera pitches. Convert Godot -Z forward to probe +Y.
func publish():
	var sh := PackedVector3Array()
	sh.resize(16)
	sh[0] = Vector3(fx.wall_heart*0.95,0,0)
	for l: OmniLight3D in sources:
		if not l.is_visible_in_tree():
			continue
		var v := (l.global_position-camera.global_position).rotated(Vector3.UP,-yaw)
		var r := v.length()
		if r >= l.omni_range:
			continue
		var c := l.light_color.srgb_to_linear()
		var rgb := Vector3(c.r,c.g,c.b)*l.light_energy*pow(1.0-pow(r/l.omni_range,4),2)/maxf(0.5,r*r)
		project_ray(sh,v,rgb)
	for j in stage.data.size():
		project_ray(sh,(stage.data[j]-camera.position).rotated(Vector3.UP,-yaw),stage.energy[j])
	if meter.visible:measure(sh)
	if capture_only:return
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

func project_ray(sh: PackedVector3Array,v: Vector3,rgb: Vector3):
	var d := v.normalized()
	var x := d.x
	var y := -d.z
	var z := d.y
	var b := [0.282095,0.488603*y,0.488603*z,0.488603*x,1.092548*x*y,1.092548*y*z,
		0.315392*(3*z*z-1),1.092548*x*z,0.546274*(x*x-y*y),
		0.590044*y*(3*x*x-y*y),2.890611*x*y*z,0.457046*y*(5*z*z-1),
		0.373176*z*(5*z*z-3),0.457046*x*(5*z*z-1),1.445306*z*(x*x-y*y),0.590044*x*(x*x-3*y*y)]
	for i in 16:
		sh[i] += rgb*b[i]
func shade_hud():
	var fade := Gradient.new()
	fade.offsets=PackedFloat32Array([0.,0.28,0.73,1.])
	fade.colors=PackedColorArray([Color(0.01,0.012,0.03,0.88),Color(0,0,0,0),Color(0,0,0,0),Color(0.01,0.012,0.03,0.9)])
	var tex := GradientTexture2D.new()
	tex.gradient=fade
	tex.fill_from=Vector2.ZERO
	tex.fill_to=Vector2.DOWN
	var layer := TextureRect.new()
	shade_layer=layer
	layer.size=Vector2(1280,720)
	layer.texture=tex
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	add_child(meter)
	for i in 6:
		var text := Label.new()
		text.position=Vector2(884+i*60,60)
		text.size=Vector2(52,24)
		text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		text.text=["LEFT","FRONT","RIGHT","BACK","UP","DOWN"][i]
		text.add_theme_font_size_override("font_size",12)
		meter.add_child(text)
		var bar := ColorRect.new()
		bar.position=Vector2(884+i*60,37)
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.size=Vector2(52,14)
		meter.add_child(bar)
		swatches.append(bar)
	meter.visible=false

func toggle_display():
	if get_window().mode==Window.MODE_FULLSCREEN:
		get_window().mode=Window.MODE_WINDOWED
	else:
		get_window().mode=Window.MODE_FULLSCREEN

func fit_hud():
	var size := get_viewport().get_visible_rect().size
	shade_layer.size=size
	pulse.size=size
	aim.position=size*0.5-Vector2(4,17)
	meter.position.x=size.x-1280
	action_label.position.y=size.y-94
	help.position.y=size.y-54

func measure(sh:PackedVector3Array):
	var axes := [Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.UP,Vector3.DOWN]
	for i in 6:
		var coeff := PackedVector3Array()
		coeff.resize(16)
		project_ray(coeff,axes[i],Vector3.ONE)
		var light := Vector3.ZERO
		for j in 16:
			var band := 1. if j==0 else (0.85 if j<4 else (0.55 if j<9 else 0.25))
			light+=sh[j]*coeff[j].x*band
		light=light.max(Vector3.ZERO)
		var peak := light[light.max_axis_index()]
		var hue := light/maxf(peak,0.000001)
		var gain := pow(peak/(peak+0.1),0.9)
		swatches[i].color=Color(pow(hue.x,1.6)*gain,pow(hue.y,1.6)*gain,pow(hue.z,1.6)*gain).linear_to_srgb()
