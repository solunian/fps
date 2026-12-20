class_name ProceduralTextures
extends RefCounted

# Fast C++-accelerated procedural PBR textures & cached materials for GL Compatibility.
# Uses FastNoiseLite.get_seamless_image + Image.bump_map_to_normal_map + fill_rect
# so all map textures generate once in milliseconds and share single GPU material states.

const PRESET_NAMES: Array[String] = [
	"concrete_floor",
	"concrete_mid",
	"wall_plaster",
	"wall_plaster_arena",
	"wall_trim",
	"pillar",
	"deck_metal",
	"crate_wood",
	"crate_steel",
	"crate_att",
	"barrier_shader",
	"hazard_trim",
	"ascent_cobble",
	"ascent_stone_light",
	"ascent_stucco_cream",
	"ascent_stucco_warm",
	"ascent_terracotta",
	"ascent_slate_trim",
	"ascent_teal_accent",
	"ascent_wood_beam",
	"ascent_foliage",
	"dock_asphalt",
	"dock_container_teal",
	"dock_container_ochre",
]

static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func prewarm_all() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for preset: String in PRESET_NAMES:
		get_material(preset)
	get_contact_shadow_texture()
	get_site_decal_texture(Color(0.95, 0.30, 0.28))
	get_site_decal_texture(Color(0.24, 0.72, 0.96))

static func prewarm_preset(preset: String) -> Material:
	if DisplayServer.get_name() == "headless":
		return null
	return get_material(preset)

static func get_all_cached_materials() -> Array[Material]:
	var out: Array[Material] = []
	for v: Variant in _mat_cache.values():
		if v is Material:
			out.append(v as Material)
	return out

static func get_material(preset: String) -> Material:
	if _mat_cache.has(preset):
		return _mat_cache[preset] as Material
	var mat: Material
	if DisplayServer.get_name() == "headless":
		var plain: StandardMaterial3D = StandardMaterial3D.new()
		_mat_cache[preset] = plain
		return plain

	match preset:
		"concrete_floor":
			mat = _build_concrete_mat(Color(0.45, 0.46, 0.48), Color(0.32, 0.34, 0.37), 0.90, 0.02, 1.45, 101)
		"concrete_mid":
			mat = _build_concrete_mat(Color(0.34, 0.37, 0.42), Color(0.24, 0.27, 0.31), 0.88, 0.04, 1.6, 202)
		"wall_plaster":
			mat = _build_wall_panel_mat(Color(0.66, 0.61, 0.54), Color(0.50, 0.46, 0.40), 0.88, 303)
		"wall_plaster_arena":
			mat = _build_wall_panel_mat(Color(0.58, 0.61, 0.65), Color(0.44, 0.47, 0.51), 0.86, 404)
		"wall_trim":
			mat = _build_trim_steel_mat(Color(0.26, 0.31, 0.38), Color(0.17, 0.21, 0.26), 0.62, 0.30, 505)
		"pillar":
			mat = _build_pillar_mat(Color(0.29, 0.33, 0.39), Color(0.19, 0.22, 0.27), 606)
		"deck_metal":
			mat = _build_deck_mat(Color(0.28, 0.38, 0.47), Color(0.19, 0.26, 0.34), 707)
		"crate_wood":
			mat = _build_wood_crate_mat(Color(0.57, 0.43, 0.27), Color(0.38, 0.27, 0.16), 808)
		"crate_steel":
			mat = _build_container_mat(Color(0.24, 0.34, 0.43), Color(0.16, 0.23, 0.30), 909)
		"crate_att":
			mat = _build_cargo_mat(Color(0.64, 0.29, 0.20), Color(0.42, 0.18, 0.12), 1010)
		"barrier_shader":
			mat = _build_barrier_shader()
		"hazard_trim":
			mat = _build_hazard_mat()
		"ascent_cobble":
			mat = _build_cobble_mat(Color(0.68, 0.64, 0.56), Color(0.46, 0.43, 0.38), 0.90, 1111)
		"ascent_stone_light":
			mat = _build_concrete_mat(Color(0.76, 0.72, 0.64), Color(0.58, 0.54, 0.47), 0.88, 0.02, 1.35, 1212)
		"ascent_stucco_cream":
			mat = _build_stucco_mat(Color(0.84, 0.76, 0.63), Color(0.68, 0.58, 0.46), 0.90, 1313)
		"ascent_stucco_warm":
			mat = _build_stucco_mat(Color(0.80, 0.66, 0.50), Color(0.62, 0.49, 0.36), 0.90, 1414)
		"ascent_terracotta":
			mat = _build_tile_roof_mat(Color(0.72, 0.35, 0.22), Color(0.48, 0.22, 0.14), 1515)
		"ascent_slate_trim":
			mat = _build_trim_steel_mat(Color(0.28, 0.34, 0.40), Color(0.18, 0.22, 0.27), 0.68, 0.22, 1616)
		"ascent_teal_accent":
			mat = _build_wall_panel_mat(Color(0.22, 0.48, 0.50), Color(0.14, 0.33, 0.35), 0.76, 1717)
		"ascent_wood_beam":
			mat = _build_wood_crate_mat(Color(0.44, 0.30, 0.19), Color(0.26, 0.17, 0.11), 1818)
		"ascent_foliage":
			mat = _build_concrete_mat(Color(0.25, 0.44, 0.26), Color(0.16, 0.30, 0.17), 0.92, 0.0, 2.1, 1919)
		"dock_asphalt":
			mat = _build_concrete_mat(Color(0.32, 0.34, 0.38), Color(0.22, 0.24, 0.28), 0.92, 0.02, 1.5, 2020)
		"dock_container_teal":
			mat = _build_container_mat(Color(0.19, 0.44, 0.48), Color(0.12, 0.29, 0.33), 2121)
		"dock_container_ochre":
			mat = _build_container_mat(Color(0.76, 0.55, 0.22), Color(0.52, 0.36, 0.13), 2222)
		_:
			var fallback: StandardMaterial3D = StandardMaterial3D.new()
			fallback.roughness = 0.85
			mat = fallback

	_mat_cache[preset] = mat
	return mat

