extends Node3D
## Mobile-friendly procedural Spirit Forest: displaced terrain, medieval settlement, paths, river, foliage.
const SIZE := 160.0
const RES := 96
var rng := RandomNumberGenerator.new()
var ground_body: StaticBody3D
var terrain3d: Node3D
var voxel_terrain: Node3D
var voxel_viewer: Node3D
var has_native_terrain := false
var has_voxel_terrain := false

func _ready() -> void:
	rng.seed = 20261230
	_build_terrain()
	_build_voxel_underground()
	_build_river()
	_build_village()
	_build_foliage()
	_build_landmarks()
	_build_breakables()

func height_at(x: float, z: float) -> float:
	var hills = sin(x * 0.052) * 2.2 + cos(z * 0.047) * 1.8 + sin((x + z) * 0.027) * 2.8
	var ridge = max(0.0, 1.0 - abs(x + 28.0) / 42.0) * 8.0
	var river_cut = exp(-pow((x - 13.0) / 9.0, 2.0)) * 2.2
	return hills + ridge - river_cut

func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = color; m.roughness = rough; m.metallic = metal; return m

func _build_terrain() -> void:
	if _build_terrain3d(): return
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
	var shape = ConcavePolygonShape3D.new(); shape.set_faces(mesh.get_faces()); shape.backface_collision = true; var col = CollisionShape3D.new(); col.shape = shape; ground_body.add_child(col)

func _build_terrain3d() -> bool:
	if not ClassDB.class_exists("Terrain3D"): return false
	var terrain=ClassDB.instantiate("Terrain3D") as Node3D
	if terrain==null: return false
	terrain.name="Terrain3D_MainLandscape"
	terrain.set("free_editor_textures",false)
	var region_size=ClassDB.class_get_integer_constant("Terrain3D","SIZE_1024")
	if region_size>=0: terrain.set("region_size",region_size)
	add_child(terrain)
	var height_image=Image.create(1024,1024,false,Image.FORMAT_RF)
	for z in range(1024):
		for x in range(1024):
			var wx=float(x)-512.0; var wz=float(z)-512.0
			var normalized=clampf((height_at(wx,wz)+20.0)/40.0,0.0,1.0)
			height_image.set_pixel(x,z,Color(normalized,0,0,1))
	var data=terrain.get("data")
	if data==null:
		terrain.queue_free()
		return false
	var images: Array[Image] = [height_image, null, null]
	data.call("import_images",images,Vector3(-512,0,-512),-20.0,40.0)
	# Terrain3D v1.1 import_images returns void; verify the resulting region instead.
	if int(data.call("get_region_count")) <= 0:
		push_warning("Terrain3D heightmap import produced no regions; using procedural mesh fallback.")
		terrain.queue_free()
		return false
	var assets=terrain.get("assets")
	if assets and ClassDB.class_exists("Terrain3DTextureAsset"):
		assets.call("set_texture_asset",0,_make_terrain_asset("Grass",Color(.15,.25,.12),Color(.30,.39,.19)))
		assets.call("set_texture_asset",1,_make_terrain_asset("Rock",Color(.22,.23,.22),Color(.43,.42,.38)))
		assets.call("set_texture_asset",2,_make_terrain_asset("Snow",Color(.63,.69,.72),Color(.91,.94,.96)))
	var material=terrain.get("material")
	if material:
		material.set("auto_shader_enabled",true)
		if material.has_method("set_shader_param"): material.call("set_shader_param","auto_slope",10.0)
	terrain.set("collision_radius",96)
	terrain.set("collision_shape_size",16)
	terrain3d=terrain
	has_native_terrain=true
	return true

func _make_terrain_asset(asset_name: String, low: Color, high: Color) -> Resource:
	var asset=ClassDB.instantiate("Terrain3DTextureAsset")
	asset.call("set_asset_name",asset_name)
	var image=Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var n=randf_range(-.035,.035)
			var c=low.lerp(high,float(x+y)/62.0)
			image.set_pixel(x,y,Color(c.r*(1.0+n),c.g*(1.0+n),c.b*(1.0+n),1.0))
	asset.set("albedo_texture",ImageTexture.create_from_image(image))
	asset.set("uv_scale",0.025)
	return asset

func set_player_camera(camera: Camera3D, player: Node3D) -> void:
	if has_voxel_terrain and ClassDB.class_exists("VoxelViewer") and voxel_viewer==null:
		voxel_viewer=ClassDB.instantiate("VoxelViewer") as Node3D
		voxel_viewer.name="PlayerVoxelViewer"
		voxel_viewer.set("view_distance",112)
		voxel_viewer.set("requires_collisions",true)
		voxel_viewer.set("requires_visuals",true)
		player.add_child(voxel_viewer)
	if terrain3d:
		terrain3d.call("set_camera",camera)
		terrain3d.set("clipmap_target",player)
		terrain3d.set("collision_target",player)

