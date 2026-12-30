class_name TextureFactory
extends RefCounted


static func _make_masonry_textures(
	size: int,
	rows: int,
	cols: int,
	base_colors: Array,
	mortar_color: Color,
	seed_val: int
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bump := Image.create(size, size, false, Image.FORMAT_L8)
	albedo.fill(mortar_color)
	bump.fill(Color(0.32, 0.32, 0.32))

	var row_h := float(size) / float(rows)
	for r in range(rows):
		var offset := float(r % 2) * (float(size) / float(cols)) * 0.5 + rng.randf_range(-4.0, 4.0)
		var local_cols := cols + (1 if rng.randf() > 0.72 else (-1 if rng.randf() < 0.25 else 0))
		var col_w := float(size) / float(local_cols)
		var gap_y := maxi(1, int(row_h * 0.07))

		for c in range(-1, local_cols + 1):
			var x := int(float(c) * col_w + offset)
			var y := int(float(r) * row_h)
			var gap_x := maxi(1, int(col_w * 0.05))
			var bx := x + gap_x / 2
			var by := y + gap_y / 2
			var bw := maxi(2, int(col_w) - gap_x)
			var bh := maxi(2, int(row_h) - gap_y)

			var pal: Color = base_colors[rng.randi() % base_colors.size()]
			var shade := rng.randf_range(0.86, 1.12)
			var col := Color(
				clampf(pal.r * shade, 0.0, 1.0),
				clampf(pal.g * shade, 0.0, 1.0),
				clampf(pal.b * shade, 0.0, 1.0),
				1.0
			)
			var rect := Rect2i(bx, by, bw, bh).intersection(Rect2i(0, 0, size, size))
			if rect.size.x > 0 and rect.size.y > 0:
				albedo.fill_rect(rect, col)
				var bv := rng.randf_range(0.56, 0.90)
				bump.fill_rect(rect, Color(bv, bv, bv))

				# Top highlight / bottom lip
				var top_lip := Rect2i(rect.position.x, rect.position.y, rect.size.x, 1)
				albedo.fill_rect(top_lip, col.lightened(0.08))
				var bot_lip := Rect2i(rect.position.x, rect.position.y + rect.size.y - 1, rect.size.x, 1)
				albedo.fill_rect(bot_lip, col.darkened(0.14))

	# Add subtle weathering noise via C++ FastNoiseLite
	var noise := FastNoiseLite.new()
	noise.seed = seed_val + 77
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var noise_img := noise.get_seamless_image(size, size)
	albedo.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(albedo)

	bump.blend_rect(noise_img, Rect2i(0, 0, size, size), Vector2i.ZERO)
	bump.bump_map_to_normal_map(2.6)
	bump.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(bump)

	return {"albedo": albedo_tex, "normal": normal_tex}


static func _make_noise_material_textures(
	size: int,
	freq: float,
	octaves: int,
	dark_col: Color,
	light_col: Color,
	seed_val: int,
	bump_strength: float
) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = freq
	noise.fractal_octaves = octaves
	var n_img := noise.get_seamless_image(size, size)

	var grad := Gradient.new()
	grad.set_color(0, dark_col)
	grad.set_color(1, light_col)

	var gtex := GradientTexture1D.new()
	gtex.gradient = grad

	# Fast image remap using a small lookup curve via NoiseTexture2D-equivalent
	var ntex := NoiseTexture2D.new()
	ntex.width = size
	ntex.height = size
	ntex.seamless = true
	ntex.noise = noise
	ntex.color_ramp = grad
	ntex.generate_mipmaps = true

	var bump := n_img.duplicate()
	bump.bump_map_to_normal_map(bump_strength)
	bump.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(bump)

	return {"albedo": ntex, "normal": normal_tex}


static func _make_cloud_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.85))
	grad.set_offset(0, 0.0)
	grad.add_point(0.45, Color(0.96, 0.94, 0.91, 0.42))
	grad.set_color(grad.get_point_count() - 1, Color(0.88, 0.86, 0.82, 0.0))
	grad.set_offset(grad.get_point_count() - 1, 1.0)

	var tex := GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	return tex