static func get_contact_shadow_texture() -> ImageTexture:
	if _tex_cache.has("contact_shadow"):
		return _tex_cache["contact_shadow"] as ImageTexture
	var sz: int = 64
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sz * sz * 4)
	var c: float = (float(sz) - 1.0) * 0.5
	var idx: int = 0
	for y: int in range(sz):
		var dy: float = (float(y) - c) / c
		var dy2: float = dy * dy
		for x: int in range(sz):
			var dx: float = (float(x) - c) / c
			var d: float = sqrt(dx * dx + dy2)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * 0.52
			bytes[idx] = 5
			bytes[idx + 1] = 10
			bytes[idx + 2] = 20
			bytes[idx + 3] = int(a * 255.0)
			idx += 4
	var img: Image = Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache["contact_shadow"] = tex
	return tex

static func get_site_decal_texture(color: Color) -> ImageTexture:
	var key: String = "site_decal_%s" % color.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(color.r, color.g, color.b, 0.08))
	var solid: Color = Color(color.r, color.g, color.b, 0.78)
	var mid: Color = Color(color.r, color.g, color.b, 0.42)
	var bw: int = 10
	img.fill_rect(Rect2i(0, 0, sz, bw), solid)
	img.fill_rect(Rect2i(0, sz - bw, sz, bw), solid)
	img.fill_rect(Rect2i(0, 0, bw, sz), solid)
	img.fill_rect(Rect2i(sz - bw, 0, bw, sz), solid)
	var cl: int = 44
	var cb: int = 16
	img.fill_rect(Rect2i(0, 0, cl, cb), solid)
	img.fill_rect(Rect2i(0, 0, cb, cl), solid)
	img.fill_rect(Rect2i(sz - cl, 0, cl, cb), solid)
	img.fill_rect(Rect2i(sz - cb, 0, cb, cl), solid)
	img.fill_rect(Rect2i(0, sz - cb, cl, cb), solid)
	img.fill_rect(Rect2i(0, sz - cl, cb, cl), solid)
	img.fill_rect(Rect2i(sz - cl, sz - cb, cl, cb), solid)
	img.fill_rect(Rect2i(sz - cb, sz - cl, cb, cl), solid)
	var pad: int = 24
	for i: int in range(pad, sz - pad, 20):
		var seg: int = mini(10, sz - pad - i)
		img.fill_rect(Rect2i(i, pad, seg, 4), mid)
		img.fill_rect(Rect2i(i, sz - pad - 4, seg, 4), mid)
		img.fill_rect(Rect2i(pad, i, 4, seg), mid)
		img.fill_rect(Rect2i(sz - pad - 4, i, 4, seg), mid)
	for d: int in range(0, 36, 12):
		for k: int in range(4):
			img.fill_rect(Rect2i(14 + d + k, 14 + k, 4, 4), mid)
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func _make_noise_img(size: int, seed_val: int, freq: float, octaves: int = 3) -> Image:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = octaves
	var img: Image = noise.get_seamless_image(size, size, false, false, 0.12)
	if img == null:
		img = Image.create(size, size, false, Image.FORMAT_L8)
		img.fill(Color(0.5, 0.5, 0.5))
	return img

