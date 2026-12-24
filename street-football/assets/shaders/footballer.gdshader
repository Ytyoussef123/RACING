shader_type spatial;
// One footballer in one material: skin, eyes, kit, socks, boots or hair, picked by the region baked
// in the mesh (tools/players/outfit.py: REGIONS). COLOR: r region / 15, g trim (edges of the
// clothes, boot soles; hair: 0 thick .. 1 skin), b ambient shade, a how far ahead of the middle of the body (0.5 + 2 x meters).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Numbers: data/config/body.json (cloth_*), set by BodyDress.
// Where the loose cloth goes (meters, body axes, ClothSway) and how much it flutters (meters).
uniform vec3 sway = vec3(0.0);
uniform float flutter = 0.0;
// Steepest slope of the folds, how dark they are inside, light caught by the fibers at the outline.
uniform float fold_slope = 0.9;
uniform float fold_shade = 0.3;
uniform float sheen = 0.5;
// White cloth is not brighter than this, or it burns out in the sun.
uniform float cloth_white = 0.8;
// Where the sleeves are sewn, meters from the middle.
uniform float sleeve_seam = 0.205;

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
// Slope and height of the folds (tools/players/cloth_map.py), of short curly hair (refine_bodies.py).
uniform sampler2D cloth_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_map : filter_linear_mipmap, repeat_enable;
// Tiles of hair per meter (long hair is stretched along its strands) and how steep the curls are.
uniform float hair_tiles = 9.0;
uniform float hair_slope = 0.8;
uniform float hair_stretch = 1.0;
// Light that comes through the skin at the outline of the face and arms.
uniform float skin_glow = 0.35;

varying flat int region;

// The clothes are loose at the bottom of the shirt, of the shorts and of the sleeves (UV: meters
// from the middle and below the neck).
void vertex() {
	region = int(COLOR.r * 15.0 + 0.5);
	float loose = 0.0;
	if (region == 3 || region == 4) {
		loose = smoothstep(0.22, 0.62, UV.y);
	} else if (region == 5) {
		loose = 0.4 * smoothstep(0.24, 0.40, abs(UV.x - 0.5));
	} else if (region == 6) {
		loose = 0.8 * smoothstep(0.55, 0.92, UV.y);
	}
	if (loose > 0.0) {
		float wave = sin(TIME * 17.0 + UV.y * 21.0 + UV.x * 13.0) + 0.6 * sin(TIME * 27.0 - UV.x * 31.0);
		// Cloth goes away from the body freely, but hardly into it.
		float out_of = dot(sway, NORMAL);
		vec3 away = sway - NORMAL * min(out_of, 0.0) * 0.85;
		VERTEX += loose * (away + NORMAL * flutter * wave);
	}
}

// A clean edge at any distance: `d` above 0 is inside.
float cut(float d) {
	float w = max(fwidth(d), 0.00001) * 0.7;
	return smoothstep(-w, w, d);
}

// The normal on cloth that goes up by `slope` along the UV axes (meters), without stored tangents.
vec3 relief(vec3 normal, vec3 at, vec2 uv, vec2 slope) {
	vec3 across = cross(dFdy(at), normal);
	vec3 along = cross(normal, dFdx(at));
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 right = across * ux.x + along * uy.x;
	vec3 down = across * ux.y + along * uy.y;
	float size = sqrt(max(max(dot(right, right), dot(down, down)), 1e-20)) * sign(dot(dFdx(at), across));
	return normalize(normal - (right * slope.x + down * slope.y) / size);
}

// Where this point is on the cloth laid flat, in meters (the UV of the kit is seen from the front:
// it would stretch the folds on his sides).
vec2 on_cloth(vec2 uv, float ahead) {
	vec2 at = vec2(uv.x - 0.5, ahead - 0.015);
	if (region <= 5 && abs(at.x) > sleeve_seam) {
		return vec2(at.y * 1.5 + uv.y, abs(at.x));
	}
	float turned = at.y > 0.0 ? atan(at.x, at.y) : 3.1416 + atan(-at.x, -at.y);
	return vec2(turned * 0.16, uv.y);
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
		return cut(0.19 - abs(fract(x / 0.075) - 0.5));
	} else if (pattern == 2) {
		return cut(0.045 - abs(uv.y - 0.27));
	} else if (pattern == 3) {
		return cut(0.25 - abs(fract(uv.y / 0.13) - 0.5));
	} else if (pattern == 4) {
		return cut(x);
	} else if (pattern == 5) {
		return cut(0.05 - abs(x * 0.9 + uv.y - 0.27));
	}
	return 0.0;
}

