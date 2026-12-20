class_name ProceduralTextures
extends RefCounted

# Fast C++-accelerated procedural PBR textures & cached materials for GL Compatibility.
# Generates seamless albedo + normal + subtle roughness variation maps once and shares
# single GPU material states across all geometry for crisp visuals and low draw-call cost.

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
			mat = _build_concrete_mat(Color(0.34, 0.36, 0.40), Color(0.22, 0.24, 0.28), 0.90, 0.02, 1.25, 101)
		"concrete_mid":
			mat = _build_concrete_mat(Color(0.25, 0.29, 0.34), Color(0.16, 0.20, 0.25), 0.86, 0.04, 1.35, 202)
		"wall_plaster":
			mat = _build_wall_panel_mat(Color(0.49, 0.46, 0.41), Color(0.35, 0.33, 0.30), 0.88, 303)
		"wall_plaster_arena":
			mat = _build_wall_panel_mat(Color(0.41, 0.45, 0.50), Color(0.30, 0.33, 0.38), 0.87, 404)
		"wall_trim":
			mat = _build_trim_steel_mat(Color(0.22, 0.27, 0.33), Color(0.13, 0.17, 0.22), 0.56, 0.34, 505)
		"pillar":
			mat = _build_pillar_mat(Color(0.26, 0.30, 0.36), Color(0.16, 0.19, 0.24), 606)
		"deck_metal":
			mat = _build_deck_mat(Color(0.25, 0.34, 0.43), Color(0.15, 0.22, 0.29), 707)
		"crate_wood":
			mat = _build_wood_crate_mat(Color(0.55, 0.40, 0.25), Color(0.33, 0.23, 0.14), 808)
		"crate_steel":
			mat = _build_container_mat(Color(0.22, 0.33, 0.42), Color(0.14, 0.22, 0.29), 909)
		"crate_att":
			mat = _build_cargo_mat(Color(0.59, 0.27, 0.19), Color(0.37, 0.16, 0.11), 1010)
		"barrier_shader":
			mat = _build_barrier_shader()
		"hazard_trim":
			mat = _build_hazard_mat()
		"ascent_cobble":
			mat = _build_cobble_mat(Color(0.60, 0.56, 0.49), Color(0.39, 0.36, 0.31), 0.90, 1111)
		"ascent_stone_light":
			mat = _build_concrete_mat(Color(0.66, 0.62, 0.55), Color(0.49, 0.45, 0.39), 0.87, 0.02, 1.20, 1212)
		"ascent_stucco_cream":
			mat = _build_stucco_mat(Color(0.74, 0.67, 0.56), Color(0.57, 0.49, 0.40), 0.90, 1313)
		"ascent_stucco_warm":
			mat = _build_stucco_mat(Color(0.70, 0.57, 0.44), Color(0.52, 0.41, 0.31), 0.90, 1414)
		"ascent_terracotta":
			mat = _build_tile_roof_mat(Color(0.67, 0.32, 0.20), Color(0.41, 0.18, 0.11), 1515)
		"ascent_slate_trim":
			mat = _build_trim_steel_mat(Color(0.24, 0.29, 0.35), Color(0.14, 0.18, 0.23), 0.64, 0.26, 1616)
		"ascent_teal_accent":
			mat = _build_wall_panel_mat(Color(0.19, 0.43, 0.46), Color(0.12, 0.28, 0.31), 0.74, 1717)
		"ascent_wood_beam":
			mat = _build_wood_beam_mat(Color(0.41, 0.27, 0.17), Color(0.23, 0.14, 0.08), 1818)
		"ascent_foliage":
			mat = _build_foliage_mat(Color(0.23, 0.42, 0.23), Color(0.12, 0.25, 0.14), 1919)
		"dock_asphalt":
			mat = _build_asphalt_mat(Color(0.26, 0.29, 0.33), Color(0.17, 0.19, 0.23), 2020)
		"dock_container_teal":
			mat = _build_container_mat(Color(0.16, 0.41, 0.46), Color(0.10, 0.27, 0.31), 2121)
		"dock_container_ochre":
			mat = _build_container_mat(Color(0.70, 0.50, 0.20), Color(0.46, 0.31, 0.11), 2222)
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
			var r2: float = dx * dx + dy2
			# Smooth Gaussian falloff for soft natural grounding
			var a: float = exp(-r2 * 4.2) * clampf(1.0 - sqrt(r2), 0.0, 1.0) * 0.58
			bytes[idx] = 6
			bytes[idx + 1] = 10
			bytes[idx + 2] = 18
			bytes[idx + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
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
	img.fill(Color(color.r, color.g, color.b, 0.055))
	var solid: Color = Color(color.r, color.g, color.b, 0.72)
	var mid: Color = Color(color.r, color.g, color.b, 0.34)
	var subtle: Color = Color(color.r, color.g, color.b, 0.16)

	# Outer crisp painted border
	var bw: int = 7
	img.fill_rect(Rect2i(0, 0, sz, bw), solid)
	img.fill_rect(Rect2i(0, sz - bw, sz, bw), solid)
	img.fill_rect(Rect2i(0, 0, bw, sz), solid)
	img.fill_rect(Rect2i(sz - bw, 0, bw, sz), solid)

	# Bold tactical corner L-brackets
	var cl: int = 40
	var cb: int = 12
	img.fill_rect(Rect2i(0, 0, cl, cb), solid)
	img.fill_rect(Rect2i(0, 0, cb, cl), solid)
	img.fill_rect(Rect2i(sz - cl, 0, cl, cb), solid)
	img.fill_rect(Rect2i(sz - cb, 0, cb, cl), solid)
	img.fill_rect(Rect2i(0, sz - cb, cl, cb), solid)
	img.fill_rect(Rect2i(0, sz - cl, cb, cl), solid)
	img.fill_rect(Rect2i(sz - cl, sz - cb, cl, cb), solid)
	img.fill_rect(Rect2i(sz - cb, sz - cl, cb, cl), solid)

	# Crisp dashed inner boundary guide
	var pad: int = 20
	for i: int in range(pad, sz - pad, 18):
		var seg: int = mini(9, sz - pad - i)
		img.fill_rect(Rect2i(i, pad, seg, 3), mid)
		img.fill_rect(Rect2i(i, sz - pad - 3, seg, 3), mid)
		img.fill_rect(Rect2i(pad, i, 3, seg), mid)
		img.fill_rect(Rect2i(sz - pad - 3, i, 3, seg), mid)

	# Subtle inner zone crosshair ticks at edges + fine center cross
	var hc: int = sz >> 1
	img.fill_rect(Rect2i(hc - 18, hc - 2, 36, 4), subtle)
	img.fill_rect(Rect2i(hc - 2, hc - 18, 4, 36), subtle)
	for side_off: int in [12, sz - 24]:
		img.fill_rect(Rect2i(hc - 10, side_off, 20, 4), mid)
		img.fill_rect(Rect2i(side_off, hc - 10, 4, 20), mid)

	# Gentle scuff breakup so paint looks grounded on concrete/stone
	var n: Image = _make_noise_img(sz, 9101 + int(color.r * 100.0), 0.09, 2)
	var nb: PackedByteArray = n.get_data()
	var data: PackedByteArray = img.get_data()
	for i: int in range(sz * sz):
		var o: int = i << 2
		var a: int = data[o + 3]
		if a > 0:
			var wear: float = lerpf(0.84, 1.0, float(nb[i]) / 255.0)
			data[o + 3] = int(clampf(float(a) * wear, 0.0, 255.0))
	img = Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, data)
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
	var img: Image = noise.get_seamless_image(size, size, false, false, 0.14)
	if img == null:
		img = Image.create(size, size, false, Image.FORMAT_L8)
		img.fill(Color(0.5, 0.5, 0.5))
	return img