func _build_voxel_underground() -> void:
	if not ClassDB.class_exists("VoxelLodTerrain") or not ClassDB.class_exists("VoxelGeneratorNoise2D") or not ClassDB.class_exists("VoxelMesherTransvoxel"): return
	var generator=ClassDB.instantiate("VoxelGeneratorNoise2D")
	var noise=FastNoiseLite.new(); noise.frequency=.006; noise.fractal_octaves=4; noise.fractal_gain=.48
	generator.set("noise",noise); generator.set("height_range",24.0)
	var volume=ClassDB.instantiate("VoxelLodTerrain") as Node3D
	volume.name="VoxelUnderground"
	volume.set("generator",generator)
	volume.set("mesher",ClassDB.instantiate("VoxelMesherTransvoxel"))
	volume.set("lod_count",3)
	volume.set("generate_collisions",true)
	volume.set("collision_lod_count",2)
	volume.position=Vector3(0,-38,0)
	add_child(volume)
	voxel_terrain=volume
	has_voxel_terrain=true
	call_deferred("_carve_initial_cavern")

func _carve_initial_cavern() -> void:
	for frame in range(30): await get_tree().physics_frame
	carve_underground_sphere(Vector3(0,-19,0),7.0)
	carve_underground_sphere(Vector3(8,-20,0),4.5)

func carve_underground_sphere(world_position: Vector3, radius: float) -> void:
	if not voxel_terrain or not voxel_terrain.has_method("get_voxel_tool"): return
	var tool=voxel_terrain.call("get_voxel_tool")
	if tool:
		tool.set("mode",1)
		tool.call("do_sphere",voxel_terrain.to_local(world_position),radius)

func _build_breakables() -> void:
	for pos in [Vector3(-3,height_at(-3,3)+.4,3),Vector3(-5,height_at(-5,2)+.4,2),Vector3(-8,height_at(-8,4)+.4,4)]:
		var prop=StaticBody3D.new()
		prop.set_script(preload("res://scripts/combat/breakable_prop.gd"))
		prop.position=pos
		var visual=MeshInstance3D.new(); var box=BoxMesh.new(); box.size=Vector3(.9,.8,.9); visual.mesh=box
		var mat=_mat(Color(.34,.22,.12)); visual.material_override=mat; visual.position.y=.4; prop.add_child(visual)
		var shape=CollisionShape3D.new(); var collision=BoxShape3D.new(); collision.size=box.size; shape.shape=collision; shape.position.y=.4; prop.add_child(shape)
		add_child(prop)

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot := 0.0) -> MeshInstance3D:
	var m = MeshInstance3D.new(); var b = BoxMesh.new(); b.size = size; m.mesh = b; m.position = pos; m.rotation.y = rot; m.material_override = _mat(color); parent.add_child(m)
	var body=StaticBody3D.new(); body.position=pos; body.rotation.y=rot; body.add_to_group("world_static_geometry")
	var collision=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=size; collision.shape=shape; body.add_child(collision); parent.add_child(body)
	return m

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
	var well_body=StaticBody3D.new(); well_body.position=well.position; add_child(well_body)
	var well_col=CollisionShape3D.new(); var well_shape=CylinderShape3D.new(); well_shape.radius=1.0; well_shape.height=1.0; well_col.shape=well_shape; well_body.add_child(well_col)
	for i in range(8):
		var a = float(i)*TAU/8.0; _box(self,Vector3(-12+cos(a)*3.5,height_at(-12+cos(a)*3.5,-4+sin(a)*3.5)+.6,-4+sin(a)*3.5),Vector3(.16,1.2,.16),Color(.20,.13,.08),-a)

func _build_river() -> void:
	var water = MeshInstance3D.new(); var plane=PlaneMesh.new(); plane.size=Vector2(14,150); water.mesh=plane; water.position=Vector3(13,0.2,0); water.rotation.y=0.04
	var mat=ShaderMaterial.new(); mat.shader=load("res://shaders/river.gdshader"); water.material_override=mat; add_child(water)
	if ClassDB.class_exists("ReflectionProbe"):
		var probe=ClassDB.instantiate("ReflectionProbe")
		probe.set("extents",Vector3(20,8,82)); probe.set("update_mode",0); probe.set("intensity",.8); probe.position=Vector3(13,3,0); add_child(probe)
	var bankmat=_mat(Color(.24,.25,.20)); for z in range(-70,71,8):
		for s in [-1,1]:
			var rock=MeshInstance3D.new(); var mesh=SphereMesh.new(); mesh.radius=1.0; mesh.height=1.3; rock.mesh=mesh; rock.scale=Vector3(1.0,.6,1.6); rock.position=Vector3(13+s*8,height_at(13+s*8,z)+.3,z); rock.material_override=bankmat; add_child(rock)

func _tree(pos: Vector3, size: float) -> void:
	var trunk=MeshInstance3D.new(); var cyl=CylinderMesh.new(); cyl.top_radius=.13*size; cyl.bottom_radius=.23*size; cyl.height=2.5*size; trunk.mesh=cyl; trunk.position=pos+Vector3(0,1.25*size,0); trunk.material_override=_mat(Color(.20,.12,.065)); add_child(trunk)
	for k in range(3):
		var branch=MeshInstance3D.new(); var cone=CylinderMesh.new(); cone.top_radius=0.0; cone.bottom_radius=(1.25-.2*k)*size; cone.height=2.2*size; branch.mesh=cone; branch.position=pos+Vector3(0,(2.0+k*.65)*size,0); branch.material_override=_mat(Color(.10+.02*k,.20+.025*k,.12)); add_child(branch)

