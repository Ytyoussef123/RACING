shader_type spatial;
// A soft light in the air, turned to the camera: halo (0), cone under a lamp (1), sign (2).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0);
uniform float power = 1.0;
uniform int kind = 0;
uniform sampler2D sign_map : filter_linear_mipmap, repeat_disable;

void vertex() {
	if (kind == 0) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	float a;
	if (kind == 0) {
		float r = length(UV - 0.5) * 2.0;
		a = pow(max(0.0, 1.0 - r), 2.6) + 1.6 * smoothstep(0.16, 0.05, r);
	} else if (kind == 1) {
		float wide = mix(0.10, 0.5, UV.y);
		float side = abs(UV.x - 0.5) / wide;
		a = pow(max(0.0, 1.0 - side), 1.4) * pow(1.0 - UV.y, 1.5);
	} else {
		a = texture(sign_map, UV).r;
	}
	ALBEDO = color * a * power;
}