static func _make_dual_noise_pair(
	sz: int,
	seed_val: int,
	macro_freq: float,
	fine_freq: float,
	base_col: Color,
	sr: float,
	sg: float,
	sb: float,
	h_base: float,
	h_scale: float,
	fine_mix: float = 0.34
) -> Array[Image]:
	var half: int = maxi(16, sz >> 1)
	var n_macro: Image = _make_noise_img(half, seed_val, macro_freq * 2.0, 3)
	var n_fine: Image = _make_noise_img(sz, seed_val + 413, fine_freq, 2)
	if half != sz:
		n_macro.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
	var mb: PackedByteArray = n_macro.get_data()
	var fb: PackedByteArray = n_fine.get_data()
	var count: int = sz * sz
	var alb_b: PackedByteArray = PackedByteArray()
	alb_b.resize(count * 4)
	var hgt_b: PackedByteArray = PackedByteArray()
	hgt_b.resize(count)
	var br: float = base_col.r
	var bg: float = base_col.g
	var bb: float = base_col.b
	var inv255: float = 1.0 / 255.0
	var macro_mix: float = 1.0 - fine_mix
	for i: int in range(count):
		var nv: float = float(mb[i]) * inv255 * macro_mix + float(fb[i]) * inv255 * fine_mix
		var centered: float = nv - 0.5
		var o: int = i << 2
		alb_b[o] = int(clampf(br + centered * sr, 0.0, 1.0) * 255.0)
		alb_b[o + 1] = int(clampf(bg + centered * sg, 0.0, 1.0) * 255.0)
		alb_b[o + 2] = int(clampf(bb + centered * sb, 0.0, 1.0) * 255.0)
		alb_b[o + 3] = 255
		hgt_b[i] = int(clampf(h_base + nv * h_scale, 0.0, 1.0) * 255.0)
	return [
		Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, alb_b),
		Image.create_from_data(sz, sz, false, Image.FORMAT_L8, hgt_b),
	]

static func _finalize_pbr(
	albedo_img: Image,
	height_img: Image,
	rough_val: float,
	metallic_val: float,
	bump_strength: float,
	rough_img: Image = null
) -> StandardMaterial3D:
	albedo_img.generate_mipmaps()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo_img)
	mat.roughness = rough_val
	mat.metallic = metallic_val
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if rough_img != null:
		rough_img.generate_mipmaps()
		mat.roughness_texture = ImageTexture.create_from_image(rough_img)
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if height_img != null:
		var normal_img: Image = height_img.duplicate() as Image
		normal_img.bump_map_to_normal_map(bump_strength)
		normal_img.generate_mipmaps()
		mat.normal_enabled = true
		mat.normal_scale = 0.78
		mat.normal_texture = ImageTexture.create_from_image(normal_img)
	return mat

