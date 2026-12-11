extends RefCounted
## Continuous closed 3D spline. Arc-length addressing keeps speed independent of
## tessellation. Parallel-transport frames smoothly follow inclines and inversion.

const ROAD_WIDTH := 24.0
const BRANCH_WIDTH := 10.0
const STEP := 4.0
var points := PackedVector3Array()
var tangents := PackedVector3Array()
var ups := PackedVector3Array()
var rights := PackedVector3Array()
var distances := PackedFloat32Array()
var length := 0.0
var markers: Dictionary = {}
var zones: Dictionary = {}
var branch_start := 0.0
var branch_end := 0.0
var branch_length := 0.0
var branch_ratio := 1.0
var branch_points := PackedVector3Array()
var branch_distances := PackedFloat32Array()
var branch_side := 1.0
var course_index := 0
var title := "DISTRITO 09"
var shortcut_title := "RAMAL FANTASMA"
var city_seed := 87031
var accent := Color(0.1,0.88,1.0)
const Catalog = preload("res://scripts/catalog.gd")

func _catmull(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return 0.5 * ((2.0 * b) + (-a+c)*t + (2.0*a-5.0*b+4.0*c-d)*t*t + (-a+3.0*b-3.0*c+d)*t*t*t)

func build(id := 0) -> void:
	course_index=clampi(id,0,Catalog.COURSES.size()-1)
	var meta:Dictionary=Catalog.COURSES[course_index]
	title=meta.name;shortcut_title=meta.shortcut;city_seed=meta.seed;accent=meta.accent
	points.clear(); tangents.clear(); ups.clear(); rights.clear(); distances.clear()
	markers.clear(); zones.clear();branch_points.clear();branch_distances.clear()
	var a: Array[Vector3] = []
	var first: Array[Vector3] = []
	var pieces: Array[Array] = []
	var loop_radius:=72.0
	var loop_shift:=68.0
	match course_index:
		0:
			first.assign([Vector3(0,112,-330), Vector3(0,112,-145), Vector3(0,112,45),Vector3(0,116,240),Vector3(0,116,410)])
			pieces=[ [Vector3(80,120,565),Vector3(165,165,710),Vector3(355,190,745)], [Vector3(515,175,625),Vector3(600,139,435),Vector3(587,111,240)], [Vector3(477,100,105),Vector3(265,118,-42),Vector3(340,145,-210)], [Vector3(438,154,-345),Vector3(370,135,-500),Vector3(212,119,-570)], [Vector3(74,120,-523),Vector3(0,113,-440)] ]
		1:
			loop_radius=58;loop_shift=59
			first.assign([Vector3(-220,132,-530),Vector3(-220,132,-355),Vector3(-220,136,-160),Vector3(-220,148,20),Vector3(-220,152,185)])
			pieces=[ [Vector3(-152,157,370),Vector3(30,203,535),Vector3(280,205,570)], [Vector3(500,171,460),Vector3(630,130,285),Vector3(620,116,100)], [Vector3(825,122,-30),Vector3(810,138,-310),Vector3(540,151,-420)], [Vector3(305,153,-490),Vector3(80,142,-650),Vector3(-110,135,-665)], [Vector3(-190,133,-630),Vector3(-220,132,-600)] ]
		2:
			loop_radius=86;loop_shift=-74
			first.assign([Vector3(40,190,-485),Vector3(40,205,-300),Vector3(40,215,-90),Vector3(40,216,145),Vector3(40,220,340)])
			pieces=[ [Vector3(-55,228,540),Vector3(-220,275,730),Vector3(-470,278,710)], [Vector3(-660,237,500),Vector3(-735,208,305),Vector3(-690,190,115)], [Vector3(-885,235,-75),Vector3(-795,260,-350),Vector3(-520,210,-450)], [Vector3(-290,178,-560),Vector3(-110,165,-705),Vector3(55,185,-695)], [Vector3(142,208,-610),Vector3(70,198,-565)] ]
	a.append_array(first)
	var marks := {"start": 0, "boost_a": 1, "loop_in": 4}
	var entry:Vector3=a[-1]
	# Helical vertical inversion; lateral offset prevents overlapping road.
	for i in range(1,25):
		var theta := TAU * float(i)/24.0
		a.append(entry+Vector3(loop_shift*float(i)/24.0,loop_radius*(1-cos(theta)),loop_radius*sin(theta)))
	marks["loop_out"]=a.size()-1
	for i in range(pieces.size()):
		for point:Vector3 in pieces[i]:a.append(point)
		if i<4:marks[["bank","fork","merge","glass"][i]]=a.size()-1
	var raw := PackedVector3Array()
	var marker_raw: Dictionary = {}
	for i in range(a.size()):
		for key in marks:
			if int(marks[key]) == i:
				marker_raw[key] = raw.size()
		var q := a[(i-1+a.size())%a.size()]
		var b := a[i]
		var c := a[(i+1)%a.size()]
		var d := a[(i+2)%a.size()]
		var count := maxi(5,ceili(b.distance_to(c)/2.4))
		for j in range(count):
			raw.append(_catmull(q,b,c,d,float(j)/count))
	raw.append(raw[0])
	var raw_dist := PackedFloat32Array([0.0])
	for i in range(1,raw.size()):
		raw_dist.append(raw_dist[i-1]+raw[i].distance_to(raw[i-1]))
	length = raw_dist[-1]
	for key in marker_raw:
		markers[key] = float(raw_dist[int(marker_raw[key])])
	var count := ceili(length/STEP)
	var k := 0
	for i in range(count+1):
		var s := length * float(i)/count
		while k < raw.size()-2 and raw_dist[k+1] < s:
			k += 1
		var t := inverse_lerp(raw_dist[k],raw_dist[k+1],s)
		points.append(raw[k].lerp(raw[k+1],t))
		distances.append(s)
	for i in range(count+1):
		var p0 := points[(i-1+count)%count]
		var p1 := points[(i+1)%count]
		tangents.append((p1-p0).normalized())
	var up := Vector3.UP
	for i in range(count+1):
		var t := tangents[i]
		if i > 0:
			up = Quaternion(tangents[i-1], t) * up
		up = (up - t * up.dot(t)).normalized()
		ups.append(up)
	# Correct residual twist at the seam; preserve the upside-down loop at its top.
	var twist := ups[-1].signed_angle_to(ups[0],tangents[0])
	for i in range(count+1):
		var t := tangents[i]
		var u := ups[i].rotated(t,twist*float(i)/count)
		var r := t.cross(u).normalized()
		var curve := tangents[(i+2)%count].dot(r)-tangents[(i-2+count)%count].dot(r)
		var bank := clampf(curve*4.0,-0.76,0.76)
		u = u.rotated(t,bank).normalized()
		ups[i] = u
		rights.append(t.cross(u).normalized())
	branch_start = float(markers["fork"])+8.0
	branch_end = float(markers["merge"])-8.0
	_build_shortcut()
	zones = {
		"boost": [Vector2(float(markers["boost_a"])+20,float(markers["boost_a"])+118),
				  Vector2(float(markers["bank"])+105,float(markers["bank"])+205)],
		"loop": [Vector2(float(markers["loop_in"]),float(markers["loop_out"]))],
		"jump": [Vector2(float(markers["loop_in"])-210,float(markers["loop_in"])-170)],
		"tunnel": [Vector2(float(markers["loop_out"])+35,float(markers["loop_out"])+170)],
		"glass": [Vector2(float(markers["glass"])-130,float(markers["glass"])+105)],
		"fork": [Vector2(branch_start,branch_end)]
	}

func wrap_distance(s: float) -> float:
	return fposmod(s,length)

func is_zone(s: float, key: String) -> bool:
	s = wrap_distance(s)
	for span: Vector2 in zones.get(key,[]):
		if s >= span.x and s <= span.y:
			return true
	return false

func branch_weight(s: float) -> float:
	s = wrap_distance(s)
	if s < branch_start or s > branch_end:
		return 0.0
	return pow(sin(PI*inverse_lerp(branch_start,branch_end,s)),2.0)

func _base(s: float) -> Dictionary:
	s = wrap_distance(s)
	var index := clampi(floori(s/length*(points.size()-1)),0,points.size()-2)
	var t := inverse_lerp(distances[index],distances[index+1],s)
	var forward := tangents[index].lerp(tangents[index+1],t).normalized()
	var up := ups[index].lerp(ups[index+1],t).normalized()
	var right := forward.cross(up).normalized()
	up = right.cross(forward).normalized()
	return {"position":points[index].lerp(points[index+1],t),"forward":forward,"up":up,"right":right}

func _build_shortcut() -> void:
	# Separate cubic path between the real fork and merge, sampled by its own
	# arc length. Canonical progress advances quicker only because this path is shorter.
	var a:=_base(branch_start)
	var d:=_base(branch_end)
	var span:=branch_end-branch_start
	var handle:=clampf(span*0.20,60.0,130.0)
	var p0:Vector3=a.position
	var p1:Vector3=p0+a.forward*handle
	var p3:Vector3=d.position
	var p2:Vector3=p3-d.forward*handle
	var prev:=p0
	branch_length=0
	for i in range(181):
		var t:=float(i)/180.0
		var u:=1.0-t
		var p:=p0*u*u*u+p1*3*u*u*t+p2*3*u*t*t+p3*t*t*t
		p.y+=sin(PI*t)*sin(PI*t)*14.0
		if i>0:branch_length+=p.distance_to(prev)
		branch_points.append(p)
		branch_distances.append(branch_length)
		prev=p
	branch_ratio=span/maxf(branch_length,1.0)
	var s:=branch_start+minf(65.0,span*0.16)
	var f:=_base(s)
	branch_side=1.0 if (_branch_position(s)-f.position).dot(f.right)>=0 else -1.0

func _branch_position(s: float) -> Vector3:
	var t:=clampf(inverse_lerp(branch_start,branch_end,wrap_distance(s)),0.0,1.0)
	var target:=t*branch_length
	var lo:=0
	var hi:=branch_distances.size()-1
	while hi-lo>1:
		var mid:=int((lo+hi)/2)
		if branch_distances[mid]<target:lo=mid
		else:hi=mid
	return branch_points[lo].lerp(branch_points[hi],inverse_lerp(branch_distances[lo],branch_distances[hi],target))

func sample(s: float, branch := false) -> Dictionary:
	var f:=_base(s)
	if branch and s>=0 and wrap_distance(s)>=branch_start and wrap_distance(s)<=branch_end:
		var q:=wrap_distance(s)
		var forward:=(_branch_position(minf(branch_end,q+1.0))-_branch_position(maxf(branch_start,q-1.0))).normalized()
		var right:=forward.cross(f.up).normalized()
		f={"position":_branch_position(s),"forward":forward,"right":right,"up":right.cross(forward).normalized()}
	return f

func width_at(s: float, branch: bool) -> float:
	return lerpf(ROAD_WIDTH,BRANCH_WIDTH,clampf(branch_weight(s)*4.0,0.0,1.0)) if branch else ROAD_WIDTH

func advance(progress: float, metres: float, branch: bool) -> float:
	if not branch:return progress+metres
	var s:=wrap_distance(progress)
	if s<branch_start or s>=branch_end:return progress+metres
	var remaining:=(branch_end-s)/branch_ratio
	if metres>=remaining:return progress+(branch_end-s)+(metres-remaining)
	return progress+metres*branch_ratio

func branch_entry(progress: float, lane: float) -> Dictionary:
	var f:=_base(progress)
	var world_pos:Vector3=f.position+f.right*lane
	var best:=INF
	var best_i:=0
	for i in range(0,mini(70,branch_points.size())):
		var d:=world_pos.distance_squared_to(branch_points[i])
		if d<best:best=d;best_i=i
	var target:=branch_start+branch_distances[best_i]/branch_length*(branch_end-branch_start)
	var frame:=sample(target,true)
	var new_lane:float=(world_pos-frame.position).dot(frame.right)
	return {"progress":progress-wrap_distance(progress)+target,"lane":clampf(new_lane,-width_at(target,true)*0.4,width_at(target,true)*0.4)}

func shortcut_saving() -> float:
	return branch_end-branch_start-branch_length

func jump_height(s: float) -> float:
	s=wrap_distance(s)
	var span:Vector2=zones["jump"][0]
	if s<span.x or s>span.y:return 0.0
	return sin(PI*inverse_lerp(span.x,span.y,s))*3.4

func zone_label(s: float, branch: bool) -> String:
	if branch: return shortcut_title
	if is_zone(s,"loop"): return "INVERSIÓN / MAG-LOCK"
	if is_zone(s,"jump"): return "SALTO / MAG-ASSIST"
	if is_zone(s,"tunnel"): return "TÚNEL DE IONES"
	if is_zone(s,"boost"): return "ACELERADOR"
	if is_zone(s,"glass"): return "CIELO TRANSPARENTE"
	if is_zone(s,"fork"): return "BIFURCACIÓN"
	return title
