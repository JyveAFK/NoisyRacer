shader_type spatial;
// The island's ground: beaches, a patchwork of fields with hedges on the low ground, gorse on the
// banks, heather and long golden grass on the moors, and rock on cliffs and steep faces.
// Made from NoiseTerrain's terrain.gdshader: vertex() and the cloud shadows are the same (keep them
// in step with it when the addon is updated), only the colours are the island's own.
// COLOR.g is forest cover, COLOR.b is 1 on a road's verges. COLOR.r and COLOR.a are not used here.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"
#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"
#include "res://addons/noise_terrain/shaders/tree_fade.gdshaderinc"
#include "res://addons/noise_terrain/shaders/cell_ease.gdshaderinc"
#include "res://addons/noise_terrain/shaders/fields.gdshaderinc" // Laid out by the terrain's `fields`.
#include "res://game/shaders/season.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sea_level = 0.0;
uniform float snow_line = 5000.0; // Set by NoiseTerrain; not used.
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3); // Towards the sun.
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;

group_uniforms moor;
uniform float moor_height = 190.0; // Fields give way to moorland about here (m).
uniform vec3 heather_color : source_color = vec3(0.23, 0.17, 0.15);
uniform vec3 heather_bloom_color : source_color = vec3(0.33, 0.23, 0.27);
uniform vec3 moor_grass_color : source_color = vec3(0.47, 0.41, 0.23);
uniform vec3 moor_green_color : source_color = vec3(0.27, 0.32, 0.13);
uniform vec3 gorse_color : source_color = vec3(0.80, 0.62, 0.08);

group_uniforms fields;
uniform vec3 pasture_pale_color : source_color = vec3(0.40, 0.50, 0.19); // Rough grass and verges.

group_uniforms ground;
uniform vec3 verge_color : source_color = vec3(0.30, 0.38, 0.15);
uniform float beach_top = 4.2; // Beach below about this height above the sea (m).
uniform sampler2D sand_map : hint_default_black, filter_linear, repeat_disable; // The beaches of a real place (PlaceSettings),
uniform vec4 sand_place = vec4(0.0); // where that picture begins (x, z) and its size (m), or 0 without one.
uniform sampler2D paved_map : hint_default_black, filter_linear, repeat_disable; // The same for the paved ground of a big city.
uniform vec4 paved_place = vec4(0.0);
uniform vec3 paved_color : source_color = vec3(0.40, 0.395, 0.385);
uniform vec4 crag_place = vec4(0.0); // The rock of a castle: its middle (x, z), how far it reaches (m), or 0 without one, and which way the castle looks.
uniform vec3 crag_color : source_color = vec3(0.60, 0.50, 0.36);
uniform vec3 beach_color : source_color = vec3(0.76, 0.69, 0.52);
uniform vec3 rock_color : source_color = vec3(0.33, 0.32, 0.31);
uniform vec3 forest_color : source_color = vec3(0.09, 0.19, 0.07); // Woods seen from afar.
uniform float forest_floor_strength : hint_range(0.0, 1.0) = 0.85;

varying vec3 world_pos;
varying vec3 world_normal;
varying float sun_shade;
varying float under_trees; // Shade from the trees round this point.
varying float tree_shadow; // Long shadows of trees, for past the real ones.

// How many levels coarser the shown cell across each edge is (z-, z+, x-, x+); set per cell
// by NoiseTerrain. Each edge has 8 numbers of 4 bits, one for every eighth of it. Edge points move
// onto the coarser cell's edge (CUSTOM0 holds the moves for 1 to 4 levels, CUSTOM2 for 5 to 8, UV.x
// which edge the point is on and how far along it, or which corner it is), so no crack or skirt
// wall shows.
instance uniform ivec4 edge_drop = ivec4(0);
// The same before the last change, and when that was, for each eighth of the four edges: they ease
// from one to the other.
instance uniform ivec4 edge_from = ivec4(0);
instance uniform vec4 edge_start_0 = vec4(-100.0);
instance uniform vec4 edge_start_1 = vec4(-100.0);
instance uniform vec4 edge_start_2 = vec4(-100.0);
instance uniform vec4 edge_start_3 = vec4(-100.0);
instance uniform vec4 edge_start_4 = vec4(-100.0);
instance uniform vec4 edge_start_5 = vec4(-100.0);
instance uniform vec4 edge_start_6 = vec4(-100.0);
instance uniform vec4 edge_start_7 = vec4(-100.0);