static func _make_noise_pair(sz: int, seed_val: int, freq: float, octaves: int, base_col: Color, sr: float, sg: float, sb: float, h_base: float, h_scale: float) -> Array[Image]:
	var half: int = maxi(16, sz >> 1)
	var n: Image = _make_noise_img(half, seed_val, freq * 2.0, octaves)
	var nb: PackedByteArray = n.get_data()
	var count: int = half * half
	var alb_b: PackedByteArray = PackedByteArray()
	alb_b.resize(count * 4)
	var hgt_b: PackedByteArray = PackedByteArray()
	hgt_b.resize(count)
	var br: float = base_col.r
	var bg: float = base_col.g
	var bb: float = base_col.b
	var inv255: float = 1.0 / 255.0
	for i: int in range(count):
		var nv: float = float(nb[i]) * inv255
		var centered: float = nv - 0.5
		var o: int = i << 2
		alb_b[o] = int(clampf(br + centered * sr, 0.0, 1.0) * 255.0)
		alb_b[o + 1] = int(clampf(bg + centered * sg, 0.0, 1.0) * 255.0)
		alb_b[o + 2] = int(clampf(bb + centered * sb, 0.0, 1.0) * 255.0)
		alb_b[o + 3] = 255
		hgt_b[i] = int(clampf(h_base + nv * h_scale, 0.0, 1.0) * 255.0)
	var alb: Image = Image.create_from_data(half, half, false, Image.FORMAT_RGBA8, alb_b)
	var hgt: Image = Image.create_from_data(half, half, false, Image.FORMAT_L8, hgt_b)
	if half != sz:
		alb.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
		hgt.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
	return [alb, hgt]

static func _finalize_pbr(albedo_img: Image, height_img: Image, rough_val: float, metallic_val: float, bump_strength: float) -> StandardMaterial3D:
	albedo_img.generate_mipmaps()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo_img)
	mat.roughness = rough_val
	mat.metallic = metallic_val
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if height_img != null:
		var normal_img: Image = height_img.duplicate() as Image
		normal_img.bump_map_to_normal_map(bump_strength)
		normal_img.generate_mipmaps()
		mat.normal_enabled = true
		mat.normal_scale = 0.85
		mat.normal_texture = ImageTexture.create_from_image(normal_img)
	return mat

