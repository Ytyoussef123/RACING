shader_type spatial;
// Every soft light in the air, in one draw call. INSTANCE_CUSTOM.x: 0 halo turned to the camera,
// 1 cone under a small lamp, 2.. a neon sign (its place in signs.png). COLOR: the light.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D signs : filter_linear_mipmap, repeat_disable;
uniform float sign_count = 4.0;
varying flat int kind;

void vertex() {
	kind = int(INSTANCE_CUSTOM.x + 0.5);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 0) {
		vec3 side = INV_VIEW_MATRIX[0].xyz * VERTEX.x * length(MODEL_MATRIX[0].xyz);
		vec3 up = INV_VIEW_MATRIX[1].xyz * VERTEX.y * length(MODEL_MATRIX[1].xyz);
		at = MODEL_MATRIX[3].xyz + side + up;
	}
	// For every kind: once a shader writes POSITION anywhere, Godot no longer places VERTEX itself.
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float a;
	if (kind == 0) {
		float r = length(UV - 0.5) * 2.0;
		a = pow(max(0.0, 1.0 - r), 2.6) + 1.6 * smoothstep(0.16, 0.05, r);
	} else if (kind == 1) {
		float side = abs(UV.x - 0.5) / mix(0.10, 0.5, UV.y);
		a = pow(max(0.0, 1.0 - side), 1.4) * pow(1.0 - UV.y, 1.5);
	} else {
		a = texture(signs, vec2((UV.x + float(kind - 2)) / sign_count, UV.y)).r;
	}
	ALBEDO = COLOR.rgb * a;
}
