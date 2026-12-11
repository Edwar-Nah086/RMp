extends RefCounted
## Continuous closed 3D spline. Arc-length addressing keeps speed independent of
## tessellation. Parallel-transport frames smoothly follow inclines and inversion.

const ROAD_WIDTH := 24.0
const BRANCH_WIDTH := 15.0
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

func _catmull(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return 0.5 * ((2.0 * b) + (-a+c)*t + (2.0*a-5.0*b+4.0*c-d)*t*t + (-a+3.0*b-3.0*c+d)*t*t*t)

func build() -> void:
	# A completely original city-sized course, assembled from named geometric modules.
	points.clear(); tangents.clear(); ups.clear(); rights.clear(); distances.clear()
	markers.clear(); zones.clear()
	var a: Array[Vector3] = [
		Vector3(0,112,-330), Vector3(0,112,-145), Vector3(0,112,45),
		Vector3(0,116,240), Vector3(0,116,410)]
	var marks := {"start": 0, "boost_a": 1, "loop_in": 4}
	# A helical vertical loop: a lateral shift prevents its entry/exit from overlapping.
	for i in range(1,25):
		var theta := TAU * float(i)/24.0
		a.append(Vector3(68.0*float(i)/24.0,116+72*(1-cos(theta)),410+72*sin(theta)))
	marks["loop_out"] = a.size()-1
	a.append_array([Vector3(80,120,565), Vector3(165,165,710), Vector3(355,190,745)])
	marks["bank"] = a.size()-1
	a.append_array([Vector3(515,175,625), Vector3(600,139,435), Vector3(587,111,240)])
	marks["fork"] = a.size()-1
	a.append_array([Vector3(477,100,105),Vector3(300,118,-42),Vector3(340,145,-210)])
	marks["merge"] = a.size()-1
	a.append_array([Vector3(438,154,-345),Vector3(370,135,-500),Vector3(212,119,-570)])
	marks["glass"] = a.size()-1
	a.append_array([Vector3(74,120,-523),Vector3(0,113,-440)])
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

func _branch_position(s: float) -> Vector3:
	var f := _base(s)
	var w := branch_weight(s)
	return f.position + f.right*42.0*w + f.up*18.0*w

func sample(s: float, branch := false) -> Dictionary:
	var f := _base(s)
	if branch and is_zone(s,"fork"):
		var forward := (_branch_position(s+1.0)-_branch_position(s-1.0)).normalized()
		var right := forward.cross(f.up).normalized()
		f = {"position":_branch_position(s),"forward":forward,"right":right,"up":right.cross(forward).normalized()}
	return f

func width_at(s: float, branch: bool) -> float:
	return lerpf(ROAD_WIDTH,BRANCH_WIDTH,clampf(branch_weight(s)*3.0,0.0,1.0)) if branch else ROAD_WIDTH

func jump_height(s: float) -> float:
	s=wrap_distance(s)
	var span:Vector2=zones["jump"][0]
	if s<span.x or s>span.y:return 0.0
	return sin(PI*inverse_lerp(span.x,span.y,s))*3.4

func zone_label(s: float, branch: bool) -> String:
	if branch: return "RAMAL FANTASMA"
	if is_zone(s,"loop"): return "INVERSIÓN / MAG-LOCK"
	if is_zone(s,"jump"): return "SALTO / MAG-ASSIST"
	if is_zone(s,"tunnel"): return "TÚNEL DE IONES"
	if is_zone(s,"boost"): return "ACELERADOR"
	if is_zone(s,"glass"): return "CIELO TRANSPARENTE"
	if is_zone(s,"fork"): return "BIFURCACIÓN"
	return "DISTRITO 09"
