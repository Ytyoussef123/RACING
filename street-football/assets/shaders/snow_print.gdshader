shader_type spatial;
// The steps the players leave in the snow, all in one draw call: each darkens the snow it is in.
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled;
uniform vec3 hole : source_color = vec3(0.6, 0.7, 0.85);

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	// A sole: narrower in the middle.
	float wide = 0.74 - 0.18 * exp(-pow((d.y - 0.15) / 0.22, 2.0));
	float inside = smoothstep(1.0, 0.62, length(vec2(d.x / wide, d.y / 0.96)));
	// Deeper on the side away from the light.
	ALBEDO = mix(vec3(1.0), mix(hole, vec3(1.0), clamp(d.x * 0.25 + 0.10, 0.0, 0.35)), inside);
}
