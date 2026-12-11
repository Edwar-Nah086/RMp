extends Control
## Resolution-independent holographic race HUD. The track map uses real track points.
const CYAN := Color(0.24,0.93,1)
const PINK := Color(1,0.23,0.53)
const GOLD := Color(1,0.72,0.28)
const WHITE := Color(0.91,0.96,1)
const MUTED := Color(0.53,0.65,0.81)
const BLACK := Color(0.025,0.039,0.083,0.90)
var font: Font
var track
var main
var map_line := PackedVector2Array()
var branch_line := PackedVector2Array()
var map_origin := Vector2.ZERO
var map_scale := 1.0
var area := Rect2(1041,490,209,184)
var primary_rect := Rect2(470,460,340,57)
var select_next_rect:=Rect2(912,624,305,48)
var back_rect:=Rect2(62,624,150,48)
var selection_rects:Array[Rect2]=[]

func setup(game, course) -> void:
	main=game;track=course
	map_line.clear();branch_line.clear()
	font=ThemeDB.fallback_font
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bmin:=Vector2(INF,INF)
	var bmax:=Vector2(-INF,-INF)
	for p in track.points:
		bmin=bmin.min(Vector2(p.x,p.z))
		bmax=bmax.max(Vector2(p.x,p.z))
	var bounds:=bmax-bmin
	map_scale=minf((area.size.x-34)/bounds.x,(area.size.y-32)/bounds.y)
	map_origin=area.position+(area.size-bounds*map_scale)*0.5-bmin*map_scale
	for i in range(0,track.points.size(),4):
		var p: Vector3=track.points[i]
		map_line.append(Vector2(p.x,p.z)*map_scale+map_origin)
	map_line.append(map_line[0])
	for s in range(0,101,2):
		var frame: Dictionary=track.sample(lerpf(track.branch_start,track.branch_end,float(s)/100.0),true)
		branch_line.append(map_pos(frame.position))

func map_pos(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)*map_scale+map_origin

func txt(value: String,p: Vector2,sz: int,col: Color=WHITE,align: int=0) -> void:
	var w:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if align==1: p.x-=w*0.5
	elif align==2:p.x-=w
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func panel(rect: Rect2, accent: Color=CYAN) -> void:
	draw_rect(rect,BLACK)
	draw_rect(rect,Color(accent.r,accent.g,accent.b,0.26),false,1.0)
	draw_line(rect.position,rect.position+Vector2(36,0),accent,2.0)
	draw_line(rect.position,rect.position+Vector2(0,17),accent,2.0)
	draw_line(rect.end,rect.end-Vector2(22,0),accent,2.0)

