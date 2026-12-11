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

func setup(game, course) -> void:
	main=game;track=course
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
	txt("RIFT MOTOR PROTOCOL  /  DISTRICT 09",Vector2(640,46),12,MUTED,1)
	txt(zone,Vector2(640,79),22,GOLD if p.branch else WHITE,1)
	var w:=404.0
	draw_rect(Rect2(438,98,w,4),Color(0.1,0.17,0.23))
	draw_rect(Rect2(438,98,w*track.wrap_distance(p.progress)/track.length,4),CYAN)
	# Speed readout with segmented arc and turbo energy.
	panel(Rect2(26,478,295,214))
	txt("SISTEMA DE VELOCIDAD",Vector2(43,505),13,MUTED)
	var ratio:=clampf(p.speed/130.0,0,1)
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
	elif p.boosting:
		alert="TURBO ACTIVO";ac=GOLD
	elif p.drifting:
		alert="DRIFT  /  CARGANDO";ac=PINK
	elif p.slipstream:
		alert="REBUFO  /  CARGANDO"
	elif track.is_zone(p.progress,"fork") and not p.branch and track.wrap_distance(p.progress)<track.branch_start+65:
		alert="RAMAL FANTASMA · ELIGE DERECHA";ac=GOLD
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
		_overlay("META / %02d" % ranking,"Tiempo: "+main.time_string(main.player.finish_time),"REVANCHA  [ENTER]","Recuperaciones: %d   ·   R reinicia   ·   ESC menú" % p.total_recoveries)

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
	txt("NAH086   //   PROTOTIPO 0.1.1",Vector2(84,62),16,CYAN)
	txt("DISTRICT 09  /  2178",Vector2(1196,62),16,MUTED,2)
	panel(Rect2(246,155,788,437),PINK)
	txt("R M P",Vector2(640,283),104,WHITE,1)
	txt("R I F T   M O T O R   P R O T O C O L",Vector2(640,328),25,CYAN,1)
	txt("El asfalto termina. La ciudad no.",Vector2(640,378),24,GOLD,1)
	txt("6 pilotos   /   3 vueltas   /   circuito aéreo",Vector2(640,414),17,MUTED,1)
	_button("INICIAR CARRERA  [ENTER]")
	txt("WASD o flechas · Shift derrape · Espacio turbo",Vector2(640,551),17,WHITE,1)
	txt("P pausa  ·  R reinicia  ·  M audio  ·  O efectos",Vector2(640,577),15,MUTED,1)
	draw_line(Vector2(84,650),Vector2(1196,650),CYAN,1)
	txt("MAGNETIC DRIVE / CIRCUITO ORIGINAL",Vector2(84,680),15,MUTED)
	txt("DESARROLLADO POR NAH086",Vector2(1196,680),15,CYAN,2)
