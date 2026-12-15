extends SceneTree
func _initialize():run.call_deferred()
func mouse(g,b,on):
	var e=InputEventMouseButton.new()
	e.button_index=b
	e.pressed=on
	g._input(e)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.checking=true
	g.begin()
	g.quiet=0.
	mouse(g,MOUSE_BUTTON_LEFT,true)
	mouse(g,MOUSE_BUTTON_LEFT,false)
	g._process(.02)
	assert(g.fired==1)
	var v=g.aim_yaw
	var p=g.hero.model.turret.rotation.y
	mouse(g,MOUSE_BUTTON_MIDDLE,true)
	g.aim_yaw+=1.2
	for i in 18:g._process(.02)
	assert(absf(p-g.hero.model.turret.rotation.y)<.04)
	mouse(g,MOUSE_BUTTON_MIDDLE,false)
	assert(is_equal_approx(g.aim_yaw,v) and not g.scanning)
	print("PASS buffered tap, free observation, turret hold and view return")
	g.shutdown()