static func _build_concrete_mat(base_col: Color, seam_col: Color, rough_v: float, metal_v: float, bump_s: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_noise_pair(sz, seed_val, 0.045, 3, base_col, 0.09, 0.09, 0.081, 0.68, 0.20)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	var shade: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	shade.fill(Color(0.0, 0.0, 0.0, 0.045))
	alb.blend_rect(shade, Rect2i(0, 0, 128, 128), Vector2i(0, 0))
	alb.blend_rect(shade, Rect2i(0, 0, 128, 128), Vector2i(128, 128))

	for pos: int in [0, 128]:
		alb.fill_rect(Rect2i(pos, 0, 3, sz), seam_col)
		alb.fill_rect(Rect2i(0, pos, sz, 3), seam_col)
		hgt.fill_rect(Rect2i(pos, 0, 3, sz), Color(0.2, 0.2, 0.2))
		hgt.fill_rect(Rect2i(0, pos, sz, 3), Color(0.2, 0.2, 0.2))

	var hi: Color = Color(minf(1.0, base_col.r + 0.05), minf(1.0, base_col.g + 0.05), minf(1.0, base_col.b + 0.05))
	for pos: int in [3, 131]:
		alb.fill_rect(Rect2i(pos, 0, 2, sz), hi)
		alb.fill_rect(Rect2i(0, pos, sz, 2), hi)

	return _finalize_pbr(alb, hgt, rough_v, metal_v, bump_s)

static func _build_wall_panel_mat(base_col: Color, seam_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_noise_pair(sz, seed_val, 0.035, 3, base_col, 0.065, 0.06175, 0.05525, 0.72, 0.16)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	for py: int in [0, 128]:
		alb.fill_rect(Rect2i(0, py, sz, 3), seam_col)
		hgt.fill_rect(Rect2i(0, py, sz, 3), Color(0.18, 0.18, 0.18))
	for px: int in [0, 128]:
		alb.fill_rect(Rect2i(px, 0, 2, sz), seam_col)
		hgt.fill_rect(Rect2i(px, 0, 2, sz), Color(0.24, 0.24, 0.24))

	var lower: Image = Image.create(sz, 16, false, Image.FORMAT_RGBA8)
	lower.fill(Color(0.0, 0.0, 0.0, 0.055))
	alb.blend_rect(lower, Rect2i(0, 0, sz, 16), Vector2i(0, 112))
	alb.blend_rect(lower, Rect2i(0, 0, sz, 16), Vector2i(0, 240))

	var dot_col: Color = seam_col.darkened(0.22)
	for py: int in [20, 108, 148, 236]:
		for px: int in [20, 108, 148, 236]:
			alb.fill_rect(Rect2i(px, py, 5, 5), dot_col)
			hgt.fill_rect(Rect2i(px, py, 5, 5), Color(0.1, 0.1, 0.1))

	return _finalize_pbr(alb, hgt, rough_v, 0.02, 1.35)

static func _build_trim_steel_mat(base_col: Color, dark_col: Color, rough_v: float, metal_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.08, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.7, 0.7, 0.7))

	for y: int in range(0, sz, 2):
		var s: float = (n.get_pixel(0, y).r - 0.5) * 0.06
		alb.fill_rect(Rect2i(0, y, sz, 2), Color(base_col.r + s, base_col.g + s, base_col.b + s))

	for y: int in [0, 64]:
		alb.fill_rect(Rect2i(0, y, sz, 4), dark_col)
		hgt.fill_rect(Rect2i(0, y, sz, 4), Color(0.15, 0.15, 0.15))
		alb.fill_rect(Rect2i(0, y + 4, sz, 2), base_col.lightened(0.12))
	for px: int in [12, 56, 72, 116]:
		for py: int in [10, 52, 74, 116]:
			alb.fill_rect(Rect2i(px, py, 3, 3), dark_col.darkened(0.15))
			hgt.fill_rect(Rect2i(px, py, 3, 3), Color(0.95, 0.95, 0.95))

	return _finalize_pbr(alb, hgt, rough_v, metal_v, 1.8)

static func _build_pillar_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var pair: Array[Image] = _make_noise_pair(sz, seed_val, 0.06, 2, base_col, 0.07, 0.07, 0.07, 0.70, 0.0)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]
	for y: int in [0, 42, 85]:
		alb.fill_rect(Rect2i(0, y, sz, 4), dark_col)
		hgt.fill_rect(Rect2i(0, y, sz, 4), Color(0.15, 0.15, 0.15))
		alb.fill_rect(Rect2i(0, y + 4, sz, 2), base_col.lightened(0.10))
	return _finalize_pbr(alb, hgt, 0.72, 0.18, 1.5)

static func _build_deck_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.07, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.55, 0.55, 0.55))

	for y: int in range(0, sz, 4):
		for x: int in range(0, sz, 4):
			var s: float = (n.get_pixel(x, y).r - 0.5) * 0.05
			alb.fill_rect(Rect2i(x, y, 4, 4), Color(base_col.r + s, base_col.g + s, base_col.b + s))

	var bump_c: Color = base_col.lightened(0.10)
	for y: int in range(6, sz, 16):
		for x: int in range(6, sz, 16):
			var ox: int = x if (y / 16) % 2 == 0 else (x + 8) % sz
			alb.fill_rect(Rect2i(ox, y, 6, 3), bump_c)
			hgt.fill_rect(Rect2i(ox, y, 6, 3), Color(0.95, 0.95, 0.95))
	alb.fill_rect(Rect2i(0, 0, sz, 3), dark_col)
	alb.fill_rect(Rect2i(0, 0, 3, sz), dark_col)
	hgt.fill_rect(Rect2i(0, 0, sz, 3), Color(0.1, 0.1, 0.1))
	hgt.fill_rect(Rect2i(0, 0, 3, sz), Color(0.1, 0.1, 0.1))

	return _finalize_pbr(alb, hgt, 0.62, 0.28, 1.9)