static func _build_rough_from_height(hgt: Image, min_r: float, max_r: float, invert: bool = true) -> Image:
	var w: int = hgt.get_width()
	var h: int = hgt.get_height()
	var src: PackedByteArray = hgt.get_data()
	var out: PackedByteArray = PackedByteArray()
	out.resize(w * h)
	var inv255: float = 1.0 / 255.0
	for i: int in range(w * h):
		var t: float = float(src[i]) * inv255
		if invert:
			t = 1.0 - t
		out[i] = int(clampf(lerpf(min_r, max_r, t), 0.0, 1.0) * 255.0)
	return Image.create_from_data(w, h, false, Image.FORMAT_L8, out)

static func _blend_rect_alpha(dst: Image, rect: Rect2i, col: Color) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var stamp: Image = Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	stamp.fill(col)
	dst.blend_rect(stamp, Rect2i(0, 0, rect.size.x, rect.size.y), rect.position)

static func _build_concrete_mat(base_col: Color, seam_col: Color, rough_v: float, metal_v: float, bump_s: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.032, 0.095, base_col, 0.075, 0.074, 0.068, 0.68, 0.16, 0.30)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	# Very subtle slab-to-slab tonal shift (reads naturally without checkerboard harshness)
	_blend_rect_alpha(alb, Rect2i(0, 0, 128, 128), Color(0.0, 0.0, 0.0, 0.022))
	_blend_rect_alpha(alb, Rect2i(128, 128, 128, 128), Color(1.0, 0.99, 0.96, 0.018))

	# Clean expansion joints with soft feathered edge and subtle highlight chamfer
	var hi: Color = base_col.lightened(0.065)
	for pos: int in [0, 128]:
		_blend_rect_alpha(alb, Rect2i((pos + 253) % sz, 0, 3, sz), Color(0.0, 0.0, 0.0, 0.06))
		_blend_rect_alpha(alb, Rect2i(0, (pos + 253) % sz, sz, 3), Color(0.0, 0.0, 0.0, 0.06))
		alb.fill_rect(Rect2i(pos, 0, 2, sz), seam_col)
		alb.fill_rect(Rect2i(0, pos, sz, 2), seam_col)
		hgt.fill_rect(Rect2i(pos, 0, 2, sz), Color(0.18, 0.18, 0.18))
		hgt.fill_rect(Rect2i(0, pos, sz, 2), Color(0.18, 0.18, 0.18))
		alb.fill_rect(Rect2i(pos + 2, 0, 1, sz), hi)
		alb.fill_rect(Rect2i(0, pos + 2, sz, 1), hi)
		hgt.fill_rect(Rect2i(pos + 2, 0, 1, sz), Color(0.84, 0.84, 0.84))
		hgt.fill_rect(Rect2i(0, pos + 2, sz, 1), Color(0.84, 0.84, 0.84))

	var rough: Image = _build_rough_from_height(hgt, maxf(0.55, rough_v - 0.08), minf(0.98, rough_v + 0.06), true)
	return _finalize_pbr(alb, hgt, 1.0, metal_v, bump_s, rough)

static func _build_asphalt_mat(base_col: Color, seam_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.04, 0.16, base_col, 0.085, 0.085, 0.082, 0.62, 0.24, 0.52)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	# Soft aggregate speckles & subtle sealed-seam lines for industrial yard look
	for pos: int in [0, 128]:
		_blend_rect_alpha(alb, Rect2i(pos, 0, 2, sz), Color(seam_col.r, seam_col.g, seam_col.b, 0.55))
		_blend_rect_alpha(alb, Rect2i(0, pos, sz, 2), Color(seam_col.r, seam_col.g, seam_col.b, 0.45))
		hgt.fill_rect(Rect2i(pos, 0, 2, sz), Color(0.32, 0.32, 0.32))
		hgt.fill_rect(Rect2i(0, pos, sz, 2), Color(0.32, 0.32, 0.32))

	# Subtle tire-track wear sheen variation across tile
	var rough: Image = _build_rough_from_height(hgt, 0.78, 0.96, true)
	return _finalize_pbr(alb, hgt, 1.0, 0.03, 1.45, rough)

static func _build_wall_panel_mat(base_col: Color, seam_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.028, 0.085, base_col, 0.055, 0.052, 0.047, 0.72, 0.14, 0.28)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	# Smooth vertical tonal fade at lower edge of each architectural panel course
	for band_y: int in [0, 128]:
		for dy: int in range(28):
			var t: float = float(dy) / 28.0
			var a: float = (1.0 - t) * (1.0 - t) * 0.055
			_blend_rect_alpha(alb, Rect2i(0, band_y + 127 - dy, sz, 1), Color(0.05, 0.06, 0.07, a))

	# Clean architectural panel seams (wider horizontal feel, minimal subtle tie dimples)
	var hi: Color = base_col.lightened(0.045)
	for py: int in [0, 128]:
		alb.fill_rect(Rect2i(0, py, sz, 2), seam_col)
		hgt.fill_rect(Rect2i(0, py, sz, 2), Color(0.26, 0.26, 0.26))
		alb.fill_rect(Rect2i(0, py + 2, sz, 1), hi)
		hgt.fill_rect(Rect2i(0, py + 2, sz, 1), Color(0.80, 0.80, 0.80))
	alb.fill_rect(Rect2i(0, 0, 2, sz), seam_col)
	hgt.fill_rect(Rect2i(0, 0, 2, sz), Color(0.28, 0.28, 0.28))
	alb.fill_rect(Rect2i(2, 0, 1, sz), hi)

	# Very subtle small architectural form-tie pinholes (avoids polka-dot distraction)
	var dot_soft: Color = seam_col.lerp(base_col, 0.42)
	for py: int in [22, 108, 150, 236]:
		for px: int in [26, 226]:
			alb.fill_rect(Rect2i(px, py, 2, 2), dot_soft)
			hgt.fill_rect(Rect2i(px, py, 2, 2), Color(0.36, 0.36, 0.36))

	var rough: Image = _build_rough_from_height(hgt, maxf(0.58, rough_v - 0.08), minf(0.96, rough_v + 0.05), true)
	return _finalize_pbr(alb, hgt, 1.0, 0.02, 1.25, rough)

