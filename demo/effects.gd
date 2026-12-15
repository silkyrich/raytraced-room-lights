extends Node3D
# The visible effects are also probe sources. World-space effects stay put when you turn.
var lights: Array[OmniLight3D] = []
var active := {}
var clock := 0.0
var palette := [Color("ff246b"),Color("28f2ff"),Color("9eff31"),Color("b455ff")]
var index := 0
var marks: Array[OmniLight3D] = []
var beam: MeshInstance3D
var heart := 0.0
var wall_heart := 0.0
var automatic := -1
var beam_time := 0.0
var lead := 0.08
var last_pop := -10.0
var last_burst := -10.0
var last_beam := -10.0

func source(c: Color, size: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = c
	lamp.omni_range = 5.5
	lamp.visible = false
	add_child(lamp)
	lights.append(lamp)
	var obj := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1
	obj.mesh = mesh
	obj.scale = size
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = c
	mat.albedo_color = c
	mat.emission_energy_multiplier = 4
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(obj)
	return lamp

var pop: OmniLight3D
var burst: OmniLight3D
var laser: OmniLight3D
var fire: OmniLight3D
var orbs: Array[OmniLight3D] = []

func _ready():
	pop = source(Color("ffcb75"),Vector3.ONE*0.14)
	burst = source(palette[0],Vector3.ONE*0.2)
	laser = source(Color("2efcff"),Vector3.ONE*0.13)
	beam = laser.get_child(0)
	beam.scale = Vector3(0.045,0.045,6.4)
	fire = source(Color("ff6918"),Vector3(0.32,0.7,0.32))
	for c in [Color("ff175e"),Color("168aff"),Color("ffa31c")]:
		orbs.append(source(c,Vector3.ONE*0.28))
	for i in 8:
		marks.append(source(palette[i%4],Vector3(1.65,0.035,1.2)))
		var dye: StandardMaterial3D = marks[i].get_child(0).material_override
		dye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dye.emission_enabled = false

func clear():
	for lamp in lights:
		lamp.visible = false
	active.clear()
	heart = 0
	wall_heart = 0
	automatic = -1
	index = 0

func enter(room: int):
	clear()
	automatic = room
	var center := Vector3(0,1.75,1)
	match room:
		5:
			beam_time = clock
			laser.rotation.y = 0
			laser.visible = true
		6: trigger("mix",center,0)
		7:
			trigger("fire",center,0)
			fire.position = Vector3(0,1.13,0)
		8:
			for i in 8:
				var stain := marks[i]
				stain.position = center+Vector3(-0.68 if i%2==0 else 0.68,-1.615,4.85-i*1.44)
				stain.light_energy = 5
				stain.get_child(0).scale=Vector3(3.1,0.05,2.8)
				stain.visible = true
		9: trigger("health",center,0)

func trigger(action: String, p: Vector3, yaw: float):
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right := Vector3.RIGHT.rotated(Vector3.UP,yaw)
	match action:
		"clear":
			clear()
		"flash":
			if clock-last_pop < 0.65: return
			last_pop = clock
			pop.position = p+forward*1.25+right*0.42-Vector3.UP*0.25
			pop.visible = true
		"burst":
			if clock-last_burst < 1.9: return
			last_burst = clock
			burst.position = p-forward*2.1-right*0.7
			burst.light_color = palette[index%4]
			index += 1
			var mat: StandardMaterial3D = burst.get_child(0).material_override
			mat.emission = burst.light_color
			mat.albedo_color = burst.light_color
			burst.visible = true
		"paint":
			var paint := marks[index%marks.size()]
			index += 1
			paint.position = p+forward*1.4
			paint.position.y = 0.035
			paint.light_energy = 7
			paint.visible = true
		"beam":
			if clock-last_beam < 1.8: return
			automatic = -1
			last_beam = clock
			laser.position = p
			laser.rotation.y = yaw
			laser.visible = true
		"fire","mix","health":
			if active.has(action):
				active.erase(action)
			else:
				active[action] = clock
			if action == "fire":
				fire.position = p+forward*1.9-right*0.95
				fire.position.y = 0.5

func tick(dt: float, pos: Vector3):
	clock += dt
	if pop.visible:
		var t := clock-last_pop
		pop.visible = t < 0.35
		pop.light_energy = 18*exp(-t*17)
		pop.get_child(0).scale = Vector3.ONE*(0.03+0.38*exp(-t*16))
	if burst.visible:
		var t := clock-last_burst-0.7
		burst.visible = t < 1.7
		burst.light_energy = 0.25 if t<0 else 28*exp(-t*3.2)
		burst.get_child(0).scale = Vector3.ONE*(0.15 if t<0 else 1.35*exp(-t*2))
	if automatic == 5:
		var a := (clock-beam_time)*1.55
		laser.position = Vector3(4.6*sin(a),2.6+0.32*cos(a),pos.z)
		laser.light_energy = 4.5
	elif laser.visible:
		var t := (clock-last_beam)/1.65
		laser.visible = t < 1
		laser.position = pos+laser.basis.x*lerpf(-2.4,2.4,t)+Vector3.UP*0.25
		laser.light_energy = 3.4*sin(PI*clampf(t,0,1))
	fire.visible = active.has("fire")
	if fire.visible:
		var wave := 0.76+0.15*sin(clock*10)+0.07*sin(clock*23)+0.05*sin(clock*37)
		fire.light_energy = 23*wave
		fire.omni_range = 14 if automatic==7 else 5.5
		fire.get_child(0).scale = Vector3(0.38,1.1*wave,0.38)
	for i in 3:
		var orb := orbs[i]
		orb.visible = active.has("mix")
		if orb.visible:
			var phase := float(clock-active.mix)*TAU/14.0
			var offset := i*TAU/3.0
			var a := phase+offset+0.32*sin(phase*0.5+offset)
			var elevation := 0.28+0.73*sin(phase+offset)
			orb.position = pos+1.85*Vector3(sin(a)*cos(elevation),sin(elevation),-cos(a)*cos(elevation))
			orb.light_energy = 2.5
	heart = 0
	wall_heart = 0
	if active.has("health"):
		# Only this scripted beat is predictable. Give Hue a head start and
		# cut the tail before the brightness curve stretches it into a glow.
		var elapsed := clock-float(active.health)
		var t := fmod(elapsed-lead+1.25,1.25)
		heart = exp(-pow((t-0.12)/0.095,2))+0.52*exp(-pow((t-0.36)/0.12,2))
		var u := fmod(elapsed,1.25)
		wall_heart = exp(-pow((u-0.105)/0.068,2))+0.36*exp(-pow((u-0.305)/0.068,2))
		if wall_heart < 0.025: wall_heart = 0

func describe() -> String:
	var tags := PackedStringArray()
	if pop.visible: tags.append("FLASH")
	if burst.visible: tags.append("BURST")
	if laser.visible: tags.append("BEAM")
	if fire.visible: tags.append("FLAME")
	if active.has("mix"): tags.append("ORBIT")
	if active.has("health"): tags.append("LOW HEALTH")
	if marks.any(func(m): return m.visible): tags.append("PAINT")
	return "   /   ".join(tags)
