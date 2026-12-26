shader_type spatial;
// Where drops hit the ground: small rings that open and go, all in one draw call.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(0.8, 0.9, 1.0);
uniform float alpha = 0.35;
varying float age;
varying float shown;

void vertex() {
	age = fract(TIME * 1.7 + INSTANCE_CUSTOM.y);
	shown = INSTANCE_CUSTOM.x;
	VERTEX *= 0.35 + age;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.55, 0.85, r) * smoothstep(1.0, 0.88, r) + 0.8 * smoothstep(0.35, 0.0, r) * (1.0 - age);
	ALBEDO = color * ring * (1.0 - age) * alpha * shown;
}
