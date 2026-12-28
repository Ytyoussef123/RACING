shader_type spatial;
// Rounded snow on walls and along the street: bright where it looks up, blue on its sides.
render_mode unshaded, shadows_disabled, cull_disabled;
uniform vec3 high : source_color = vec3(0.8, 0.86, 1.0);
uniform vec3 low : source_color = vec3(0.3, 0.4, 0.7);
uniform sampler2D field_map : filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
}

void fragment() {
	float grain = texture(field_map, vec2(at.x + at.y, at.z + at.y) / 2.3).r - 0.5;
	float up = clamp(normalize(way).y * 0.85 + way.x * -0.25 + grain * 0.5, 0.0, 1.0);
	ALBEDO = mix(low, high, up * up * (3.0 - 2.0 * up));
}
