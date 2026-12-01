// shaders/enemies/flying_eye/ground_explosion.gdshader
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform float explosion_time : hint_range(0.0, 2.0) = 0.0;
uniform float max_radius : hint_range(1.0, 10.0) = 5.0;
uniform float duration : hint_range(0.3, 3.0) = 1.2;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 0.95, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 outer_color : source_color = vec4(0.8, 0.2, 0.05, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.2, 0.2, 0.2, 1.0);

uniform float shockwave_width : hint_range(0.05, 0.3) = 0.15;
uniform float distortion_scale : hint_range(0.0, 3.0) = 1.5;
uniform float detail_scale : hint_range(5.0, 25.0) = 15.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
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
	float progress = clamp(explosion_time / duration, 0.0, 1.0);
	
	// Early exit if explosion is complete
	if (progress >= 1.0) {
		discard;
	}
	
	vec2 uv = UV;
	vec2 center = vec2(0.5, 0.5);
	vec2 offset = uv - center;
	float dist = length(offset) * 2.0;
	float angle = atan(offset.y, offset.x);
	
	// Expanding radius over time
	float current_radius = progress;
	
	// Multi-octave noise for organic distortion
	vec2 noise_uv = uv * detail_scale;
	float noise1 = fbm(noise_uv + explosion_time * 2.0, 6);
	float noise2 = fbm(noise_uv * 1.5 - explosion_time * 1.5, 5);
	float noise3 = fbm(noise_uv * 2.3 + explosion_time * 3.0, 4);
	
	// Combine noises for complex turbulence
	float turbulence = noise1 * 0.5 + noise2 * 0.3 + noise3 * 0.2;
	
	// Radial distortion based on angle
	float radial_noise = fbm(vec2(angle * 8.0, explosion_time * 4.0), 5);
	float distorted_dist = dist + (turbulence - 0.5) * distortion_scale * progress;
	distorted_dist += radial_noise * 0.2;
	
	// Voronoi cells for chunky fire/debris detail
	vec2 voronoi_uv = uv * 12.0 + explosion_time * 3.0;
	float cells = voronoi(voronoi_uv);
	
	// Expanding shockwave ring
	float shockwave = 1.0 - abs(distorted_dist - current_radius) / shockwave_width;
	shockwave = smoothstep(0.0, 1.0, shockwave);
	shockwave *= (1.0 - progress * 0.7); // Fade shockwave
	
	// Hot core that expands and fades
	float core = 1.0 - smoothstep(0.0, current_radius * 0.4, distorted_dist);
	core *= (1.0 - progress * progress);
	core *= turbulence;
	
	// Inner fireball
	float inner = 1.0 - smoothstep(current_radius * 0.3, current_radius * 0.7, distorted_dist);
	inner *= (1.0 - progress * 1.2);
	inner *= (0.5 + turbulence * 0.5);
	
	// Mid explosion layer with detail
	float mid = 1.0 - smoothstep(current_radius * 0.5, current_radius * 0.95, distorted_dist);
	mid *= (1.0 - progress * 1.5);
	mid *= cells;
	
	// Outer edge with chunks
	float outer = 1.0 - smoothstep(current_radius * 0.8, current_radius * 1.1, distorted_dist);
	outer *= (1.0 - progress * 1.8);
	outer *= (0.3 + radial_noise * 0.7);
	
	// Smoke trails at the edges
	float smoke = smoothstep(current_radius * 0.7, current_radius * 1.3, distorted_dist);
	smoke *= (1.0 - smoothstep(current_radius * 1.0, current_radius * 1.5, distorted_dist));
	smoke *= turbulence;
	smoke *= (1.0 - progress);
	
	// Spiral patterns in the explosion
	float spiral = sin(angle * 6.0 + progress * 15.0 + turbulence * 5.0) * 0.5 + 0.5;
	spiral *= outer * 0.5;
	
	// Pulsing energy
	float pulse = sin(explosion_time * 20.0) * 0.5 + 0.5;
	pulse = pow(pulse, 3.0) * (1.0 - progress);
	
	// Color mixing based on heat and distance
	vec4 final_color = core_color * core;
	final_color = mix(final_color, inner_color, clamp(inner * 2.0, 0.0, 1.0));
	final_color = mix(final_color, mid_color, clamp(mid * 1.5, 0.0, 1.0));
	final_color = mix(final_color, outer_color, clamp(outer * 1.2, 0.0, 1.0));
	final_color = mix(final_color, smoke_color, smoke * 0.6);
	
	// Add shockwave flash
	final_color.rgb += vec3(1.0, 0.9, 0.7) * shockwave * 2.0;
	
	// Add spiral detail
	final_color.rgb += outer_color.rgb * spiral;
	
	// Apply pulse to intensity
	final_color.rgb *= (0.8 + pulse * 0.4);
	
	// Calculate final alpha
	float alpha = 0.0;
	alpha += core * 1.0;
	alpha += inner * 0.8;
	alpha += mid * 0.6;
	alpha += outer * 0.5;
	alpha += shockwave * 1.2;
	alpha += smoke * 0.3;
	alpha += spiral * 0.4;
	
	// Exponential fadeout
	alpha *= pow(1.0 - progress, 1.5);
	
	// Edge fade for smooth borders
	float edge_fade = 1.0 - smoothstep(current_radius * 1.2, current_radius * 1.4, dist);
	alpha *= edge_fade;
	
	alpha = clamp(alpha, 0.0, 1.0);
	
	ALBEDO = final_color.rgb;
	ALPHA = alpha;
	EMISSION = final_color.rgb * (8.0 + pulse * 4.0);
}