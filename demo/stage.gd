extends Node3D

const TITLES = ["Chroma", "Borrowed light", "Firefly", "Echo lake", "Afterimage", "Laser harp", "Orrery", "Cinders", "Pigment", "Pulse"]
const NOTES = [
	"Stand on the centre mark. Your shadow blocks green and leaves magenta.",
	"The spotlight stays white. Change the surface and watch the room borrow its colour.",
	"Follow the glow. Hold the firefly in the centre for one second. Catch five.",
	"Walk across the water. Stand still and wait for your footsteps to return.",
	"Watch the turquoise disc turn grey. Does your eye invent a new colour?",
	"Walk through the strings. Each one plays a different colour and note.",
	"Stand inside the orbits. Follow one colour as it climbs behind you.",
	"Turn your back to the fire. Feel the warmth move to the other side.",
	"Leave pools of light. Walk back through your own palette.",
	"A double heartbeat compares the glow on the wall with the screen."
]
const TONES = ["ff526a","ff7034","adff63","37e4ff","9184ff","eb53ff","ffc467","ff6931","43dcca","ff274a"]
const PALETTE = ["ea152a","f3f3f3","165dff","1fd290","ff9e18"]
const MATERIALS = ["Vermilion","Porcelain","Ultramarine","Jade","Ochre"]
const MIX = ["Dark","Red","Green","Yellow","Blue","Magenta","Cyan","White"]
const DELTAS = [7,5,3,6,1,2,4]
var id := 0
var age := 0.0
var accent: Color
var rim: Material
var slate: Material
var brass: Material
var lights: Array[Node] = []
var surface: ShaderMaterial
var air: ShaderMaterial
var heads := PackedVector3Array()
var targets := PackedVector3Array()
var lens: Array[MeshInstance3D] = []
var shafts: Array[SpotLight3D] = []
var bounce: Array[SpotLight3D] = []
var pearl: MeshInstance3D
var reflectors: Array[MeshInstance3D] = []
var data := PackedVector3Array()
var energy := PackedVector3Array()
var shadow_head: MeshInstance3D
var shadow_body: MeshInstance3D
var screen_power := Vector3.ZERO
var variant := 0
var extra := ""
var cue := ""
var last_pos := Vector3.ZERO
var echoes: Array[Vector4] = []
var colours: Array[Vector3] = []
var foot := 0
var fly: OmniLight3D
var fly_dir := 0.0
var hold := 0.0
var catches := 0
var celebration := -10.0
var flight := 0.0
var sparks: Array[MeshInstance3D] = []
var strings: Array[OmniLight3D] = []
var last_string := -1
var struck := -10.0
var anim: Array[MeshInstance3D] = []
var blocks: Array[Vector3] = []
var guide: MeshInstance3D
var echo_lights: Array[OmniLight3D] = []
var next_note := 9
var delay := 0.0

