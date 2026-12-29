extends SceneTree

func _init():
	if not "--geometry" in OS.get_cmdline_user_args():
		pack_motion()
	for i in 9:
		for j in (1 if i==0 else 3):
			pack(str(i)+str(j))
	quit()

func pack_motion():
	var motion := Resource.new()
	for name in ["walk", "run", "idle", "talk"]:
		var path: String = ProjectSettings.globalize_path("res://")+"../build/"+name+".bin"
		var data := FileAccess.get_file_as_bytes(path).to_float32_array()
		assert(data.size() > 0 and data.size() % 29 == 0)
		motion.set_meta(name, data)
	ResourceSaver.save(motion,"res://props/characters/motion.res",ResourceSaver.FLAG_COMPRESS)

func pack(id):
	var file=FileAccess.open(ProjectSettings.globalize_path("res://")+"../build/person"+id+".bin",FileAccess.READ)
	var count=file.get_32()
	var size=file.get_32()
	var data=file.get_buffer(count*44).to_float32_array()
	var indices=file.get_buffer(size*4).to_int32_array()
	var v=PackedVector3Array()
	var n=PackedVector3Array()
	n.resize(count)
	var c=PackedColorArray()
	var b=PackedInt32Array()
	var w=PackedFloat32Array()
	var uv=PackedVector2Array()
	var delta=PackedVector3Array()
	for k in range(0,data.size(),11):
		var p=Vector3(data[k],data[k+1],data[k+2])
		v.append(p)
		uv.append(Vector2(data[k+9],data[k+10]))
		c.append(Color(data[k+3],data[k+4],data[k+5]))
		b.append_array(PackedInt32Array([data[k+6],data[k+7],0,0]))
		w.append_array(PackedFloat32Array([1-data[k+8],data[k+8],0,0]))
		var mouth_y: float = [1.529,1.533,1.528,1.532,1.529,1.535,1.534,1.548,1.534][int(id.left(1))]
		var lip=exp(-pow(p.x/.027,2)-pow((p.y-mouth_y+.014)/.026,2)) * (1. - smoothstep(mouth_y-.003,mouth_y+.003,p.y)) if p.z<-.081 and data[k+9]>1.5 else 0.
		delta.append(p+Vector3.DOWN*lip*.014)
	var tangent_sum=PackedVector3Array()
	tangent_sum.resize(count)
	for k in range(0,size,3):
		var a=indices[k]
		var d=indices[k+1]
		var e=indices[k+2]
		var normal=(v[e]-v[a]).cross(v[d]-v[a])
		var du=uv[e]-uv[a]
		var dv=uv[d]-uv[a]
		var determinant=du.cross(dv)
		if absf(determinant)>0.0000001:
			var along=((v[e]-v[a])*dv.y-(v[d]-v[a])*du.y)/determinant
			for index in [a,d,e]:
				tangent_sum[index]+=along.normalized()
		n[a]+=normal
		n[d]+=normal
		n[e]+=normal
	# UV boundaries duplicate the same spatial vertex. Share their
	# normals to keep directional light continuous across the nape.
	var seam_normals := {}
	for i in count:
		if uv[i].x > 1.5 and uv[i].x < 3.5 and v[i].z > 0.:
			seam_normals[v[i]] = seam_normals.get(v[i],Vector3.ZERO) + n[i]
	for i in count:
		if seam_normals.has(v[i]):
			n[i] = seam_normals[v[i]]
		n[i]=n[i].normalized() if not n[i].is_zero_approx() else Vector3.UP
	# Blend across the larger cheek and temple triangles left by
	# decimation. Reject sharp changes around the lips, nose and ears.
	var soft := n.duplicate()
	for k in range(0,size,3):
		var a : int = indices[k]
		if uv[a].x <= 1.5 or uv[a].x >= 3.5:
			continue
		for side in 3:
			var i : int = indices[k+side]
			var j : int = indices[k+(side+1)%3]
			var similarity := smoothstep(.47,.86,n[i].dot(n[j]))
			soft[i] += n[j]*similarity
			soft[j] += n[i]*similarity
	var tangents=PackedFloat32Array()
	for i in count:
		if uv[i].x > 1.5 and uv[i].x < 3.5 and v[i].z < .025:
			n[i] = n[i].lerp(soft[i].normalized(),.72).normalized()
		var t=tangent_sum[i].slide(n[i]).normalized()
		if t.is_zero_approx():
			t=Vector3.UP.cross(n[i]).normalized()
		tangents.append_array(PackedFloat32Array([t.x,t.y,t.z,1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[0]=v
	arrays[1]=n
	arrays[2]=tangents
	arrays[3]=c
	arrays[4]=uv
	arrays[10]=b
	arrays[11]=w
	arrays[12]=indices
	var mesh=ArrayMesh.new()
	var shapes=[]
	if not id.ends_with("2"):
		mesh.add_blend_shape("mouth_open")
		mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
		var shape=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[0]=delta
		shape[1]=n
		shape[2]=tangents
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
	ResourceSaver.save(mesh,"res://props/characters/person"+id+".res",ResourceSaver.FLAG_COMPRESS)
