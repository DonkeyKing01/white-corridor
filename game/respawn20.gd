extends RefCounted
## Reuse the tactical-map viewport. Drawing and pointer hit testing share the
## coordinates of the HUD canvas, including on ultrawide and 4:3 displays.
const Status=preload("res://skirmish.gd").SpawnStatus
const LABELS=["可部署","中立","敌方控制","争夺中","敌军接近"]
const SIZE=Vector2(900.,540.)
const MAP_HEIGHT=392.
const ROW_STEP=66.

static func layout(ui,op)->Rect2:
	var corner=(ui.C-SIZE*.5+Vector2(0,40)).round()
	var map_size=Vector2(ui.cartography.size)
	var scale1=MAP_HEIGHT/map_size.y
	var paper=Rect2(corner+Vector2(24,86),map_size*scale1)
	op.spawn_boxes.resize(6)
	op.spawn_markers.resize(5)
	for key in 6:
		op.spawn_boxes[key]=Rect2(corner+Vector2(347,86+key*ROW_STEP),Vector2(529,61))
		if key==0:continue
		var pos:Vector2=op.home_marker if key==1 else op.SITES[key-2]
		op.spawn_markers[key-1]=paper.get_center()+pos*ui.map_scale*scale1
	return paper


static func draw(ui,game):
	var op=game.ops
	var paper:=layout(ui,op)
	var x:=paper.position.x-24.
	var y:=paper.position.y-86.
	var hover:int=op.spawn_at(ui.get_local_mouse_position())
	var remaining:float=op.respawn_left
	var fraction=clampf(remaining/op.RETURN_DELAY,0.,1.)
	ui.panel(x,y,SIZE.x,SIZE.y,Color(ui.DEEP,.95))
	ui.panel(x,y,SIZE.x,4,Color(ui.GOLD,.22))
	ui.panel(x,y,SIZE.x*fraction,4,ui.GOLD)
	ui.text_at("座车被毁",x+24,y+53,25,ui.RUST,ui.BOLD)
	ui.line(x+144,y+29,x+144,y+56,ui.hair,2.)
	ui.text_at("选择复活点",x+164,y+54,28,ui.PAPER,ui.BOLD)
	ui.text_at("%.1f"%remaining,x+751,y+56,39,ui.GOLD,ui.mono,2)
	ui.text_at("秒后复活",x+876,y+53,24,ui.PAPER,ui.BOLD,2)
	ui.draw_texture_rect(ui.cartography.get_texture(),paper,false,Color(.92,.93,.89))
	ui.text_at("N",paper.position.x+19,paper.position.y+28,18,ui.MAP_INK,ui.BOLD,1)
	for key in 6:
		var status:int=Status.READY if key<2 else op.spawn_status(key-2)
		var available:=status==Status.READY
		var active:bool=op.spawn_choice==key
		var over:bool=hover==key and available
		var label:String
		var detail:String
		if key==0:
			label="自动选择"
			detail="优先靠近目标"
		elif key==1:
			label="后方基地"
			detail="出发地"
		else:
			label=op.LETTERS[key-2]+"    "+op.NAMES[key-2]
			detail=LABELS[status]
		var tone:Color=ui.CYAN
		if not available:tone=ui.DULL if status==Status.NEUTRAL else ui.RUST
		if active:tone=ui.GOLD
		var box:Rect2=op.spawn_boxes[key]
		var baseline:=box.position.y+39.
		ui.draw_rect(box,Color(tone,.17 if active or over else (.075 if available else .035)))
		if active or over:
			ui.draw_rect(box,Color(tone,.87 if active else .58),false,1.5)
			ui.panel(box.position.x,box.position.y,4.,box.size.y,tone)
		# The keyboard number remains visible even when a relay is temporarily closed.
		var key_rect=Rect2(box.position+Vector2(18,14),Vector2(34,33))
		if available:ui.draw_rect(key_rect,tone)
		else:ui.draw_rect(key_rect,Color(ui.DULL,.27),false,1.)
		ui.text_at(str(key),key_rect.get_center().x,baseline,23,ui.INK if available else ui.DULL,ui.mono,1)
		ui.text_at(label,box.position.x+72,baseline,22,ui.PAPER if available else ui.DULL,ui.BOLD)
		if active:ui.text_at("已选",box.position.x+286,baseline,18,ui.GOLD,ui.BOLD,1)
		ui.text_at(detail,box.end.x-19,baseline,19,tone,ui.REG,2)
		if key==0:continue
		var p:Vector2=op.spawn_markers[key-1]
		var pin:Color=ui.MAP_BLUE if available else (ui.MAP_INK if status==Status.NEUTRAL else ui.MAP_RED)
		if active or over:
			ui.draw_circle(p,24.,ui.MAP_INK)
			ui.draw_circle(p,22.,tone)
		ui.draw_circle(p,18.,ui.PAPER)
		ui.draw_circle(p,16.,pin)
		ui.text_at("营" if key==1 else op.LETTERS[key-2],p.x,p.y+7.,19,ui.PAPER,ui.BOLD,1)
	var hint:String=op.spawn_note
	var next:int=game.switcher.pending(game,game.hero) if "switcher" in game else -1
	if hint.is_empty() and game.sea and game.FleetData.naval(next if next>=0 else game.hero.profile):hint="舰艇统一从己方锚地重新出航，所选据点不影响位置。"
	if hint.is_empty():
		hint="按 0–5 或点击地图、列表选点。选定据点遇险时自动改选。"
	ui.text_at(hint,x+24,y+517,19,ui.DULL if op.spawn_note.is_empty() else ui.GOLD,ui.REG)
