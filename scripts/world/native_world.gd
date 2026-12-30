extends Node3D
## Mobile-friendly procedural Spirit Forest: displaced terrain, medieval settlement, paths, river, foliage.
const SIZE := 160.0
const RES := 96
var rng := RandomNumberGenerator.new()
var ground_body: StaticBody3D

func _ready() -> void:
	rng.seed = 20261230
	_build_terrain()
	_build_river()
	_build_village()
	_build_foliage()
	_build_landmarks()

func height_at(x: float, z: float) -> float:
	var hills = sin(x * 0.052) * 2.2 + cos(z * 0.047) * 1.8 + sin((x + z) * 0.027) * 2.8
	var ridge = max(0.0, 1.0 - abs(x + 28.0) / 42.0) * 8.0
	var river_cut = exp(-pow((x - 13.0) / 9.0, 2.0)) * 2.2
	return hills + ridge - river_cut

func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = color; m.roughness = rough; m.metallic = metal; return m

func _build_terrain() -> void:
	var vertices := PackedVector3Array(); var normals := PackedVector3Array(); var uvs := PackedVector2Array(); var indices := PackedInt32Array()
	for z in range(RES + 1):
		for x in range(RES + 1):
			var wx = (float(x) / RES - 0.5) * SIZE; var wz = (float(z) / RES - 0.5) * SIZE
			vertices.append(Vector3(wx, height_at(wx, wz), wz)); uvs.append(Vector2(float(x) / RES * 8.0, float(z) / RES * 8.0))
	for z in range(RES):
		for x in range(RES):
			var a = z * (RES + 1) + x; var b = a + 1; var c = a + RES + 1; var d = c + 1
			indices.append_array(PackedInt32Array([a,c,b,b,c,d]))
	var arrays = []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX] = vertices; arrays[Mesh.ARRAY_TEX_UV] = uvs; arrays[Mesh.ARRAY_INDEX] = indices
	var raw_mesh = ArrayMesh.new(); raw_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays); var st = SurfaceTool.new(); st.create_from(raw_mesh, 0); st.generate_normals(); var mesh = st.commit(); var terrain_mat=ShaderMaterial.new(); terrain_mat.shader=load("res://shaders/terrain_layers.gdshader"); mesh.surface_set_material(0,terrain_mat)
	var mi = MeshInstance3D.new(); mi.mesh = mesh; add_child(mi)
	ground_body = StaticBody3D.new(); add_child(ground_body)
	var shape = ConcavePolygonShape3D.new(); shape.set_faces(mesh.get_faces()); var col = CollisionShape3D.new(); col.shape = shape; ground_body.add_child(col)

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot := 0.0) -> MeshInstance3D:
	var m = MeshInstance3D.new(); var b = BoxMesh.new(); b.size = size; m.mesh = b; m.position = pos; m.rotation.y = rot; m.material_override = _mat(color); parent.add_child(m); return m

func _build_house(pos: Vector3, scale := 1.0) -> void:
	var h = Node3D.new(); h.position = pos; add_child(h)
	var wall = Color(0.43,0.34,0.24); var timber = Color(0.13,0.085,0.05); var roof = Color(0.16,0.20,0.23)
	_box(h,Vector3(0,1.3*scale,0),Vector3(5,2.6,4)*scale,wall)
	for x in [-2.25,2.25]:
		for z in [-1.75,1.75]: _box(h,Vector3(x*scale,1.3*scale,z*scale),Vector3(.22,2.8,.22)*scale,timber)
	for y in [.35,2.55]:
		_box(h,Vector3(0,y*scale,2.02*scale),Vector3(4.8,.18,.18)*scale,timber)
	# visible framed windows and ledges on front and side
	for x in [-1.35,1.35]:
		_box(h,Vector3(x*scale,1.65*scale,2.08*scale),Vector3(.82,.9,.10)*scale,Color(.08,.12,.15))
		_box(h,Vector3(x*scale,1.65*scale,2.16*scale),Vector3(.08,1.02,.08)*scale,timber); _box(h,Vector3(x*scale,1.65*scale,2.16*scale),Vector3(.9,.08,.08)*scale,timber)
		_box(h,Vector3(x*scale,1.12*scale,2.24*scale),Vector3(1.05,.12,.34)*scale,timber)
	_box(h,Vector3(0,1.0*scale,2.1*scale),Vector3(.85,1.9,.12)*scale,Color(.10,.075,.05))
	# pitched roof ridge, two roof planes and overhanging eaves
	var r1 = _box(h,Vector3(0,3.15*scale,0),Vector3(5.8, .20, 2.95)*scale,roof); r1.rotation.z = -0.48
	var r2 = _box(h,Vector3(0,3.15*scale,0),Vector3(5.8, .20, 2.95)*scale,roof); r2.rotation.z = 0.48
	_box(h,Vector3(0,4.05*scale,0),Vector3(5.9,.22,.25)*scale,timber)

