shader_type spatial;
render_mode cull_back;
// Everything beside the road (RoadSideMesh). COLOR.r is what a face is made of: the number in
// RoadSideMesh.Stuff over 32. UV is metres along the road and metres round the shape, except on
// grass blades, where UV.y runs from 0 at the ground to 1 at the tips.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"
#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://game/shaders/season.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3);
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float nearer : hint_range(0.0, 0.1) = 0.02; // As in road.gdshader.
uniform float moor_height = 190.0;
// Drawn whole up to the first distance, gone by the second (m).
uniform vec2 fade = vec2(720.0, 860.0);
// Nothing up to the first distance, whole from the second: for what takes over from something that fades.
uniform vec2 fade_in = vec2(0.0, 0.0);
uniform float lamps_lit : hint_range(0.0, 1.0) = 0.0;

uniform float sea_level = 0.0;
uniform float flowers = 1.0; // How many there are in the long grass, against summer.

group_uniforms colours;
uniform vec3 grass_color : source_color = vec3(0.27, 0.37, 0.12);
uniform vec3 long_grass_color : source_color = vec3(0.46, 0.46, 0.21);
uniform vec3 moor_grass_color : source_color = vec3(0.55, 0.47, 0.25);
uniform vec3 kerb_color : source_color = vec3(0.47, 0.46, 0.44);
uniform vec3 gravel_color : source_color = vec3(0.47, 0.43, 0.37);
uniform vec3 path_color : source_color = vec3(0.27, 0.265, 0.26);
uniform vec3 leaf_color : source_color = vec3(0.11, 0.23, 0.06);
uniform vec3 leaf_light_color : source_color = vec3(0.24, 0.37, 0.10);
uniform vec3 stone_color : source_color = vec3(0.40, 0.39, 0.36);
uniform vec3 lichen_color : source_color = vec3(0.70, 0.71, 0.66);
uniform vec3 metal_color : source_color = vec3(0.30, 0.21, 0.17);
uniform vec3 wood_color : source_color = vec3(0.36, 0.31, 0.25);
uniform vec3 gorse_color : source_color = vec3(0.86, 0.62, 0.05);
uniform vec3 gorse_green_color : source_color = vec3(0.13, 0.21, 0.06);

varying vec3 world_pos;
varying float sun_shade;
varying flat int stuff;
varying flat vec3 tint_raw; // The colour of its own that this face has (from RENDER on).