static func _build_wood_crate_mat(light_wood: Color, dark_wood: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.04, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(light_wood.darkened(0.06))
	hgt.fill(Color(0.45, 0.45, 0.45))

	for py: int in range(0, sz, 32):
		var tone: float = (float((py / 32) % 3) - 1.0) * 0.035
		for x: int in range(0, sz, 4):
			var grain: float = (n.get_pixel(x, py).r - 0.5) * 0.08 + tone
			alb.fill_rect(Rect2i(x, py, 4, 29), Color(
				clampf(light_wood.r + grain, 0.0, 1.0),
				clampf(light_wood.g + grain * 0.85, 0.0, 1.0),
				clampf(light_wood.b + grain * 0.7, 0.0, 1.0)
			))
		alb.fill_rect(Rect2i(0, py + 29, sz, 3), dark_wood.darkened(0.25))
		hgt.fill_rect(Rect2i(0, py + 29, sz, 3), Color(0.12, 0.12, 0.12))

	for i: int in range(sz):
		var bw: int = 22
		var px: int = clampi(i - bw / 2, 0, sz - 1)
		var rw: int = mini(bw, sz - px)
		alb.fill_rect(Rect2i(px, px, rw, 4), light_wood.lightened(0.06))
		hgt.fill_rect(Rect2i(px, px, rw, 4), Color(0.82, 0.82, 0.82))

	var fw: int = 24
	var frame_c: Color = light_wood.lightened(0.08)
	alb.fill_rect(Rect2i(0, 0, sz, fw), frame_c)
	alb.fill_rect(Rect2i(0, sz - fw, sz, fw), frame_c)
	alb.fill_rect(Rect2i(0, 0, fw, sz), frame_c)
	alb.fill_rect(Rect2i(sz - fw, 0, fw, sz), frame_c)
	hgt.fill_rect(Rect2i(0, 0, sz, fw), Color(0.92, 0.92, 0.92))
	hgt.fill_rect(Rect2i(0, sz - fw, sz, fw), Color(0.92, 0.92, 0.92))
	hgt.fill_rect(Rect2i(0, 0, fw, sz), Color(0.92, 0.92, 0.92))
	hgt.fill_rect(Rect2i(sz - fw, 0, fw, sz), Color(0.92, 0.92, 0.92))

	alb.fill_rect(Rect2i(fw, fw, sz - fw * 2, 4), dark_wood)
	alb.fill_rect(Rect2i(fw, sz - fw - 4, sz - fw * 2, 4), dark_wood)
	alb.fill_rect(Rect2i(fw, fw, 4, sz - fw * 2), dark_wood)
	alb.fill_rect(Rect2i(sz - fw - 4, fw, 4, sz - fw * 2), dark_wood)

	var steel: Color = Color(0.22, 0.24, 0.28)
	for cx: int in [0, sz - 18]:
		for cy: int in [0, sz - 18]:
			alb.fill_rect(Rect2i(cx, cy, 18, 18), steel)
			hgt.fill_rect(Rect2i(cx, cy, 18, 18), Color(1.0, 1.0, 1.0))

	return _finalize_pbr(alb, hgt, 0.78, 0.06, 2.2)

static func _build_container_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.05, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.5, 0.5, 0.5))

	var rib_w: int = 16
	for x: int in range(0, sz, rib_w):
		alb.fill_rect(Rect2i(x, 0, 7, sz), base_col.lightened(0.08))
		alb.fill_rect(Rect2i(x + 7, 0, 3, sz), base_col)
		alb.fill_rect(Rect2i(x + 10, 0, 6, sz), dark_col)
		hgt.fill_rect(Rect2i(x, 0, 7, sz), Color(0.92, 0.92, 0.92))
		hgt.fill_rect(Rect2i(x + 7, 0, 3, sz), Color(0.52, 0.52, 0.52))
		hgt.fill_rect(Rect2i(x + 10, 0, 6, sz), Color(0.18, 0.18, 0.18))

	for y: int in range(0, sz, 4):
		if n.get_pixel(y, y).r > 0.65:
			var wash: Image = Image.create(sz, 4, false, Image.FORMAT_RGBA8)
			wash.fill(Color(0.05, 0.07, 0.09, 0.08))
			alb.blend_rect(wash, Rect2i(0, 0, sz, 4), Vector2i(0, y))

	alb.fill_rect(Rect2i(0, 0, sz, 18), dark_col.darkened(0.12))
	alb.fill_rect(Rect2i(0, sz - 18, sz, 18), dark_col.darkened(0.12))
	hgt.fill_rect(Rect2i(0, 0, sz, 18), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(0, sz - 18, sz, 18), Color(0.98, 0.98, 0.98))
	alb.fill_rect(Rect2i(0, 24, sz, 8), Color(0.86, 0.89, 0.92))

	return _finalize_pbr(alb, hgt, 0.56, 0.36, 2.8)