static func _build_trim_steel_mat(base_col: Color, dark_col: Color, rough_v: float, metal_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.09, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.68, 0.68, 0.68))
	rgh.fill(Color(rough_v, rough_v, rough_v))

	for y: int in range(sz):
		var s: float = (n.get_pixel(0, y).r - 0.5) * 0.048
		var c: Color = Color(
			clampf(base_col.r + s, 0.0, 1.0),
			clampf(base_col.g + s, 0.0, 1.0),
			clampf(base_col.b + s, 0.0, 1.0)
		)
		alb.fill_rect(Rect2i(0, y, sz, 1), c)
		var rv: float = clampf(rough_v - s * 1.4, 0.25, 0.85)
		rgh.fill_rect(Rect2i(0, y, sz, 1), Color(rv, rv, rv))

	var bevel_hi: Color = base_col.lightened(0.14)
	for y: int in [0, 64]:
		alb.fill_rect(Rect2i(0, y, sz, 3), dark_col)
		hgt.fill_rect(Rect2i(0, y, sz, 3), Color(0.15, 0.15, 0.15))
		alb.fill_rect(Rect2i(0, y + 3, sz, 2), bevel_hi)
		hgt.fill_rect(Rect2i(0, y + 3, sz, 2), Color(0.90, 0.90, 0.90))
		rgh.fill_rect(Rect2i(0, y + 3, sz, 2), Color(maxf(0.24, rough_v - 0.16), 0.0, 0.0))

	# Clean fastener bolts with bright head & subtle shadow rim
	for px: int in [12, 56, 72, 116]:
		for py: int in [10, 52, 74, 116]:
			alb.fill_rect(Rect2i(px - 1, py - 1, 5, 5), dark_col.darkened(0.18))
			alb.fill_rect(Rect2i(px, py, 3, 3), base_col.lightened(0.16))
			hgt.fill_rect(Rect2i(px, py, 3, 3), Color(0.96, 0.96, 0.96))

	return _finalize_pbr(alb, hgt, 1.0, metal_v, 1.65, rgh)

static func _build_pillar_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.045, 0.12, base_col, 0.06, 0.06, 0.06, 0.68, 0.10, 0.35)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]
	var hi: Color = base_col.lightened(0.11)
	for y: int in [0, 42, 85]:
		alb.fill_rect(Rect2i(0, y, sz, 3), dark_col)
		hgt.fill_rect(Rect2i(0, y, sz, 3), Color(0.15, 0.15, 0.15))
		alb.fill_rect(Rect2i(0, y + 3, sz, 2), hi)
		hgt.fill_rect(Rect2i(0, y + 3, sz, 2), Color(0.88, 0.88, 0.88))
	var rough: Image = _build_rough_from_height(hgt, 0.56, 0.78, true)
	return _finalize_pbr(alb, hgt, 1.0, 0.22, 1.45, rough)

static func _build_deck_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.06, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.50, 0.50, 0.50))
	rgh.fill(Color(0.68, 0.68, 0.68))

	for y: int in range(0, sz, 2):
		for x: int in range(0, sz, 2):
			var s: float = (n.get_pixel(x, y).r - 0.5) * 0.045
			alb.fill_rect(Rect2i(x, y, 2, 2), Color(
				clampf(base_col.r + s, 0.0, 1.0),
				clampf(base_col.g + s, 0.0, 1.0),
				clampf(base_col.b + s, 0.0, 1.0)
			))

	# Clean alternating industrial diamond-plate lugs
	var bump_c: Color = base_col.lightened(0.12)
	var shadow_c: Color = dark_col.darkened(0.08)
	for gy: int in range(0, sz, 16):
		for gx: int in range(0, sz, 16):
			var alt: bool = ((gx / 16) + (gy / 16)) % 2 == 0
			for k: int in range(6):
				var lx: int = gx + (5 + k if alt else 10 - k)
				var ly: int = gy + 5 + k
				alb.fill_rect(Rect2i(lx, ly + 1, 2, 2), shadow_c)
				alb.fill_rect(Rect2i(lx, ly, 2, 2), bump_c)
				hgt.fill_rect(Rect2i(lx, ly, 2, 2), Color(0.95, 0.95, 0.95))
				rgh.fill_rect(Rect2i(lx, ly, 2, 2), Color(0.42, 0.42, 0.42))

	# Plate seam border
	alb.fill_rect(Rect2i(0, 0, sz, 2), dark_col)
	alb.fill_rect(Rect2i(0, 0, 2, sz), dark_col)
	hgt.fill_rect(Rect2i(0, 0, sz, 2), Color(0.10, 0.10, 0.10))
	hgt.fill_rect(Rect2i(0, 0, 2, sz), Color(0.10, 0.10, 0.10))

	return _finalize_pbr(alb, hgt, 1.0, 0.34, 1.75, rgh)