void vertex() {
	stuff = int(COLOR.r * 32.0 + 0.5);
	tint_raw = COLOR.gba;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

float hash_at(vec2 cell) {
	uvec2 u = uvec2(ivec2(cell));
	uint h = u.x * 1597334677u ^ u.y * 3812015801u;
	h = (h ^ (h >> 15u)) * 2654435769u;
	return float((h ^ (h >> 13u)) & 0xFFFFu) / 65535.0;
}

// Stones laid in rows: how far into a gap between two this is, and a number for the stone in y.
vec2 stones(vec2 at, vec2 size) {
	at /= size;
	float row = floor(at.y);
	at.x += hash_at(vec2(row, 9.0));
	vec2 in_stone = abs(fract(at) - 0.5) * 2.0;
	float pixel = max(fwidth(at.x), fwidth(at.y)) * 2.0;
	float gap = max(smoothstep(0.80 - pixel, 1.0, in_stone.x), smoothstep(0.72 - pixel, 1.0, in_stone.y));
	return vec2(mix(gap, 0.3, smoothstep(0.4, 1.5, pixel)), hash_at(vec2(floor(at.x), row)));
}

// A wall with a window in the middle of every whole square of UV: x counts windows, y storeys. Lit
// windows (by the house's own numbers) are given back in lit_window.
vec3 house_front(vec2 at, vec3 wall, inout float rough, inout float lit_window) {
	if (at.y < 0.0) {
		return wall * 0.75;
	}
	vec2 number = floor(at);
	vec2 off = abs(fract(at) - vec2(0.5, 0.55));
	vec2 pixel = fwidth(at) + 0.0001;
	vec2 frame = smoothstep(vec2(0.23, 0.265) + pixel, vec2(0.23, 0.265) - pixel, off);
	vec2 glass = smoothstep(vec2(0.195, 0.235) + pixel, vec2(0.195, 0.235) - pixel, off);
	float is_frame = frame.x * frame.y;
	// One bar across and one down, which melt away in the distance.
	float bars = max(smoothstep(0.012 + pixel.x, 0.012, off.x), smoothstep(0.012 + pixel.y, 0.012, off.y));
	float is_glass = glass.x * glass.y * (1.0 - bars * smoothstep(0.08, 0.02, max(pixel.x, pixel.y)));
	float own = hash_at(number + vec2(3.0, 17.0));
	vec3 pane = mix(vec3(0.03, 0.04, 0.05), vec3(0.2, 0.25, 0.3), fract(at.y) * (0.4 + 0.6 * own));
	// Curtains at the sides of some.
	pane = mix(pane, vec3(0.55, 0.5, 0.45), step(0.5, own) * smoothstep(0.12, 0.17, off.x) * 0.7);
	lit_window = is_glass * step(0.42, hash_at(number + vec2(11.0, 5.0))) * (0.5 + 0.5 * own);
	rough = mix(rough, 0.25, is_glass);
	return mix(mix(wall, vec3(0.86, 0.86, 0.83), is_frame), pane, is_glass);
}

void fragment() {
	vec3 tint = pow(tint_raw, vec3(2.2));
	float lit_window = 0.0;
	vec3 glow = vec3(0.0);
	vec2 world_xz = world_pos.xz + world_origin;
	float fine = texture(detail_noise, UV / 2.2).r;
	float mid = texture(detail_noise, world_pos.xz / 9.0).r;
	float broad = texture(detail_noise, world_pos.xz / 90.0).r;
	float moor = smoothstep(moor_height - 30.0, moor_height + 40.0, world_pos.y);
	vec3 grass = mix(mix(source_light(grass_color), source_light(long_grass_color), clamp(mid * 0.6 + broad * 0.6 - 0.2, 0.0, 1.0)), source_light(moor_grass_color), moor * 0.8);
	vec3 colour = vec3(1.0, 0.0, 1.0);
	float rough = 0.95;
	if (stuff == 0) {
		colour = grass * (0.65 + 0.6 * fine);
	} else if (stuff == 1) {
		colour = source_light(kerb_color) * (0.8 + 0.35 * fine) * (1.0 - 0.45 * smoothstep(0.97, 1.0, abs(fract(UV.x / 0.9) - 0.5) * 2.0));
		if (tint_raw.r > 0.5) { // Painted: one stone white, the next black. Far off the two run together.
			float at = UV.x / 1.8;
			float pixel = fwidth(at);
			float block = clamp((0.25 - abs(fract(at) - 0.5)) / max(pixel, 0.0001) + 0.5, 0.0, 1.0);
			colour = mix(vec3(0.035), vec3(0.82, 0.82, 0.79), mix(block, 0.5, smoothstep(0.35, 0.9, pixel))) * (0.85 + 0.25 * fine);
			rough = 0.7;
		}
	} else if (stuff == 2) {
		colour = source_light(path_color) * (0.8 + 0.4 * fine) * (0.9 + 0.2 * broad);
	} else if (stuff == 3) {
		float leaves = texture(detail_noise, UV / 0.8).r * 0.6 + fine * 0.4;
		colour = mix(source_light(leaf_color), source_light(leaf_light_color), smoothstep(0.3, 0.7, leaves + (broad - 0.5) * 0.5)) * (0.75 + 0.8 * leaves);
	} else if (stuff == 4) {
		vec2 stone = stones(UV + vec2(0.0, fine * 0.05), vec2(0.44, 0.21));
		colour = source_light(stone_color) * (0.7 + 0.5 * stone.y) * (0.8 + 0.4 * fine);
		colour = mix(colour, source_light(lichen_color), smoothstep(0.62, 0.8, mid * 0.6 + fine * 0.4) * 0.5);
		colour *= 1.0 - 0.6 * stone.x;
	} else if (stuff == 5) {
		float spots = texture(detail_noise, UV / 1.3 + 0.37).r;
		colour = mix(source_light(stone_color) * 0.75, source_light(lichen_color), smoothstep(0.45, 0.62, spots * 0.7 + mid * 0.3)) * (0.7 + 0.5 * fine);
	} else if (stuff == 6) {
		colour = source_light(metal_color) * (0.7 + 0.6 * fine);
		rough = 0.7;
	} else if (stuff == 7) {
		colour = source_light(wood_color) * (0.75 + 0.5 * fine);
	} else if (stuff == 8 || stuff == 11) { // Blades: pointed, each its own height and lean.
		float across = UV.x * (stuff == 8 ? 26.0 : 9.0);
		float pixel = fwidth(across);
		float blade = floor(across);
		float tall = 0.45 + 0.55 * hash_at(vec2(blade, 3.0));
		float lean = (hash_at(vec2(blade, 5.0)) - 0.5) * 0.7 * UV.y;
		float half_wide = 0.5 * (1.0 - UV.y / tall);
		float cover = half_wide - abs(fract(across) - 0.5 + lean * 0.5);
		// Far off a blade is thinner than a pixel: a softer edge that keeps the same amount of grass.
		if (mix(cover, tall * 0.6 - UV.y, smoothstep(0.5, 1.2, pixel)) < 0.0) {
			discard;
		}
		colour = (stuff == 8 ? grass * (0.55 + 0.75 * UV.y) : mix(source_light(leaf_color), source_light(leaf_light_color), UV.y) * 1.2) * (0.8 + 0.4 * hash_at(vec2(blade, 7.0)));
		// A few flowers at the tips.
		float flower = stuff == 11 ? 0.0 : step(1.0 - 0.035 * flowers, hash_at(vec2(blade, 11.0))) * step(tall * 0.68, UV.y);
		colour = mix(colour, hash_at(vec2(blade, 13.0)) > 0.4 ? vec3(0.85, 0.72, 0.12) : vec3(0.88, 0.88, 0.84), flower * (1.0 - moor));
	} else if (stuff == 9) {
		float bloom = texture(detail_noise, world_xz / 2.7 + world_pos.y * 0.31).r * 0.4 + texture(detail_noise, world_xz / 0.35 + world_pos.y * 2.3).r * 0.6;
		colour = mix(source_light(gorse_green_color), source_light(gorse_color), smoothstep(0.34, 0.62, bloom)) * (0.7 + 0.5 * fine);
	} else if (stuff == 12) { // Plaster and paint.
		colour = tint * (0.88 + 0.2 * fine);
		rough = 0.8;
	} else if (stuff == 13) {
		colour = house_front(UV, tint * (0.88 + 0.2 * fine), rough, lit_window);
	} else if (stuff == 14) { // Rows of tiles or slates.
		vec2 tile = vec2(UV.x / 0.3, UV.y / 0.26);
		float row = floor(tile.y);
		float pixel = max(fwidth(tile.y), fwidth(tile.x));
		float each = mix(hash_at(vec2(floor(tile.x + 0.5 * mod(row, 2.0)), row)), 0.5, smoothstep(0.4, 1.2, pixel));
		float edge = mix(smoothstep(0.25, 0.0, fract(tile.y)), 0.12, smoothstep(0.3, 1.0, pixel));
		colour = tint * (0.8 + 0.35 * each) * (1.0 - 0.45 * edge) * (0.85 + 0.3 * mid);
		rough = 0.75;
	} else if (stuff == 15) { // Arrows that point along UV.x.
		float across = UV.x + abs(UV.y - 0.5);
		float pixel = fwidth(across);
		float stripe = abs(fract(across) - 0.5) * 2.0;
		colour = mix(vec3(0.03), vec3(0.88), smoothstep(0.5 - pixel, 0.5 + pixel, stripe));
		rough = 0.5;
	} else if (stuff == 16) { // Flowers: round heads on green, thicker towards the top.
		vec2 cell = vec2(UV.x * 7.0, UV.y * 4.0);
		cell.x += 0.5 * mod(floor(cell.y), 2.0);
		vec2 number = floor(cell);
		vec2 off = fract(cell) - 0.5 - (vec2(hash_at(number), hash_at(number + 31.0)) - 0.5) * 0.4;
		float head = length(off) - 0.3 - 0.12 * hash_at(number + 7.0);
		float top = 0.7 + 0.3 * hash_at(vec2(floor(UV.x * 7.0), 21.0));
		if (UV.y > top) {
			discard;
		}
		bool bloom = head < 0.0 && UV.y > 0.3 && hash_at(number + 3.0) > 0.3;
		if (!bloom && fract(UV.x * 23.0) > 1.15 - UV.y * 0.8 && fwidth(UV.x) < 0.03) {
			discard;
		}
		colour = bloom ? tint * (0.75 + 0.4 * hash_at(number + 5.0)) : mix(source_light(leaf_color), source_light(leaf_light_color), UV.y) * (0.6 + 0.8 * fine);
	} else if (stuff == 17) { // Gravel: small stones, scattered where UV.y nears 0.
		vec2 at = world_xz / 0.075;
		float pixel = max(length(dFdx(at)), length(dFdy(at)));
		float clumps = texture(detail_noise, world_xz / 1.7).r;
		float stone = 0.5;
		float gap = 0.0;
		if (pixel < 1.0) { // Round stones: the nearest of those in the squares about.
			float nearest = 9.0;
			for (int one = 0; one < 9; one++) {
				vec2 square = floor(at) + vec2(float(one % 3 - 1), float(one / 3 - 1));
				float number = hash_at(square);
				float far = length(at - square - 0.2 - 0.6 * vec2(number, hash_at(square + 17.0)));
				if (far < nearest) {
					nearest = far;
					stone = hash_at(square + 5.0);
				}
			}
			gap = smoothstep(0.35, 0.75, nearest);
		}
		float distant = smoothstep(0.3, 0.95, pixel);
		if (UV.y < 0.995 && UV.y < 0.15 + 0.85 * mix(mix(stone, clumps, 0.55), clumps, distant)) {
			discard;
		}
		colour = source_light(gravel_color) * mix((0.72 + 0.6 * stone) * (1.0 - 0.45 * gap), 0.92, distant) * (0.7 + 0.35 * mid + 0.3 * clumps);
	} else if (stuff == 18) { // Blocks of paving, laid in a ring.
		vec2 stone = stones(UV, vec2(0.62, 0.42));
		colour = mix(vec3(0.42, 0.25, 0.19), vec3(0.45, 0.40, 0.34), stone.y) * (0.75 + 0.45 * fine) * (1.0 - 0.45 * stone.x);
	} else if (stuff == 19) { // Courses of brick, darker and lighter in bands where it was weathered.
		vec2 brick = stones(UV, vec2(0.23, 0.077));
		float weather = texture(detail_noise, vec2(UV.x * 0.02 + world_pos.x * 0.004, world_pos.y * 0.035)).r;
		colour = tint * (0.78 + 0.35 * brick.y) * (0.7 + 0.6 * weather) * (0.88 + 0.24 * mid);
		colour = mix(colour, vec3(0.42, 0.38, 0.33), 0.45 * brick.x);
	} else {
		colour = vec3(0.8, 0.78, 0.7);
		glow = vec3(1.0, 0.8, 0.5) * 3.0 * lamps_lit;
	}
	EMISSION = scene_colour(glow + vec3(1.0, 0.72, 0.38) * 0.9 * lit_window * lamps_lit);
	bool hard = stuff == 1 || stuff == 2 || stuff == 17 || stuff == 18; // Kerbs, paths, gravel and paving.
	if (hard || stuff == 14) {
		colour *= mix(1.0, 0.7, road_wet);
		rough = mix(rough, 0.4, road_wet);
	}
	if (snow_lie.x > 0.0 && stuff != 1 && stuff != 10 && stuff != 15) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		if (stuff == 8 || stuff == 11 || stuff == 16) { // Upright blades and twigs: on their tips.
			up = 0.35 + 0.5 * UV.y;
		}
		// Paths are cleared, more or less. Leaves and stone let it through here and there.
		float snow = snow_here(world_pos.y - sea_level, up, mid * 0.4 + broad * 0.3 + fine * 0.3, hard ? -0.35 : 0.2);
		colour = mix(colour, SNOW_COLOUR * (0.88 + 0.24 * fine), snow * 0.94);
	}
	// Thins out in a pattern of dots instead of vanishing at once.
	float gone = smoothstep(fade.x, fade.y, length(VERTEX));
	float dots = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (gone > 0.0 && dots < gone) {
		discard;
	}
	if (fade_in.y > 0.0 && dots >= smoothstep(fade_in.x, fade_in.y, length(VERTEX))) {
		discard;
	}
	ALBEDO = scene_colour(colour);
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
}
