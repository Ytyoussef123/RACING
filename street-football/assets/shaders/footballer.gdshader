shader_type spatial;
// One footballer in one material: skin, eyes, kit, socks, boots or hair, picked by the region baked
// in the mesh (tools/players/outfit.py: REGIONS). COLOR: r region / 15, g trim (edges of the
// clothes, boot soles; hair: 0 thick .. 1 skin; skin: 1 on the head), b ambient shade, a how far ahead of the middle of the body (0.5 + 2 x meters).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/cloth.gdshaderinc"

// Numbers: data/config/body.json (cloth_*), set by BodyDress.
// Steepest slope of the folds.
uniform float fold_slope = 0.9;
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
// Photographs of skin divided by their own tone, for the body and for the head (HEAD: its place in the uv
// layout: x, y, width, height), hair painted on the head (r scalp, g beard, b eyebrows), an eye
// (tools/players/skin_photos.py).
const vec4 HEAD = vec4(0.63, 0.17, 0.37, 0.69);
const float PHOTO_TONE = 4.67; // 1 / the linear value of 0.5
uniform sampler2D body_skin : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D head_skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D head_marks : filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_map : source_color, filter_linear_mipmap, repeat_disable;
// Lightens the iris (1: dark brown).
uniform vec3 eye_tint = vec3(1.0);
// He blinks every so many seconds, in this long.
uniform float blink_period = 3.7;
uniform float blink_seconds = 0.16;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
// Slope and height of the folds of real shirts and shorts (tools/players/kit_folds.py), of short curly hair (refine_bodies.py).
uniform sampler2D kit_folds : filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_map : filter_linear_mipmap, repeat_enable;
// Tiles of hair per meter (long hair is stretched along its strands) and how steep the curls are.
uniform float hair_tiles = 9.0;
uniform float hair_slope = 0.8;
uniform float hair_stretch = 1.0;
// Light that comes through the skin at the outline of the face and arms.
uniform float skin_glow = 0.35;
// The photographs are darkened by this much for the sun of the courts.
uniform float skin_light = 0.6;
// The clothes are darkened by this much, for the same reason.
uniform float cloth_light = 0.85;
// Where the shirt ends over the shorts (UV: meters below the neck), how dark the shorts are under its edge when he
// stands and when he lifts his thigh into it, and how long that shade is (meters).
uniform float hem = 0.622;
uniform float hem_shade = 0.2;
uniform float hem_shade_lifted = 0.5;
uniform float hem_length = 0.09;
// How much the folds of kit_folds.png show in the color.
uniform float folds_high = 0.9;
// Black cloth keeps this much light, more on its folds than between them, or his shorts are a flat black shape.
uniform float cloth_black = 0.11;
// The light on his shaded side, as on the photographed men (footballer_photo.gdshader).
uniform float shade_fill = 0.0;
// How strong he is: the clothes stand this far out (meters). Gloves are this thick.
uniform float build = 0.0;
uniform float glove_thick = 0.005;
// His own face, meters out (+) or in: jaw, cheeks, nose, chin.
uniform vec4 face_shape = vec4(0.0);

varying flat int region;

// Where he is in kit_folds.png (across for his front, across for his back, down): once around him the picture ends and
// begins again, and no triangle may reach over that place.
varying vec3 laid;

// The rows of kit_folds.png (shirts, shorts: where the first one starts and how tall one is) and its size.
const vec2 SHIRTS = vec2(0.0, 0.3125);
const vec2 SHORTS = vec2(0.625, 0.1875);
const vec2 FOLDS_SIZE = vec2(1024.0, 2048.0);

// The cloth laid flat. `ahead`: meters in front of the middle of the body. Everybody has one of two shirts and shorts, as
// they are or turned over.
vec3 lay(vec2 uv, float ahead) {
	float side = uv.x < 0.5 ? -1.0 : 1.0;
	vec2 at = vec2(uv.x - 0.5, ahead - 0.015);
	vec3 there = vec3(atan(at.x, at.y) / TAU + 0.5, atan(-at.x, -at.y) / TAU + 1.0, uv.y / hem);
	vec2 row = SHIRTS;
	if (region == 5) {
		// A sleeve takes a piece of the front of the shirt, its end under the arm.
		there.xy = vec2(0.5 + 0.055 * atan(ahead + 0.01, 0.085 - uv.y));
		there.z = abs(at.x) / hem;
	} else if (region == 6) {
		// Half of the picture is the left leg, its outside in the middle.
		float turned = fract(atan(at.x * side - 0.105, at.y) / TAU + 0.25) - 0.5;
		there.xy = vec2(0.25 + 0.5 * side * turned) + (side < 0.0 ? vec2(-0.5, 0.5) : vec2(0.0));
		there.z = (uv.y - 0.60) / 0.335;
		row = SHORTS;
	}
	there.xy *= (number & 1) == 1 ? -1.0 : 1.0;
	there.z = row.x + row.y * (float((number >> 1) & 1) + clamp(there.z, 0.004, 0.996));
	return there;
}

