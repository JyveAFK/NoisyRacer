// Snow on the ground and water on the road, the same for everything that is drawn. Set by Seasons and Weather.

// Where snow lies: white over from x metres above the sea, starting y metres lower, and on z of the low ground.
global uniform vec3 snow_lie;
global uniform float road_wet; // 0 dry, 1 soaked.
global uniform float raining; // 0 to 1, for rings in the puddles.

const vec3 SNOW_COLOUR = vec3(0.80, 0.84, 0.90);

// How much of this spot is under snow, 0 to 1. more adds to the cover, as beside a cleared road; up is how level
// it is (the normal's y); patches is noise of 0 to 1, mostly about a half.
float snow_here(float height, float up, float patches, float more) {
	if (snow_lie.x <= 0.0) {
		return 0.0;
	}
	float cover = mix(snow_lie.z, 1.0, smoothstep(snow_lie.x - snow_lie.y, snow_lie.x, height + (patches - 0.5) * snow_lie.y));
	cover = min(cover + more * step(0.01, snow_lie.z), 1.0) * 1.3 - 0.15;
	float spread = clamp((patches - 0.5) * 2.2 + 0.5, 0.0, 1.0);
	return smoothstep(-0.13, 0.13, cover - spread) * smoothstep(0.45, 0.8, up);
}

// Tarmac in the wet: darker, and shiny enough to show the sky, with puddles in the dips. pits is noise of 0 to 1.
// Gives back how much of a puddle this is.
float wet_look(float pits, inout vec3 colour, inout float rough, inout float shine) {
	float puddle = smoothstep(0.52, 0.66, pits) * smoothstep(0.55, 1.0, road_wet);
	colour *= mix(1.0, mix(0.55, 0.4, puddle), road_wet);
	rough = mix(rough, mix(0.33, 0.07, puddle), road_wet);
	shine = mix(shine, 0.5, road_wet);
	return puddle;
}

// The sun, or a lamp, shining off it.
float wet_glint(vec3 normal, vec3 light, vec3 view, float rough) {
	float power = mix(400.0, 24.0, clamp(rough * 2.5, 0.0, 1.0));
	return road_wet * pow(clamp(dot(normal, normalize(light + view)), 0.0, 1.0), power) * power * 0.005;
}