static func _build_wood_crate_mat(light_wood: Color, dark_wood: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.04, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(light_wood.darkened(0.06))
	hgt.fill(Color(0.46, 0.46, 0.46))
	rgh.fill(Color(0.80, 0.80, 0.80))

	# Smooth horizontal planks with realistic wood grain variation
	for py: int in range(0, sz, 32):
		var plank_idx: int = py / 32
		var tone: float = (float((plank_idx * 5) % 4) - 1.5) * 0.022
		for dy: int in range(29):
			var row_g: float = sin(float(dy) * 0.42 + float(plank_idx) * 1.9) * 0.015
			for x: int in range(0, sz, 2):
				var nv: float = n.get_pixel(x, (py + dy) % sz).r
				var grain: float = (nv - 0.5) * 0.075 + tone + row_g
				alb.fill_rect(Rect2i(x, py + dy, 2, 1), Color(
					clampf(light_wood.r + grain, 0.0, 1.0),
					clampf(light_wood.g + grain * 0.85, 0.0, 1.0),
					clampf(light_wood.b + grain * 0.68, 0.0, 1.0)
				))
				var hv: float = clampf(0.48 + (nv - 0.5) * 0.14, 0.0, 1.0)
				hgt.fill_rect(Rect2i(x, py + dy, 2, 1), Color(hv, hv, hv))
		# Recessed tongue-and-groove seam + top bevel highlight
		alb.fill_rect(Rect2i(0, py + 29, sz, 3), dark_wood.darkened(0.24))
		hgt.fill_rect(Rect2i(0, py + 29, sz, 3), Color(0.10, 0.10, 0.10))
		alb.fill_rect(Rect2i(0, py, sz, 1), light_wood.lightened(0.08))

	# Smooth diagonal brace with soft edge shadows (avoid jagged stair-steps)
	var brace_c: Color = light_wood.lightened(0.05)
	var brace_hi: Color = light_wood.lightened(0.10)
	var brace_sh: Color = dark_wood.darkened(0.18)
	var half_b: int = 12
	for y: int in range(22, sz - 22):
		var sx: int = clampi(y - half_b, 20, sz - 20)
		var ex: int = clampi(y + half_b, 20, sz - 20)
		if ex > sx:
			alb.fill_rect(Rect2i(sx - 2, y, 2, 1), brace_sh)
			alb.fill_rect(Rect2i(sx, y, ex - sx, 1), brace_c)
			alb.fill_rect(Rect2i(sx, y, 2, 1), brace_hi)
			alb.fill_rect(Rect2i(ex, y, 2, 1), brace_sh)
			hgt.fill_rect(Rect2i(sx, y, ex - sx, 1), Color(0.76, 0.76, 0.76))

	# Crisp perimeter frame rails
	var fw: int = 22
	var frame_c: Color = light_wood.lightened(0.07)
	alb.fill_rect(Rect2i(0, 0, sz, fw), frame_c)
	alb.fill_rect(Rect2i(0, sz - fw, sz, fw), frame_c)
	alb.fill_rect(Rect2i(0, 0, fw, sz), frame_c)
	alb.fill_rect(Rect2i(sz - fw, 0, fw, sz), frame_c)
	hgt.fill_rect(Rect2i(0, 0, sz, fw), Color(0.90, 0.90, 0.90))
	hgt.fill_rect(Rect2i(0, sz - fw, sz, fw), Color(0.90, 0.90, 0.90))
	hgt.fill_rect(Rect2i(0, 0, fw, sz), Color(0.90, 0.90, 0.90))
	hgt.fill_rect(Rect2i(sz - fw, 0, fw, sz), Color(0.90, 0.90, 0.90))

	# Inner frame shadow grooves
	alb.fill_rect(Rect2i(fw, fw, sz - fw * 2, 3), dark_wood)
	alb.fill_rect(Rect2i(fw, sz - fw - 3, sz - fw * 2, 3), dark_wood)
	alb.fill_rect(Rect2i(fw, fw, 3, sz - fw * 2), dark_wood)
	alb.fill_rect(Rect2i(sz - fw - 3, fw, 3, sz - fw * 2), dark_wood)

	# Forged corner brackets & rivet pins
	var steel: Color = Color(0.18, 0.21, 0.25)
	var rivet: Color = Color(0.36, 0.40, 0.46)
	for cx: int in [0, sz - 20]:
		for cy: int in [0, sz - 20]:
			alb.fill_rect(Rect2i(cx, cy, 20, 20), steel)
			hgt.fill_rect(Rect2i(cx, cy, 20, 20), Color(0.98, 0.98, 0.98))
			rgh.fill_rect(Rect2i(cx, cy, 20, 20), Color(0.46, 0.46, 0.46))
			alb.fill_rect(Rect2i(cx + 4, cy + 4, 3, 3), rivet)
			alb.fill_rect(Rect2i(cx + 13, cy + 13, 3, 3), rivet)

	# Clean stenciled shipping mark on upper-right area
	_blend_rect_alpha(alb, Rect2i(162, 38, 48, 8), Color(0.24, 0.19, 0.14, 0.72))
	_blend_rect_alpha(alb, Rect2i(162, 50, 32, 5), Color(0.24, 0.19, 0.14, 0.56))

	return _finalize_pbr(alb, hgt, 1.0, 0.08, 1.95, rgh)

static func _build_wood_beam_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.045, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(base_col)
	hgt.fill(Color(0.60, 0.60, 0.60))
	rgh.fill(Color(0.78, 0.78, 0.78))

	for py: int in range(0, sz, 64):
		var tone: float = (float((py / 64) % 2) - 0.5) * 0.028
		for dy: int in range(61):
			var fiber: float = sin(float(dy) * 0.55) * 0.014
			for x: int in range(0, sz, 2):
				var nv: float = n.get_pixel(x, (py + dy) % sz).r
				var g: float = (nv - 0.5) * 0.075 + tone + fiber
				alb.fill_rect(Rect2i(x, py + dy, 2, 1), Color(
					clampf(base_col.r + g, 0.0, 1.0),
					clampf(base_col.g + g * 0.85, 0.0, 1.0),
					clampf(base_col.b + g * 0.70, 0.0, 1.0)
				))
				var hv: float = clampf(0.58 + (nv - 0.5) * 0.16, 0.0, 1.0)
				hgt.fill_rect(Rect2i(x, py + dy, 2, 1), Color(hv, hv, hv))
		alb.fill_rect(Rect2i(0, py + 61, sz, 3), dark_col)
		hgt.fill_rect(Rect2i(0, py + 61, sz, 3), Color(0.16, 0.16, 0.16))

	return _finalize_pbr(alb, hgt, 1.0, 0.02, 1.45, rgh)

static func _build_container_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.055, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)

	# Smooth trapezoidal steel corrugation profile
	var rib_w: int = 16
	for x: int in range(sz):
		var rx: float = float(x % rib_w) / float(rib_w)
		var profile: float = 0.0
		if rx < 0.32:
			profile = 1.0
		elif rx < 0.48:
			profile = lerpf(1.0, 0.0, (rx - 0.32) / 0.16)
		elif rx < 0.84:
			profile = 0.0
		else:
			profile = lerpf(0.0, 1.0, (rx - 0.84) / 0.16)
		var col: Color = dark_col.lerp(base_col.lightened(0.08), profile)
		var hv: float = lerpf(0.20, 0.90, profile)
		var rv: float = lerpf(0.62, 0.46, profile)
		alb.fill_rect(Rect2i(x, 0, 1, sz), col)
		hgt.fill_rect(Rect2i(x, 0, 1, sz), Color(hv, hv, hv))
		rgh.fill_rect(Rect2i(x, 0, 1, sz), Color(rv, rv, rv))

	# Soft vertical weathering streaks near bottom/top edges
	for x: int in range(0, sz, 4):
		var wv: float = n.get_pixel(x, 12).r
		if wv > 0.56:
			_blend_rect_alpha(alb, Rect2i(x, 16, 4, 24), Color(0.04, 0.05, 0.07, (wv - 0.56) * 0.28))
		var bmv: float = n.get_pixel(x, 220).r
		if bmv > 0.52:
			_blend_rect_alpha(alb, Rect2i(x, sz - 42, 4, 26), Color(0.08, 0.07, 0.05, (bmv - 0.52) * 0.30))

	# Reinforced top/bottom steel frame rails & corner castings
	var rail_col: Color = dark_col.darkened(0.18)
	var rail_hi: Color = base_col.lightened(0.12)
	alb.fill_rect(Rect2i(0, 0, sz, 16), rail_col)
	alb.fill_rect(Rect2i(0, sz - 16, sz, 16), rail_col)
	alb.fill_rect(Rect2i(0, 16, sz, 2), rail_hi)
	alb.fill_rect(Rect2i(0, sz - 18, sz, 2), rail_hi)
	hgt.fill_rect(Rect2i(0, 0, sz, 16), Color(0.98, 0.98, 0.98))
	hgt.fill_rect(Rect2i(0, sz - 16, sz, 16), Color(0.98, 0.98, 0.98))
	rgh.fill_rect(Rect2i(0, 0, sz, 16), Color(0.52, 0.52, 0.52))
	rgh.fill_rect(Rect2i(0, sz - 16, sz, 16), Color(0.58, 0.58, 0.58))

	# Clean industrial identification band
	_blend_rect_alpha(alb, Rect2i(0, 26, sz, 7), Color(0.89, 0.91, 0.94, 0.86))
	_blend_rect_alpha(alb, Rect2i(20, 40, 46, 5), Color(0.92, 0.93, 0.95, 0.65))

	return _finalize_pbr(alb, hgt, 1.0, 0.38, 2.5, rgh)

