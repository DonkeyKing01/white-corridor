extends RefCounted
## Independent frames, one common block per tick. Even with 24 vehicles,
## no packet needs transport fragmentation. Keep positions and HP as floats.
const Fleet=preload("res://fleet.gd")
const HEADER=34
const STRIDE=13
const LOCAL=25
const RECORD=31

static func size_for(count:int)->int:
	return (HEADER+LOCAL)*4+RECORD*count

static func encode(a:PackedFloat32Array)->PackedByteArray:
	var count=int((a.size()-HEADER)/STRIDE)
	var out=a.slice(0,HEADER).to_byte_array()
	out.resize(HEADER*4+RECORD*count)
	for i in count:
		var j=HEADER+STRIDE*i
		var k=HEADER*4+RECORD*i
		out.encode_float(k,a[j])
		out.encode_float(k+4,a[j+1])
		out.encode_s16(k+8,roundi(wrapf(a[j+2],-PI,PI)*8192.))
		out.encode_half(k+10,a[j+3])
		out.encode_half(k+12,a[j+4])
		for l in 3:out.encode_s16(k+14+2*l,roundi(wrapf(a[j+5+l],-PI,PI)*8192.))
		out.encode_float(k+20,a[j+8])
		out.encode_u16(k+24,roundi(a[j+9]*1000.))
		out.encode_s16(k+26,roundi(a[j+10]*32.))
		out.encode_s16(k+28,roundi(a[j+11]*32.))
		out[k+30]=int(a[j+12])
	out[0]=0x57
	out[1]=0x43
	return out

static func decode(data:PackedByteArray,count:int)->PackedFloat32Array:
	if count<2 or count>24 or data.size()!=size_for(count) or data[0]!=0x57 or data[1]!=0x43:return PackedFloat32Array()
	var a=data.slice(0,HEADER*4).to_float32_array()
	a.resize(HEADER+STRIDE*count)
	for i in count:
		var j=HEADER+STRIDE*i
		var k=HEADER*4+RECORD*i
		a[j]=data.decode_float(k)
		a[j+1]=data.decode_float(k+4)
		a[j+2]=data.decode_s16(k+8)/8192.
		a[j+3]=data.decode_half(k+10)
		a[j+4]=data.decode_half(k+12)
		for l in 3:a[j+5+l]=data.decode_s16(k+14+2*l)/8192.
		a[j+8]=data.decode_float(k+20)
		a[j+9]=data.decode_u16(k+24)*.001
		a[j+10]=data.decode_s16(k+26)/32.
		a[j+11]=data.decode_s16(k+28)/32.
		a[j+12]=data[k+30]
		if data[k+30]>=Fleet.CODE.size():return PackedFloat32Array()
	a.append_array(data.slice(data.size()-LOCAL*4).to_float32_array())
	return a
