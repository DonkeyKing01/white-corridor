extends SceneTree
## CPU projection check for the two roster screens. No profile or screen capture.
const Fleet=preload("res://fleet.gd")
var screen_size:=Vector2i(1600,900)
var widths:={}
const TOP=286.
const CLEARANCE=20.
const COLUMN_WIDTH=764.
# Include both extrema of the camera pan and vertical sway, plus intermediate poses.
const TIMES=[0.,3.,6.,9.,12.,15.,18.,21.,24.,27.,30.,33.,36.,39.,42.,45.,48.,51.,
	PI/(2.*.122),3.*PI/(2.*.122),PI/(2.*.17),3.*PI/(2.*.17)]

class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var game
var failures:=0
var samples:=0
var worst_margin:=INF
var worst_offset:=Vector2.ZERO

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("preview231.gd requires --headless")
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,detail:String):
	if not ok:
		failures+=1
		push_error("PREVIEW231 "+detail)

func vertices(part:MeshInstance3D,code:int)->PackedVector3Array:
	# The mesh combines multiple LODs in a shared vertex stream. The base
	# index buffer selects just the close-up geometry, including the barrel.
	var unique:={}
	if part.mesh==null:return PackedVector3Array()
	for surface in part.mesh.get_surface_count():
		var data:=part.mesh.surface_get_arrays(surface)
		if data.size()<Mesh.ARRAY_MAX:continue
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var channels:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		for i in indices:
			# patina.gdshader collapses all unused vehicle-number glyphs.
			var uv:=channels[i]
			if uv.x<-.5:
				var digit:=absi(code)%100/10 if uv.x< -1.5 else absi(code)%10
				if absf(digit-uv.y)>.5:continue
			unique[points[i]]=true
	return PackedVector3Array(unique.keys())

func projected(parts:Array[MeshInstance3D],geometry:Array[PackedVector3Array],time:float)->Rect2:
	game.title_time=time
	game.title_camera()
	var camera:Camera3D=game.camera
	var projection:=camera.get_camera_projection()
	var view:=camera.get_camera_transform().affine_inverse()
	var low:=Vector2.INF
	var high:=-Vector2.INF
	var wind:=Vector3(.013*sin(time*3.8),0.,.015*sin(time*2.1))
	var whip:bool=game.hero.profile in [0,1,18]
	for k in parts.size():
		var part:=parts[k]
		var transform:=projection*Projection(view*part.global_transform)
		var offset:=0.
		if whip:
			var material:ShaderMaterial=part.material_override
			var shift:Vector3=material.get_shader_parameter("offset")
			offset=shift.y
		for p:Vector3 in geometry[k]:
			if whip and p.y+offset>2.64:
				var flex:=p.y+offset-2.64
				p+=wind*flex*flex
			var clip:=transform*Vector4(p.x,p.y,p.z,1.)
			if clip.w<=camera.near or clip.w>=camera.far or not clip.is_finite():
				check(false,"depth clipping in "+str(part.name))
				return Rect2()
			var point:=Vector2(clip.x,-clip.y)/clip.w
			low=low.min(point)
			high=high.max(point)
	var half:=Vector2(screen_size)*.5
	return Rect2(half+half*low,half*(high-low))

func inspect(id:int,slot:Rect2):
	var unit=game.hero
	unit.configure(id)
	unit.model.turret.rotation.y=0. if unit.fixed else -.27
	var label:String="%s id=%d %s"%[game.mode,id,Fleet.CODE[id]]
	var parts:Array[MeshInstance3D]=[unit.model.get_node("RunningGear"),unit.model.turret,unit.model.gun]
	var geometry:Array[PackedVector3Array]=[]
	var total:=0
	for part in parts:
		var data:=vertices(part,unit.code)
		if data.is_empty() or not part.is_visible_in_tree():
			check(false,label+" missing geometry "+str(part.name))
			return
		geometry.append(data)
		total+=data.size()
	var above:=INF
	var below:=INF
	var left:=INF
	var right:=INF
	var offset:=Vector2.ZERO
	for t in TIMES:
		var bounds:=projected(parts,geometry,t)
		if not bounds.has_area():
			check(false,label+" empty projection at "+str(t))
			return
		samples+=1
		if t==0.:widths[id]=bounds.size.x
		above=minf(above,bounds.position.y-slot.position.y)
		below=minf(below,slot.end.y-bounds.end.y)
		left=minf(left,bounds.position.x-slot.position.x)
		right=minf(right,slot.end.x-bounds.end.x)
		offset=offset.max((bounds.get_center()-slot.get_center()).abs())
	worst_margin=minf(worst_margin,minf(above,below))
	worst_offset=worst_offset.max(offset)
	var result:String="%s vertices=%d min(T B L R)=%.2f %.2f %.2f %.2f max_center_delta=%.2f %.2f"%[
		label,total,above,below,left,right,offset.x,offset.y]
	print("PREVIEW231 ",result)
	check(minf(above,below)>=CLEARANCE,"vertical clearance "+result)
	check(minf(left,right)>=0.,"horizontal clipping "+result)
	# Allow small silhouette shifts with an asymmetric barrel or sloped ground.
	check(offset.x<=slot.size.x*.05 and offset.y<=slot.size.y*.075,"off center "+result)

func run():
	seed(1944231)
	# The headless root window may be a 64x64 dummy. This viewport supplies
	# the actual menu aspect ratio to both Camera3D and the UI.
	if "--wide" in OS.get_cmdline_user_args():screen_size=Vector2i(2100,900)
	if "--tall" in OS.get_cmdline_user_args():screen_size=Vector2i(1600,1200)
	var view:=SubViewport.new()
	view.size=screen_size
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	game=Fixture.new()
	view.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	await process_frame
	check(view.get_visible_rect().size==Vector2(screen_size),"unexpected logical viewport")
	check(Fleet.GUEST==22 and Fleet.NAME.size()==57,"expected 22 originals and 35 additions")
	for story in [false,true]:
		game.deployment(story)
		await process_frame
		check(game.mode==("chapter" if story else "deploy"),"unexpected menu "+game.mode)
		var bottom:=screen_size.y-(307. if story else 305.)
		var left:=roundf(screen_size.x*.065)
		var slot:=Rect2(screen_size.x-left-COLUMN_WIDTH,TOP,COLUMN_WIDTH,bottom-TOP)
		widths.clear()
		for id in Fleet.NAME.size():inspect(id,slot)
		check(widths.size()==Fleet.NAME.size(),"missing silhouettes")
		if widths.size()==Fleet.NAME.size():
			check(widths[Fleet.MAUS]>widths[Fleet.KV2] and widths[Fleet.KV2]>widths[Fleet.MINI]*1.35,"relative vehicle scale")
	check(samples==2*Fleet.NAME.size()*TIMES.size(),"incomplete model or phase coverage")
	print("PREVIEW231 samples=%d min_vertical=%.2f max_center_delta=%.2f %.2f failures=%d"%[
		samples,worst_margin,worst_offset.x,worst_offset.y,failures])
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	view.queue_free()
	await process_frame
	var drain_until:=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<drain_until:await process_frame
	quit(1 if failures else 0)