static func _build_cargo_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.045, 0.14, base_col, 0.06, 0.05, 0.045, 0.58, 0.12, 0.38)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]
	var rgh: Image = _build_rough_from_height(hgt, 0.50, 0.68, true)

	# Molded horizontal reinforcement ribs
	for py: int in [88, 122, 156]:
		alb.fill_rect(Rect2i(16, py, sz - 32, 6), dark_col)
		alb.fill_rect(Rect2i(16, py + 6, sz - 32, 2), base_col.lightened(0.08))
		hgt.fill_rect(Rect2i(16, py, sz - 32, 6), Color(0.24, 0.24, 0.24))

	# Steel perimeter frame & rivets
	var frame: Color = Color(0.17, 0.20, 0.24)
	var fw: int = 16
	alb.fill_rect(Rect2i(0, 0, sz, fw), frame)
	alb.fill_rect(Rect2i(0, sz - fw, sz, fw), frame)
	alb.fill_rect(Rect2i(0, 0, fw, sz), frame)
	alb.fill_rect(Rect2i(sz - fw, 0, fw, sz), frame)
	hgt.fill_rect(Rect2i(0, 0, sz, fw), Color(0.96, 0.96, 0.96))
	hgt.fill_rect(Rect2i(0, sz - fw, sz, fw), Color(0.96, 0.96, 0.96))
	hgt.fill_rect(Rect2i(0, 0, fw, sz), Color(0.96, 0.96, 0.96))
	hgt.fill_rect(Rect2i(sz - fw, 0, fw, sz), Color(0.96, 0.96, 0.96))
	rgh.fill_rect(Rect2i(0, 0, sz, fw), Color(0.42, 0.42, 0.42))
	rgh.fill_rect(Rect2i(0, sz - fw, sz, fw), Color(0.42, 0.42, 0.42))
	rgh.fill_rect(Rect2i(0, 0, fw, sz), Color(0.42, 0.42, 0.42))
	rgh.fill_rect(Rect2i(sz - fw, 0, fw, sz), Color(0.42, 0.42, 0.42))

	# Clean stencil markings & brushed steel latches
	alb.fill_rect(Rect2i(32, 32, 58, 12), Color(0.93, 0.90, 0.82))
	alb.fill_rect(Rect2i(98, 32, 16, 12), Color(0.94, 0.72, 0.24))
	for lx: int in [56, 184]:
		alb.fill_rect(Rect2i(lx, 114, 14, 24), Color(0.36, 0.40, 0.46))
		hgt.fill_rect(Rect2i(lx, 114, 14, 24), Color(0.98, 0.98, 0.98))

	return _finalize_pbr(alb, hgt, 1.0, 0.24, 1.85, rgh)

