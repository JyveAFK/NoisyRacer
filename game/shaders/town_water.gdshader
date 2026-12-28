shader_type spatial;
render_mode cull_back;
// The water of docks and rivers in a real place (WaterView): murky, so solid, and nearly still. On every
// renderer the same; the sea has a shader of its own.

#include "res://addons/noise_terrain/shaders/colour.gdshaderinc"

uniform vec2 origin_wrap = vec2(0.0); // Set by WaterView.
uniform vec3 near_color : source_color = vec3(0.17, 0.23, 0.20); // Looking down into it,
uniform vec3 far_color : source_color = vec3(0.36, 0.45, 0.50); // and along it, where it has the sky in it.
uniform float nearer : hint_range(0.0, 0.1) = 0.02; // As in road_side.gdshader, or its walls would stand off it.

varying vec2 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + origin_wrap;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	// Small ripples that cross, gone before they would flicker. Their lengths repeat every 1024 m, as origin_wrap does.
	float close = smoothstep(160.0, 12.0, length(VERTEX));
	vec2 phase = world_at * TAU / 1024.0;
	vec4 ripple = vec4(dot(phase, vec2(311.0, 97.0)) + TIME * 1.1, dot(phase, vec2(-173.0, 389.0)) + TIME * 1.4,
			dot(phase, vec2(757.0, -421.0)) + TIME * 2.1, dot(phase, vec2(263.0, 911.0)) + TIME * 2.4);
	vec4 slope = cos(ripple) * vec4(1.0, 1.0, 0.6, 0.6);
	float patches = 0.5 + 0.5 * sin(dot(phase, vec2(9.0, 14.0)) + sin(dot(phase, vec2(-17.0, 6.0))) * 1.7); // Where a breath of wind is.
	vec3 up = normalize(vec3((slope.x - slope.y * 0.4 + slope.z) * 0.035, 1.0, (slope.y + slope.w - slope.z * 0.5) * 0.035) * vec3(close * (0.4 + patches), 1.0, close * (0.4 + patches)));
	vec3 normal = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float along = pow(1.0 - clamp(dot(VIEW, normal), 0.0, 1.0), 3.0);
	ALBEDO = scene_colour(mix(source_light(near_color), source_light(far_color), along) * (0.94 + 0.1 * patches));
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	NORMAL = normal;
}
