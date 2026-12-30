class_name TextureFactory
extends RefCounted


static func _blend_l8(base: Image, overlay: Image, weight: float) -> Image:
	var w := base.get_width()
	var h := base.get_height()
	var b_data := base.get_data()
	var o_data := overlay.get_data()
	var n := b_data.size()
	var inv := 1.0 - weight
	var out := PackedByteArray()
	out.resize(n)
	for i in range(n):
		out[i] = int(clampf(float(b_data[i]) * inv + float(o_data[i]) * weight, 0.0, 255.0))
	return Image.create_from_data(w, h, false, Image.FORMAT_L8, out)


static func _apply_noise_patina(albedo: Image, noise_img: Image, strength: float, tint: Color) -> void:
	var w := albedo.get_width()
	var h := albedo.get_height()
	var a_data := albedo.get_data()
	var n_data := noise_img.get_data()
	var px_count := w * h
	for i in range(px_count):
		var t := (float(n_data[i]) / 255.0) * strength
		var inv := 1.0 - t
		var bi := i * 4
		a_data[bi]     = int(clampf(float(a_data[bi]) * inv + tint.r * 255.0 * t, 0.0, 255.0))
		a_data[bi + 1] = int(clampf(float(a_data[bi + 1]) * inv + tint.g * 255.0 * t, 0.0, 255.0))
		a_data[bi + 2] = int(clampf(float(a_data[bi + 2]) * inv + tint.b * 255.0 * t, 0.0, 255.0))
	albedo.set_data(w, h, false, Image.FORMAT_RGBA8, a_data)


