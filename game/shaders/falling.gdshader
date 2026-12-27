shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, skip_vertex_transform;
// Snow, rain, leaves or petals falling round the camera (Weather, game/season/weather.gd).
//
// One MultiMesh of quads, each instance's origin a random point in a box. The box is wrapped
// round the camera here, so what falls is the same thickness however fast the bike goes, and
// nothing has to be moved from code. The box's x and z must divide 4096 m (the floating
// origin's step), so nothing jumps when the origin moves.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"

uniform vec3 box = vec3(64.0, 40.0, 64.0);
uniform vec3 drift = vec3(0.6, -1.4, 0.3); // m/s, y down.
uniform float sway = 0.5; // m it wanders from side to side.
uniform vec2 size = vec2(0.09, 0.09); // m, width and height.
uniform vec3 colour_a : source_color = vec3(1.0);
uniform vec3 colour_b : source_color = vec3(1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
// 0: a round flake facing the camera. 1: a streak along the way it falls. 2: a tumbling leaf.
uniform int shape = 0;
uniform vec3 camera_velocity = vec3(0.0); // Slants and stretches what falls at speed.
uniform float exposure = 0.018; // Streaks are as long as the way they go past the camera in this time (s).

varying flat vec3 tint;
varying float shown;

vec4 hash4(vec3 p) {
	vec4 q = fract(vec4(p.xyzx) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec4 r = hash4(seed * 7.3);
	vec3 velocity = drift * (0.8 + 0.4 * r.x);
	vec3 swing = sway * vec3(sin(TIME * (0.7 + r.y) + r.z * TAU), 0.0, cos(TIME * (0.6 + r.z) + r.w * TAU));
	// The box runs ahead of a fast camera, as what is behind it is not seen.
	vec3 middle = CAMERA_POSITION_WORLD + camera_velocity * min(0.25, 20.0 / max(length(camera_velocity), 1.0));
	vec3 in_box = mod(seed + velocity * TIME + swing - middle, box) - box * 0.5;
	vec3 centre = middle + in_box;
	vec3 off = centre - CAMERA_POSITION_WORLD;
	vec3 past = velocity - camera_velocity;
	float quick = length(past);
	// Gone before the edges of the box, and not right in the lens.
	float edge = length(in_box / box);
	shown = (1.0 - smoothstep(0.36, 0.49, edge)) * smoothstep(1.5, 4.0, length(off));
	vec2 corner = VERTEX.xy * size * (0.7 + 0.6 * r.w);
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	vec3 along = INV_VIEW_MATRIX[1].xyz;
	if (shape == 1) {
		along = past / max(quick, 0.001);
		across = normalize(cross(along, off) + vec3(0.0001, 0.0, 0.0));
		corner.y *= max(1.0, quick * exposure / size.y);
	} else if (shape == 0 && quick > 12.0) { // Flakes streak as well, once they fly past.
		along = past / quick;
		across = normalize(cross(along, off) + vec3(0.0001, 0.0, 0.0));
		corner.y *= max(1.0, quick * exposure * 0.6 / size.y);
	} else if (shape == 2) {
		float turn = r.x * TAU + TIME * (0.8 + 1.6 * r.y);
		float roll = r.z * TAU + TIME * (1.0 + 1.8 * r.w);
		across = vec3(cos(turn), 0.0, sin(turn));
		along = cos(roll) * vec3(-sin(turn), 0.0, cos(turn)) + sin(roll) * vec3(0.0, 1.0, 0.0);
	}
	tint = mix(source_light(colour_a), source_light(colour_b), r.y);
	VERTEX = (VIEW_MATRIX * vec4(centre + (across * corner.x + along * corner.y) * step(0.001, shown), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); // Lit like the ground.
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float cover;
	if (shape == 0) {
		cover = smoothstep(1.0, 0.45, length(p));
	} else if (shape == 1) {
		cover = (1.0 - abs(p.x)) * smoothstep(1.0, 0.5, abs(p.y));
	} else {
		cover = step(abs(p.x), 0.95 * (1.0 - p.y * p.y)); // Pointed at both ends.
	}
	ALBEDO = scene_colour(tint);
	ALPHA = cover * shown * opacity;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
