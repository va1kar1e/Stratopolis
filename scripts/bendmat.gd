extends ShaderMaterial
# วัสดุที่ดัดพื้นโลกให้โค้งตามพื้นผิวดาวเคราะห์ (โค้งลงตามระยะจากจุดที่กล้องมอง)
# ใช้แทน StandardMaterial3D ในฉากเมืองทั้งหมด

const BEND_K := 0.0035          # ความโค้ง: ตกลง K * ระยะ^2 (รัศมีดาวเทียบเท่า ~143 ช่อง)

static var _shaders := {}
static var _globals_ready := false

var albedo_color: Color:
	get:
		return get_shader_parameter("albedo")
	set(v):
		set_shader_parameter("albedo", v)
var emission: Color:
	get:
		return get_shader_parameter("emission_col")
	set(v):
		set_shader_parameter("emission_col", v)
var emission_energy_multiplier: float:
	get:
		return get_shader_parameter("emission_energy")
	set(v):
		set_shader_parameter("emission_energy", v)


static func ensure_globals() -> void:
	if _globals_ready:
		return
	_globals_ready = true
	RenderingServer.global_shader_parameter_add("bend_center", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
	RenderingServer.global_shader_parameter_add("bend_k", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, BEND_K)


static func set_center(p: Vector3) -> void:
	ensure_globals()
	RenderingServer.global_shader_parameter_set("bend_center", p)


static func set_enabled(on: bool) -> void:
	ensure_globals()
	RenderingServer.global_shader_parameter_set("bend_k", BEND_K if on else 0.0)


static func _shader(vcol: bool, unshaded: bool, alpha: bool, nocull: bool) -> Shader:
	var key := "%d%d%d%d" % [int(vcol), int(unshaded), int(alpha), int(nocull)]
	if _shaders.has(key):
		return _shaders[key]
	var modes := ["skip_vertex_transform"]
	if unshaded:
		modes.append("unshaded")
	else:
		modes.append("specular_disabled")
	if nocull:
		modes.append("cull_disabled")
	var code := "shader_type spatial;\nrender_mode %s;\n" % ", ".join(modes)
	code += """
global uniform vec3 bend_center;
global uniform float bend_k;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 emission_col : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
varying vec3 world_pos_v;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos_v = wp;
	vec2 d = wp.xz - bend_center.xz;
	wp.y -= bend_k * dot(d, d);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wn = normalize(wn + vec3(2.0 * bend_k * d.x, 0.0, 2.0 * bend_k * d.y) * wn.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}

void fragment() {
"""
	if vcol:
		code += "	vec4 c = albedo * COLOR;\n"
	else:
		code += "	vec4 c = albedo;\n"
	if vcol and not unshaded and not alpha:
		code += "	vec2 gcell = floor(world_pos_v.xz * 10.0);\n"
		code += "	float grain = fract(sin(dot(gcell, vec2(12.9898, 78.233))) * 43758.5453);\n"
		code += "	c.rgb *= (0.965 + grain * 0.07);\n"
	code += "	ALBEDO = c.rgb;\n"
	if alpha:
		code += "	ALPHA = c.a;\n"
	code += "	ROUGHNESS = 1.0;\n	EMISSION = emission_col.rgb * emission_energy;\n}\n"
	var sh := Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh


# ชนิด: vcol = ใช้สีจุดยอด, unshaded = ไม่รับแสง, alpha = โปร่งแสง, nocull = เห็นสองหน้า
static func make(vcol: bool = false, unshaded: bool = false, alpha: bool = false, nocull: bool = false, col: Color = Color.WHITE):
	ensure_globals()
	var m = new()
	m.shader = _shader(vcol, unshaded, alpha, nocull)
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("emission_col", Color(0, 0, 0, 1))
	m.set_shader_parameter("emission_energy", 0.0)
	return m
