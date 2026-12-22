shader_type spatial;
// One footballer in one material: skin, eyes, kit, socks, boots or hair, picked by the region baked
// in the mesh (tools/players/outfit.py: REGIONS). COLOR: r region / 15, g trim (edges of the
// clothes, boot soles), b ambient shade.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 skin_color : source_color = vec3(0.6, 0.4, 0.3);
uniform vec3 hair_color : source_color = vec3(0.05, 0.04, 0.03);
uniform vec3 shirt_color : source_color = vec3(1.0);
uniform vec3 trim_color : source_color = vec3(0.1);
uniform vec3 shorts_color : source_color = vec3(0.1);
uniform vec3 socks_color : source_color = vec3(1.0);
uniform vec3 boots_color : source_color = vec3(0.1);
uniform vec3 glove_color : source_color = vec3(0.9);
uniform bool gloves = false;
// 0 plain, 1 stripes, 2 band, 3 hoops, 4 halves, 5 sash.
uniform int pattern = 0;
uniform int number = 0;
// Painted scalp hair (0 bald .. 1) and beard (0 .. 1).
uniform float scalp = 0.9;
uniform float beard = 0.0;
uniform sampler2D skin_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D skin_hair : filter_linear_mipmap, repeat_enable;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
uniform sampler2D folds : filter_linear_mipmap, repeat_enable;

varying flat int region;

void vertex() {
	region = int(COLOR.r * 15.0 + 0.5);
}

float digit(vec2 at, int value) {
	// `at`: 0..1 inside the digit's cell.
	if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) {
		return 0.0;
	}
	return textureLod(digits, vec2((float(value) + at.x) / 10.0, at.y), 0.0).r;
}

// The shirt number, `size` meters tall, centered at `center`.
float shirt_number(vec2 uv, vec2 center, float size) {
	float cell = size * 0.667;
	vec2 at = vec2((uv.x - center.x) / cell, (uv.y - center.y) / size + 0.5);
	if (number < 10) {
		return digit(vec2(at.x + 0.5, at.y), number);
	}
	return at.x < 0.0 ? digit(vec2(at.x + 0.97, at.y), number / 10) : digit(vec2(at.x + 0.03, at.y), number % 10);
}

float pattern_mask(vec2 uv) {
	float x = uv.x - 0.5;
	if (pattern == 1) {
		return step(0.62, fract(x / 0.075 + 0.31 + 0.5));
	} else if (pattern == 2) {
		return step(abs(uv.y - 0.27), 0.045);
	} else if (pattern == 3) {
		return step(0.5, fract(uv.y / 0.13));
	} else if (pattern == 4) {
		return step(0.0, x);
	} else if (pattern == 5) {
		return step(abs(x * 0.9 + uv.y - 0.27), 0.05);
	}
	return 0.0;
}

void fragment() {
	vec3 color;
	float rough = 0.82;
	float shine = 0.3;
	float edge = step(0.55, COLOR.g);
	if (region <= 1) {
		vec3 detail = texture(skin_detail, UV).rgb;
		vec2 hair = texture(skin_hair, UV).rg;
		color = skin_color * detail.r;
		// Warmer where the skin is thin, lips redder.
		color = mix(color, color * vec3(0.98, 0.62, 0.60), detail.g * 0.75);
		color = mix(color, hair_color * 0.75, clamp(detail.b * 0.85, 0.0, 1.0));
		color = mix(color, hair_color, clamp(hair.g * beard, 0.0, 0.85));
		color = mix(color, hair_color, hair.r * scalp);
		rough = 0.58;
		shine = 0.4;
		if (region == 1 && gloves) {
			color = glove_color;
			rough = 0.7;
		}
	} else if (region == 2) {
		float r = length(UV - vec2(0.5)) * 2.0;
		color = mix(vec3(0.03, 0.02, 0.015), vec3(0.17, 0.09, 0.045), smoothstep(0.16, 0.22, r));
		color = mix(color, vec3(0.74, 0.71, 0.68), smoothstep(0.42, 0.48, r));
		rough = 0.15;
		shine = 0.6;
	} else if (region <= 5) {
		float second = region == 5 ? 0.0 : pattern_mask(UV);
		if (region == 4) {
			// A plain panel behind the number keeps it readable on striped shirts.
			second *= 1.0 - step(abs(UV.x - 0.5), 0.15) * step(abs(UV.y - 0.24), 0.14);
			if (pattern == 4) {
				second = 0.0;
			}
			second = max(second, shirt_number(UV, vec2(0.5, 0.24), 0.21));
		} else if (region == 3) {
			second = mix(second, 1.0 - second, shirt_number(UV, vec2(0.41, 0.17), 0.07));
		}
		color = mix(shirt_color, trim_color, max(second, edge));
		color *= texture(folds, UV * 2.2).r * 1.22;
	} else if (region == 6) {
		color = mix(shorts_color, shorts_color * 0.8, edge) * texture(folds, UV * 1.9 + 0.37).r * 1.22;
	} else if (region == 7) {
		color = mix(socks_color, trim_color, edge) * (0.94 + 0.06 * sin(UV.x * 900.0));
	} else if (region == 8) {
		color = mix(boots_color, vec3(0.82), edge);
		rough = 0.35;
		shine = 0.5;
	} else {
		float strands = texture(folds, vec2(UV.x * 9.0, UV.y * 2.5)).r;
		color = hair_color * (0.55 + 0.75 * strands);
		rough = 0.75;
	}
	ALBEDO = color * mix(0.45, 1.0, COLOR.b);
	ROUGHNESS = rough;
	SPECULAR = shine;
}