float edge_start(int e, int part) {
	vec4 starts = part < 4
			? (part < 2 ? (part == 0 ? edge_start_0 : edge_start_1) : (part == 2 ? edge_start_2 : edge_start_3))
			: (part < 6 ? (part == 4 ? edge_start_4 : edge_start_5) : (part == 6 ? edge_start_6 : edge_start_7));
	return starts[e];
}

// Ground normal (x, z) and forest cover of a coarser shape at this point, packed in 8 bits each by
// NoiseTerrain._coarser_shapes(). Returns the cell's own for its own shape, or if none is stored.
vec4 shape_look(vec4 stored, float levels, vec4 own) {
	float v = shape_value(stored, levels);
	if (v < 0.5) {
		return own;
	}
	float nx = floor(v / 65536.0) / 127.0 - 1.0;
	float nz = floor(mod(v, 65536.0) / 256.0) / 127.0 - 1.0;
	return vec4(nx, sqrt(max(1.0 - nx * nx - nz * nz, 0.0)), nz, mod(v, 256.0) / 255.0);
}

void vertex() {
	under_trees = UV.y;
	tree_shadow = UV2.x;
	if (UV.y > 0.0 || UV2.x > 0.0) { // UV2.y holds three whole numbers: level, shade left, shadow left.
		float m = tree_metric((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float level = floor(UV2.y / 65536.0);
		float shade_left = floor(mod(UV2.y, 65536.0) / 256.0) / 255.0;
		float shadow_left = mod(UV2.y, 256.0) / 255.0;
		under_trees = tree_shade_left(UV.y, shade_left, level, m);
		tree_shadow = tree_shade_left(UV2.x, shadow_left, level, m);
	}	int edge = int(UV.x);
	if (edge > 0) {
		int e = edge - 1;
		int part = min(int(fract(UV.x) / 0.875 * 8.0 + 0.01), 7);
		if (edge > 4) { // A corner, which has two edges: the coarser one counts, or the one that changed last.
			int row = (edge - 5) & 1;
			int column = (edge - 5) >> 1;
			e = row;
			part = column * 7;
			int drop = (edge_drop[e] >> (part * 4)) & 15;
			int other = (edge_drop[2 + column] >> (row * 28)) & 15;
			if (other > drop || (other == drop && edge_start(2 + column, row * 7) > edge_start(e, part))) {
				e = 2 + column;
				part = row * 7;
			}
		}
		int to = (edge_drop[e] >> (part * 4)) & 15;
		int from = (edge_from[e] >> (part * 4)) & 15;
		float move = to > 4 ? CUSTOM2[to - 5] : (to > 0 ? CUSTOM0[to - 1] : 0.0);
		if (from != to) {
			float old = from > 4 ? CUSTOM2[from - 5] : (from > 0 ? CUSTOM0[from - 1] : 0.0);
			move = mix(old, move, swap_progress(edge_start(e, part)));
		}
		VERTEX.y += move;
	}
	float eased = swap_progress(cell_ease.z);
	if (cell_ease.x + cell_ease.y * eased > 0.0 && (eased < 1.0 || cell_ease.y > 0.0)) {
		if (edge == 0) {
			VERTEX.y += mix(shape_value(CUSTOM0, cell_ease.x), shape_value(CUSTOM0, cell_ease.y), eased);
		}
		vec4 own = vec4(NORMAL, COLOR.g);
		vec4 look = mix(shape_look(CUSTOM1, cell_ease.x, own), shape_look(CUSTOM1, cell_ease.y, own), eased);
		NORMAL = normalize(look.xyz);
		COLOR.g = look.w;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	float n_fine = texture(detail_noise, xz / 16.0).r;
	float n_mid = texture(detail_noise, xz / 128.0).r;
	float n_big = texture(detail_noise, xz / 1024.0).r;

	// Fine bumps close to the camera.
	vec3 bump = texture(detail_normal, xz / 32.0).rgb * 2.0 - 1.0;
	n = normalize(n + vec3(bump.x, 0.0, bump.y) * 0.35 * smoothstep(500.0, 30.0, dist));

	float h = world_pos.y - sea_level;
	float slope = 1.0 - n.y;
	float forest = COLOR.g;

	// Low ground: fields, with rough grass on slopes too steep to farm.
	float moor = smoothstep(moor_height - 45.0, moor_height + 55.0, h + (n_big - 0.5) * 190.0 + (n_mid - 0.5) * 60.0);
	FieldLook field = field_look(xz + world_origin);
	vec3 rough_grass = mix(source_light(moor_green_color), source_light(pasture_pale_color), n_mid) * (0.75 + 0.5 * n_fine);
	vec3 low = field.ground * (0.82 + 0.36 * n_fine);
	low = mix(low, field.border * (0.7 + 0.6 * n_fine), field.border_share);
	low = mix(low, rough_grass, smoothstep(0.035, 0.075, slope + (n_mid - 0.5) * 0.02));

	// High ground: patches of heather, grass between them.
	// (n_wide has its own direction and an odd size, so the patches never line up into a pattern.)
	float n_wide = texture(detail_noise, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * xz / 409.6).r;
	float patches = smoothstep(0.34, 0.66, n_mid * 0.3 + n_wide * 0.45 + n_big * 0.25);
	vec3 heather = mix(source_light(heather_color), source_light(heather_bloom_color), smoothstep(0.35, 0.85, n_fine * 0.5 + n_wide * 0.5)) * (0.75 + 0.5 * n_fine);
	vec3 moor_grass = mix(source_light(moor_grass_color), source_light(moor_green_color), smoothstep(0.35, 0.65, n_big)) * (0.75 + 0.5 * n_fine);
	vec3 high = mix(moor_grass, heather, patches);
	vec3 colour = mix(low, high, moor);

	// Gorse in flower on the banks between the two.
	float banks = moor * (1.0 - moor) * 4.0;
	colour = mix(colour, source_light(gorse_color), banks * smoothstep(0.60, 0.68, n_fine * 0.6 + n_mid * 0.4) * 0.75);

	// Woods: the same weighting the trees are placed with, so tint and trees match.
	float trees_here = pow(clamp(forest, 0.0, 1.0), 0.6);
	colour = mix(colour, source_light(forest_floor_color) * (0.75 + 0.5 * n_mid), trees_here * forest_floor_strength);
	float canopy = trees_here * (1.0 - tree_drawn_share(tree_metric(world_pos)));
	colour = mix(colour, source_light(forest_color) * (0.7 + 0.6 * n_mid), canopy * 0.9);

	vec3 rock = source_light(rock_color) * (0.65 + 0.7 * n_fine * n_mid * 2.0);
	colour = mix(colour, rock, smoothstep(0.16, 0.30, slope + (n_mid - 0.5) * 0.12));
	colour = mix(colour, source_light(beach_color) * (0.9 + 0.2 * n_fine), smoothstep(beach_top, beach_top - 2.0, h + (n_mid - 0.5) * 2.0));
	// Mown grass beside the roads, dusty at the tarmac. (Far away the ground is too coarse for it.)
	float verge = COLOR.b * smoothstep(1500.0, 700.0, dist);
	vec3 verge_look = mix(mix(source_light(verge_color), source_light(pasture_pale_color) * 0.9, n_mid), mix(source_light(moor_grass_color), source_light(verge_color), 0.4), moor) * (0.7 + 0.6 * n_fine);
	verge = smoothstep(0.25, 0.75, verge + (n_fine - 0.5) * 0.7);
	colour = mix(colour, verge_look, verge * 0.85);
	// Bare sandstone in level beds where the rock under a castle is steep, grass on its ledges and on the bank below its front.
	if (crag_place.z > 0.0) {
		float reach = smoothstep(crag_place.z, crag_place.z * 0.75, distance(xz + world_origin, crag_place.xy));
		vec2 off = xz + world_origin - crag_place.xy;
		float ahead = dot(off, vec2(sin(crag_place.w), cos(crag_place.w)));
		float along = dot(off, vec2(cos(crag_place.w), -sin(crag_place.w)));
		reach *= 1.0 - smoothstep(8.0, 14.0, ahead) * (1.0 - smoothstep(38.0, 52.0, abs(along) + (n_mid - 0.5) * 10.0));
		float bed = texture(detail_noise, vec2(world_pos.y / 9.0, n_big * 0.4)).r;
		vec3 stone = source_light(crag_color) * (0.42 + 0.7 * bed + 0.5 * n_fine);
		colour = mix(colour, stone, reach * smoothstep(0.13, 0.24, slope + (n_fine - 0.5) * 0.1 + (n_mid - 0.5) * 0.06));
	}
	// Real beaches, however high they lie: with an uneven edge, ripples of wetter sand lower down.
	float sand = 0.0;
	if (sand_place.z > 0.0) {
		vec2 at = (xz + world_origin - sand_place.xy) / sand_place.zw;
		sand = texture(sand_map, at).r * step(abs(at.x - 0.5), 0.5) * step(abs(at.y - 0.5), 0.5);
		sand = smoothstep(0.3, 0.7, sand + (n_fine - 0.5) * 0.3 + (n_mid - 0.5) * 0.2);
		colour = mix(colour, source_light(beach_color) * (0.86 + 0.2 * n_fine + 0.12 * (n_mid - 0.5)), sand);
	}
	if (paved_place.z > 0.0) {
		vec2 at = (xz + world_origin - paved_place.xy) / paved_place.zw;
		float paved = texture(paved_map, at).r * step(abs(at.x - 0.5), 0.5) * step(abs(at.y - 0.5), 0.5);
		paved = smoothstep(0.35, 0.65, paved + (n_fine - 0.5) * 0.2);
		// Concrete in fields of 3 m, each a little different, with a joint between them that is gone from afar.
		vec2 field_at = (xz + world_origin) / 3.0;
		vec2 joint = smoothstep(0.485, 0.5, abs(fract(field_at) - 0.5));
		float shade = fract(sin(dot(floor(field_at), vec2(12.99, 78.23))) * 43758.5) * smoothstep(120.0, 40.0, dist);
		vec3 slabs = source_light(paved_color) * (0.78 + 0.3 * n_mid + 0.14 * n_fine + 0.1 * shade) * (1.0 - 0.35 * max(joint.x, joint.y) * smoothstep(60.0, 15.0, dist));
		colour = mix(colour, slabs * mix(1.0, 0.75, road_wet), paved);
	}
	colour *= mix(1.0, 0.86, road_wet);
	// Snow, not on the beach or steep rock, and more of it at the roadside, where the road was cleared.
	float snow = snow_here(h, 1.0 - slope * 1.6, n_mid * 0.45 + n_big * 0.25 + n_fine * 0.3, verge * 0.25) * smoothstep(beach_top - 1.0, beach_top + 2.0, h) * (1.0 - sand);
	snow *= 1.0 - max(field.border_share * (1.0 - moor) * 0.6, canopy * 0.55);
	colour = mix(colour, SNOW_COLOUR * (0.9 + 0.2 * n_fine), snow * 0.94);
	colour *= tree_shade(under_trees, world_pos, -VERTEX.z);
	colour *= mix(1.0, 0.55, smoothstep(0.4, -4.0, h)); // Wet sand, and ground under water.

	ALBEDO = scene_colour(colour);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
	sun_shade *= tree_cast_light(tree_shadow, world_pos, -VERTEX.z);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
}