func _build_village() -> void:
	for p in [Vector3(-12, height_at(-12,-9),-9),Vector3(-21,height_at(-21,-1),-1),Vector3(-9,height_at(-9,7),7),Vector3(0,height_at(0,-18),-18)]: _build_house(p,1.0)
	# village square, well, fence, road markers
	_box(self,Vector3(-12,height_at(-12,-4)+.08,-4),Vector3(12,.12,9),Color(.30,.25,.19))
	var well = CSGCylinder3D.new(); well.radius=1.0; well.height=1.0; well.position=Vector3(-12,height_at(-12,-4)+.6,-4); well.material=_mat(Color(.30,.32,.31)); add_child(well)
	for i in range(8):
		var a = float(i)*TAU/8.0; _box(self,Vector3(-12+cos(a)*3.5,height_at(-12+cos(a)*3.5,-4+sin(a)*3.5)+.6,-4+sin(a)*3.5),Vector3(.16,1.2,.16),Color(.20,.13,.08),-a)

func _build_river() -> void:
	var water = MeshInstance3D.new(); var plane=PlaneMesh.new(); plane.size=Vector2(14,150); water.mesh=plane; water.position=Vector3(13,0.2,0); water.rotation.y=0.04
	var mat=ShaderMaterial.new(); mat.shader=load("res://shaders/river.gdshader"); water.material_override=mat; add_child(water)
	var bankmat=_mat(Color(.24,.25,.20)); for z in range(-70,71,8):
		for s in [-1,1]:
			var rock=MeshInstance3D.new(); var mesh=SphereMesh.new(); mesh.radius=1.0; mesh.height=1.3; rock.mesh=mesh; rock.scale=Vector3(1.0,.6,1.6); rock.position=Vector3(13+s*8,height_at(13+s*8,z)+.3,z); rock.material_override=bankmat; add_child(rock)

func _tree(pos: Vector3, size: float) -> void:
	var trunk=MeshInstance3D.new(); var cyl=CylinderMesh.new(); cyl.top_radius=.13*size; cyl.bottom_radius=.23*size; cyl.height=2.5*size; trunk.mesh=cyl; trunk.position=pos+Vector3(0,1.25*size,0); trunk.material_override=_mat(Color(.20,.12,.065)); add_child(trunk)
	for k in range(3):
		var branch=MeshInstance3D.new(); var cone=CylinderMesh.new(); cone.top_radius=0.0; cone.bottom_radius=(1.25-.2*k)*size; cone.height=2.2*size; branch.mesh=cone; branch.position=pos+Vector3(0,(2.0+k*.65)*size,0); branch.material_override=_mat(Color(.10+.02*k,.20+.025*k,.12)); add_child(branch)

func _build_foliage() -> void:
	var trunk_mesh=CylinderMesh.new(); trunk_mesh.top_radius=.13; trunk_mesh.bottom_radius=.23; trunk_mesh.height=2.5
	var trunk_mat=_mat(Color(.20,.12,.065)); var canopy_mesh=CylinderMesh.new(); canopy_mesh.top_radius=0.0; canopy_mesh.bottom_radius=1.0; canopy_mesh.height=2.2
	var canopy_mat=_mat(Color(.10,.22,.13))
	var trunks=MultiMesh.new(); trunks.transform_format=MultiMesh.TRANSFORM_3D; trunks.mesh=trunk_mesh; trunks.instance_count=150
	var crowns=MultiMesh.new(); crowns.transform_format=MultiMesh.TRANSFORM_3D; crowns.mesh=canopy_mesh; crowns.instance_count=450
	var idx=0
	for i in range(150):
		var x=rng.randf_range(-72,72); var z=rng.randf_range(-72,72)
		if abs(x-13)<11 or Vector2(x+12,z+4).length()<12: x+=18
		var size=rng.randf_range(.7,1.4); var base=Vector3(x,height_at(x,z),z)
		trunks.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),base+Vector3(0,1.25*size,0)))
		for k in range(3):
			var radius=(1.25-.2*k)*size; var h=2.2*size; var y=(2.0+k*.65)*size
			crowns.set_instance_transform(idx,Transform3D(Basis.from_scale(Vector3(radius,size,radius)),base+Vector3(0,y,0))); idx+=1
	var ti=MultiMeshInstance3D.new(); ti.multimesh=trunks; ti.material_override=trunk_mat; add_child(ti)
	var ci=MultiMeshInstance3D.new(); ci.multimesh=crowns; ci.material_override=canopy_mat; add_child(ci)

func _build_landmarks() -> void:
	# Broken Spirit Bridge: timber deck, rails and visibly missing middle span.
	for z in range(-6,7):
		if abs(z)<2: continue
		_box(self,Vector3(13,height_at(13,z)+.65,z),Vector3(2.8,.22,1.0),Color(.25,.16,.09))
	for s in [-1,1]:
		for z in range(-6,7,2): _box(self,Vector3(13+s*1.25,height_at(13,z)+1.2,z),Vector3(.14,1.1,.14),Color(.17,.11,.07))
	# Moss shrine and old-root stone ring
	for i in range(8):
		var a=float(i)*TAU/8; var x=26+cos(a)*4; var z=-26+sin(a)*4; _box(self,Vector3(x,height_at(x,z)+.8,z),Vector3(.8,1.6,.8),Color(.34,.35,.31),-a)
	_box(self,Vector3(26,height_at(26,-26)+2,-26),Vector3(3,.25,3),Color(.26,.29,.25))
