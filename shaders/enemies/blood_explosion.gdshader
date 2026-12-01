shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform float explosion_time : hint_range(0.0, 3.0) = 0.0;
uniform float max_radius : hint_range(1.0, 8.0) = 4.0;
uniform float duration : hint_range(0.5, 4.0) = 2.0;

uniform vec4 fresh_blood : source_color = vec4(0.8, 0.05, 0.05, 1.0);
uniform vec4 dark_blood : source_color = vec4(0.4, 0.02, 0.02, 1.0);
uniform vec4 splatter_color : source_color = vec4(0.6, 0.03, 0.03, 1.0);
uniform vec4 mist_color : source_color = vec4(0.5, 0.1, 0.1, 0.3);

uniform float splatter_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float viscosity : hint_range(0.1, 3.0) = 1.5;
uniform float detail_scale : hint_range(8.0, 30.0) = 18.0;
uniform float drip_scale : hint_range(0.0, 2.0) = 1.0;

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
	
	if (progress >= 1.0) {
		discard;
	}
	
	vec2 uv = UV;
	vec2 center = vec2(0.5, 0.5);
	vec2 offset = uv - center;
	float dist = length(offset) * 2.0;
	float angle = atan(offset.y, offset.x);
	
	float current_radius = progress * 1.2;
	
	vec2 noise_uv = uv * detail_scale;
	float noise1 = fbm(noise_uv + explosion_time * viscosity, 6);
	float noise2 = fbm(noise_uv * 1.8 - explosion_time * viscosity * 0.8, 5);
	float noise3 = fbm(noise_uv * 2.5 + explosion_time * viscosity * 1.2, 4);
	
	float organic_noise = noise1 * 0.5 + noise2 * 0.3 + noise3 * 0.2;
	
	float radial_splatter = fbm(vec2(angle * 12.0, explosion_time * 2.0), 5);
	
	vec2 drip_uv = uv * 8.0;
	drip_uv.y += explosion_time * 2.0 * drip_scale;
	float drips = fbm(drip_uv, 4);
	
	float distorted_dist = dist + (organic_noise - 0.5) * splatter_intensity * progress;
	distorted_dist += radial_splatter * 0.3;
	
	vec2 splatter_uv = uv * 15.0 + explosion_time * 2.0;
	float splatters = voronoi(splatter_uv);
	splatters = 1.0 - splatters;
	
	float core_splash = 1.0 - smoothstep(0.0, current_radius * 0.3, distorted_dist);
	core_splash *= (1.0 - progress * progress);
	core_splash *= organic_noise;
	
	float main_blood = 1.0 - smoothstep(current_radius * 0.2, current_radius * 0.8, distorted_dist);
	main_blood *= (1.0 - progress * 1.3);
	main_blood *= (0.4 + organic_noise * 0.6);
	
	float splatter_layer = 1.0 - smoothstep(current_radius * 0.5, current_radius * 1.0, distorted_dist);
	splatter_layer *= (1.0 - progress * 1.6);
	splatter_layer *= splatters;
	splatter_layer *= (0.5 + radial_splatter * 0.5);
	
	float outer_spray = 1.0 - smoothstep(current_radius * 0.7, current_radius * 1.2, distorted_dist);
	outer_spray *= (1.0 - progress * 1.9);
	outer_spray *= (0.2 + radial_splatter * 0.8);
	
	float blood_mist = smoothstep(current_radius * 0.6, current_radius * 1.1, distorted_dist);
	blood_mist *= (1.0 - smoothstep(current_radius * 0.9, current_radius * 1.4, distorted_dist));
	blood_mist *= organic_noise;
	blood_mist *= (1.0 - progress * 0.8);
	
	float drip_layer = drips * outer_spray * 0.6;
	
	float radial_streaks = sin(angle * 16.0 + progress * 8.0 + organic_noise * 3.0) * 0.5 + 0.5;
	radial_streaks *= splatter_layer * 0.7;
	
	vec4 final_color = fresh_blood * core_splash;
	final_color = mix(final_color, fresh_blood, clamp(main_blood * 1.5, 0.0, 1.0));
	final_color = mix(final_color, splatter_color, clamp(splatter_layer * 1.2, 0.0, 1.0));
	final_color = mix(final_color, dark_blood, clamp(outer_spray * 1.1, 0.0, 1.0));
	final_color = mix(final_color, mist_color, blood_mist * 0.5);
	
	final_color.rgb += dark_blood.rgb * radial_streaks * 0.3;
	final_color.rgb = mix(final_color.rgb, dark_blood.rgb * 0.5, drip_layer * 0.4);
	
	float alpha = 0.0;
	alpha += core_splash * 1.0;
	alpha += main_blood * 0.9;
	alpha += splatter_layer * 0.7;
	alpha += outer_spray * 0.5;
	alpha += blood_mist * 0.2;
	alpha += radial_streaks * 0.3;
	alpha += drip_layer * 0.4;
	
	alpha *= pow(1.0 - progress, 1.2);
	
	float edge_fade = 1.0 - smoothstep(current_radius * 1.1, current_radius * 1.3, dist);
	alpha *= edge_fade;
	
	alpha = clamp(alpha, 0.0, 1.0);
	
	ALBEDO = final_color.rgb;
	ALPHA = alpha;
	EMISSION = final_color.rgb * 0.5;
}
