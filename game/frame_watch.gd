extends RefCounted
## Local diagnostic for a stalled update or a long gap between updates.
## Only fixed-size counters cross the mutex. No scene access or disk I/O under lock.
const STEP_MS=125
const GAP_MS=125
const STUCK_MS=4000
const REPORT_MS=15000
const MAX_BYTES=512*1024
var _worker=Thread.new()
var _lock=Mutex.new()
var _stop=false
var _inside=false
var _stamp=0
var _last=0
var _gap=0
var _busy=0
var _text=""
var _activity="idle"
var _next=0
var _slow=0
var _slow_text=""
var _directory=""
var _header=""

func begin(directory:String,renderer:String)->bool:
	_directory=directory
	_header="White Corridor "+str(ProjectSettings.get_setting("application/config/version"))+" | "+Time.get_datetime_string_from_system()+" | "+renderer
	_stamp=Time.get_ticks_msec()
	return _worker.start(_poll,Thread.PRIORITY_LOW)==OK

# Main-thread breadcrumbs for rare blocking calls. Nested calls restore their parent.
func mark(activity:String)->String:
	_lock.lock()
	var previous=_activity
	_activity=activity
	_lock.unlock()
	return previous

func enter():
	var now=Time.get_ticks_msec()
	_lock.lock()
	_inside=true
	_stamp=now
	if _last>0:
		var elapsed=now-_last
		_gap=maxi(_gap,elapsed)
		if elapsed>=GAP_MS and elapsed>_slow:
			_slow=elapsed
			_slow_text=_text
	_last=now
	_lock.unlock()

func leave(game):
	var now=Time.get_ticks_msec()
	var detail=""
	if now>=_next:
		_next=now+500
		detail="%s map=%d t=%.1f units=%d effects=%d nodes=%d"%[game.mode,game.arena_loaded,game.time,game.units.size(),game.fx._live.size(),game.get_tree().get_node_count()]
	_lock.lock()
	if detail!="":_text=detail
	_busy=maxi(_busy,now-_stamp)
	_inside=false
	_stamp=now
	_lock.unlock()

func finish():
	if not _worker.is_started():return
	_lock.lock()
	_stop=true
	_lock.unlock()
	_worker.wait_to_finish()

func _poll():
	# Overwrite the older of two bounded session logs, keeping the previous one.
	var a=_directory.path_join("frame-watch-a.log")
	var b=_directory.path_join("frame-watch-b.log")
	var file_path=a
	if FileAccess.file_exists(a) and (not FileAccess.file_exists(b) or FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b)):file_path=b
	var file=FileAccess.open(file_path,FileAccess.WRITE)
	if file==null:
		push_warning("Frame log unavailable (%s)"%FileAccess.get_open_error())
		return
	file.store_line(_header)
	file.flush()
	var due=0
	var stuck=false
	while true:
		OS.delay_msec(STEP_MS)
		var now=Time.get_ticks_msec()
		_lock.lock()
		var closing=_stop
		var delay=now-_stamp
		var hang=delay>=STUCK_MS
		var report=closing or hang!=stuck or now>=due or _slow>0
		var gap=_gap
		var busy=_busy
		var inside=_inside
		var activity=_activity
		var detail=_slow_text if _slow>0 else _text
		if report:
			_gap=0
			_busy=0
			_slow=0
			_slow_text=""
		_lock.unlock()
		if report:
			var reason="exit" if closing else ("stall" if hang else ("resume" if stuck else ("slow" if gap>=GAP_MS else "sample")))
			var line="%d %s %s gap_ms=%d update_ms=%d age_ms=%d phase=%s"%[now,reason,detail,gap,busy,maxi(0,delay),"update" if inside else "between"]
			line+=" task="+activity
			if file.get_position()+512>MAX_BYTES:
				file.close()
				file=FileAccess.open(file_path,FileAccess.WRITE)
				if file==null:
					push_warning("Frame log rotation failed (%s)"%FileAccess.get_open_error())
					return
				file.store_line(_header)
			file.store_line(line)
			file.flush()
			due=now+REPORT_MS
		stuck=hang
		if closing:break
	file.close()
