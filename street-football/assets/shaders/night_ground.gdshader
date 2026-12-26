shader_type spatial;
// The wet court at night. No light is computed here: the light of the lamps is one small picture
// made once (light_map), the reflections are one small picture of the scene seen from under the ground.
render_mode unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slope_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_map : source_color, filter_linear_mipmap, repeat_disable;
uniform bool worn = false;
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec2 light_size = vec2(100.0, 80.0);
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
// Where the water stands (r).
uniform sampler2D puddles : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.8;
// Off on a phone too slow for reflections: the ground then shows the color of the sky.
uniform bool mirror_on = true;
uniform vec3 sky : source_color = vec3(0.05, 0.06, 0.12);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb * tint.rgb;
	if (worn) {
		color *= texture(wear_map, UV2).rgb;
	}
	vec2 slope = texture(slope_map, at.xz / 5.0).rg * 2.0 - 1.0;
	float water = smoothstep(0.50, 0.68, texture(puddles, at.xz / 17.0).r) * wet;
	vec3 light = texture(light_map, at.xz / light_size + 0.5).rgb;
	float flat_view = 1.0 - clamp((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0);
	// Wet concrete is darker; standing water darker still, and it reflects more.
	color *= light * mix(1.0 - 0.3 * wet, 0.6, water);
	vec2 look = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + slope * mix(0.010, 0.0015, water) * vec2(0.5, 1.0);
	// Rough ground draws the lights out along the view: five looks up and down.
	float spread = mix(0.013, 0.002, water);
	vec3 seen = sky;
	if (mirror_on) {
		seen = texture(mirror, look).rgb * 0.3;
		seen += texture(mirror, look + vec2(0.0, spread)).rgb * 0.22;
		seen += texture(mirror, look - vec2(0.0, spread)).rgb * 0.22;
		seen += texture(mirror, look + vec2(0.0, spread * 2.1)).rgb * 0.13;
		seen += texture(mirror, look - vec2(0.0, spread * 2.1)).rgb * 0.13;
	}
	float shine = mix(0.8, 1.25, water) * (0.45 + 0.9 * flat_view * flat_view) * wet;
	ALBEDO = color + seen * shine;
}
