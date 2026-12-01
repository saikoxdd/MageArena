// shaders/enemies/flying_eye/kamikaze_explosion.gdshader
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 hot_core_color : source_color = vec4(1.0, 1.0, 0.95, 1.0);
uniform vec4 mid_flame_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform vec4 outer_flame_color : source_color = vec4(1.0, 0.2, 0.0, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.3, 0.1, 0.0, 1.0);
uniform float intensity : hint_range(0.0, 15.0) = 8.0;
uniform float flame_height : hint_range(0.5, 3.0) = 1.5;
uniform float turbulence_strength : hint_range(0.0, 2.0) = 1.2;
uniform float flicker_speed : hint_range(1.0, 15.0) = 8.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int octaves) {
	float value = 0.0;
	float amplitude = 0.5;
	float frequency = 1.0;
	
	for(int i = 0; i < octaves; i++) {
		value += amplitude * noise(p * frequency);
		frequency *= 2.0;
		amplitude *= 0.5;
	}
	
	return value;
}

float voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	
	float min_dist = 1.0;
	for(int y = -1; y <= 1; y++) {
		for(int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 point = neighbor + vec2(hash(i + neighbor), hash(i + neighbor + 0.5));
			float dist = length(f - point);
			min_dist = min(min_dist, dist);
		}
	}
	
	return min_dist;
}

void fragment() {
	vec2 uv = UV;
	
	// Convert to polar coordinates for radial flame shape
	vec2 center_offset = uv - 0.5;
	float dist = length(center_offset) * 2.0;
	float angle = atan(center_offset.y, center_offset.x);
	
	// Vertical flame movement
	float time_flow = TIME * 2.0;
	float vertical_flow = uv.y - time_flow * 0.3;
	
	// Multi-layered turbulent noise for organic flame look
	vec2 noise_uv1 = vec2(uv.x * 4.0, vertical_flow * 3.0);
	vec2 noise_uv2 = vec2(uv.x * 8.0 + TIME * 0.5, vertical_flow * 5.0 + TIME);
	vec2 noise_uv3 = vec2(uv.x * 12.0, vertical_flow * 7.0 - TIME * 1.5);
	
	float noise1 = fbm(noise_uv1, 4);
	float noise2 = fbm(noise_uv2, 5);
	float noise3 = fbm(noise_uv3, 3);
	
	// Combine noises for complex turbulence
	float turbulence = noise1 * 0.5 + noise2 * 0.3 + noise3 * 0.2;
	
	// Distort the distance based on turbulence
	float distorted_dist = dist + (turbulence - 0.5) * turbulence_strength;
	
	// Vertical gradient for flame shape (stronger at bottom)
	float vertical_gradient = 1.0 - pow(uv.y, flame_height);
	vertical_gradient *= (1.0 + turbulence * 0.5);
	
	// Create flame cells using voronoi
	vec2 voronoi_uv = vec2(uv.x * 6.0, vertical_flow * 4.0);
	float cells = voronoi(voronoi_uv);
	cells = pow(cells, 0.8);
	
	// Core heat - bright center
	float core = 1.0 - smoothstep(0.0, 0.4, distorted_dist);
	core *= vertical_gradient;
	core = pow(core, 1.5);
	
	// Mid flame layer
	float mid_flame = 1.0 - smoothstep(0.2, 0.8, distorted_dist);
	mid_flame *= vertical_gradient * turbulence;
	mid_flame = pow(mid_flame, 1.2);
	
	// Outer flame layer
	float outer_flame = 1.0 - smoothstep(0.5, 1.2, distorted_dist);
	outer_flame *= vertical_gradient * cells;
	
	// Flickering effect
	float flicker = sin(TIME * flicker_speed + noise1 * 10.0) * 0.5 + 0.5;
	flicker = pow(flicker, 2.0);
	
	// Animated wisps
	float wisp_noise = fbm(vec2(angle * 3.0, dist * 4.0 - TIME * 3.0), 4);
	float wisps = smoothstep(0.4, 0.6, wisp_noise) * outer_flame;
	
	// Color mixing based on temperature
	vec4 final_color = hot_core_color * core;
	final_color = mix(final_color, mid_flame_color, mid_flame);
	final_color = mix(final_color, outer_flame_color, outer_flame * 0.8);
	final_color = mix(final_color, smoke_color, (1.0 - vertical_gradient) * 0.3);
	
	// Add wisps and detail
	final_color.rgb += wisps * outer_flame_color.rgb * 0.5;
	
	// Apply intensity and flicker
	final_color.rgb *= intensity * (0.8 + flicker * 0.4);
	
	// Alpha combines all layers with vertical falloff
	float alpha = (core + mid_flame * 0.7 + outer_flame * 0.5) * vertical_gradient;
	alpha += wisps * 0.3;
	alpha *= (0.7 + turbulence * 0.3);
	alpha *= (1.0 - uv.y * 0.3); // Fade at top
	alpha = clamp(alpha, 0.0, 1.0);
	
	// Edge darkening for smoke effect
	float smoke = smoothstep(0.8, 1.5, distorted_dist) * (1.0 - vertical_gradient * 0.5);
	final_color.rgb = mix(final_color.rgb, smoke_color.rgb, smoke * 0.4);
	
	ALBEDO = final_color.rgb;
	ALPHA = alpha;
	EMISSION = final_color.rgb * intensity * 1.2;
}