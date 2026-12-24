shader_type spatial;
// The tarmac and its paint. UV.x is metres across from the middle, UV.y metres along the road;
// COLOR.r is how much paint shows (none across a junction).

#include "res://addons/noise_terrain/shaders/clouds.gdshaderinc"

uniform vec3 tarmac_color : source_color = vec3(0.20, 0.20, 0.21);
uniform vec3 worn_color : source_color = vec3(0.29, 0.285, 0.28);
uniform vec3 paint_color : source_color = vec3(0.86, 0.86, 0.83);
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.3);
uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float half_width = 3.75;
// Drawn this share nearer than it is once it is far off, so that the coarser ground there does not
// hide it. It stays at the same spot on the screen.
uniform float nearer : hint_range(0.0, 0.1) = 0.02;

varying vec3 world_pos;
varying float sun_shade;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - nearer * smoothstep(60.0, 700.0, length(seen));
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

// A painted line's cover, softened to a pixel, and thinner than one when far away.
float line(float off, float half_line, float pixel) {
	return clamp((half_line - off) / pixel + 0.5, 0.0, 1.0) * min(1.0, half_line * 2.0 / pixel);
}

void fragment() {
	float across = UV.x;
	float pixel = max(fwidth(UV.x), 0.002);
	float grain = texture(detail_noise, world_pos.xz / 3.0).r;
	float patches = texture(detail_noise, vec2(UV.x / 40.0, UV.y / 260.0)).r;
	// Two worn wheel tracks in each lane.
	float track = smoothstep(0.55, 0.15, abs(abs(abs(across) - half_width * 0.5) - 0.75));
	vec3 colour = mix(tarmac_color, worn_color, clamp(0.15 + (track * 0.45 + (patches - 0.5) * 1.3) * COLOR.r, 0.0, 1.0));
	colour *= 0.82 + 0.36 * grain;
	float edge = line(abs(abs(across) - (half_width - 0.28)), 0.06, pixel);
	float dash = step(fract(UV.y / 9.0), 0.44);
	float along_pixel = fwidth(UV.y);
	dash = mix(dash, 0.44, smoothstep(2.0, 6.0, along_pixel));
	float middle = line(abs(across), 0.055, pixel) * dash;
	colour = mix(colour, paint_color, max(edge, middle) * COLOR.r * (0.75 + 0.25 * grain));
	ALBEDO = colour;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	vec3 world = world_pos + vec3(world_origin.x, 0.0, world_origin.y);
	sun_shade = 1.0 - cloud_shadow_strength * cloud_shadow_at(world, normalize(sun_direction), TIME);
}

void light() {
	float shade = LIGHT_IS_DIRECTIONAL ? sun_shade : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * shade;
}