func _build_foliage() -> void:
	# A small number of source meshes are instanced into thousands of branch and needle cards.
	var trunk_mesh=CylinderMesh.new(); trunk_mesh.top_radius=.13; trunk_mesh.bottom_radius=.23; trunk_mesh.height=2.5
	var branch_mesh=CylinderMesh.new(); branch_mesh.top_radius=.025; branch_mesh.bottom_radius=.07; branch_mesh.height=1.55
	var needle_mesh=PlaneMesh.new(); needle_mesh.size=Vector2(1.15,1.45)
	var trunk_mat=_mat(Color(.20,.12,.065))
	var branch_mat=_mat(Color(.17,.105,.055))
	var needle_mat=StandardMaterial3D.new()
	needle_mat.albedo_color=Color(.72,.9,.66)
	needle_mat.albedo_texture=_make_needle_texture()
	needle_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	needle_mat.alpha_scissor_threshold=.42
	needle_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	needle_mat.roughness=.88
	needle_mat.subsurf_scatter_enabled=true
	needle_mat.subsurf_scatter_strength=.42
	needle_mat.subsurf_scatter_transmittance_color=Color(.36,.58,.24)
	var trunks=MultiMesh.new(); trunks.transform_format=MultiMesh.TRANSFORM_3D; trunks.mesh=trunk_mesh; trunks.instance_count=150
	var branches=MultiMesh.new(); branches.transform_format=MultiMesh.TRANSFORM_3D; branches.mesh=branch_mesh; branches.instance_count=750
	var needles=MultiMesh.new(); needles.transform_format=MultiMesh.TRANSFORM_3D; needles.mesh=needle_mesh; needles.instance_count=3000
	var branch_index=0; var needle_index=0
	for i in range(150):
		var x=rng.randf_range(-72,72); var z=rng.randf_range(-72,72)
		if abs(x-13)<11 or Vector2(x+12,z+4).length()<12: x+=18
		var size=rng.randf_range(.7,1.4); var base=Vector3(x,height_at(x,z),z)
		trunks.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(size,size,size)),base+Vector3(0,1.25*size,0)))
		for b in range(5):
			var angle=float(b)*TAU/5.0+rng.randf_range(-.16,.16)
			var radial=Vector3(cos(angle),.22+rng.randf_range(0,.28),sin(angle)).normalized()
			var branch_axis=Vector3.UP.cross(radial).normalized(); var branch_basis=Basis(branch_axis,Vector3.UP.angle_to(radial))
			var branch_pos=base+Vector3(0,2.05*size,0)+radial*.62*size
			branches.set_instance_transform(branch_index,Transform3D(branch_basis.scaled(Vector3(size,size,size)),branch_pos)); branch_index+=1
			for layer in range(4):
				var card_angle=angle+float(layer)*PI*.5
				var card_pos=base+Vector3(cos(card_angle)*(.62+.12*layer)*size,(2.15+.42*layer)*size,sin(card_angle)*(.62+.12*layer)*size)
				var card_basis=Basis(Vector3.RIGHT,PI*.5).rotated(Vector3.UP,card_angle)
				needles.set_instance_transform(needle_index,Transform3D(card_basis.scaled(Vector3(size,size,1)),card_pos)); needle_index+=1
	var ti=MultiMeshInstance3D.new(); ti.multimesh=trunks; ti.material_override=trunk_mat; add_child(ti)
	for i in range(0,150,3):
		var xform=trunks.get_instance_transform(i)
		var tree_body=StaticBody3D.new(); tree_body.position=xform.origin-Vector3(0,1.25*xform.basis.get_scale().y,0); tree_body.add_to_group("world_static_geometry"); add_child(tree_body)
		var tree_collision=CollisionShape3D.new(); var tree_shape=CylinderShape3D.new(); tree_shape.radius=.25; tree_shape.height=2.5*xform.basis.get_scale().y; tree_collision.shape=tree_shape; tree_collision.position.y=1.25*xform.basis.get_scale().y; tree_body.add_child(tree_collision)
	var bi=MultiMeshInstance3D.new(); bi.multimesh=branches; bi.material_override=branch_mat; add_child(bi)
	var ni=MultiMeshInstance3D.new(); ni.multimesh=needles; ni.material_override=needle_mat; add_child(ni)

func _make_needle_texture() -> Texture2D:
	var image=Image.create(64,64,false,Image.FORMAT_RGBA8); image.fill(Color(0,0,0,0))
	for cluster in range(7):
		var center_x=7+cluster*8
		for stem in range(3):
			var sx=center_x+stem*2-2
			for y in range(12,58):
				var spread=int((y-12)*.10)
				for dx in range(-spread,spread+1):
					var px=clampi(sx+dx,0,63)
					var shade=randf_range(.72,1.0)
					image.set_pixel(px,y,Color(.10*shade,.26*shade,.075*shade,1.0))
	return ImageTexture.create_from_image(image)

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
