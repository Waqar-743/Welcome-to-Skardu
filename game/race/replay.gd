extends RefCounted
## Fixed 15 Hz frames. Time penalties appear as a stationary hold.
const STRIDE = 28
const MAX_FRAMES = 54000
var frames := PackedByteArray()
var splits := PackedFloat32Array()
var best := 0.0
var cursor := 0
var invalid := false

func record(seconds: float, progress: float, state: PackedFloat32Array):
	if invalid or state.size() != 9:
		return
	var count := floori(seconds * 15 + .000001) + 1
	if count > MAX_FRAMES:
		invalid = true
		return
	while frames.size() < count * STRIDE:
		var i := frames.size()
		frames.resize(i + STRIDE)
		for k in 3:
			frames.encode_s32(i+k*4, roundi(state[k]*100))
		for k in 4:
			frames.encode_s16(i+12+k*2, roundi(state[3+k]*32767))
		frames.encode_half(i+20,state[7])
		frames.encode_half(i+22,wrapf(state[8],-PI,PI))
		frames.encode_float(i+24,progress)

func frame(i: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for k in 3:
		a.append(frames.decode_s32(i+k*4)*0.01)
	for k in 4:
		a.append(frames.decode_s16(i+12+k*2)/32767.0)
	a.append(frames.decode_half(i+20))
	a.append(frames.decode_half(i+22))
	return a

func sample(seconds: float) -> PackedFloat32Array:
	var t := clampf(seconds*15,0,frames.size()/STRIDE-1)
	var i := floori(t)*STRIDE
	var a := frame(i)
	var b := frame(mini(i+STRIDE,frames.size()-STRIDE))
	var q := Quaternion(a[3],a[4],a[5],a[6]).normalized().slerp(Quaternion(b[3],b[4],b[5],b[6]).normalized(),t-floor(t))
	a[8]=lerp_angle(a[8],b[8],t-floor(t))
	for k in [0,1,2,7]:
		a[k] = lerpf(a[k],b[k],t-floor(t))
	for k in 4:
		a[k+3] = [q.x,q.y,q.z,q.w][k]
	return a

func time_at(s: float) -> float:
	while cursor > 0 and frames.decode_float(cursor+24) > s:
		cursor -= STRIDE
	while cursor+STRIDE < frames.size() and frames.decode_float(cursor+STRIDE+24) <= s:
		cursor += STRIDE
	var f := frames.decode_float(cursor+24)
	var g := frames.decode_float(mini(cursor+STRIDE+24,frames.size()-4))
	return (cursor/STRIDE + (clampf((s-f)/(g-f),0,1) if g>f else 0.0))/15.0

func save(path: String):
	if invalid or frames.is_empty():
		return
	var data := splits.to_byte_array()
	data.append_array(frames)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file:
		file.store_32(0x53520101)
		file.store_32(data.size())
		file.store_32(hash(data))
		file.store_buffer(data.compress(FileAccess.COMPRESSION_DEFLATE))
		file.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))

func restore(path: String, gates: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<13 or f.get_length()>2000000 or f.get_32()!=0x53520101:
		return false
	var size := f.get_32()
	var checksum := f.get_32()
	var offset := gates*4
	if size <= offset or size>MAX_FRAMES*STRIDE+offset or (size-offset)%STRIDE:
		return false
	var bytes := f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=size or (hash(bytes)&0xffffffff)!=checksum:
		return false
	var times := bytes.slice(0,offset).to_float32_array()
	var prev := 0.0
	for t in times:
		if not is_finite(t) or t<=prev or t>3600:
			return false
		prev=t
	splits=times
	best=prev
	frames=bytes.slice(offset)
	cursor=0
	return true
