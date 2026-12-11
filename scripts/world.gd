extends Node3D
## Geometry is generated from the same moving frames used by driving physics.
## No imported scenery, racing circuit or vehicle assets.

var track
var palette := {"cyan":Color(0.06,0.86,1.0),"magenta":Color(1.0,0.13,0.46),"amber":Color(1.0,0.57,0.12)}
var road_material: Material
var glass_material: Material
var border: Material
var pink: Material
var gold: Material
var support: Material
var obstacle_nodes: Array[Node3D] = []
var obstacle_specs: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var sky: WorldEnvironment

func material(c: Color, glow := 0.0, metallic := 0.0, roughness := 0.5, transparent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(c.r,c.g,c.b)
		m.emission_energy_multiplier = glow
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func neon(c: Color) -> StandardMaterial3D:
	var m := material(c,2.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size=size
	var n := MeshInstance3D.new()
	n.mesh=mesh; n.material_override=mat
	n.position=pos
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, uv_a := Vector2.ZERO, uv_b := Vector2.RIGHT, uv_c := Vector2.ONE, uv_d := Vector2.DOWN) -> void:
	for v in [[a,uv_a],[b,uv_b],[c,uv_c],[a,uv_a],[c,uv_c],[d,uv_d]]:
		st.set_normal(normal)
		st.set_uv(v[1])
		st.add_vertex(v[0])

func _finish(st: SurfaceTool, mat: Material, title: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name=title
	n.mesh=st.commit()
	n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _road_shader() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	float along = UV.y;
	float x = UV.x;
	float wet = 0.5+0.5*sin(along*1.55+x*54.0)*sin(along*0.71-x*32.0);
	float stripe = (1.0-smoothstep(0.006,0.016,abs(x-0.5))) * step(0.55,fract(along/18.0));
	float lane = (1.0-smoothstep(0.003,0.008,abs(x-0.25)) + 1.0-smoothstep(0.003,0.008,abs(x-0.75))) * 0.16;
	float seam = 1.0-smoothstep(0.018,0.045,abs(fract(along/8.0)-0.5));
	vec3 asphalt= mix(vec3(0.036,0.048,0.072),vec3(0.074,0.098,0.138),wet);
	ALBEDO=asphalt+ vec3(0.06,0.09,0.14)*(stripe+lane) - seam*0.008;
	METALLIC=0.67;
	ROUGHNESS=0.22+wet*0.12;
	float halo=exp(-min(x,1.0-x)*24.0);
	vec3 spill=mix(vec3(0.035,0.40,0.53),vec3(0.65,0.05,0.23),x);
	EMISSION=asphalt*0.58 + vec3(0.10,0.30,0.38)*stripe*0.62 + vec3(0.04,0.13,0.18)*lane + spill*halo*0.22;
}
"""
	m.shader=sh
	return m

func build(course) -> void:
	track=course;rng.seed=track.city_seed
	if track.course_index==1:palette={"cyan":Color(0.08,0.78,0.92),"magenta":Color(1,0.46,0.10),"amber":Color(0.56,1,0.2)}
	elif track.course_index==2:palette={"cyan":Color(0.62,0.38,1),"magenta":Color(0.14,0.93,1),"amber":Color(1,0.66,0.24)}
	road_material=_road_shader()
	glass_material=material(Color(0.055,0.23,0.34,0.32),0.2,0.48,0.20,true)
	border=neon(palette.cyan); pink=neon(palette.magenta); gold=neon(palette.amber)
	support=material(Color(0.035,0.045,0.070),0.0,0.65,0.36)
	_make_environment()
	_make_city()
	_make_landmarks()
	_make_track(false)
	_make_track(true)
	_make_features()
	_make_obstacles()

func _make_environment() -> void:
	sky=WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=[Color(0.043,0.057,0.113),Color(0.075,0.043,0.065),Color(0.075,0.055,0.17)][track.course_index]
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(0.46,0.54,0.72)
	e.ambient_light_energy=1.0
	e.fog_enabled=true
	e.fog_light_color=[Color(0.055,0.072,0.14),Color(0.12,0.065,0.065),Color(0.115,0.09,0.22)][track.course_index]
	e.fog_density=0.00065
	e.fog_sky_affect=0.15
	sky.environment=e
	add_child(sky)
	var key := DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-55,-38,0); key.light_color=Color(0.57,0.76,1)
	key.light_energy=1.3
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-34,136,0);rim.light_color=Color(1,0.30,0.62)
	rim.light_energy=0.62
	add_child(rim)
	# Dark ground grid under the raised city.
	box(self,Vector3(250,-12,70),Vector3(2700,1,2700),material(Color(0.022,0.025,0.046)))

func _multimesh(name_id: String, transforms: Array[Transform3D], mat: Material) -> void:
	if transforms.is_empty(): return
	var mesh := BoxMesh.new();mesh.size=Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh;mm.instance_count=transforms.size()
	for i in range(transforms.size()): mm.set_instance_transform(i,transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name=name_id;node.multimesh=mm;node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _tr(p: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(scale),p)

func _make_city() -> void:
	var towers: Array[Transform3D] = []
	var towers2: Array[Transform3D] = []
	var windows: Array[Array] = [[],[],[]]
	var rooftops: Array[Transform3D] = []
	var cables: Array[Transform3D] = []
	for x in range(-12,19):
		for z in range(-16,17):
			if rng.randf()<0.20: continue
			var cx := x*74.0+rng.randf_range(-7,7)-(450.0 if track.course_index==2 else 0.0)
			var cz := z*74.0+rng.randf_range(-7,7)
			var w := rng.randf_range(24,49)
			var d := rng.randf_range(25,48)
			var h := rng.randf_range(16,85)
			# Skyline outside the actual race corridor, preserving all road clearance.
			if cx<-150 or cx>770 or cz<-680 or cz>840:
				h*=rng.randf_range(1.15,2.05)
			# Track clearance must also include the independent shortcut.
			var clearance:=INF
			for k in range(0,track.points.size(),10):
				var q:Vector3=track.points[k]
				if Vector2(q.x-cx,q.z-cz).length()<maxf(w,d)*0.8+30.0:clearance=minf(clearance,q.y-13.0)
			for k in range(0,track.branch_points.size(),6):
				var q:Vector3=track.branch_points[k]
				if Vector2(q.x-cx,q.z-cz).length()<maxf(w,d)*0.8+22.0:clearance=minf(clearance,q.y-13.0)
			h=minf(h,clearance+10.0)
			var p := Vector3(cx,-10+h*0.5,cz)
			(towers if rng.randf()<0.6 else towers2).append(_tr(p,Vector3(w,h,d)))
			rooftops.append(_tr(Vector3(cx,h-9.4,cz),Vector3(w+0.7,0.6,d+0.7)))
			if rng.randf()<0.18:
				cables.append(_tr(Vector3(cx,h-2,cz),Vector3(0.8,14,0.8)))
			var rows := mini(13,floori(h/5.0))
			for row in range(rows):
				var y := -7.0+row*5.7
				for j in range(3):
					if rng.randf()<0.38: continue
					var c := rng.randi_range(0,2)
					var ox := (j-1)*w*0.28
					var oz := (j-1)*d*0.28
					windows[c].append(_tr(Vector3(cx+ox,y,cz-d*0.5-0.1),Vector3(w*0.18,0.8,0.14)))
					windows[c].append(_tr(Vector3(cx+ox,y,cz+d*0.5+0.1),Vector3(w*0.18,0.8,0.14)))
					if j!=1:
						windows[c].append(_tr(Vector3(cx-w*0.5-0.1,y,cz+oz),Vector3(0.14,0.8,d*0.18)))
						windows[c].append(_tr(Vector3(cx+w*0.5+0.1,y,cz+oz),Vector3(0.14,0.8,d*0.18)))
	_multimesh("Obsidian towers",towers,material(Color(0.070,0.090,0.145),0.0,0.35))
	_multimesh("Indigo towers",towers2,material(Color(0.105,0.071,0.155),0.0,0.35))
	_multimesh("Roof trim",rooftops,material(Color(0.14,0.20,0.27),0.18,0.4))
	_multimesh("Antennae",cables,pink)
	for i in range(3):
		var t: Array[Transform3D] = []
		t.assign(windows[i])
		_multimesh("City light matrix "+str(i),t,neon([Color(0.07,0.49,0.78),Color(0.65,0.12,0.42),Color(0.8,0.46,0.10)][i]))

func _make_landmarks() -> void:
	if track.course_index==1:
		# Industrial dock cranes and stacks visible below the eastern loop.
		var metal:=material(Color(0.22,0.17,0.11),0.02,0.5,0.4)
		for x in [700.0,845.0,990.0]:
			for z in [285.0,425.0]:
				var crane:=Node3D.new();crane.position=Vector3(x,0,z);add_child(crane)
				box(crane,Vector3(0,24,0),Vector3(5,48,5),metal)
				box(crane,Vector3(-20,46,0),Vector3(48,5,5),metal)
				box(crane,Vector3(-20,47,3),Vector3(44,0.32,0.32),gold)
				box(crane,Vector3(-39,31,0),Vector3(0.44,28,0.44),support)
		for i in range(28):
			var cx:=900.0+(i%7)*22.0;var cz:=30.0+floori(i/7.0)*15.0
			box(self,Vector3(cx,3.5,cz),Vector3(17,6,10),material(Color(0.2,0.12,0.09) if i%2==0 else Color(0.045,0.17,0.2),0.04,0.35))
	elif track.course_index==2:
		# Violet observation spires and floating ring beacons in the high city.
		for i in range(5):
			var x:float=-390-i*90;var z:float=150+i*120
			var tower:=Node3D.new();tower.position=Vector3(x,125,z);add_child(tower)
			box(tower,Vector3(0,-48,0),Vector3(9,96,9),support)
			var mesh:=TorusMesh.new();mesh.inner_radius=12;mesh.outer_radius=13
			var ring:=MeshInstance3D.new();ring.mesh=mesh;ring.material_override=border;tower.add_child(ring)
			box(tower,Vector3(0,0,0),Vector3(4,20,4),pink)

func _ribbon(st: SurfaceTool,f: Dictionary,g: Dictionary,left: float,right: float,height: float,s: float,t: float) -> void:
	_quad(st,f.position+f.right*left+f.up*height,
		f.position+f.right*right+f.up*height,
		g.position+g.right*right+g.up*height,
		g.position+g.right*left+g.up*height,
		(f.up+g.up).normalized(),Vector2(0,s),Vector2(1,s),Vector2(1,t),Vector2(0,t))

func _make_track(branch: bool) -> void:
	var road := _tool();var glass := _tool();var edge := _tool();var edge_other := _tool()
	var pads := _tool();var under := _tool();var grid := _tool()
	var start: float = track.branch_start if branch else 0.0
	var end: float = track.branch_end if branch else track.length
	var count := ceili((end-start)/4.0)
	for i in range(count):
		var s := lerpf(start,end,float(i)/count)
		var t := lerpf(start,end,float(i+1)/count)
		var f: Dictionary = track.sample(s,branch);var g: Dictionary = track.sample(t,branch)
		# Clip coincident branch geometry at the fork mouth; tapered width is sampled per vertex.
		if branch and (s<start+4.0 or t>end-4.0): continue
		var w: float = track.width_at(s,branch)*0.5
		var v: float = track.width_at(t,branch)*0.5
		var is_glass: bool = not branch and track.is_zone((s+t)*0.5,"glass")
		var st := glass if is_glass else road
		if branch:
			f.position+=f.up*0.07;g.position+=g.up*0.07
		var gap:bool=not branch and track.is_zone((s+t)*0.5,"jump")
		if not gap:
			_quad(st,f.position-f.right*w,f.position+f.right*w,g.position+g.right*v,g.position-g.right*v,(f.up+g.up).normalized(),Vector2(0,s),Vector2(1,s),Vector2(1,t),Vector2(0,t))
		# Two bright guidance edges, narrow upper rail and darker structural underside.
		for sign_side in [-1.0,1.0]:
			var a: Vector3 = f.position+f.right*w*sign_side
			var b: Vector3 = g.position+g.right*v*sign_side
			var e: SurfaceTool = edge if sign_side<0 else edge_other
			_quad(e,a-f.right*0.24+f.up*0.065,a+f.right*0.24+f.up*0.065,b+g.right*0.24+g.up*0.065,b-g.right*0.24+g.up*0.065,(f.up+g.up).normalized())
			_quad(e,a+f.up*0.08,a+f.up*0.32,b+g.up*0.32,b+g.up*0.08,f.right*sign_side)
			if not gap:_quad(under,a,a-f.up*1.35,b-g.up*1.35,b,f.right*sign_side)
		if (track.is_zone(s,"boost") or (branch and track.branch_weight(s)>0.52)) and i%3!=2:
			_ribbon(pads,f,g,-3.2,3.2,0.086,s,t)
		if is_glass:
			if i%7==0:
				_ribbon(grid,f,g,-w,w,0.035,s,t)
			_ribbon(grid,f,g,-0.14,0.14,0.055,s,t)
		if i%10==0 and not gap:
			var p:=Node3D.new();p.transform=Transform3D(Basis(f.right,f.up,-f.forward),f.position)
			add_child(p)
			box(p,Vector3(0,-1.28,0),Vector3(w*2.2,0.44,1.6),support)
			for o in [-1.0,1.0]:
				box(p,Vector3(o*(w-0.2),0.45,0),Vector3(0.40,1.1,0.44),support)
	_finish(road,road_material,"Ramal alternativo" if branch else "Circuito principal")
	_finish(edge,gold if branch else border,"Rail izquierdo")
	_finish(edge_other,gold if branch else pink,"Rail derecho")
	_finish(under,support,"Estructura de pista")
	_finish(pads,gold,"Placas de aceleración")
	if not branch:
		_finish(glass,glass_material,"Pasarela de cristal")
		_finish(grid,border,"Retícula de cristal")

func _make_features() -> void:
	# Ribs span the energy tunnel. They are actual 3D mesh objects, not painted sprites.
	var tunnel: Vector2=track.zones["tunnel"][0]
	for i in range(8):
		var s := lerpf(tunnel.x,tunnel.y,float(i)/7.0)
		var f: Dictionary = track.sample(s)
		var gate := Node3D.new();gate.transform=Transform3D(Basis(f.right,f.up,-f.forward),f.position)
		add_child(gate)
		for j in range(9):
			var a := PI*float(j)/8.0
			var b := PI*float(j+1)/8.0
			if j==8: break
			var q0:=Vector3(cos(a)*13.0,sin(a)*11.0,0)
			var q1:=Vector3(cos(b)*13.0,sin(b)*11.0,0)
			var q:=box(gate,(q0+q1)*0.5,Vector3(q0.distance_to(q1)+0.25,0.44,0.52),border if i%2==0 else pink)
			q.rotation.z=atan2(q1.y-q0.y,q1.x-q0.x)
	# Starting arch with checkered luminous strips.
	var f: Dictionary=track.sample(8.0)
	var arch:=Node3D.new();arch.transform=Transform3D(Basis(f.right,f.up,-f.forward),f.position)
	add_child(arch)
	for sign_side in [-1.0,1.0]:
		box(arch,Vector3(12.7*sign_side,6.0,0),Vector3(0.6,12,0.9),border)
	box(arch,Vector3(0,12,0),Vector3(25.9,0.75,1.2),border)
	var title:=Label3D.new();title.text="RIFT / "+track.title;title.font_size=90;title.pixel_size=0.043
	title.position=Vector3(0,11.5,0.8);title.rotation.y=0
	title.modulate=Color(0.62,0.93,1);title.outline_size=8
	arch.add_child(title)
	# Directional warning before the physical shortcut entrance.
	var fork:Dictionary=track.sample(track.branch_start-47.0)
	var gate_ad:=Node3D.new();gate_ad.transform=Transform3D(Basis(fork.right,fork.up,-fork.forward),fork.position+fork.up*8.5)
	add_child(gate_ad)
	var sign:=Label3D.new();sign.text=("%s  →" % track.shortcut_title) if track.branch_side>0 else ("←  %s" % track.shortcut_title)
	sign.font_size=76;sign.pixel_size=0.047;sign.modulate=palette.amber;sign.outline_size=9;gate_ad.add_child(sign)
	# Holographic ads near different segments, kept outside the lane.
	for data in [[90.0,-26.0,"NOVA\nENERGY"],[float(track.markers["bank"])+60,29.0,"VOID / 09"],[float(track.markers["fork"])-75,-32.0,"RIFT\nINDUSTRIES"],[float(track.markers["glass"]),28.0,"SKYLINK"]]:
		var frame: Dictionary=track.sample(float(data[0]))
		var base: Vector3=frame.position+frame.right*float(data[1])+frame.up*27.0
		var ad:=Node3D.new();ad.position=base;add_child(ad)
		var b:=box(ad,Vector3.ZERO,Vector3(22,12,0.35),material(Color(0.035,0.17,0.25,0.43),0.4,0,0.3,true))
		b.rotation.y=atan2(frame.forward.x,frame.forward.z)
		var label:=Label3D.new();label.text=str(data[2]);label.font_size=105;label.pixel_size=0.092
		label.modulate=palette.cyan if float(data[1])<0 else palette.magenta
		label.outline_size=3;label.no_depth_test=false;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		ad.add_child(label)

func _make_obstacles() -> void:
	var locations: Array[float] = [float(track.markers["loop_out"])+250,float(track.markers["bank"])+265,float(track.markers["merge"])+135,float(track.markers["glass"])+45,lerpf(track.branch_start,track.branch_end,0.58)]
	for i in range(locations.size()):
		var n:=Node3D.new();add_child(n)
		box(n,Vector3(0,0.9,0),Vector3(4.0,1.8,2.0),material(Color(0.14,0.045,0.10),0.1,0.55))
		for x in [-1.8,1.8]:
			box(n,Vector3(x,1.05,1.01),Vector3(0.38,1.55,0.12),pink)
		box(n,Vector3(0,1.9,0),Vector3(2.7,0.22,1.4),gold)
		var marker:=Label3D.new();marker.text="HAZARD";marker.font_size=42;marker.pixel_size=0.035
		marker.position=Vector3(0,3.35,0);marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED;marker.modulate=palette.amber
		n.add_child(marker)
		obstacle_nodes.append(n);obstacle_specs.append({"s":locations[i],"lane":0.0,"phase":i*1.9,"branch":i==locations.size()-1})
	update_obstacles(0.0)

func update_obstacles(time: float) -> void:
	for i in range(obstacle_specs.size()):
		var o:=obstacle_specs[i]
		o.lane=sin(time*0.83+float(o.phase))*(3.3 if o.branch else 7.2)
		var f: Dictionary=track.sample(float(o.s),bool(o.branch))
		obstacle_nodes[i].transform=Transform3D(Basis(f.right,f.up,-f.forward),f.position+f.right*float(o.lane))

# Vehicle design: tapered carbon monocoque, cockpit, enclosed wheel/fan housings,
# ion thrusters, front/rear lights and emissive acceleration trail.
func car(color: Color, shape := 0) -> Node3D:
	var n:=Node3D.new()
	var body:=material(color,0.12,0.53,0.23)
	var carbon:=material(Color(0.027,0.035,0.06),0,0.68,0.3)
	var lamp:=neon(color)
	var glass:=material(Color(0.025,0.075,0.16),0.12,0.8,0.12)
	# Two low, tapered chassis prisms.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width:float=[1.0,1.15,0.95,1.06,1.02,0.91][shape]
	var nose:float=[1.0,0.75,1.12,1.05,1.17,0.88][shape]
	var ring1:=PackedVector3Array([Vector3(-1.45,-0.35,1.85),Vector3(1.45,-0.35,1.85),Vector3(1.08,-0.2,-2.25),Vector3(-1.08,-0.2,-2.25)])
	var ring2:=PackedVector3Array([Vector3(-1.2,0.27,1.5),Vector3(1.2,0.27,1.5),Vector3(0.78,0.12,-2.05),Vector3(-0.78,0.12,-2.05)])
	for i in range(4):
		ring1[i].x*=width if i<2 else nose
		ring2[i].x*=width if i<2 else nose
	for i in range(4):
		var j: int=(i+1)%4
		_quad(st,ring1[i],ring1[j],ring2[j],ring2[i],(ring1[j]-ring1[i]).cross(ring2[i]-ring1[i]).normalized())
	_quad(st,ring2[0],ring2[1],ring2[2],ring2[3],Vector3.UP)
	_quad(st,ring1[3],ring1[2],ring1[1],ring1[0],Vector3.DOWN)
	var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=body;n.add_child(mesh)
	var cockpit:=box(n,Vector3(0,0.46,-0.18),Vector3([1.38,1.12,1.49,1.50,1.63,1.28][shape],[0.66,0.49,0.78,0.64,0.82,0.61][shape],[1.63,1.33,1.83,1.52,1.95,1.72][shape]),glass)
	cockpit.rotation.x=-0.05
	box(n,Vector3(0,0.80,-0.13),Vector3(0.10,0.10,1.46),lamp)
	box(n,Vector3(0,-0.32,0.15),Vector3(2.28,0.28,3.65),carbon)
	for side in [-1.0,1.0]:
		for z in [-1.15,1.16]:
			box(n,Vector3(1.28*side,-0.03,z),Vector3(0.58,0.64,1.04),carbon)
			box(n,Vector3(1.55*side,0.09,z),Vector3(0.06,0.09,0.81),lamp)
		box(n,Vector3(0.84*side,0.29,1.30),Vector3(0.37,0.23,0.93),body)
		box(n,Vector3(0.91*side,0.39,1.70),Vector3(0.44,0.14,0.16),lamp)
		box(n,Vector3(0.79*side,-0.02,-2.19),Vector3(0.61,0.14,0.11),neon(Color(0.70,0.96,1)))
		box(n,Vector3(0.85*side,0.08,1.92),Vector3(0.66,0.29,0.16),lamp)
		box(n,Vector3(1.4*side,0.40,1.72),Vector3(0.10,0.7,0.57),body)
	if shape in [1,3]:
		for side in [-1.0,1.0]:
			box(n,Vector3(side*1.52,0.26,0.10),Vector3(0.42,0.45,2.5),body)
	if shape in [2,4]:
		box(n,Vector3(0,0.33,-1.55),Vector3(1.9,0.30,1.02),body)
	if shape==5:
		box(n,Vector3(0,0.35,-1.3),Vector3(0.22,0.36,1.5),lamp)
		for side in [-1.0,1.0]:box(n,Vector3(side*1.45,0.19,1.12),Vector3(0.40,0.30,0.65),body)
	var wing_h:float=[0.67,0.84,0.47,0.93,0.63,0.74][shape]
	box(n,Vector3(0,wing_h,1.71),Vector3(3.0*width,0.12,0.65),carbon)
	box(n,Vector3(0,wing_h+0.05,1.69),Vector3(2.98*width,0.06,0.56),body)
	box(n,Vector3(0,0.16,1.91),Vector3(0.66,0.11,0.13),carbon)
	for x in [-0.23,0.0,0.23]:
		box(n,Vector3(x,0.16,1.98),Vector3(0.09,0.06,0.05),lamp)
	box(n,Vector3(0,wing_h+0.07,1.98),Vector3(2.8*width,0.07,0.08),lamp)
	var flame:=Node3D.new();flame.name="Thrusters";flame.position=Vector3(0,0,1.96);n.add_child(flame)
	for side in [-1.0,1.0]:
		var jet:=box(flame,Vector3(0.78*side,-0.02,0.39),Vector3(0.19,0.13,0.8),lamp)
		jet.name="Jet"
	var spark_mat := neon(Color(1,0.58,0.16))
	var sparks:=Node3D.new();sparks.name="DriftSparks";n.add_child(sparks)
	for side in [-1.0,1.0]:
		for i in range(4):
			box(sparks,Vector3(1.35*side,-0.42,1.55+i*0.29),Vector3(0.055,0.055,0.18+0.07*i),spark_mat)
	sparks.visible=false
	return n

func paint_car(racer, elapsed: float) -> void:
	racer.node.transform=racer.pose(track)
	var flame:=racer.node.get_node("Thrusters") as Node3D
	flame.scale.z=0.75+racer.speed/85.0+racer.heat*5.2
	(racer.node.get_node("DriftSparks") as Node3D).visible=racer.drifting and int(elapsed*25.0)%3!=0