// 1 in the middle of a spot, 0 far from it.
float spot(vec2 at, vec2 middle, vec2 size) {
	vec2 d = (at - middle) / size;
	return exp(-dot(d, d));
}

void vertex() {
	region = int(COLOR.r * 15.0 + 0.5);
	laid = region >= 3 && region <= 6 ? lay(UV, (COLOR.a - 0.5) * 0.5) : vec3(0.0);
	bool dressed = region >= 3 && region <= 7;
	int part = PART_SHIRT;
	float loose = 0.0;
	float ahead = (COLOR.a - 0.5) * 0.5;
	// Where he is on the cloth laid flat, as cloth_moves wants it: how far round, and down.
	// (His back is painted mirrored: its left half is on his right.)
	vec2 flat_at = vec2(atan((UV.x - 0.5) * (region == 4 ? -1.0 : 1.0), ahead - 0.015) / TAU + 0.5, UV.y);
	float side = UV.x < 0.5 ? -1.0 : 1.0;
	if (region == 3 || region == 4) {
		loose = smoothstep(0.22, 0.62, UV.y);
	} else if (region == 5) {
		part = PART_SLEEVE;
		loose = 0.5 * smoothstep(0.24, 0.40, abs(UV.x - 0.5));
		flat_at = vec2(atan(ahead + 0.01, 0.085 - UV.y) / TAU + 0.5, abs(UV.x - 0.5) - 0.19);
	} else if (region == 6) {
		part = PART_SHORTS;
		loose = 0.8 * smoothstep(0.60, 0.92, UV.y) * (0.35 + 0.65 * smoothstep(0.02, 0.10, abs(UV.x - 0.5)));
		flat_at.x = atan(ahead - 0.015, (UV.x - 0.5) * side - 0.105) / TAU + 0.5;
	} else {
		part = PART_SOCK;
	}
	flat_at.x += side < 0.0 && (part == PART_SLEEVE || part == PART_SHORTS) ? 2.0 : 0.0;
	vec3 cloth_place;
	vec4 live;
	cloth_moves(VERTEX, NORMAL, part, flat_at.x, flat_at.y, loose, cloth_place, live);
	// The cloth on a thigh that is lifted looks up.
	cloth_at = vec4(cloth_place, smoothstep(0.1, 0.8, NORMAL.y));
	cloth_live = live * float(dressed);
	if (dressed) {
		// Nothing at the collar and at the ankles, where the skin shows.
		float share = region <= 5 ? smoothstep(0.03, 0.16, UV.y) : region == 7 ? 0.4 : 1.0;
		VERTEX += NORMAL * build * share;
	} else if (region == 1 && gloves) {
		VERTEX += NORMAL * glove_thick;
	} else if (region == 0 && COLOR.g > 0.5) {
		// Where it is on the head seen flat: x down the face, y across it (0: the middle).
		vec2 at = (UV - HEAD.xy) / HEAD.zw;
		at.y = abs(at.y - 0.5);
		VERTEX += NORMAL * (face_shape.x * spot(at, vec2(0.80, 0.15), vec2(0.07, 0.07))
			+ face_shape.y * spot(at, vec2(0.70, 0.10), vec2(0.05, 0.04))
			+ face_shape.z * spot(at, vec2(0.655, 0.0), vec2(0.035, 0.022))
			+ face_shape.w * spot(at, vec2(0.86, 0.0), vec2(0.04, 0.05)));
	}
}