func _draw() -> void:
	if not is_instance_valid(main):return
	if main.state=="menu":
		_menu()
		return
	if main.state=="garage":
		_garage()
		return
	if main.state=="courses":
		_courses()
		return
	var p=main.player
	# Status bars use consistent, high contrast type and a strict safe margin.
	panel(Rect2(26,25,215,111))
	txt("POSICIÓN",Vector2(43,49),13,MUTED)
	txt("%02d" % main.rank(),Vector2(40,104),57,WHITE)
	txt("/ %02d" % main.cars.size(),Vector2(128,100),24,CYAN)
	panel(Rect2(1035,25,219,111),GOLD)
	txt("VUELTA",Vector2(1052,49),13,MUTED)
	txt("%02d / %02d" % [main.lap(),main.LAPS],Vector2(1050,85),32,WHITE)
	txt(main.time_string(main.elapsed),Vector2(1053,114),18,GOLD)
	var zone: String=track.zone_label(p.progress,p.branch)
	panel(Rect2(436,24,408,72),PINK if p.branch else CYAN)
	txt("RIFT MOTOR PROTOCOL / "+track.title,Vector2(640,46),12,MUTED,1)
	txt(zone,Vector2(640,79),22,GOLD if p.branch else WHITE,1)
	var w:=404.0
	draw_rect(Rect2(438,98,w,4),Color(0.1,0.17,0.23))
	draw_rect(Rect2(438,98,w*track.wrap_distance(p.progress)/track.length,4),CYAN)
	# Speed readout with segmented arc and turbo energy.
	panel(Rect2(26,478,295,214))
	txt(str(p.profile.name)+"  /  "+str(p.profile.brand).to_upper(),Vector2(43,505),13,MUTED)
	var ratio:=clampf(p.speed/p.boost_speed,0,1)
	var center:=Vector2(171,594)
	draw_arc(center,72,PI*0.88,TAU*1.06,64,Color(0.11,0.22,0.31),9,true)
	draw_arc(center,72,PI*0.88,PI*0.88+(TAU*1.06-PI*0.88)*ratio,64,GOLD if p.boosting else CYAN,9,true)
	txt("%03d" % int(p.speed*3.6),Vector2(171,604),53,WHITE,1)
	txt("KM/H",Vector2(171,629),14,MUTED,1)
	txt("TURBO",Vector2(43,654),13,CYAN)
	txt("%d%%" % int(p.energy),Vector2(301,654),13,WHITE,2)
	for i in range(12):
		draw_rect(Rect2(43+i*21.7,664,18,11),CYAN if p.energy/100.0>i/12.0 else Color(0.10,0.20,0.31))
	# Real minimap: road and actual racer locations.
	panel(area.grow(5.0),CYAN)
	txt("CIRCUITO // LIVE",Vector2(area.position.x+2,area.position.y-9),12,MUTED)
	draw_polyline(map_line,Color(0.12,0.48,0.61),3.0,true)
	draw_polyline(branch_line,GOLD,1.5,true)
	var start: Vector2=map_pos(track.points[0])
	draw_circle(start,4.0,GOLD)
	for car in main.cars:
		var f: Dictionary=track.sample(car.progress,car.branch)
		draw_circle(map_pos(f.position),5.0 if car==p else 3.2,CYAN if car==p else car.color)
		if car==p:draw_arc(map_pos(f.position),8,0,TAU,20,WHITE,1.2,true)
	var alert: String=""
	var ac:=CYAN
	if p.falling>0:
		alert="FUERA DE TRAZADA · RECUPERANDO";ac=PINK
	elif p.recovery_time>0:
		alert="MAG-LOCK RESTABLECIDO";ac=GOLD
	elif p.impact_cooldown>0.9:
		alert="IMPACTO · PÉRDIDA DE ENERGÍA";ac=PINK
	elif p.branch:
		alert="%s  ·  ATAJO ACTIVO" % track.shortcut_title;ac=GOLD
	elif track.wrap_distance(p.progress)>=track.branch_start-150 and track.wrap_distance(p.progress)<track.branch_start+65:
		alert="ATAJO %s · %d M MENOS" % ["→ DERECHA" if track.branch_side>0 else "← IZQUIERDA",roundi(track.shortcut_saving())];ac=GOLD
	elif p.boosting:
		alert="TURBO ACTIVO";ac=GOLD
	elif p.drifting:
		alert="DRIFT  /  CARGANDO";ac=PINK
	elif p.slipstream:
		alert="REBUFO  /  CARGANDO"
	elif track.is_zone(p.progress,"loop"):
		alert="INVERSIÓN  /  ADHERENCIA MAGNÉTICA"
	if alert!="":
		panel(Rect2(385,632,510,40),ac)
		txt(alert,Vector2(640,659),18,ac,1)
	txt("W A S D  /  ESPACIO TURBO  /  SHIFT DRIFT  ·  R REINICIAR  ·  P PAUSA",Vector2(640,706),12,MUTED,1)
	if main.state=="countdown":
		draw_rect(Rect2(0,230,1280,240),Color(0.01,0.025,0.06,0.38))
		txt("SINCRONIZANDO MAG-LOCK",Vector2(640,276),19,CYAN,1)
		txt(str(maxi(1,ceili(main.countdown))),Vector2(640,407),116,WHITE,1)
	elif main.go_flash>0:
		txt("¡RIFT!",Vector2(640,312),60,Color(CYAN,clampf(main.go_flash,0,1)),1)
	elif main.state=="paused":
		_overlay("PAUSA","Carrera suspendida","CONTINUAR  [ENTER]","Pulsa R para reiniciar o ESC para volver al menú.")
	elif main.state=="finish":
		var ranking: int=main.rank()
		_overlay("META / %02d" % ranking,"Tiempo: "+main.time_string(main.player.finish_time),"REVANCHA  [ENTER]","Atajos: %d · Recuperaciones: %d · ESC menú" % [p.shortcut_count,p.total_recoveries])

func _button(label: String) -> void:
	draw_rect(primary_rect,Color(0.08,0.78,0.86))
	draw_rect(primary_rect.grow(3.0),CYAN,false,1.5)
	txt(label,Vector2(primary_rect.get_center().x,primary_rect.position.y+37),22,Color(0.02,0.08,0.12),1)

func _overlay(title: String,desc: String,button: String,hint: String) -> void:
	draw_rect(Rect2(0,0,1280,720),Color(0.01,0.02,0.05,0.78))
	panel(Rect2(324,180,632,388),PINK)
	txt(title,Vector2(640,260),52,WHITE,1)
	txt(desc,Vector2(640,316),24,CYAN,1)
	txt(hint,Vector2(640,384),18,MUTED,1)
	_button(button)