static func _build_hazard_mat() -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, 3131, 0.12, 2)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sz * sz * 4)
	var idx: int = 0
	for y: int in range(sz):
		for x: int in range(sz):
			var p: float = fposmod(float(x + y) / 32.0, 1.0)
			# Subtle anti-aliased edge transition between amber and deep slate
			var blend: float = smoothstep(0.46, 0.54, p) - smoothstep(0.96, 1.04, p)
			var w: float = (n.get_pixel(x, y).r - 0.5) * 0.08
			var r: float = lerpf(0.16, 0.86, clampf(blend, 0.0, 1.0)) + w
			var g: float = lerpf(0.18, 0.65, clampf(blend, 0.0, 1.0)) + w
			var b: float = lerpf(0.22, 0.17, clampf(blend, 0.0, 1.0)) + w
			bytes[idx] = int(clampf(r, 0.0, 1.0) * 255.0)
			bytes[idx + 1] = int(clampf(g, 0.0, 1.0) * 255.0)
			bytes[idx + 2] = int(clampf(b, 0.0, 1.0) * 255.0)
			bytes[idx + 3] = 255
			idx += 4
	var img: Image = Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	img.generate_mipmaps()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.72
	m.metallic = 0.10
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

static func _build_barrier_shader() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 base_color : source_color = vec4(0.14, 0.68, 0.94, 0.20);
uniform vec4 stripe_color : source_color = vec4(0.56, 0.92, 1.0, 0.48);
void fragment() {
	vec2 uv = UV * vec2(10.0, 3.0);
	float wave = fract((uv.x * 0.85 + uv.y * 0.9) - TIME * 0.14);
	float band = smoothstep(0.62, 0.78, wave) * (1.0 - smoothstep(0.84, 0.98, wave));
	float grid = max(smoothstep(0.955, 1.0, fract(uv.x * 2.0)), smoothstep(0.955, 1.0, fract(uv.y * 2.0)));
	float edge_y = smoothstep(0.42, 0.5, abs(UV.y - 0.5));
	float rim = smoothstep(0.465, 0.5, abs(UV.y - 0.5));
	float a = base_color.a + band * 0.08 + grid * 0.07 + edge_y * 0.18 + rim * 0.26;
	vec3 col = mix(base_color.rgb, stripe_color.rgb, band * 0.55 + grid * 0.45 + edge_y * 0.55 + rim * 0.4);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.64);
}
"""
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	return sm

static func _build_cobble_mat(base_col: Color, mortar_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var n: Image = _make_noise_img(sz, seed_val, 0.06, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var rgh: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	alb.fill(mortar_col)
	hgt.fill(Color(0.18, 0.18, 0.18))
	rgh.fill(Color(0.96, 0.96, 0.96))

	var rows: int = 8
	var cols: int = 4
	var rh: int = sz / rows
	var cw: int = sz / cols
	var gap: int = 3
	for r: int in range(rows):
		var offset: int = (cw / 2) if (r % 2 == 1) else 0
		for c: int in range(cols):
			var raw_x: int = c * cw + offset
			var by: int = r * rh
			var nv: float = n.get_pixel(raw_x % sz, (by + rh / 2) % sz).r
			var shift: float = (nv - 0.5) * 0.12
			var col: Color = Color(
				clampf(base_col.r + shift, 0.0, 1.0),
				clampf(base_col.g + shift * 0.94, 0.0, 1.0),
				clampf(base_col.b + shift * 0.84, 0.0, 1.0)
			)
			var hv: float = clampf(0.70 + nv * 0.20, 0.0, 1.0)
			var rv: float = clampf(rough_v - 0.08 + (1.0 - nv) * 0.10, 0.65, 0.94)
			var sw: int = cw - gap * 2
			var sh: int = rh - gap * 2
			# Wrap horizontally so staggered stones tile seamlessly!
			for wrap_off: int in [0, -sz]:
				var sx: int = raw_x + gap + wrap_off
				var sy: int = by + gap
				var rx0: int = maxi(0, sx)
				var rx1: int = mini(sz, sx + sw)
				if rx1 <= rx0:
					continue
				alb.fill_rect(Rect2i(rx0, sy, rx1 - rx0, sh), col)
				hgt.fill_rect(Rect2i(rx0, sy, rx1 - rx0, sh), Color(hv, hv, hv))
				rgh.fill_rect(Rect2i(rx0, sy, rx1 - rx0, sh), Color(rv, rv, rv))
				# Soft stone bevel highlight & lower shadow lip
				alb.fill_rect(Rect2i(rx0, sy, rx1 - rx0, 2), col.lightened(0.07))
				alb.fill_rect(Rect2i(rx0, sy + sh - 2, rx1 - rx0, 2), col.darkened(0.08))
				hgt.fill_rect(Rect2i(rx0, sy + sh - 1, rx1 - rx0, 1), Color(0.45, 0.45, 0.45))

	return _finalize_pbr(alb, hgt, 1.0, 0.01, 1.85, rgh)

static func _build_stucco_mat(base_col: Color, seam_col: Color, rough_v: float, seed_val: int) -> StandardMaterial3D:
	var sz: int = 256
	var pair: Array[Image] = _make_dual_noise_pair(sz, seed_val, 0.032, 0.11, base_col, 0.072, 0.066, 0.056, 0.62, 0.22, 0.36)
	var alb: Image = pair[0]
	var hgt: Image = pair[1]

	# Soft lower weathering gradient along stone courses
	for band_y: int in [0, 128]:
		for dy: int in range(32):
			var t: float = float(dy) / 32.0
			var a: float = (1.0 - t) * (1.0 - t) * 0.09
			_blend_rect_alpha(alb, Rect2i(0, band_y + 127 - dy, sz, 1), Color(seam_col.r * 0.85, seam_col.g * 0.80, seam_col.b * 0.72, a))

	var hi: Color = base_col.lightened(0.05)
	for py: int in [0, 128]:
		alb.fill_rect(Rect2i(0, py, sz, 3), seam_col)
		hgt.fill_rect(Rect2i(0, py, sz, 3), Color(0.24, 0.24, 0.24))
		alb.fill_rect(Rect2i(0, py + 3, sz, 1), hi)

	var rough: Image = _build_rough_from_height(hgt, maxf(0.74, rough_v - 0.08), minf(0.98, rough_v + 0.06), true)
	return _finalize_pbr(alb, hgt, 1.0, 0.0, 1.30, rough)

static func _build_tile_roof_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.07, 2)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var tile_w: int = 16
	for tx: int in range(0, sz, tile_w):
		var nv: float = n.get_pixel(tx, 16).r
		var shift: float = (nv - 0.5) * 0.09
		var c: Color = Color(
			clampf(base_col.r + shift, 0.0, 1.0),
			clampf(base_col.g + shift * 0.72, 0.0, 1.0),
			clampf(base_col.b + shift * 0.52, 0.0, 1.0)
		)
		# Smooth rounded barrel-tile shading across tile width
		for dx: int in range(tile_w):
			var u: float = float(dx) / float(tile_w)
			var arch: float = sin(u * PI)
			var sc: Color = dark_col.lerp(c.lightened(0.08), arch)
			alb.fill_rect(Rect2i(tx + dx, 0, 1, sz), sc)
			var hv: float = lerpf(0.18, 0.94, arch)
			hgt.fill_rect(Rect2i(tx + dx, 0, 1, sz), Color(hv, hv, hv))

	for y: int in range(0, sz, 32):
		alb.fill_rect(Rect2i(0, y, sz, 2), dark_col.darkened(0.22))
		_blend_rect_alpha(alb, Rect2i(0, y + 2, sz, 4), Color(0.08, 0.04, 0.02, 0.16))
		hgt.fill_rect(Rect2i(0, y, sz, 2), Color(0.08, 0.08, 0.08))

	return _finalize_pbr(alb, hgt, 0.78, 0.02, 2.35)

static func _build_foliage_mat(base_col: Color, dark_col: Color, seed_val: int) -> StandardMaterial3D:
	var sz: int = 128
	var n: Image = _make_noise_img(sz, seed_val, 0.095, 3)
	var alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt: Image = Image.create(sz, sz, false, Image.FORMAT_L8)
	var count: int = sz * sz
	var nb: PackedByteArray = n.get_data()
	var ab: PackedByteArray = PackedByteArray()
	ab.resize(count * 4)
	var hb: PackedByteArray = PackedByteArray()
	hb.resize(count)
	var inv255: float = 1.0 / 255.0
	for i: int in range(count):
		var v: float = float(nb[i]) * inv255
		# Soft organic leaf-cluster contrast without concrete seams
		var t: float = smoothstep(0.28, 0.76, v)
		var col: Color = dark_col.lerp(base_col.lightened(0.10), t)
		var o: int = i << 2
		ab[o] = int(col.r * 255.0)
		ab[o + 1] = int(col.g * 255.0)
		ab[o + 2] = int(col.b * 255.0)
		ab[o + 3] = 255
		hb[i] = int(clampf(0.25 + t * 0.65, 0.0, 1.0) * 255.0)
	alb = Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, ab)
	hgt = Image.create_from_data(sz, sz, false, Image.FORMAT_L8, hb)
	return _finalize_pbr(alb, hgt, 0.90, 0.0, 2.0)
