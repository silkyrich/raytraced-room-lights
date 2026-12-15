extends SceneTree
# Run headless from the demo directory with godot --headless --script check.gd.
var scene
var failed := false
var listener := PacketPeerUDP.new()

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	print(label,"  ",ok)
	if not ok: failed = true

func button(code: JoyButton):
	var e := InputEventJoypadButton.new()
	e.device = scene.pad
	e.button_index = code
	e.pressed = true
	scene._input(e)

func axis(code: JoyAxis, value: float):
	var e := InputEventJoypadMotion.new()
	e.device = scene.pad
	e.axis = code
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func packet() -> PackedByteArray:
	scene.publish()
	var buf := PackedByteArray()
	while listener.get_available_packet_count():
		buf = listener.get_packet()
	return buf

func run():
	if listener.bind(0,"127.0.0.1") != OK:
		push_error("Cannot bind a local test socket")
		quit(1)
		return
	scene = load("res://gallery.tscn").instantiate()
	scene.port = listener.get_local_port()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.pad = 0
	button(JOY_BUTTON_DPAD_LEFT)
	scene._process(0.001)
	check(scene.current == 9 and scene.fx.active.has("health"),"Wrap to pulse")
	scene.jump(4)
	scene._process(0.001)
	var dark := packet()
	check(dark.size()==216 and dark.slice(20,212).count(0)==192,"Dark")
	axis(JOY_AXIS_TRIGGER_LEFT,0.9)
	scene._process(0.01)
	scene.fx.tick(0.71,scene.camera.position)
	var rear := packet()
	scene.yaw = PI
	var front := packet()
	check(rear.decode_float(32)<-0.1 and front.decode_float(32)>0.1,"Rear burst becomes front")
	button(JOY_BUTTON_B)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.9)
	scene._process(0.01)
	check(packet().decode_float(32)>0.1,"Front flash")
	button(JOY_BUTTON_B)
	button(JOY_BUTTON_A)
	check(packet().decode_float(44)<-0.1,"Paint below")
	button(JOY_BUTTON_B)
	button(JOY_BUTTON_X)
	scene.fx.tick(0.5,scene.camera.position)
	var left := packet().decode_float(60)
	scene.fx.tick(0.65,scene.camera.position)
	check(left<0 and packet().decode_float(60)>0,"Beam crosses head")
	button(JOY_BUTTON_B)
	button(JOY_BUTTON_Y)
	scene.fx.tick(2.06,scene.camera.position)
	var mix := packet()
	check(mix.decode_float(20)>0.1 and mix.decode_float(28)>0.1,"Orbit mixes red and blue")
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	scene.fx.tick(0.12,scene.camera.position)
	check(scene.fx.wall_heart>0.9 and scene.fx.heart<scene.fx.wall_heart,"Heartbeat wall lead")
	scene.fx.tick(scene.fx.lead,scene.camera.position)
	check(scene.fx.fire.visible and scene.fx.heart>0.9,"Flame and pulse")
	button(JOY_BUTTON_B)
	check(packet().slice(20,212).count(0)==192,"Clear")
	for station in range(5,10):
		button(JOY_BUTTON_DPAD_RIGHT)
		scene._process(0.02)
		check(scene.current == station and scene.fx.describe()!="","Experience "+str(station+1))
	button(JOY_BUTTON_DPAD_RIGHT)
	axis(JOY_AXIS_LEFT_Y,-0.65)
	axis(JOY_AXIS_RIGHT_X,0.7)
	scene._process(0.1)
	check(scene.camera.position.z<5.7 and scene.yaw<0,"Analog movement and look")
	button(JOY_BUTTON_BACK)
	scene.jump(0)
	axis(JOY_AXIS_LEFT_Y,0)
	axis(JOY_AXIS_RIGHT_X,0)
	# Stand behind the projectors to measure additive colour without shadows.
	scene.camera.position.z=8.
	for k in 4:
		scene._process(0.02)
		var rgb: Color = scene.swatches[1].color
		var mask: int = scene.stage.DELTAS[k]
		check((rgb.r>0.12)==bool(mask&1) and (rgb.g>0.12)==bool(mask&2) and (rgb.b>0.12)==bool(mask&4),"Additive "+scene.stage.MIX[mask])
		button(JOY_BUTTON_DPAD_UP)
	scene.jump(0)
	scene._process(0.02)
	var forward_colour: Color=scene.swatches[1].color
	var rear_colour: Color=scene.swatches[3].color
	check(forward_colour.r>0.5 and forward_colour.b>0.5 and forward_colour.g<0.4,"Shadow is magenta")
	check(rear_colour.g>0.5 and rear_colour.r<0.2 and rear_colour.b<0.2,"Green arrives from behind")
	scene.yaw=PI
	scene._process(0.02)
	check(scene.swatches[1].color.g>0.5 and scene.swatches[3].color.r>0.5 and scene.swatches[3].color.b>0.5,"Turn to face the projectors")
	scene.stage.data.clear()
	scene.stage.energy.clear()
	scene.stage.direct_beams(Vector3(0,1.75,8))
	check(scene.stage.energy.is_empty(),"No direct light behind housings")
	scene.stage.direct_beams(Vector3(-4.4,1.75,4))
	check(scene.stage.energy.size()==1 and scene.stage.energy[0].x>0,"Inside red cone only")
	scene.stage.sample_screen(Vector3(0,1.75,8))
	var full: float = scene.stage.screen_power.length()
	scene.stage.sample_screen(Vector3(0,1.75,-7))
	check(scene.stage.screen_power.length()<full,"Player casts shadow")
	scene.jump(1)
	scene._process(0.02)
	var red: Color = scene.swatches[1].color
	check(red.r>0.2 and red.b<0.05,"Red bounce")
	button(JOY_BUTTON_DPAD_UP)
	scene._process(0.02)
	var neutral: Color = scene.swatches[1].color
	check(abs(neutral.r-neutral.b)<0.01 and neutral.b>0.2,"White bounce")
	button(JOY_BUTTON_DPAD_UP)
	scene._process(0.02)
	check(scene.swatches[1].color.b>0.2 and scene.swatches[1].color.r<0.05,"Blue bounce")
	axis(JOY_AXIS_LEFT_Y,0)
	axis(JOY_AXIS_RIGHT_X,0)
	scene.yaw=PI
	scene._process(0.02)
	check(scene.swatches[3].color.b>scene.swatches[1].color.b,"Reflected light behind")
	scene.jump(2)
	for i in 70:
		scene._process(0.016)
		scene.camera.look_at(scene.stage.fly.position)
		scene.pitch=scene.camera.rotation.x
		scene.yaw=scene.camera.rotation.y
	check(scene.stage.catches==1,"Firefly captured")
	for i in 286:
		scene._process(0.016)
		scene.camera.look_at(scene.stage.fly.position)
		scene.pitch=scene.camera.rotation.x
		scene.yaw=scene.camera.rotation.y
	check(scene.stage.catches==5 and scene.stage.data.size()==24,"Firefly finale")
	scene.jump(3)
	scene._process(0.1)
	check(scene.stage.data.size()>0 and packet().decode_float(24)>0,"Ripples")
	scene.jump(4)
	button(JOY_BUTTON_DPAD_UP)
	scene._process(0.1)
	check(scene.stage.guide.visible and packet().decode_float(24)>0,"Opponent colour")
	scene.jump(5)
	button(JOY_BUTTON_DPAD_UP)
	scene._process(0.1)
	check(scene.stage.next_note==1,"Harp")
	scene.camera.position=Vector3(9.7,1.75,-7.4)
	scene._process(0.1)
	check(scene.current==6,"Walk through gate")
	quit(1 if failed else 0)