static func _make_masonry_textures(
	size: int,
	rows: int,
	cols: int,
	base_colors: Array,
	mortar_color: Color,
	seed_val: int,
	bump_strength: float = 2.9
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bump := Image.create(size, size, false, Image.FORMAT_L8)
	albedo.fill(mortar_color)
	bump.fill(Color(0.24, 0.24, 0.24))

	var row_h := float(size) / float(rows)
	for r in range(rows):
		var offset := float(r % 2) * (float(size) / float(cols)) * 0.5 + rng.randf_range(-6.0, 6.0)
		var local_cols := cols + (1 if rng.randf() > 0.72 else (-1 if rng.randf() < 0.25 else 0))
		var col_w := float(size) / float(local_cols)
		var gap_y := maxi(2, int(row_h * 0.075))

		for c in range(-1, local_cols + 1):
			var x := int(float(c) * col_w + offset)
			var y := int(float(r) * row_h)
			var gap_x := maxi(2, int(col_w * 0.055))
			var bx := x + gap_x / 2
			var by := y + gap_y / 2
			var bw := maxi(4, int(col_w) - gap_x)
			var bh := maxi(4, int(row_h) - gap_y)

			var pal: Color = base_colors[rng.randi() % base_colors.size()]
			var shade := rng.randf_range(0.84, 1.13)
			var warm_shift := rng.randf_range(-0.025, 0.025)
			var col := Color(
				clampf(pal.r * shade + warm_shift, 0.0, 1.0),
				clampf(pal.g * shade + warm_shift * 0.4, 0.0, 1.0),
				clampf(pal.b * shade - warm_shift * 0.5, 0.0, 1.0),
				1.0
			)
			var rect := Rect2i(bx, by, bw, bh).intersection(Rect2i(0, 0, size, size))
			if rect.size.x > 0 and rect.size.y > 0:
				albedo.fill_rect(rect, col)
				var bv := rng.randf_range(0.58, 0.92)
				bump.fill_rect(rect, Color(bv, bv, bv))

				# Subtle inner carved ashlar face variation & chisel bands
				if rect.size.x > 6 and rect.size.y > 6:
					var inner := Rect2i(rect.position.x + 2, rect.position.y + 2, rect.size.x - 4, rect.size.y - 4)
					var inner_col := col.lightened(rng.randf_range(-0.03, 0.04))
					albedo.fill_rect(inner, inner_col)
					var ibv := clampf(bv + rng.randf_range(-0.05, 0.06), 0.42, 0.96)
					bump.fill_rect(inner, Color(ibv, ibv, ibv))

					# Faint weathered horizontal striation across ashlar face
					var mid_y := rect.position.y + rect.size.y / 2 + rng.randi_range(-3, 3)
					if mid_y > rect.position.y + 2 and mid_y < rect.position.y + rect.size.y - 2:
						albedo.fill_rect(Rect2i(inner.position.x, mid_y, inner.size.x, 1), col.darkened(0.06))

				# Bevel top highlight / bottom shadow lip for strong masonry relief
				var lip_h := 2 if rect.size.y >= 10 else 1
				var top_lip := Rect2i(rect.position.x, rect.position.y, rect.size.x, lip_h)
				albedo.fill_rect(top_lip, col.lightened(0.09))
				bump.fill_rect(top_lip, Color(minf(0.98, bv + 0.08), minf(0.98, bv + 0.08), minf(0.98, bv + 0.08)))
				var bot_lip := Rect2i(rect.position.x, rect.position.y + rect.size.y - lip_h, rect.size.x, lip_h)
				albedo.fill_rect(bot_lip, col.darkened(0.16))
				bump.fill_rect(bot_lip, Color(maxf(0.30, bv - 0.16), maxf(0.30, bv - 0.16), maxf(0.30, bv - 0.16)))

	# Blend subtle weathering into bump map WITHOUT overwriting mortar & bevels
	var noise := FastNoiseLite.new()
	noise.seed = seed_val + 77
	noise.frequency = 0.032
	noise.fractal_octaves = 4
	var noise_img := noise.get_seamless_image(size, size)
	bump = _blend_l8(bump, noise_img, 0.24)
	bump.bump_map_to_normal_map(bump_strength)
	bump.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(bump)

	# Subtle weathering patina overlay modulated directly by noise (preserves mortar & stone relief)
	var grain := FastNoiseLite.new()
	grain.seed = seed_val + 313
	grain.frequency = 0.048
	grain.fractal_octaves = 3
	var g_img := grain.get_seamless_image(size, size)
	_apply_noise_patina(albedo, g_img, 0.16, Color(0.18, 0.13, 0.09))
	albedo.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(albedo)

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


static func _make_sand_ripple_textures(size: int, seed_val: int) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.032
	noise.fractal_octaves = 4
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 26.0
	noise.domain_warp_frequency = 0.022
	var n_img := noise.get_seamless_image(size, size)

	# Directional wind-rippled sand via stretched wave noise
	var ripple := FastNoiseLite.new()
	ripple.seed = seed_val + 41
	ripple.noise_type = FastNoiseLite.TYPE_PERLIN
	ripple.frequency = 0.065
	ripple.fractal_octaves = 2
	ripple.domain_warp_enabled = true
	ripple.domain_warp_amplitude = 14.0
	ripple.domain_warp_frequency = 0.03
	var r_img := ripple.get_seamless_image(size, size)

	# Compose horizontal wind ripples blended with warped noise (preserves ripples!)
	var ripple_bump := Image.create(size, size, false, Image.FORMAT_L8)
	var freq := TAU * 18.0 / float(size)
	for y in range(size):
		var wave := 0.5 + 0.5 * sin(float(y) * freq)
		wave = pow(maxf(wave, 0.0001), 0.78) * 0.60 + 0.20
		ripple_bump.fill_rect(Rect2i(0, y, size, 1), Color(wave, wave, wave))
	ripple_bump = _blend_l8(ripple_bump, r_img, 0.35)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.66, 0.56, 0.44))
	grad.set_offset(0, 0.0)
	grad.add_point(0.55, Color(0.84, 0.74, 0.60))
	grad.set_color(grad.get_point_count() - 1, Color(0.95, 0.86, 0.72))
	grad.set_offset(grad.get_point_count() - 1, 1.0)

	var ntex := NoiseTexture2D.new()
	ntex.width = size
	ntex.height = size
	ntex.seamless = true
	ntex.noise = noise
	ntex.color_ramp = grad
	ntex.generate_mipmaps = true

	var bump := ripple_bump.duplicate()
	bump.bump_map_to_normal_map(2.2)
	bump.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(bump)

	return {"albedo": ntex, "normal": normal_tex, "grain": n_img}


static func _make_cedar_wood_textures(size: int, seed_val: int) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 22.0
	noise.domain_warp_frequency = 0.04

	var grad := Gradient.new()
	grad.set_color(0, Color(0.18, 0.11, 0.07))
	grad.set_offset(0, 0.0)
	grad.add_point(0.42, Color(0.34, 0.21, 0.12))
	grad.add_point(0.75, Color(0.46, 0.30, 0.17))
	grad.set_color(grad.get_point_count() - 1, Color(0.58, 0.40, 0.24))
	grad.set_offset(grad.get_point_count() - 1, 1.0)

	var ntex := NoiseTexture2D.new()
	ntex.width = size
	ntex.height = size
	ntex.seamless = true
	ntex.noise = noise
	ntex.color_ramp = grad
	ntex.generate_mipmaps = true

	# Elongated wood grain bands for normal map
	var grain := Image.create(size, size, false, Image.FORMAT_L8)
	var freq := TAU * 20.0 / float(size)
	for x in range(size):
		var v := 0.42 + 0.36 * sin(float(x) * freq + sin(float(x) * 0.12) * 1.4)
		grain.fill_rect(Rect2i(x, 0, 1, size), Color(v, v, v))
	var n_img := noise.get_seamless_image(size, size)
	grain = _blend_l8(grain, n_img, 0.32)
	grain.bump_map_to_normal_map(2.2)
	grain.generate_mipmaps()
	var normal_tex := ImageTexture.create_from_image(grain)

	return {"albedo": ntex, "normal": normal_tex}


