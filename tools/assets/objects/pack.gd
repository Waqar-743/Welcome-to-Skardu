extends SceneTree
const DIR="res://props/nature/"
func _initialize():
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://../build/trees.json".replace("res://..",ProjectSettings.globalize_path("res://")+"..")))
 for id in data:
  var mesh=ArrayMesh.new()
  var far=id.ends_with("_far")
  var rock=id.begins_with("rock")
  var species=id.trim_suffix("_far")
  for idx in data[id].size():
   var st=SurfaceTool.new()
   st.begin(Mesh.PRIMITIVE_TRIANGLES)
   for row in data[id][idx]:
    st.set_uv(Vector2(row[6],row[7]))
    st.set_normal(Vector3(row[3],row[4],row[5]))
    st.add_vertex(Vector3(row[0],row[1],row[2]))
   st.index()
   var mat=ShaderMaterial.new()
   if far or idx==1:
    mat.shader=load(DIR+"crown.gdshader")
    mat.set_shader_parameter("distant",far)
    mat.set_shader_parameter("albedo",load(DIR+(species if far else "spray")+".png"))
    if far: mat.set_shader_parameter("detail",load(DIR+species+"_n.png"))
    mat.set_shader_parameter("radius",{"poplar":1.08,"apricot":2.0,"willow":2.6,"buckthorn":.83}[species])
    var apr=species=="apricot"
    mat.set_shader_parameter("base",Vector3(.68,.38,.2) if apr else Vector3(.75,.6,.27))
    mat.set_shader_parameter("autumn",Vector3(.72,.43,.24) if apr else (Vector3(.56,.60,.32) if species=="willow" else Vector3(.76,.69,.32)))
   else:
    st.generate_tangents()
    mat.shader=load(DIR+"solid.gdshader")
    var prefix=DIR+("stone" if rock else "wood")
    mat.set_shader_parameter("albedo",load(prefix+"Diffuse.jpg"))
    mat.set_shader_parameter("detail",load(prefix+"nor_gl.jpg"))
    mat.set_shader_parameter("rock",rock)
    mat.set_shader_parameter("gain",1.04 if species=="poplar" else 1.0)
   st.set_material(mat)
   st.commit(mesh)
  print(id," ",mesh.get_faces().size()/3)
  assert(ResourceSaver.save(mesh,DIR+id+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 quit()