func mat(c: Color, glow := 0.0, metal := 0.0, rough := 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func shape(mesh: PrimitiveMesh, p: Vector3, material: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = p
	obj.material_override = material
	add_child(obj)
	if material is StandardMaterial3D and material.emission_enabled:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return obj

func box(p: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return shape(mesh,p,material)

func orb(p: Vector3,r: float,material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = 2*r
	mesh.radial_segments = 32 if r>0.08 else 8
	mesh.rings = 18 if r>0.08 else 4
	return shape(mesh,p,material)

func ring(p: Vector3,r: float,w: float,material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = r-w
	mesh.outer_radius = r+w
	mesh.rings = 96
	mesh.ring_segments = 8
	return shape(mesh,p,material)

func cylinder(p: Vector3,r: float,h: float,material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	return shape(mesh,p,material)

func omni(p: Vector3,c: Color,power: float,r: float,probe := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position=p
	l.light_color=c
	l.light_energy=power
	l.omni_range=r
	add_child(l)
	if probe: lights.append(l)
	return l

func sign_text(p:Vector3,s:String,size:float,tint:Color) -> Label3D:
	var label := Label3D.new()
	label.text=s
	label.position=p
	label.font_size=62
	label.pixel_size=size/62.
	label.modulate=tint
	label.outline_size=5
	add_child(label)
	return label

func gate(side: int):
	var dest := posmod(id+side,10)
	var tint := Color(TONES[dest])
	var trim := mat(tint,2.5)
	var x := 9.7*side
	box(Vector3(x,2.6,-9),Vector3(3.5,5.2,0.4),slate)
	for j in range(3):
		var z := -8.79+0.22*j
		var w := 1.05+0.15*j
		for k in [-1,1]:
			box(Vector3(x+k*w,1.92,z),Vector3(0.03,3.84,0.03),trim)
		box(Vector3(x,3.84,z),Vector3(w*2,0.03,0.03),trim)
	sign_text(Vector3(x,4.44,-8.62),"%02d   /   %s"%[dest+1,TITLES[dest].to_upper()],0.244,tint)
	var desc := sign_text(Vector3(x,1.92,-8.54),NOTES[dest],0.133,Color.WHITE)
	desc.width=846
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	omni(Vector3(x,1.4,-7.65),tint,1.8,4.0,false)

func build(room: int):
	id=room
	accent=Color(TONES[id])
	rim=mat(accent,1.6)
	slate=mat(Color("282937"),0.,0.36,0.32)
	brass=mat(Color("c09a67"),0.025,0.8,0.28)
	var plaster := mat(Color("98959d") if id<=1 else Color("343044"),0.,0.07,0.54)
	var floor_mat := mat(Color("767583") if id<=1 else Color("41445c"),0.,0.48,0.25)
	for a in range(-6,6):
		for b in range(-5,7):
			box(Vector3(a*2+1,-0.105,b*2+1),Vector3(1.984,0.2,1.984),floor_mat)
	box(Vector3(0,6,-10.2),Vector3(25,12,0.3),slate)
	box(Vector3(0,6,14),Vector3(25,12,0.3),slate)
	for side in [-1,1]:
		gate(side)
		for j in 12:
			var z := j*2.0-9
			var w := 0.36 if id in [0,1,5] else 0.8
			box(Vector3(11.95*side,5.5,z),Vector3(w,11.,1.92),plaster)
			box(Vector3(11.55*side,5.5,z-0.96),Vector3(0.65,11.,0.14),brass)
			var h := 2.6+2*sin(j*0.6+id)
			box(Vector3(11.17*side,2+h/2,z-0.96),Vector3(0.04,h,0.05),rim)
		for i in 16:
			var p := Vector3(side*(5.8+i*0.24),0.005,5.0-i*0.77)
			box(p,Vector3(0.07,0.012,0.33),rim).rotation.y=-side*0.3
	for j in 15:
		var x := (j-7)*1.6
		box(Vector3(x,11.4,-3),Vector3(0.25,1.8,18),slate)
		if j%2==0:
			box(Vector3(x,10.48,-3),Vector3(0.04,0.04,17),rim)
	for j in 6:
		var r := 2.6+j*1.25
		ring(Vector3(0,0.012,1),r,0.018,brass if j%3 else rim)
	if id<=1:
		build_screen()
	else:
		build_space()

func build_screen():
	surface=ShaderMaterial.new()
	surface.shader=preload("res://canvas.gdshader")
	box(Vector3(0,5.1,-8.08),Vector3(15.6,10.2,0.16),surface)
	box(Vector3(0,0.11,-7.91),Vector3(15.6,0.22,0.12),brass)
	var ivory := mat(Color("e2dfd5"),0.015,0.0,0.29)
	pearl=orb(Vector3(0,3.4,-3.65),0.93,ivory)
	for side in [-1,1]:
		for j in 3:
			var p := Vector3(side*(3.25+j*0.72),0,-4.5+j*0.38)
			var h := 0.27+0.37*j
			cylinder(p+Vector3.UP*h/2,0.47,h,ivory)
			ring(p+Vector3.UP*h,0.458,0.021,brass)
			reflectors.append(orb(p+Vector3.UP*(h+0.45),0.43,ivory))
			blocks.append(Vector3(p.x,p.z,0.73))
	shadow_head=orb(Vector3.ZERO,0.29,slate)
	shadow_body=cylinder(Vector3.ZERO,0.46,1.43,slate)
	for caster in [shadow_head,shadow_body]:
		caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if id==0:
		for distance in [0.,-2.0,-4.0]:
			ring(Vector3(0,0.027,distance),0.54,0.02,mat(Color("ff56c7"),1.2))
	for i in 3:
		var p := Vector3((i-1)*4.65,1.48 if i==1 else 1.85,5.9)
		var q := Vector3((i-1)*2.15,3.7 if i==1 else 2.85,-8.)
		if id==1:
			p.y=5.8
			q.y=4.5
		heads.append(p)
		targets.append(q)
		var c := [Color.RED,Color.GREEN,Color.BLUE][i] as Color
		if id==1: c=Color.WHITE
		var spot := SpotLight3D.new()
		add_child(spot)
		spot.position=p
		spot.look_at(q)
		spot.light_color=c
		spot.light_energy=35
		spot.spot_range=16.8
		spot.spot_angle=20.6
		spot.spot_angle_attenuation=0.18
		spot.light_volumetric_fog_energy=0.08
		spot.shadow_enabled=true
		shafts.append(spot)
		if id==0 or i==1:
			projector(i,p,q,c)
		else:
			lens.append(null)
		var fill := SpotLight3D.new()
		add_child(fill)
		fill.position=Vector3((i-1)*4.4,3.0,-7.75)
		fill.look_at(fill.position+Vector3(0,-0.18,1))
		fill.spot_angle=79
		fill.spot_range=16
		fill.light_volumetric_fog_energy=0.07
		bounce.append(fill)
	air=ShaderMaterial.new()
	air.shader=preload("res://air.gdshader")
	var quad := QuadMesh.new()
	quad.size=Vector2(2.,2.)
	var haze := shape(quad,Vector3.ZERO,air)
	haze.extra_cull_margin=128
	haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.set_shader_parameter("sources",heads)
	air.set_shader_parameter("centres",targets)
	air.set_shader_parameter("white_beam",id==1)
	surface.set_shader_parameter("sources",heads)
	surface.set_shader_parameter("centres",targets)
	surface.set_shader_parameter("white_beam",id==1)
	refresh()

func refresh():
	var mask: int = DELTAS[variant%7] if id==0 else 2
	var pigment := Color.WHITE if id==0 else Color(PALETTE[variant%5])
	air.set_shader_parameter("mask",mask)
	surface.set_shader_parameter("mask",mask)
	surface.set_shader_parameter("pigment",pigment)
	for i in 3:
		shafts[i].visible=(mask & (1<<i))!=0
		if lens[i]:lens[i].visible=shafts[i].visible
	extra = ("RGB    /    "+MIX[mask] if id==0 else "WHITE BEAM    /    "+MATERIALS[variant%5])
	cue="Switch beams" if id==0 else "Change wall"

func ball(a: Vector3,d: Vector3,c: Vector3,r: float) -> float:
	var u := clampf((c-a).dot(d)/d.length_squared(),0.,1.)
	return smoothstep(r-0.04,r+0.04,(a+d*u).distance_to(c))

# Evaluate the same projected irradiance as the visible screen. The oriented
# patches subtend different solid angles as the observer moves around them.
func reflected(q:Vector3,pos:Vector3,albedo:Color)->Vector3:
	var rgb := Vector3.ZERO
	for i in 3:
		if not shafts[i].visible: continue
		var a := heads[i]
		var d := q-a
		var axis := (targets[i]-a).normalized()
		var v := smoothstep(0.936,0.953,d.normalized().dot(axis))
		if v<=0.: continue
		v *= -d.normalized().z*150./d.length_squared()
		v *= ball(a,d,pearl.position,0.93)*ball(a,d,pos,0.29)
		var b := a+d*clampf((pos.z-a.z)/d.z,0.,1.)
		var dx := absf(b.x-pos.x)
		var height := 1.54-0.20*smoothstep(0.11,0.49,dx)
		if pos.z<a.z and pos.z>q.z: v *= maxf(smoothstep(0.43,0.5,dx),smoothstep(height-0.03,height+0.03,b.y))
		rgb[i]=v
	if id==1: rgb=Vector3.ONE*rgb.y
	rgb *= Vector3(albedo.r,albedo.g,albedo.b)
	return rgb

func sample_screen(pos: Vector3):
	shadow_head.position=pos
	shadow_body.position=Vector3(pos.x,0.715,pos.z)
	air.set_shader_parameter("pearl",pearl.position)
	surface.set_shader_parameter("head",pos)
	surface.set_shader_parameter("pearl",pearl.position)
	var albedo := Color.WHITE if id==0 else Color(PALETTE[variant%5]).srgb_to_linear()
	var sums := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	data.clear()
	energy.clear()
	for row in 22:
		for col in 36:
			var q := Vector3((col-17.5)*0.43333,0.23+row*0.46,-8)
			var rgb := reflected(q,pos,albedo)
			if rgb.length_squared()<0.00001: continue
			sums[col/12]+=rgb
			data.append(q)
			var delta := pos-q
			energy.append(rgb*(0.22 if id==0 else 1.)*0.1993*maxf(0.,delta.normalized().z)/maxf(0.4,delta.length_squared()))
	# Keep the nearest wall colour legible on a small number of room lights.
	# Blend a local sample with the angular integral instead of tinting the whole sphere.
	if id==0 and absf(pos.x)<7.8:
		var q := Vector3(pos.x,pos.y,-8.)
		var focus := reflected(q,pos,albedo)
		var weight := smoothstep(0.,0.75,7.8-absf(pos.x))*clampf(12./(pos.z+8.),0.,1.)
		data.append(q)
		energy.append(focus*weight*1.65)
	screen_power=sums[0]+sums[1]+sums[2]
	for i in 3:
		var flux: Vector3 = sums[i]/144.
		var peak := maxf(0.001,flux[flux.max_axis_index()])
		var hue := flux/peak
		bounce[i].light_color = Color(hue.x,hue.y,hue.z).linear_to_srgb()
		bounce[i].light_energy = peak*19.
	direct_beams(pos)
func build_space():
	var sky := mat(Color("96bee3"),2.4)
	var rng := RandomNumberGenerator.new()
	rng.seed=715+id
	for n in 165:
		var p := Vector3(rng.randf_range(-11,11),rng.randf_range(0.15,10),-9.55)
		orb(p,rng.randf_range(0.008,0.034),sky if n%3 else rim)
	match id:
		2:
			fly=omni(Vector3(0,2,-2),accent,12,16)
			var core := orb(fly.position,0.17,mat(Color("d5ff68"),7))
			core.reparent(fly)
			for i in 24:
				sparks.append(orb(fly.position,0.07,rim))
			for i in 18:
				var a := i*TAU/18.
				var p := Vector3(7.9*sin(a),0,7.9*cos(a)+1)
				var h := rng.randf_range(1,5)
				cylinder(p+Vector3.UP*h/2,0.14,h,slate)
				ring(p+Vector3.UP*h,0.16,0.025,rim)
				blocks.append(Vector3(p.x,p.z,0.43))
			release_fly(0.,false)
		3:
			surface=ShaderMaterial.new()
			surface.shader=preload("res://pool.gdshader")
			box(Vector3(0,0.026,2),Vector3(23,0.02,23),surface)
			for i in 6:
				echoes.append(Vector4(0,0,0,0))
				colours.append(Vector3.ZERO)
				echo_lights.append(omni(Vector3.ZERO,accent,0,8,false))
			wave(Vector3(-3.6,1.75,-1.8))
			wave(Vector3(3.6,1.75,0.7))
			for i in 13:
				var y := 1.5+0.31*i
				var r := sqrt(4.3-pow(y-3.55,2))
				box(Vector3(0,y,-9),Vector3(2*r,0.21,0.2),mat(Color("fd5171").lerp(Color("ffb36b"),i/13.),2))
			cue="Send a wave"
		4:
			guide=orb(Vector3(0,2,-7),1.26,mat(Color("18dcca"),1.2))
			guide.hide()
			cue="Start afterimage"
			fly=omni(guide.position+Vector3.BACK,Color("18dcca"),0,20)
		5:
			for i in 9:
				var c := Color.from_hsv(i/10.,0.86,1)
				var x := (i-4)*1.48
				var z := -1.8+0.046*x*x
				var line := cylinder(Vector3(x,5,z),0.027,10,mat(c,2.6))
				anim.append(line)
				strings.append(omni(Vector3(x,1.2,z),c,1.7,6.5))
				ring(Vector3(x,0.055,z),0.58,0.035,mat(c,2))
			cue="Play the scale"
		6:
			for i in 8:
				var shell := ring(Vector3(0,3.4,0),3.8+i*0.57,0.034,brass if i%2 else mat(Color("7585cc"),1.5))
				anim.append(shell)
			omni(Vector3(0,6,0),Color("4b5fae"),8,14,false)
		7:
			for i in 40:
				var a := i*TAU/40.
				var p := Vector3(sin(a)*8.2,0,cos(a)*8.2)
				var h := 3+2*sin(a*5)+1.4*cos(a*9)
				if absf(p.x)<2.1 or (absf(p.x)>4 and p.z< -3):continue
				var pillar := cylinder(p+Vector3.UP*h/2,0.54,h,slate)
				pillar.mesh.radial_segments=6
				blocks.append(Vector3(p.x,p.z,0.84))
			for i in 90:
				sparks.append(orb(Vector3.ZERO,rng.randf_range(0.012,0.046),mat(Color("ff631c"),3.5)))
			cylinder(Vector3(0,0.26,0),1.42,0.52,slate)
			ring(Vector3(0,0.53,0),1.39,0.045,brass)
			blocks.append(Vector3(0,0,1.68))
			for i in 9:
				anim.append(orb(Vector3.ZERO,0.19,mat(Color("ff4710").lerp(Color("ffbd3b"),i/9.),2.8)))
		8:
			for i in 22:
				var p := Vector3(sin(i*1.32)*6.6,2.4+sin(i)*1.85,-7)
				var hoop := ring(p,1.4,0.1,mat(Color.from_hsv(i/22.,0.91,1),1.6))
				hoop.rotation.x=PI/2
				anim.append(hoop)
		9:
			for i in 9:
				var hoop := ring(Vector3(0,2.4,-1-i*0.93),2.68,0.055,mat(Color("ee1645"),0.17))
				hoop.rotation.x=PI/2
				anim.append(hoop)

func release_fly(yaw: float,behind: bool):
	fly_dir = yaw+(2.28 if catches%2==0 else -2.28) if behind else 0.32
	hold=0
	flight=age

func wave(p: Vector3):
	var c := Color.from_hsv(fmod(0.53+foot*0.119,1.0),0.95,1).srgb_to_linear()
	colours[foot%6]=Vector3(c.r,c.g,c.b)
	echoes[foot%6]=Vector4(p.x,p.z,0,1)
	foot+=1
	last_pos=p

func action(pos: Vector3, yaw: float):
	variant+=1
	match id:
		0,1:refresh()
		2:
			celebration=-10.
			release_fly(yaw,true)
		3:wave(pos)
		4:
			delay=age+5
			guide.show()
		5:
			struck=age
			next_note=0

func lake(pos: Vector3,dt: float):
	if pos.distance_to(last_pos)>1.95: wave(pos)
	for i in 6:
		if echoes[i].w<=0.:continue
		echoes[i].z+=dt*4.6
		echoes[i].w=clampf((17.-echoes[i].z)/11.,0.,1.)
		var col := colours[i]
		var r := 8.5-absf(8.5-echoes[i].z)
		var p := Vector3(echoes[i].x,0.23,echoes[i].y)
		echo_lights[i].position=p
		echo_lights[i].light_color=Color(col.x,col.y,col.z).linear_to_srgb()
		echo_lights[i].light_energy=echoes[i].w*2.4
		for j in 24:
			var a := TAU*j/24.
			var q := p+Vector3(sin(a)*r,0,cos(a)*r)
			if absf(q.x)>11.5 or q.z< -9.5 or q.z>13.5: continue
			data.append(q)
			energy.append(col*echoes[i].w*(0.26+0.1*r)/maxf(1.,q.distance_squared_to(pos)))
	var visual := echoes.duplicate()
	for k in 6:visual[k].z=8.5-absf(8.5-visual[k].z)
	surface.set_shader_parameter("waves",visual)
	surface.set_shader_parameter("tones",colours)

func tick(dt: float,pos: Vector3,look: Vector3,yaw: float,fx):
	age+=dt
	if id<=1:
		pearl.position=Vector3(sin(age*0.73)*2.1,(4.14 if id==0 else 3.44)+sin(age)*0.56,-3.65)
		sample_screen(pos)
		return
	data.clear()
	energy.clear()
	match id:
		2:
			if age-celebration < 4.:
				var u := (age-celebration)/4.
				extra="FIVE CAUGHT     /     A sky full of fireflies"
				fly.light_energy=0
				for i in sparks.size():
					var a := TAU*i/24.+u*PI
					var dist := 1.+5.*u
					var q := pos+Vector3(cos(a)*dist,sin(PI*u)*3.+sin(i*2.4)*0.8,sin(a)*dist)
					var c := Color.from_hsv(fmod(i/24.+u,1.),0.85,1.)
					sparks[i].position=q
					sparks[i].scale=Vector3.ONE*(1.25-0.65*u)
					if sparks[i].material_override==fly.get_child(0).material_override:
						sparks[i].material_override=mat(c,3.)
					sparks[i].material_override.emission=c
					data.append(q)
					var linear := c.srgb_to_linear()
					energy.append(Vector3(linear.r,linear.g,linear.b)*0.23*(1.-u))
				return
			var a := fly_dir+0.38*sin((age-flight)*0.85)
			var radius := 4.8+0.7*sin(age*1.32)
			fly.position=Vector3(-radius*sin(a),2.38+sin(age*1.7)*0.86,1-radius*cos(a))
			fly.light_energy=17+6*sin(age*3)
			var aligned := look.dot(pos.direction_to(fly.position))>0.976
			hold=clampf(hold+dt*(1. if aligned else -1.8),0.,1.1)
			if hold>1.:
				catches+=1
				chime(catches+3)
				if catches%5==0:celebration=age
				release_fly(yaw,true)
				fly.light_color=Color.from_hsv(fmod(catches*0.38+0.2,1.),0.92,1)
				fly.get_child(0).material_override=mat(fly.light_color,7)
			for i in range(sparks.size()-1,0,-1):
				sparks[i].position=sparks[i].position.lerp(sparks[i-1].position,minf(1,dt*28))
				sparks[i].scale=Vector3.ONE*(1.-i/24.)
				sparks[i].material_override=fly.get_child(0).material_override
			sparks[0].position=fly.position
			sparks[0].material_override=fly.get_child(0).material_override
			extra="CAUGHT   %d / 5     %s"%[catches%5,"●".repeat(int(hold*10))+"·".repeat(10-int(hold*10))]
			cue="Release it behind you"
		3:lake(pos,dt)
		4:
			if delay>0:
				guide.visible=age<delay+2.
				var green := age<delay
				guide.material_override.albedo_color=Color("18dcca") if green else Color("999999")
				guide.material_override.emission=guide.material_override.albedo_color
				fly.light_color=guide.material_override.albedo_color
				fly.light_energy=18 if green else (5 if guide.visible else 0)
				extra="Hold your gaze on the disc" if green else ("What colour do you see?" if guide.visible else "")
				if not guide.visible:delay=0
		5:
			if next_note < 9 and age-struck>=next_note*0.17:
				chime(next_note)
				next_note+=1
			var key := -1
			for i in strings.size():
				var p := strings[i].position
				var distance := Vector2(p.x-pos.x,p.z-pos.z).length()
				var intensity := exp(-distance*distance*1.55)
				if distance<0.71: key=i
				if age-struck<2: intensity=maxf(intensity,exp(-pow((age-struck-i*0.17)/0.145,2)))
				strings[i].light_energy=1.25+14*intensity
				anim[i].scale.x=1+6*intensity
				anim[i].scale.z=1+6*intensity
			if key>=0 and key!=last_string:chime(key)
			last_string=key
		6:
			for i in anim.size():
				anim[i].rotation=Vector3(0.3+sin(age*0.26+i)*0.57,age*0.19+i*1.52,cos(age*0.19+i)*0.62)
		7:
			for i in sparks.size():
				var t := fmod(i*0.127+age*(0.22+0.12*sin(i)),1.)
				sparks[i].position=Vector3(sin(i+age)*(.25+t),1+t*5,cos(i*0.88+age)*0.84)
				sparks[i].scale=Vector3.ONE*(1.-t)
				sparks[i].visible=fx.fire.visible
			for i in anim.size():
				anim[i].visible=fx.fire.visible
				anim[i].position=Vector3(0.52*sin(i*2.4),1.12,0.52*cos(i*2.4))
				anim[i].scale=Vector3(1.5,2.7+1.8*sin(i+age*7),1.5)
				anim[i].rotation.z=sin(age*3+i)*0.18
		8:
			for i in anim.size():anim[i].position.y=3+sin(i+age*0.58)*1.91
		9:
			for i in anim.size():
				anim[i].material_override.emission_energy_multiplier=0.13+3.6*fx.heart
				anim[i].scale=Vector3.ONE*(1.+0.1*fx.heart)
func chime(index: int):
	if DisplayServer.get_name()=="headless" or "--plates" in OS.get_cmdline_user_args(): return
	var note := AudioStreamWAV.new()
	note.mix_rate=22050
	note.format=AudioStreamWAV.FORMAT_16_BITS
	var freq := 220.*pow(2.,float([0,3,5,7,10,12,15,17,19][index%9])/12.)
	var pcm := PackedByteArray()
	pcm.resize(44100)
	for i in 22050:
		var t := i/22050.
		var a := TAU*freq*t
		var sample := (sin(a)+0.26*sin(a*2.01)*exp(-4*t)+0.09*sin(a*3.99))*minf(t*240,1.)*exp(-5.2*t)
		pcm.encode_s16(2*i,int(sample*8100))
	note.data=pcm
	var player := AudioStreamPlayer.new()
	player.stream=note
	player.volume_db=-7
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
func projector(i:int,p:Vector3,q:Vector3,c:Color):
	var axis := (q-p).normalized()
	var pivot := p-axis*0.53
	var graphite := mat(Color("35394a"),0.08,0.5,0.35)
	var baffle := mat(Color("0a0c15"),0.04,0.25,0.5)
	var lamp := mat(c,0.6)
	lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var at := Vector3(pivot.x,0,pivot.z)
	cylinder(at+Vector3.UP*0.08,0.58,0.16,graphite)
	cylinder(at+Vector3.UP*pivot.y*0.5,0.085,pivot.y,brass)
	cylinder(at+Vector3.UP*0.48,0.15,0.75,graphite)
	ring(at+Vector3.UP*0.165,0.53,0.021,mat(c,0.52))
	for side in [-1,1]:
		var right := axis.cross(Vector3.UP).normalized()
		var yoke: Vector3 = pivot+right*(side*0.48)
		box(yoke-Vector3.UP*0.34,Vector3(0.09,0.68,0.09),graphite)
		var bar := box(pivot-Vector3.UP*0.68,Vector3(1.02,0.09,0.09),graphite)
		bar.look_at(bar.position+axis)
		var cap := cylinder(yoke,0.12,0.13,brass)
		cap.basis=Basis(Quaternion(Vector3.UP,right))
	var rot := Basis(Quaternion(Vector3.UP,axis))
	var barrel := cylinder(pivot,0.413,1.02,graphite)
	barrel.basis=rot
	for j in 7:
		var fin := cylinder(pivot+axis*(j*0.085-0.425),0.443,0.024,baffle)
		fin.basis=rot
	for j in 3:
		var trim := ring(p-axis*(j*0.108+0.05),0.41,0.02,brass if j==0 else graphite)
		trim.basis=rot
	var rear := cylinder(pivot-axis*0.532,0.37,0.06,baffle)
	rear.basis=rot
	var glass := cylinder(p,0.34,0.032,lamp)
	glass.basis=rot
	lens.append(glass)
	var hood := ring(p+axis*0.04,0.382,0.044,baffle)
	hood.basis=rot
	hood.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blocks.append(Vector3(pivot.x,pivot.z,1.05))
	var filler := omni(pivot+Vector3.UP*2.4,Color("b4cafa"),2.2,4.6,false)
	filler.light_volumetric_fog_energy=0.
	var plaque := sign_text(at+Vector3(0,0.52,-0.35),"WHITE" if id==1 else ["RED","GREEN","BLUE"][i],0.132,c.lightened(0.3))
	plaque.rotation.y=PI

func direct_beams(pos:Vector3):
	# Only the lenses inside whose cones the viewer stands deliver direct light.
	for i in 3:
		if not shafts[i].visible:continue
		var a := heads[i]
		var d := pos-a
		var axis := (targets[i]-a).normalized()
		var coverage := smoothstep(0.936,0.953,d.normalized().dot(axis))
		if coverage<=0. or d.length_squared()<0.001:continue
		coverage *= ball(a,d,pearl.position,0.93)
		if coverage<=0.:continue
		var tint := Vector3.ONE if id==1 else Vector3.ZERO
		if id==0:tint[i]=1.
		data.append(a)
		energy.append(tint*coverage*minf(1.45,34./d.length_squared()))
