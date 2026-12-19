extends SceneTree
## Refresh the reference sheet directly from the Godot balance tables.
const F=preload("res://fleet.gd")
const C=preload("res://contact.gd")

func _initialize():
	var out=FileAccess.open("res://../docs/vehicles.csv",FileAccess.WRITE)
	if not out:
		push_error(error_string(FileAccess.get_open_error()))
		quit(1)
		return
	out.store_buffer(PackedByteArray([239,187,191]))
	out.store_csv_line(["阵营","车型","编队点数","游戏极速 km/h","整车耐久","AP 单发参考","标准装填秒","游戏正面防护分","游戏侧面防护分","游戏背面防护分","车体耐久","上部耐久","左履带耐久","右履带耐久","车体轻伤装填加时","上部轻伤转速降幅","单履带轻伤车速降幅","抢修秒","AP 穿透分","HE 穿透分","HE 直击贯穿参考伤害"])
	var u=preload("res://unit.gd").new()
	for team in F.EXTENDED_GROUPS.size():
		for id in F.EXTENDED_GROUPS[team]:
			u.profile=id
			var row=PackedStringArray([F.EXTENDED_SIDES[team],F.NAME[id],str(F.COST[id]),str(F.SPEED[id]),str(F.HP[id]),str(roundi(F.round_damage(id,0))),"%.2f"%F.CYCLE[id]])
			for side in [C.Face.FRONT,C.Face.LEFT,C.Face.REAR]:
				row.append(str(roundi(100.*F.GUARD[id]*C.SHIELD[side])))
			for part in 4:row.append(str(int(u.part_cap(part))))
			for key in 3:row.append("%d%%"%roundi(100.*F.DAMAGE_RESPONSE[id][key]))
			row.append("%.0f"%u.repair_seconds(1))
			for kind in 2:row.append(str(roundi(F.round_power(id,kind)*100.)))
			row.append(str(roundi(F.round_damage(id,1))))
			out.store_csv_line(row)
	out.close()
	u.model.free()
	u.free()
	print("Wrote ",F.CODE.size()," game profiles")
	quit()