func _menu() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(0.01,0.025,0.055,0.52))
	# Hero framing leaves the actual 3D city and track visible through the panel.
	draw_line(Vector2(84,82),Vector2(1196,82),CYAN,1.0)
	draw_line(Vector2(84,82),Vector2(84,107),CYAN,3.0)
	txt("NAH086   //   PROTOTIPO 0.2.0",Vector2(84,62),16,CYAN)
	txt("3 CIRCUITOS  /  2178",Vector2(1196,62),16,MUTED,2)
	panel(Rect2(246,155,788,437),PINK)
	txt("R M P",Vector2(640,283),104,WHITE,1)
	txt("R I F T   M O T O R   P R O T O C O L",Vector2(640,328),25,CYAN,1)
	txt("El asfalto termina. La ciudad no.",Vector2(640,378),24,GOLD,1)
	txt("6 prototipos  /  3 circuitos  /  atajos físicos",Vector2(640,414),17,MUTED,1)
	_button("ELEGIR COCHE  [ENTER]")
	txt("WASD o flechas · Shift derrape · Espacio turbo",Vector2(640,551),17,WHITE,1)
	txt("P pausa  ·  R reinicia  ·  M audio  ·  O efectos",Vector2(640,577),15,MUTED,1)
	draw_line(Vector2(84,650),Vector2(1196,650),CYAN,1)
	txt("MAGNETIC DRIVE / CIRCUITO ORIGINAL",Vector2(84,680),15,MUTED)
	txt("DESARROLLADO POR NAH086",Vector2(1196,680),15,CYAN,2)

func _selection_header(title: String, step: String) -> void:
	draw_rect(Rect2(0,0,1280,720),Color(0.01,0.02,0.05,0.80))
	txt("RMP  /  "+step,Vector2(62,42),15,CYAN)
	txt(title,Vector2(60,100),44,WHITE)
	txt("DESARROLLADO POR NAH086",Vector2(1217,42),14,MUTED,2)
	draw_line(Vector2(62,119),Vector2(1217,119),Color(0.2,0.42,0.55),1)

func _selection_footer(next: String) -> void:
	panel(back_rect,CYAN)
	txt("‹  VOLVER",Vector2(back_rect.get_center().x,back_rect.position.y+30),18,WHITE,1)
	draw_rect(select_next_rect,Color(0.08,0.78,0.86))
	txt(next,Vector2(select_next_rect.get_center().x,select_next_rect.position.y+31),20,Color(0.02,0.08,0.12),1)
	txt("Flechas / mando o clic para seleccionar · Enter confirma",Vector2(640,698),14,MUTED,1)

func _stat(name_id: String,v: float,rect: Rect2,col: Color) -> void:
	txt(name_id,rect.position+Vector2(0,-6),13,MUTED)
	draw_rect(rect,Color(0.075,0.15,0.22))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(v,0,1),rect.size.y)),col)

func _garage() -> void:
	# Left selection list; the actual rendered 3D vehicle stays visible on the right.
	_selection_header("ELIGE TU COCHE","01 / GARAJE")
	selection_rects.clear()
	for i in range(main.garage_profiles.size()):
		var c: Dictionary=main.garage_profiles[i]
		var rect:=Rect2(60,144+i*72,450,63)
		selection_rects.append(rect)
		panel(rect,c.color if i==main.selected_car else MUTED)
		if i==main.selected_car:draw_rect(rect,Color(c.color,0.14));draw_rect(rect,c.color,false,2.0)
		draw_rect(Rect2(rect.position+Vector2(14,12),Vector2(6,39)),c.color)
		txt(str(c.brand).to_upper(),rect.position+Vector2(31,24),13,c.color)
		txt(c.name,rect.position+Vector2(30,48),22,WHITE)
		txt("%d KM/H" % roundi(c.boost*3.6),Vector2(rect.end.x-16,rect.position.y+38),19,WHITE,2)
	var c:Dictionary=main.garage_profiles[main.selected_car]
	panel(Rect2(542,144,675,160),c.color)
	txt("INSPIRACIÓN / "+str(c.brand).to_upper(),Vector2(561,171),14,c.color)
	txt(c.name,Vector2(560,211),36,WHITE)
	txt(c.style,Vector2(560,240),18,GOLD)
	_stat("ACELERACIÓN",c.accel/1.30,Rect2(560,276,190,8),c.color)
	_stat("MANEJO",c.handling/1.30,Rect2(773,276,190,8),c.color)
	_stat("EFICIENCIA TURBO",c.efficiency/1.35,Rect2(985,276,208,8),c.color)
	# Transparent showroom cut-out around the real car: minimal technical silhouette diagram.
	panel(Rect2(542,322,675,234),c.color)
	if is_instance_valid(main.garage_view) and DisplayServer.get_name()!="headless":
		draw_texture_rect(main.garage_view.get_texture(),Rect2(551,330,657,190),false)
	else:
		_draw_vehicle_schematic(c,Rect2(565,340,626,168))
	txt("CONCEPTO NO OFICIAL · ESTADÍSTICAS FICTICIAS",Vector2(879,540),13,MUTED,1)
	_selection_footer("ELEGIR CIRCUITO  ›")

