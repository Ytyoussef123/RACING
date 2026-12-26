shader_type spatial;
// Houses, walls, fence and goals at night, lit without any real light: a share of the night, the
// small lamps on the houses, and the windows with somebody at home.
render_mode unshaded, shadows_disabled, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool facade = false;
uniform vec3 night : source_color = vec3(0.1, 0.15, 0.3);
uniform float night_energy = 0.5;
uniform vec3 lamp : source_color = vec3(1.0);
// Light of the floodlights on what stands around the court.
uniform float flood = 0.5;
uniform vec3 lantern : source_color = vec3(1.0);
uniform float lantern_spacing = 6.0;
uniform float lantern_height = 3.4;
uniform vec3 window_a : source_color;
uniform vec3 window_b : source_color;
uniform vec3 window_c : source_color;
uniform float windows_lit = 0.5;
uniform float keep_color = 0.4;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 paint = texture(albedo_map, UV) * tint;
	// Few colors are left at night: red bricks must not turn orange under the lamps.
	paint.rgb = mix(vec3(dot(paint.rgb, vec3(0.3, 0.59, 0.11))), paint.rgb, keep_color);
	vec3 color = paint.rgb * (night * night_energy + lamp * flood * mix(0.45, 1.0, clamp(way.z * 0.5 + 0.5, 0.0, 1.0)));
	if (facade && abs(way.y) < 0.5) {
		float along = abs(way.x) > 0.5 ? at.z : at.x;
		float off = mod(along, lantern_spacing) - lantern_spacing * 0.5;
		float below = lantern_height - at.y;
		// A cone of light on the bricks under each small lamp.
		float cone = exp(-pow(off / (0.35 + 0.42 * max(below, 0.0)), 2.0)) * smoothstep(-0.25, 0.15, below) * exp(-max(below, 0.0) * 0.38);
		color += paint.rgb * lantern * (cone * 2.4 + 0.10 * exp(-off * off * 0.12) * exp(-abs(below) * 0.5));
		vec2 tile = vec2(UV.x * 2.0, UV.y);
		vec2 in_bay = fract(tile);
		vec2 edge = smoothstep(vec2(0.262, 0.212), vec2(0.282, 0.226), in_bay) * (1.0 - smoothstep(vec2(0.722, 0.738), vec2(0.742, 0.752), in_bay));
		float glass = edge.x * edge.y * (1.0 - smoothstep(0.25, 0.45, texture(albedo_map, UV).r));
		vec2 cell = floor(tile) + (abs(way.x) > 0.5 ? 71.0 : 0.0);
		float who = chance(cell);
		if (who < windows_lit) {
			float kind = chance(cell + 3.7);
			vec3 inside = kind < 0.5 ? window_a : (kind < 0.8 ? window_b : window_c);
			// Brighter near the ceiling lamp, a curtain on some sides.
			float shape = mix(0.55, 1.15, 1.0 - in_bay.y) * mix(0.55, 1.0, smoothstep(0.28, 0.42, kind > 0.3 ? in_bay.x : 1.0 - in_bay.x));
			color = mix(color, inside * shape * (0.7 + 0.9 * chance(cell + 9.1)), glass);
		}
	}
	ALBEDO = color;
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