static func _make_cloud_texture() -> ImageTexture:
	const SIZE := 128
	var noise := FastNoiseLite.new()
	noise.seed = 808
	noise.frequency = 0.042
	noise.fractal_octaves = 4
	var n_img := noise.get_seamless_image(SIZE, SIZE)

	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(SIZE * 0.5, SIZE * 0.5)
	var max_r := float(SIZE) * 0.48
	for y in range(SIZE):
		for x in range(SIZE):
			var d := Vector2(float(x), float(y)).distance_to(center) / max_r
			var radial := clampf(1.0 - d, 0.0, 1.0)
			radial = radial * radial * (3.0 - 2.0 * radial)
			var n := n_img.get_pixel(x, y).r
			var billow := clampf((radial * 1.25 - (1.0 - n) * 0.45), 0.0, 1.0)
			var shade := lerpf(0.84, 1.0, clampf(1.0 - float(y) / float(SIZE) + n * 0.2, 0.0, 1.0))
			img.set_pixel(x, y, Color(shade, shade * 0.99, shade * 0.96, billow * radial * 0.88))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func create_all() -> Dictionary:
	# 512x512 carved weathered Babylonian ashlar blocks (exterior)
	var ext_tex := _make_masonry_textures(
		512, 16, 8,
		[
			Color(0.69, 0.53, 0.35),
			Color(0.61, 0.45, 0.29),
			Color(0.55, 0.39, 0.25),
			Color(0.73, 0.58, 0.41),
			Color(0.50, 0.36, 0.23),
			Color(0.66, 0.49, 0.32),
		],
		Color(0.36, 0.27, 0.19),
		101,
		3.1
	)
	var ext_mat := StandardMaterial3D.new()
	ext_mat.albedo_texture = ext_tex.albedo
	ext_mat.normal_enabled = true
	ext_mat.normal_texture = ext_tex.normal
	ext_mat.normal_scale = 0.78
	ext_mat.roughness = 0.92
	ext_mat.metallic = 0.0
	ext_mat.metallic_specular = 0.14
	ext_mat.uv1_triplanar = true
	ext_mat.uv1_scale = Vector3(0.11, 0.11, 0.11)
	ext_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ext_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# 512x512 darker warm interior ashlar vaulting
	var int_tex := _make_masonry_textures(
		512, 12, 6,
		[
			Color(0.54, 0.40, 0.27),
			Color(0.47, 0.34, 0.22),
			Color(0.41, 0.29, 0.19),
			Color(0.59, 0.44, 0.30),
		],
		Color(0.28, 0.20, 0.13),
		202,
		2.8
	)
	var int_mat := StandardMaterial3D.new()
	int_mat.albedo_texture = int_tex.albedo
	int_mat.normal_enabled = true
	int_mat.normal_texture = int_tex.normal
	int_mat.normal_scale = 0.74
	int_mat.roughness = 0.93
	int_mat.metallic = 0.0
	int_mat.metallic_specular = 0.14
	int_mat.uv1_triplanar = true
	int_mat.uv1_scale = Vector3(0.13, 0.13, 0.13)
	int_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	int_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# 512x512 courtyard sandstone pavers
	var paver_tex := _make_masonry_textures(
		512, 8, 8,
		[
			Color(0.64, 0.52, 0.37),
			Color(0.57, 0.46, 0.32),
			Color(0.52, 0.41, 0.28),
			Color(0.68, 0.57, 0.42),
		],
		Color(0.38, 0.29, 0.20),
		404,
		2.5
	)
	var paver_mat := StandardMaterial3D.new()
	paver_mat.albedo_texture = paver_tex.albedo
	paver_mat.normal_enabled = true
	paver_mat.normal_texture = paver_tex.normal
	paver_mat.normal_scale = 0.62
	paver_mat.roughness = 0.91
	paver_mat.metallic = 0.0
	paver_mat.metallic_specular = 0.15
	paver_mat.uv1_triplanar = true
	paver_mat.uv1_scale = Vector3(0.16, 0.16, 0.16)
	paver_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paver_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# 256x256 charred / aged cedar wood
	var wood_tex := _make_cedar_wood_textures(256, 303)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_texture = wood_tex.albedo
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = wood_tex.normal
	wood_mat.normal_scale = 0.72
	wood_mat.roughness = 0.88
	wood_mat.metallic = 0.0
	wood_mat.metallic_specular = 0.16
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.24, 0.24, 0.24)
	wood_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wood_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# 512x512 wind-rippled desert sand terrain
	var terrain_tex := _make_sand_ripple_textures(512, 505)
	var terrain_mat := StandardMaterial3D.new()
	terrain_mat.vertex_color_use_as_albedo = true
	terrain_mat.albedo_texture = terrain_tex.albedo
	terrain_mat.normal_enabled = true
	terrain_mat.normal_texture = terrain_tex.normal
	terrain_mat.normal_scale = 0.68
	terrain_mat.roughness = 0.96
	terrain_mat.metallic = 0.0
	terrain_mat.metallic_specular = 0.13
	terrain_mat.uv1_scale = Vector3(34.0, 34.0, 1.0)
	terrain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	terrain_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# 256x256 weathered mudbrick adobe
	var adobe_tex := _make_noise_material_textures(
		256, 0.055, 4,
		Color(0.49, 0.37, 0.24),
		Color(0.68, 0.53, 0.37),
		707, 1.9
	)
	var adobe_mat := StandardMaterial3D.new()
	adobe_mat.albedo_texture = adobe_tex.albedo
	adobe_mat.normal_enabled = true
	adobe_mat.normal_texture = adobe_tex.normal
	adobe_mat.normal_scale = 0.65
	adobe_mat.roughness = 0.95
	adobe_mat.metallic_specular = 0.14
	adobe_mat.uv1_triplanar = true
	adobe_mat.uv1_scale = Vector3(0.18, 0.18, 0.18)
	adobe_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	adobe_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# Kiln-fired terracotta Babylonian brick
	var brick_mat := StandardMaterial3D.new()
	brick_mat.albedo_color = Color(0.66, 0.39, 0.24)
	brick_mat.albedo_texture = ext_tex.albedo
	brick_mat.normal_enabled = true
	brick_mat.normal_texture = ext_tex.normal
	brick_mat.normal_scale = 0.68
	brick_mat.roughness = 0.91
	brick_mat.metallic_specular = 0.15
	brick_mat.uv1_triplanar = true
	brick_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	brick_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	brick_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# Woven linen tent canvas
	var tent_mat := StandardMaterial3D.new()
	tent_mat.albedo_color = Color(0.73, 0.63, 0.48)
	tent_mat.roughness = 0.96
	tent_mat.metallic_specular = 0.08
	tent_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Shimmering turquoise-blue river water with procedural ripple normal map
	var water_noise := _make_noise_material_textures(
		256, 0.075, 4,
		Color(0.08, 0.28, 0.32),
		Color(0.22, 0.56, 0.60),
		909, 2.4
	)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.22, 0.52, 0.58, 0.92)
	water_mat.albedo_texture = water_noise.albedo
	water_mat.normal_enabled = true
	water_mat.normal_texture = water_noise.normal
	water_mat.normal_scale = 0.48
	water_mat.uv1_scale = Vector3(3.0, 5.0, 1.0)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.16
	water_mat.metallic = 0.22
	water_mat.metallic_specular = 0.48
	water_mat.emission_enabled = true
	water_mat.emission = Color(0.07, 0.20, 0.24)
	water_mat.emission_energy_multiplier = 0.26
	water_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	water_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.18, 0.31, 0.35, 0.86)
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.10
	puddle_mat.metallic = 0.28
	puddle_mat.metallic_specular = 0.45
	puddle_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# Aged patinated bronze with subtle normal micro-texture
	var bronze_tex := _make_noise_material_textures(
		256, 0.08, 3,
		Color(0.24, 0.19, 0.12),
		Color(0.56, 0.41, 0.22),
		606, 1.6
	)
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_texture = bronze_tex.albedo
	bronze_mat.normal_enabled = true
	bronze_mat.normal_texture = bronze_tex.normal
	bronze_mat.normal_scale = 0.38
	bronze_mat.roughness = 0.44
	bronze_mat.metallic = 0.62
	bronze_mat.metallic_specular = 0.46
	bronze_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	bronze_mat.cull_mode = BaseMaterial3D.CULL_BACK

	# Hand-thrown Mesopotamian terracotta ceramic
	var ceramic_mat := StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.70, 0.39, 0.23)
	ceramic_mat.roughness = 0.78
	ceramic_mat.metallic_specular = 0.20
	ceramic_mat.cull_mode = BaseMaterial3D.CULL_BACK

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