func _draw_vehicle_schematic(c:Dictionary, r:Rect2) -> void:
	var cx:=r.get_center().x;var y:=r.position.y+22
	var shape:int=c.shape
	var w:float=[76,91,72,80,84,68][shape]
	var nose:float=[47,38,54,52,60,42][shape]
	var poly:=PackedVector2Array([Vector2(cx-nose,y),Vector2(cx+nose,y),Vector2(cx+w,y+59),Vector2(cx+w,y+112),Vector2(cx+w-13,y+135),Vector2(cx-w+13,y+135),Vector2(cx-w,y+112),Vector2(cx-w,y+59)])
	for dx in [-1.0,1.0]:
		for yy in [y+50,y+105]:
			draw_rect(Rect2(cx+dx*(w+8)-9,yy-15,18,35),Color(0.14,0.22,0.31))
	draw_colored_polygon(poly,Color(c.color,0.18))
	poly.append(poly[0]);draw_polyline(poly,c.color,3,true)
	var cockpit:=Rect2(cx-32,y+36,64,[53,44,64,52,70,51][shape])
	draw_rect(cockpit,Color(0.04,0.15,0.25));draw_rect(cockpit,CYAN,false,1.6)
	draw_line(Vector2(cx-w,y+118),Vector2(cx+w,y+118),c.color,5)
	draw_line(Vector2(cx,y+4),Vector2(cx,y+30),CYAN,2)
	draw_line(Vector2(cx-w-32,y+25),Vector2(cx-w-9,y+25),MUTED,1)
	draw_line(Vector2(cx+w+9,y+25),Vector2(cx+w+32,y+25),MUTED,1)
	txt("ION CHASSIS",Vector2(r.position.x+6,y+24),13,MUTED)
	txt("%02d / PROTO" % (shape+1),Vector2(r.end.x-6,y+24),13,MUTED,2)
	txt("%d KM/H TURBO" % roundi(c.boost*3.6),Vector2(r.end.x-6,y+127),14,c.color,2)

func _course_map(course, rect: Rect2, accent: Color) -> void:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for q:Vector3 in course.points:
		lo=lo.min(Vector2(q.x,q.z));hi=hi.max(Vector2(q.x,q.z))
	var delta:=hi-lo
	var k:=minf((rect.size.x-30)/delta.x,(rect.size.y-20)/delta.y)
	var origin:=rect.position+(rect.size-delta*k)*0.5-lo*k
	var pts:=PackedVector2Array()
	for i in range(0,course.points.size(),5):
		var q:Vector3=course.points[i];pts.append(Vector2(q.x,q.z)*k+origin)
	pts.append(pts[0]);draw_polyline(pts,accent,4,true)
	var branch:=PackedVector2Array()
	for i in range(0,course.branch_points.size(),3):
		var q:Vector3=course.branch_points[i];branch.append(Vector2(q.x,q.z)*k+origin)
	draw_polyline(branch,GOLD,3,true)
	draw_circle(pts[0],5,WHITE)

func _courses() -> void:
	_selection_header("ELIGE EL CIRCUITO","02 / CAMPEONATO")
	selection_rects.clear()
	for i in range(main.course_profiles.size()):
		var entry:Dictionary=main.course_profiles[i]
		var course=main.courses[i]
		var rect:=Rect2(60+i*392,146,376,423)
		selection_rects.append(rect)
		panel(rect,entry.accent)
		if i==main.selected_course:draw_rect(rect,Color(entry.accent,0.12));draw_rect(rect,entry.accent,false,2.4)
		txt("0%d  /  %s" % [i+1,entry.difficulty],rect.position+Vector2(18,31),14,entry.accent)
		txt(entry.name,rect.position+Vector2(18,65),28,WHITE)
		txt(entry.subtitle,rect.position+Vector2(18,93),16,MUTED)
		_course_map(course,Rect2(rect.position+Vector2(12,105),Vector2(352,206)),entry.accent)
		txt("%.2f KM · 3 VUELTAS" % (course.length/1000.0),rect.position+Vector2(18,335),19,WHITE)
		txt(entry.shortcut,rect.position+Vector2(18,369),18,GOLD)
		txt("AHORRO REAL: %d M" % roundi(course.shortcut_saving()),rect.position+Vector2(18,395),15,GOLD)
	_selection_footer("CORRER  ›")