// A clean edge at any distance: `d` above 0 is inside.
float cut(float d) {
	float w = max(fwidth(d), 0.00001) * 0.7;
	return smoothstep(-w, w, d);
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

// `ahead`: meters in front of the middle of the body. On his sides the stripes go on around him.
float pattern_mask(vec2 uv, float ahead) {
	float x = uv.x - 0.5;
	if (pattern == 1) {
		float around = max(0.0, 0.11 - abs(ahead - 0.015)) * smoothstep(0.10, 0.17, abs(x)) * smoothstep(0.20, 0.30, uv.y);
		x += sign(x) * around;
	}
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
	bool cloth = false;
	if (region <= 1) {
		vec3 hair = vec3(0.0);
		vec3 photo;
		if (region == 0 && COLOR.g > 0.5) {
			vec2 at = (UV - HEAD.xy) / HEAD.zw;
			photo = texture(head_skin, at).rgb;
			hair = texture(head_marks, at).rgb;
		} else {
			photo = texture(body_skin, UV).rgb;
		}
		color = skin_color * photo * PHOTO_TONE * skin_light;
		color = mix(color, hair_color * 0.7, clamp(hair.b * 0.95, 0.0, 1.0));
		color = mix(color, hair_color, clamp(hair.g * beard, 0.0, 0.85));
		// Short hair: its grain shows where it is cut close.
		float grain = texture(hair_map, UV * 26.0).b;
		color = mix(color, hair_color * (0.55 + 0.7 * grain), clamp(hair.r * scalp * (0.82 + 0.36 * grain), 0.0, 1.0));
		// The skin is softer and warmer where it turns away; short hair does not shine.
		color *= 1.0 + skin_glow * vec3(1.0, 0.72, 0.6) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		rough = mix(0.58, 0.85, hair.r * scalp);
		shine = mix(0.4, 0.15, hair.r * scalp);
		if (region == 1 && gloves) {
			color = glove_color;
			rough = 0.7;
		}
	} else if (region == 2) {
		float r = length(UV - vec2(0.5)) * 2.0;
		color = texture(eye_map, UV).rgb * mix(eye_tint, vec3(0.8), smoothstep(0.40, 0.46, r));
		// In the shadow of the upper lid.
		color *= 1.0 - 0.55 * smoothstep(0.0, 0.4, (UV.y - 0.5) * 2.0);
		rough = 0.12;
		shine = 0.6;
		// Each one blinks at his own time.
		float shut = 1.0 - abs(mod(TIME + float(number) * 1.37, blink_period) / blink_seconds * 2.0 - 1.0);
		if (shut > 0.0 && UV.y - 0.5 > mix(0.4, -0.4, shut)) {
			color = skin_color * 0.8;
			rough = 0.6;
			shine = 0.3;
		}
	} else if (region <= 5) {
		// The pattern stops at the seam of the sleeves, a thin darker line.
		float seam = abs(UV.x - 0.5) - sleeve_seam;
		float second = region == 5 ? 0.0 : pattern_mask(UV, (COLOR.a - 0.5) * 0.5) * cut(-seam);
		if (region == 4) {
			// A plain panel behind the number keeps it readable on striped shirts.
			second *= 1.0 - cut(0.15 - abs(UV.x - 0.5)) * cut(0.14 - abs(UV.y - 0.24));
			// Halves and the sash are on the front only.
			if (pattern >= 4) {
				second = 0.0;
			}
			second = max(second, shirt_number(UV, vec2(0.5, 0.24), 0.21));
		} else if (region == 3) {
			// A plain patch behind the small number too.
			second *= 1.0 - cut(0.048 - abs(UV.x - 0.41)) * cut(0.045 - abs(UV.y - 0.17)) * (pattern == 1 || pattern == 3 ? 1.0 : 0.0);
			second = mix(second, 1.0 - second, shirt_number(UV, vec2(0.41, 0.17), 0.07));
		}
		color = min(mix(shirt_color, trim_color, max(second, edge)), vec3(cloth_white));
		if (region == 3) {
			// The badge of the club on his heart: a shield with a band across.
			vec2 at = vec2(UV.x - 0.585, UV.y - 0.17);
			float half_wide = 0.021 * sqrt(clamp((0.030 - at.y) / 0.040, 0.0, 1.0));
			float shield = min(half_wide - abs(at.x), at.y + 0.026);
			// Under its point there is nothing.
			float here = 1.0 - smoothstep(0.0320, 0.0330, at.y);
			color = mix(color, shirt_color * 0.3, here * cut(min(shield, 0.030 - at.y) + 0.0025));
			color = mix(color, min(trim_color, vec3(cloth_white)), here * cut(shield));
			vec3 inside = mix(shorts_color, shirt_color, cut(0.006 - abs(at.y + 0.004 + at.x * 0.5)));
			color = mix(color, min(inside, vec3(cloth_white)), here * cut(shield - 0.004));
		}
		color *= region == 5 ? 1.0 : 1.0 - 0.25 * cut(0.0015 - abs(seam)) * (1.0 - smoothstep(0.001, 0.003, fwidth(UV.x)));
		cloth = true;
	} else if (region == 6) {
		color = min(mix(shorts_color, shorts_color * 0.8, edge), vec3(cloth_white));
		// In the shade of the shirt that hangs over them, more when the thigh comes up under it.
		float lifted = cloth_at.w;
		color *= 1.0 - mix(hem_shade, hem_shade_lifted, lifted) * (1.0 - smoothstep(0.0, hem_length * (1.0 + lifted), UV.y - hem));
		cloth = true;
	} else if (region == 7) {
		color = min(mix(socks_color, trim_color, edge), vec3(cloth_white));
		// Ribs, gone when they are thinner than a pixel.
		color *= 1.0 - 0.10 * (0.5 + 0.5 * sin(UV.x * 900.0)) * (1.0 - smoothstep(1.0, 3.0, fwidth(UV.x * 900.0)));
	} else if (region == 8) {
		// Uv: across the foot (0.5 + 5 x meters), up from the ground (10 x meters).
		vec2 at = vec2(abs(UV.x - 0.5) * 0.2, UV.y * 0.1);
		float ahead = (COLOR.a - 0.5) * 0.5;
		vec3 second = dot(boots_color, vec3(0.33)) > 0.35 ? vec3(0.03) : vec3(0.8);
		// Two slanted bands on the sides, laces on the tongue, the lining at the ankle, the sole.
		float slant = ahead - at.y * 0.7;
		float bands = max(cut(0.006 - abs(slant - 0.030)), cut(0.004 - abs(slant - 0.050))) * cut(at.x - 0.020) * cut(0.055 - at.y);
		float tongue = cut(0.014 - at.x) * cut(ahead - 0.005) * cut(0.095 - ahead);
		float laces = tongue * cut(0.0022 - abs(mod(ahead, 0.013) - 0.0065));
		color = mix(boots_color, second, bands);
		color = mix(color, boots_color * 0.45, tongue);
		color = mix(color, vec3(0.8), laces);
		color = mix(color, vec3(0.03), cut(at.y - 0.074));
		color = mix(color, second, cut(0.013 - at.y));
		rough = 0.38;
		shine = 0.5;
	} else {
		vec2 at = UV * hair_tiles * vec2(1.0, hair_stretch);
		vec3 curl = texture(hair_map, at).rgb;
		// Thinner and thinner toward its edge, the hollows between the curls first.
		float skin = smoothstep(0.0, 0.35, COLOR.g * 1.35 - 0.7 * curl.z);
		// Past its edge there is only the head under it, with its short hair.
		if (skin > 0.6) {
			discard;
		}
		color = hair_color * (0.45 + 1.0 * curl.z);
		NORMAL = relief(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dFdx(at), dFdy(at), (curl.xy * 2.0 - 1.0) * hair_slope * (1.0 - skin));
		rough = 0.62;
		shine = 0.35;
	}
	if (region >= 3 && region <= 7) {
		color *= cloth_light;
	}
	if (cloth) {
		// The folds here: slope around him and down, height.
		bool front = COLOR.a > 0.5;
		vec3 step_x = dFdx(laid);
		vec3 step_y = dFdy(laid);
		vec2 ux = vec2(front ? step_x.x : step_x.y, step_x.z) * FOLDS_SIZE;
		vec2 uy = vec2(front ? step_y.x : step_y.y, step_y.z) * FOLDS_SIZE;
		vec3 fold = textureLod(kit_folds, vec2(front ? laid.x : laid.y, laid.z), 0.5 * log2(max(dot(ux, ux), dot(uy, uy)))).rgb;
		NORMAL = relief(NORMAL, dFdx(VERTEX), dFdy(VERTEX), ux, uy, (fold.xy * 2.0 - 1.0) * fold_slope * (region == 5 ? 0.35 : 1.0));
		// Their tops are paler, the hollows between them dark: those of real shirts, and those that come and go.
		float high = clamp(0.5 + (fold.z - 0.5) * folds_high * (region == 5 ? 0.35 : 1.0), 0.0, 1.0);
		NORMAL = cloth_folded(NORMAL, VERTEX, 1.0, high);
		float most = max(color.r, max(color.g, color.b));
		// Black cloth keeps a little light, or its folds are one flat black shape.
		color += cloth_black * (1.0 - smoothstep(0.02, 0.14, most)) * vec3(0.985, 0.98, 1.025);
		color *= fold_light(high, smoothstep(0.1, 0.7, most));
		rough = 0.95;
		shine = 0.0;
	}
	float worn = cloth || region == 7 ? 1.0 : 0.0;
	shine *= 1.0 - worn;
	ALBEDO = color * mix(0.45, 1.0, COLOR.b);
	ROUGHNESS = rough;
	SPECULAR = shine;
	// The shaded side of him keeps his forms.
	float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float pale = smoothstep(0.05, 0.4, max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
	EMISSION = ALBEDO * mix(shade_fill, cloth_fill, worn * (1.0 - pale)) * mix(0.35, 1.4, up);
	cloth_seen = vec2(worn, shine);
}

void light() {
	cloth_light_on(NORMAL, LIGHT, VIEW, LIGHT_COLOR * ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
