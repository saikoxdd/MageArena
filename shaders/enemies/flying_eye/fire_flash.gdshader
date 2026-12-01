// shaders/enemies/flying_eye/fire_flash.gdshader
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 fire_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float intensity : hint_range(0.0, 5.0) = 2.5;
uniform float flash_speed : hint_range(0.0, 20.0) = 8.0;
uniform float distortion_strength : hint_range(0.0, 1.0) = 0.3;

varying vec3 world_pos;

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

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	float frequency = 1.0;
	
	for(int i = 0; i < 4; i++) {
		value += amplitude * noise(p * frequency);
		frequency *= 2.0;
		amplitude *= 0.5;
	}
	
	return value;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	
	float dist_from_center = length(uv - 0.5) * 2.0;
	
	float time_offset = TIME * flash_speed;
	vec2 noise_uv = uv * 3.0 + vec2(time_offset * 0.5, time_offset);
	float noise_val = fbm(noise_uv);
	
	uv += (noise_val - 0.5) * distortion_strength;
	dist_from_center = length(uv - 0.5) * 2.0;
	
	float radial_gradient = 1.0 - smoothstep(0.0, 1.0, dist_from_center);
	radial_gradient = pow(radial_gradient, 2.0);
	
	float animated_noise = fbm(uv * 5.0 + TIME * 2.0);
	animated_noise = animated_noise * 0.5 + 0.5;
	
	float core_mask = 1.0 - smoothstep(0.0, 0.3, dist_from_center);
	core_mask *= animated_noise;
	
	float flash_pulse = sin(TIME * flash_speed * 2.0) * 0.5 + 0.5;
	flash_pulse = pow(flash_pulse, 3.0);
	
	vec4 final_color = mix(fire_color, core_color, core_mask);
	final_color.rgb *= intensity * (1.0 + flash_pulse);
	
	float alpha = radial_gradient * animated_noise;
	alpha *= (1.0 + flash_pulse * 0.5);
	
	ALBEDO = final_color.rgb;
	ALPHA = alpha;
	EMISSION = final_color.rgb * intensity;
}