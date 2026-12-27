extends SceneTree

const MTOON := preload("res://addons/vrm/1.0/VRMC_materials_mtoon.gd")
var failures := 0

func _initialize():
	call_deferred("_test")

func _check(condition: bool, label: String):
	if not condition:
		failures += 1
		print("FAIL ", label)

func _test():
	var extension := MTOON.new()
	GLTFDocument.register_gltf_document_extension(extension)
	for pair in [Vector2(0.71, 0.91), Vector2(0, 0.9), Vector2(-0.2, 0.8), Vector2(0.25, 0), Vector2(-1, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(-0.9, 0.1), Vector2(1, 1), Vector2(-1, 0.999999), Vector2(-3, 0), Vector2(3, 0)]:
		var data := PackedFloat32Array([0,0,0, 1,0,0, 0,1,0]).to_byte_array()
		var json := {
			"asset": {"version":"2.0"}, "scene":0, "scenes":[{"nodes":[0]}],
			"nodes":[{"mesh":0}], "meshes":[{"primitives":[{"attributes":{"POSITION":0},"material":0}]}],
			"buffers":[{"byteLength":36,"uri":"data:application/octet-stream;base64,"+Marshalls.raw_to_base64(data)}],
			"bufferViews":[{"buffer":0,"byteLength":36}],
			"accessors":[{"bufferView":0,"componentType":5126,"count":3,"type":"VEC3","min":[0,0,0],"max":[1,1,0]}],
			"extensionsUsed":["VRMC_materials_mtoon"],
			"materials":[{"extensions":{"VRMC_materials_mtoon":{"specVersion":"1.0","shadingShiftFactor":pair.x,"shadingToonyFactor":pair.y, "outlineWidthMode":"worldCoordinates","outlineWidthFactor":0.01}}}]
		}
		if pair == Vector2(0, 0.9):
			json["materials"][0]["extensions"]["VRMC_materials_mtoon"].erase("shadingShiftFactor")
			json["materials"][0]["extensions"]["VRMC_materials_mtoon"].erase("shadingToonyFactor")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_buffer(JSON.stringify(json).to_utf8_buffer(), "", state)
		_check(err == OK, "append_from_buffer " + str(pair))
		if err != OK: continue
		var root_node := doc.generate_scene(state)
		_check(root_node != null, "generate_scene " + str(pair))
		if root_node == null: continue
		var mat = state.get_materials()[0]
		_check(mat is ShaderMaterial, "shader material " + str(pair))
		if mat is ShaderMaterial:
			var min_t: float = mat.get_shader_parameter("_ShadeShift")
			var toony: float = mat.get_shader_parameter("_ShadeToony")
			var max_t := lerpf(1.0, min_t, toony)
			print("PAIR ", pair, " imported shift/toony:", min_t, ", ", toony, " thresholds: ", min_t, ", ", max_t)
			_check(is_finite(min_t) and is_finite(toony), "finite " + str(pair))
			_check(is_equal_approx(min_t, -1.0+pair.y-pair.x), "min threshold " + str(pair))
			_check(is_equal_approx(max_t, 1.0-pair.y-pair.x), "max threshold " + str(pair))
			_check(is_equal_approx(mat.next_pass.get_shader_parameter("_ShadeShift"), min_t), "outline shift " + str(pair))
			_check(is_equal_approx(mat.next_pass.get_shader_parameter("_ShadeToony"), toony), "outline toony " + str(pair))
			for i in range(101):
				var dot_nl := -1.0 + 2.0*i/100.0
				var expected := clampf((dot_nl - (-1.0+pair.y-pair.x))/maxf(0.00001,2.0-2.0*pair.y),0.0,1.0)
				var actual := clampf((dot_nl-min_t)/maxf(0.00001,max_t-min_t),0.0,1.0)
				_check(absf(expected-actual) <= 0.0001, "lighting " + str(pair) + " at " + str(dot_nl))
			# Export through the material extension path used by GLTFDocument.
			var standard := StandardMaterial3D.new()
			standard.set_meta("mtoon_material", mat)
			standard.set_meta("has_zwrite", false)
			standard.set_meta("has_cull_off", false)
			var exported := {}
			extension._export_mtoon_properties(standard, exported, {})
			var props = exported["extensions"]["VRMC_materials_mtoon"]
			print("EXPORT ", props["shadingShiftFactor"], ", ", props["shadingToonyFactor"])
			_check(is_equal_approx(props["shadingShiftFactor"], pair.x), "export shift " + str(pair))
			_check(is_equal_approx(props["shadingToonyFactor"], pair.y), "export toony " + str(pair))
		var export_doc := GLTFDocument.new()
		var export_state := GLTFState.new()
		var container := Node3D.new()
		container.add_child(root_node)
		root_node.owner = container
		for child in root_node.find_children("*", "", true, false):
			child.owner = container
		for mesh_node in container.find_children("*", "MeshInstance3D", true, false):
			# Runtime GLTFDocument post-pass may not replace an already generated scene mesh.
			# Use the converted shader resource explicitly to exercise public GLB export.
			mesh_node.set_surface_override_material(0, mat)
		_check(export_doc.append_from_scene(container, export_state) == OK, "append_from_scene " + str(pair))
		var bytes := export_doc.generate_buffer(export_state)
		_check(not bytes.is_empty(), "export buffer " + str(pair))
		var roundtrip := GLTFState.new()
		_check(doc.append_from_buffer(bytes, "", roundtrip) == OK, "roundtrip import " + str(pair))
		var materials_json = roundtrip.json.get("materials", [])
		if materials_json.size() > 0:
			var props = materials_json[0].get("extensions", {}).get("VRMC_materials_mtoon", {})
			print("FULL EXPORT ", props)
			_check(is_equal_approx(props.get("shadingShiftFactor", 999.0), pair.x), "full export shift " + str(pair))
			_check(is_equal_approx(props.get("shadingToonyFactor", 999.0), pair.y), "full export toony " + str(pair))
		else:
			_check(false, "full export material missing " + str(pair))
		container.free()
	GLTFDocument.unregister_gltf_document_extension(extension)
	print("failures=", failures)
	quit(failures)