static func create_all() -> Dictionary:
	var ext_tex := _make_masonry_textures(
		256, 16, 8,
		[
			Color(0.68, 0.53, 0.36),
			Color(0.62, 0.46, 0.31),
			Color(0.58, 0.42, 0.28),
			Color(0.72, 0.57, 0.42),
			Color(0.53, 0.39, 0.26),
		],
		Color(0.46, 0.35, 0.24),
		101
	)
	var ext_mat := StandardMaterial3D.new()
	ext_mat.albedo_texture = ext_tex.albedo
	ext_mat.normal_enabled = true
	ext_mat.normal_texture = ext_tex.normal
	ext_mat.normal_scale = 0.65
	ext_mat.roughness = 0.94
	ext_mat.metallic = 0.0
	ext_mat.metallic_specular = 0.16
	ext_mat.uv1_triplanar = true
	ext_mat.uv1_scale = Vector3(0.11, 0.11, 0.11)
	ext_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var int_tex := _make_masonry_textures(
		256, 12, 6,
		[
			Color(0.56, 0.42, 0.29),
			Color(0.50, 0.37, 0.24),
			Color(0.45, 0.33, 0.22),
			Color(0.60, 0.46, 0.32),
		],
		Color(0.35, 0.25, 0.16),
		202
	)
	var int_mat := StandardMaterial3D.new()
	int_mat.albedo_texture = int_tex.albedo
	int_mat.normal_enabled = true
	int_mat.normal_texture = int_tex.normal
	int_mat.normal_scale = 0.65
	int_mat.roughness = 0.94
	int_mat.metallic = 0.0
	int_mat.metallic_specular = 0.16
	int_mat.uv1_triplanar = true
	int_mat.uv1_scale = Vector3(0.13, 0.13, 0.13)
	int_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var paver_tex := _make_masonry_textures(
		256, 8, 8,
		[
			Color(0.63, 0.52, 0.38),
			Color(0.58, 0.47, 0.33),
			Color(0.54, 0.43, 0.30),
			Color(0.67, 0.56, 0.42),
		],
		Color(0.44, 0.34, 0.23),
		404
	)
	var paver_mat := StandardMaterial3D.new()
	paver_mat.albedo_texture = paver_tex.albedo
	paver_mat.normal_enabled = true
	paver_mat.normal_texture = paver_tex.normal
	paver_mat.normal_scale = 0.55
	paver_mat.roughness = 0.93
	paver_mat.metallic = 0.0
	paver_mat.metallic_specular = 0.16
	paver_mat.uv1_triplanar = true
	paver_mat.uv1_scale = Vector3(0.16, 0.16, 0.16)
	paver_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var wood_tex := _make_noise_material_textures(
		128, 0.09, 3,
		Color(0.32, 0.22, 0.14),
		Color(0.58, 0.42, 0.27),
		303, 1.8
	)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_tex.albedo
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = wood_tex.normal
	wood_mat.roughness = 0.92
	wood_mat.metallic_specular = 0.16
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	wood_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var terrain_tex := _make_noise_material_textures(
		256, 0.05, 4,
		Color(0.72, 0.65, 0.56),
		Color(0.92, 0.86, 0.76),
		505, 2.0
	)
	var terrain_mat := StandardMaterial3D.new()
	terrain_mat.vertex_color_use_as_albedo = true
	terrain_mat.albedo_texture = terrain_tex.albedo
	terrain_mat.normal_enabled = true
	terrain_mat.normal_texture = terrain_tex.normal
	terrain_mat.normal_scale = 0.55
	terrain_mat.roughness = 0.96
	terrain_mat.metallic = 0.0
	terrain_mat.metallic_specular = 0.16
	terrain_mat.uv1_scale = Vector3(28.0, 28.0, 1.0)
	terrain_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var adobe_tex := _make_noise_material_textures(
		128, 0.06, 3,
		Color(0.52, 0.40, 0.27),
		Color(0.68, 0.54, 0.38),
		707, 1.6
	)
	var adobe_mat := StandardMaterial3D.new()
	adobe_mat.albedo_texture = adobe_tex.albedo
	adobe_mat.normal_enabled = true
	adobe_mat.normal_texture = adobe_tex.normal
	adobe_mat.roughness = 0.95
	adobe_mat.metallic_specular = 0.16
	adobe_mat.uv1_triplanar = true
	adobe_mat.uv1_scale = Vector3(0.18, 0.18, 0.18)
	adobe_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var brick_mat := StandardMaterial3D.new()
	brick_mat.albedo_color = Color(0.62, 0.40, 0.26)
	brick_mat.albedo_texture = ext_tex.albedo
	brick_mat.normal_enabled = true
	brick_mat.normal_texture = ext_tex.normal
	brick_mat.roughness = 0.93
	brick_mat.metallic_specular = 0.16
	brick_mat.uv1_triplanar = true
	brick_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	brick_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var tent_mat := StandardMaterial3D.new()
	tent_mat.albedo_color = Color(0.72, 0.63, 0.49)
	tent_mat.roughness = 0.96
	tent_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.56, 0.67, 0.71, 0.94)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.12
	water_mat.metallic = 0.35
	water_mat.emission_enabled = true
	water_mat.emission = Color(0.23, 0.30, 0.32)
	water_mat.emission_energy_multiplier = 0.35

	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.31, 0.36, 0.38, 0.88)
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.08
	puddle_mat.metallic = 0.35

	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.32, 0.24, 0.16)
	bronze_mat.roughness = 0.62
	bronze_mat.metallic = 0.45

	var ceramic_mat := StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.72, 0.42, 0.26)
	ceramic_mat.roughness = 0.78

	return {
		"ext_mat": ext_mat,
		"int_mat": int_mat,
		"paver_mat": paver_mat,
		"wood_mat": wood_mat,
		"terrain_mat": terrain_mat,
		"adobe_mat": adobe_mat,
		"brick_mat": brick_mat,
		"tent_mat": tent_mat,
		"water_mat": water_mat,
		"puddle_mat": puddle_mat,
		"bronze_mat": bronze_mat,
		"ceramic_mat": ceramic_mat,
		"cloud_tex": _make_cloud_texture(),
	}
