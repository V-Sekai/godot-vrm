extends SceneTree

const MTOON := preload("res://addons/vrm/1.0/VRMC_materials_mtoon.gd")

func _initialize():
	call_deferred("_test")

func _test():
	var extension := MTOON.new()
	var failures := 0
	# The old MToon shader defaults are shift=0, toony=0.9. Test explicitly
	# clearing either or both overrides, as well as an intentionally zero value.
	for pair in [[null, null], [null, 0.5], [-0.5, null], [0.0, 0.0]]:
		var mat := extension._process_vrm_material(StandardMaterial3D.new(), [], [], {}, {"specVersion":"1.0"})
		mat.set_shader_parameter("_ShadeShift", pair[0])
		mat.set_shader_parameter("_ShadeToony", pair[1])
		var standard := StandardMaterial3D.new()
		standard.set_meta("mtoon_material", mat)
		standard.set_meta("has_zwrite", false)
		standard.set_meta("has_cull_off", false)
		var data := {}
		extension._export_mtoon_properties(standard, data, {})
		var props = data.get("extensions", {}).get("VRMC_materials_mtoon", {})
		var minimum: float = 0.0 if pair[0] == null else pair[0]
		var toony: float = 0.9 if pair[1] == null else pair[1]
		var maximum := lerpf(1.0, minimum, toony)
		var expected_shift := -(maximum + minimum) * 0.5
		var expected_toony := 1.0 - (maximum - minimum) * 0.5
		var actual_shift = props.get("shadingShiftFactor")
		var actual_toony = props.get("shadingToonyFactor")
		var ok := actual_shift != null and actual_toony != null and is_equal_approx(float(actual_shift), expected_shift) and is_equal_approx(float(actual_toony), expected_toony)
		print("PAIR ", pair, " expected=", expected_shift, ",", expected_toony, " actual=", actual_shift, ",", actual_toony, " pass=", ok)
		if not ok:
			failures += 1
	print("failures=", failures)
	quit(failures)
