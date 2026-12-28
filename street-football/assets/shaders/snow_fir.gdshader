shader_type spatial;
// Fir trees under snow: pictures that stand up, all in one draw call. COLOR: the light on this one.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D fir : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 low_light : source_color = vec3(0.5, 0.6, 0.9);

void fragment() {
	vec4 paint = texture(fir, UV);
	ALBEDO = paint.rgb * mix(COLOR.rgb, low_light * COLOR.a, smoothstep(0.35, 1.0, UV.y));
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