static func _build_cargo_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.06, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.60, 0.60, 0.60))

	for y: int in range(0, sz, 4):
		for x: int in range(0, sz, 4):
			var s: float = (n.get_pixel(x, y).r - 0.5) * 0.07
			alb.fill_rect(Rect2i(x, y, 4, 4), Color(
				clampf(base_col.r + s, 0.0, 1.0),
				clampf(base_col.g + s * 0.8, 0.0, 1.0),
				clampf(base_col.b + s * 0.7, 0.0, 1.0)
			))

	var frame: Color = Color(0.20, 0.22, 0.25)
	var fw: int = 16
	alb.fill_rect(Rect2i(0, 0, sz, fw), frame)
	alb.fill_rect(Rect2i(0, sz - fw, sz, fw), frame)
	alb.fill_rect(Rect2i(0, 0, fw, sz), frame)
	alb.fill_rect(Rect2i(sz - fw, 0, fw, sz), frame)
	alb.fill_rect(Rect2i(0, sz / 2 - 6, sz, 12), dark_col)
	hgt.fill_rect(Rect2i(0, 0, sz, fw), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(0, sz - fw, sz, fw), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(0, 0, fw, sz), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(sz - fw, 0, fw, sz), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(0, sz / 2 - 6, sz, 12), Color(0.22, 0.22, 0.22))

	alb.fill_rect(Rect2i(32, 34, 64, 14), Color(0.95, 0.90, 0.78))
	alb.fill_rect(Rect2i(104, 34, 18, 14), Color(0.98, 0.76, 0.24))

	return _finalize_pbr(alb, hgt, 0.58, 0.22, 2.0)

static func _build_hazard_mat() -> StandardMaterial3D:
	var sz: int = 128
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sz * sz * 4)
	var idx: int = 0
	for y: int in range(sz):
		for x: int in range(sz):
			if ((x + y) >> 4) & 1 == 0:
				bytes[idx] = 235
				bytes[idx + 1] = 173
				bytes[idx + 2] = 41
				bytes[idx + 3] = 255
			else:
				bytes[idx] = 46
				bytes[idx + 1] = 51
				bytes[idx + 2] = 61
				bytes[idx + 3] = 255
			idx += 4
	var img: Image = Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	img.generate_mipmaps()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.70
	m.metallic = 0.15
	return m