void fragment() {
	vec3 color;
	float rough = 0.82;
	float shine = 0.3;
	float edge = cut(COLOR.g - 0.72);
	vec2 flat_at = on_cloth(UV, (COLOR.a - 0.5) * 0.5);
	vec3 fold = vec3(0.5, 0.5, -1.0);
	if (region <= 1) {
		vec3 detail = texture(skin_detail, UV).rgb;
		vec2 hair = texture(skin_hair, UV).rg;
		color = skin_color * detail.r;
		// Warmer where the skin is thin, lips redder.
		color = mix(color, color * vec3(0.98, 0.62, 0.60), detail.g * 0.75);
		color = mix(color, hair_color * 0.75, clamp(detail.b, 0.0, 0.92));
		color = mix(color, hair_color, clamp(hair.g * beard, 0.0, 0.85));
		color = mix(color, hair_color, hair.r * scalp);
		// The skin is softer and warmer where it turns away; short hair does not shine.
		color *= 1.0 + skin_glow * vec3(1.0, 0.72, 0.6) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		rough = mix(0.56, 0.85, hair.r * scalp) + detail.r * 0.08;
		shine = mix(0.4, 0.15, hair.r * scalp);
		if (region == 1 && gloves) {
			color = glove_color;
			rough = 0.7;
		}
	} else if (region == 2) {
		float r = length(UV - vec2(0.5)) * 2.0;
		color = mix(vec3(0.03, 0.02, 0.015), vec3(0.17, 0.09, 0.045), smoothstep(0.16, 0.22, r));
		color = mix(color, vec3(0.62, 0.59, 0.56), smoothstep(0.42, 0.48, r));
		rough = 0.15;
		shine = 0.6;
	} else if (region <= 5) {
		// The pattern stops at the seam of the sleeves, a thin darker line.
		float seam = abs(UV.x - 0.5) - sleeve_seam;
		float second = region == 5 ? 0.0 : pattern_mask(UV) * cut(-seam);
		if (region == 4) {
			// A plain panel behind the number keeps it readable on striped shirts.
			second *= 1.0 - cut(0.15 - abs(UV.x - 0.5)) * cut(0.14 - abs(UV.y - 0.24));
			// Halves and the sash are on the front only.
			if (pattern >= 4) {
				second = 0.0;
			}
			second = max(second, shirt_number(UV, vec2(0.5, 0.24), 0.21));
		} else if (region == 3) {
			second = mix(second, 1.0 - second, shirt_number(UV, vec2(0.41, 0.17), 0.07));
		}
		color = min(mix(shirt_color, trim_color, max(second, edge)), vec3(cloth_white));
		color *= region == 5 ? 1.0 : 1.0 - 0.25 * cut(0.0015 - abs(seam)) * (1.0 - smoothstep(0.001, 0.003, fwidth(UV.x)));
		fold = texture(cloth_map, flat_at * 1.7 + vec2(float(number) * 0.37 + (region == 4 && seam < 0.0 ? 0.5 : 0.0), 0.0) + sway.xz).rgb;
	} else if (region == 6) {
		color = min(mix(shorts_color, shorts_color * 0.8, edge), vec3(cloth_white));
		fold = texture(cloth_map, flat_at * 2.1 + vec2(float(number) * 0.61, 0.3) + sway.xz).rgb;
	} else if (region == 7) {
		color = min(mix(socks_color, trim_color, edge), vec3(cloth_white));
		// Ribs, gone when they are thinner than a pixel.
		color *= 1.0 - 0.10 * (0.5 + 0.5 * sin(UV.x * 900.0)) * (1.0 - smoothstep(1.0, 3.0, fwidth(UV.x * 900.0)));
	} else if (region == 8) {
		color = mix(boots_color, vec3(0.82), edge);
		rough = 0.35;
		shine = 0.5;
	} else {
		vec2 at = UV * hair_tiles * vec2(1.0, hair_stretch);
		vec3 curl = texture(hair_map, at).rgb;
		// Thinner and thinner toward its edge, the hollows between the curls first.
		float skin = smoothstep(0.0, 0.35, COLOR.g * 1.35 - 0.7 * curl.z);
		vec3 shaved = mix(hair_color, skin_color * 0.8, 0.2 + 0.8 * smoothstep(0.45, 1.0, COLOR.g));
		color = mix(hair_color * (0.5 + 0.9 * curl.z), shaved, skin);
		NORMAL = relief(NORMAL, VERTEX, at, (curl.xy * 2.0 - 1.0) * hair_slope * (1.0 - skin));
		rough = 0.8;
		shine = 0.2;
	}
	if (fold.z >= 0.0) {
		color *= 1.0 - fold_shade * (1.0 - fold.z);
		NORMAL = relief(NORMAL, VERTEX, flat_at, (fold.xy * 2.0 - 1.0) * fold_slope * (region == 6 ? 0.6 : 1.0));
		rough = 0.88;
		shine = 0.2;
		color *= 1.0 + sheen * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	}
	ALBEDO = color * mix(0.45, 1.0, COLOR.b);
	ROUGHNESS = rough;
	SPECULAR = shine;
}
