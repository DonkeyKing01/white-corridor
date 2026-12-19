extends SceneTree
const Convoy=preload("res://convoy.gd")
var failed=0
var count=0
func check(value,description):
	count+=1
	if not value:
		failed+=1
		printerr("FAIL ",description)
func nic(label,ip,description=""):
	return {"name":label,"friendly":description,"addresses":PackedStringArray([ip,"fe80::1","fd7a:115c:a1e0::1"])}
func _initialize():
	var a="100.70.22.9"
	var b="100.101.3.2"
	var tunnel=nic("utun4",a)
	var extra=nic("utun11",b)
	var named=nic("en123",b,"Tailscale")
	var unrelated=[nic("lo0","127.0.0.1"),nic("en0",a),nic("utun3","192.168.1.6"),nic("utun2","100.128.1.2"),nic("utun5","100.63.254.253"),nic("tun0",a)]
	check(Convoy.VERSION==26000 and Convoy.PORT==32445,"2.6.0 protocol")
	check(Convoy.tunnel_options(unrelated,true)==[],"ignore unrelated interfaces")
	check(Convoy.tunnel_options(unrelated+[tunnel],true)==[a],"utun on Mac")
	check(Convoy.tunnel_options([tunnel],false)==[],"no utun fallback outside Mac")
	check(Convoy.tunnel_options([named],false)==[b],"named tunnel on Windows")
	check(Convoy.tunnel_options([tunnel,named],true)==[b],"prefer Tailscale")
	check(Convoy.tunnel_options([tunnel,tunnel],true)==[a],"deduplicate")
	var multi=Convoy.tunnel_options([tunnel,extra],true)
	check(multi.size()==2,"two candidates")
	check(Convoy.pick_endpoint(multi,"",false)=="","no implicit choice")
	var first=Convoy.pick_endpoint(multi,"",true)
	var second=Convoy.pick_endpoint(multi,first,true)
	check(first in multi and second in multi and first!=second,"cycle")
	check(Convoy.pick_endpoint(multi,second,false)==second,"keep selected adapter")
	check(Convoy.pick_endpoint(multi,second,true)==first,"wrap around")
	check(Convoy.pick_endpoint([],first,false)=="","clear offline adapter")
	check(Convoy.pick_endpoint([a],b,false)==a,"only candidate")
	check(Convoy.pick_endpoint(multi,"100.80.5.5",false)=="","stale choice")
	print("MAC ADAPTER CASES ",count," failed ",failed)
	quit(failed)