static func _build_barrier_shader() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 base_color : source_color = vec4(0.16, 0.72, 0.96, 0.28);
uniform vec4 stripe_color : source_color = vec4(0.55, 0.92, 1.0, 0.55);
void fragment() {
	vec2 uv = UV * vec2(8.0, 3.0);
	float stripe = step(0.52, fract((uv.x + uv.y) * 1.15 - TIME * 0.18));
	float grid = max(smoothstep(0.92, 1.0, fract(uv.x * 2.0)), smoothstep(0.92, 1.0, fract(uv.y * 2.0)));
	float edge = smoothstep(0.42, 0.5, abs(UV.y - 0.5));
	float a = base_color.a + stripe * 0.08 + grid * 0.10 + edge * 0.28;
	vec3 col = mix(base_color.rgb, stripe_color.rgb, stripe * 0.45 + grid * 0.5 + edge * 0.65);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.72);
}
"""
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	return sm

static func _build_cobble_mat(base_col: Color, mortar_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.055, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(mortar_col)
	hgt.fill(Color(0.22, 0.22, 0.22))

	var rows: int = 8
	var cols: int = 4
	var rh: int = sz / rows
	var cw: int = sz / cols
	var gap: int = 3
	for r: int in range(rows):
		var offset: int = (cw / 2) if (r % 2 == 1) else 0
		for c: int in range(cols + 1):
			var bx: int = c * cw - offset
			var by: int = r * rh
			var sx: int = clampi(bx + gap, 0, sz)
			var sy: int = clampi(by + gap, 0, sz)
			var ex: int = clampi(bx + cw - gap, 0, sz)
			var ey: int = clampi(by + rh - gap, 0, sz)
			if ex <= sx or ey <= sy:
				continue
			var nv: float = n.get_pixel(clampi(sx, 0, sz - 1), clampi(sy, 0, sz - 1)).r
			var shift: float = (nv - 0.5) * 0.14
			var col: Color = Color(
				clampf(base_col.r + shift, 0.0, 1.0),
				clampf(base_col.g + shift * 0.94, 0.0, 1.0),
				clampf(base_col.b + shift * 0.82, 0.0, 1.0)
			)
			alb.fill_rect(Rect2i(sx, sy, ex - sx, ey - sy), col)
			var hv: float = clampf(0.68 + nv * 0.22, 0.0, 1.0)
			hgt.fill_rect(Rect2i(sx, sy, ex - sx, ey - sy), Color(hv, hv, hv))
			# Top highlight bevel
			alb.fill_rect(Rect2i(sx, sy, ex - sx, 2), col.lightened(0.08))

	return _finalize_pbr(alb, hgt, rough_v, 0.01, 1.9)

static func _build_stucco_mat(base_col: Color, seam_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_noise_pair(sz, seed_val, 0.045, 3, base_col, 0.09, 0.0828, 0.0702, 0.62, 0.26)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	# Subtle Italian stone dado bands
	for py: int in [0, 128]:
		alb.fill_rect(Rect2i(0, py, sz, 3), seam_col)
		hgt.fill_rect(Rect2i(0, py, sz, 3), Color(0.25, 0.25, 0.25))
	var base_band: Image = Image.create(sz, 28, false, Image.FORMAT_RGBA8)
	base_band.fill(Color(seam_col.r * 0.9, seam_col.g * 0.85, seam_col.b * 0.78, 0.22))
	alb.blend_rect(base_band, Rect2i(0, 0, sz, 28), Vector2i(0, sz - 28))

	return _finalize_pbr(alb, hgt, rough_v, 0.0, 1.45)

static func _build_tile_roof_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.06, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.5, 0.5, 0.5))

	var tile_w: int = 16
	for x: int in range(0, sz, tile_w):
		var nv: float = n.get_pixel(x, 0).r
		var shift: float = (nv - 0.5) * 0.08
		var c: Color = Color(
			clampf(base_col.r + shift, 0.0, 1.0),
			clampf(base_col.g + shift * 0.7, 0.0, 1.0),
			clampf(base_col.b + shift * 0.5, 0.0, 1.0)
		)
		alb.fill_rect(Rect2i(x, 0, 8, sz), c.lightened(0.08))
		alb.fill_rect(Rect2i(x + 8, 0, 4, sz), c)
		alb.fill_rect(Rect2i(x + 12, 0, 4, sz), dark_col)
		hgt.fill_rect(Rect2i(x, 0, 8, sz), Color(0.92, 0.92, 0.92))
		hgt.fill_rect(Rect2i(x + 8, 0, 4, sz), Color(0.55, 0.55, 0.55))
		hgt.fill_rect(Rect2i(x + 12, 0, 4, sz), Color(0.18, 0.18, 0.18))

	for y: int in range(0, sz, 32):
		alb.fill_rect(Rect2i(0, y, sz, 3), dark_col.darkened(0.18))
		hgt.fill_rect(Rect2i(0, y, sz, 3), Color(0.10, 0.10, 0.10))

	return _finalize_pbr(alb, hgt, 0.80, 0.02, 2.2)
