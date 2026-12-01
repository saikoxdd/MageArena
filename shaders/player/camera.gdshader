// Godot 4.3, Forward+ or Mobile
// PS2-Style Retro Shader
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D screen_texture : source_color, hint_screen_texture;
uniform sampler2D depth_texture : hint_depth_texture;

// Pixelation settings
uniform float pixel_size : hint_range(1.0, 8.0) = 3.0;

// Color reduction
uniform bool enable_color_reduction = true;
uniform float color_depth : hint_range(2.0, 32.0) = 16.0;
uniform float brightness_preservation : hint_range(0.0, 2.0) = 0.8;

// Dithering
uniform bool enable_dithering = true;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.3;

// Chromatic aberration
uniform bool enable_chromatic_aberration = false;
uniform float aberration_strength : hint_range(0.0, 0.01) = 0.002;

// Scanlines
uniform bool enable_scanlines = false;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.15;
uniform float scanline_count : hint_range(100.0, 500.0) = 240.0;

// Vignette
uniform bool enable_vignette = false;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.4;

// Depth-based fog
uniform bool enable_depth_fog = false;
uniform vec3 fog_color : source_color = vec3(0.5, 0.5, 0.6);
uniform float fog_start : hint_range(0.0, 100.0) = 20.0;
uniform float fog_end : hint_range(0.0, 200.0) = 80.0;
uniform float fog_density : hint_range(0.0, 1.0) = 0.7;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Bayer matrix for dithering
float bayer8x8(vec2 pos) {
	int x = int(pos.x) % 8;
	int y = int(pos.y) % 8;
	
	int index = y * 8 + x;
	float bayer[64] = float[](
		0.0/64.0, 32.0/64.0, 8.0/64.0, 40.0/64.0, 2.0/64.0, 34.0/64.0, 10.0/64.0, 42.0/64.0,
		48.0/64.0, 16.0/64.0, 56.0/64.0, 24.0/64.0, 50.0/64.0, 18.0/64.0, 58.0/64.0, 26.0/64.0,
		12.0/64.0, 44.0/64.0, 4.0/64.0, 36.0/64.0, 14.0/64.0, 46.0/64.0, 6.0/64.0, 38.0/64.0,
		60.0/64.0, 28.0/64.0, 52.0/64.0, 20.0/64.0, 62.0/64.0, 30.0/64.0, 54.0/64.0, 22.0/64.0,
		3.0/64.0, 35.0/64.0, 11.0/64.0, 43.0/64.0, 1.0/64.0, 33.0/64.0, 9.0/64.0, 41.0/64.0,
		51.0/64.0, 19.0/64.0, 59.0/64.0, 27.0/64.0, 49.0/64.0, 17.0/64.0, 57.0/64.0, 25.0/64.0,
		15.0/64.0, 47.0/64.0, 7.0/64.0, 39.0/64.0, 13.0/64.0, 45.0/64.0, 5.0/64.0, 37.0/64.0,
		63.0/64.0, 31.0/64.0, 55.0/64.0, 23.0/64.0, 61.0/64.0, 29.0/64.0, 53.0/64.0, 21.0/64.0
	);
	
	return bayer[index];
}

void fragment() {
	vec2 viewport_size = vec2(textureSize(screen_texture, 0));
	
	// Pixelation
	vec2 pixelated_uv = SCREEN_UV;
	if (pixel_size > 1.0) {
		vec2 pixel_count = viewport_size / pixel_size;
		pixelated_uv = floor(SCREEN_UV * pixel_count) / pixel_count;
		pixelated_uv += (0.5 / pixel_count);
	}
	
	// Chromatic aberration
	vec3 color;
	if (enable_chromatic_aberration) {
		vec2 offset = vec2(aberration_strength, 0.0);
		float r = texture(screen_texture, pixelated_uv - offset).r;
		float g = texture(screen_texture, pixelated_uv).g;
		float b = texture(screen_texture, pixelated_uv + offset).b;
		color = vec3(r, g, b);
	} else {
		color = texture(screen_texture, pixelated_uv).rgb;
	}
	
	// Store original brightness for preservation
	float original_brightness = max(max(color.r, color.g), color.b);
	bool is_bright = original_brightness > brightness_preservation;
	
	// Depth-based fog (only affects non-bright pixels)
	float fog_factor = 0.0;
	if (enable_depth_fog && !is_bright) {
		float depth_raw = texture(depth_texture, pixelated_uv).x;
		vec3 ndc = vec3(pixelated_uv * 2.0 - 1.0, depth_raw);
		vec4 position_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		position_view.xyz /= position_view.w;
		float linear_depth = -position_view.z;
		
		fog_factor = clamp((linear_depth - fog_start) / (fog_end - fog_start), 0.0, 1.0);
		fog_factor = pow(fog_factor, 2.0) * fog_density;
		color = mix(color, fog_color, fog_factor);
	}
	
	// Color reduction with brightness preservation
	if (enable_color_reduction) {
		if (is_bright) {
			// Preserve bright colors with less aggressive quantization
			float reduced_depth = color_depth * 1.5;
			color = floor(color * reduced_depth) / reduced_depth;
		} else {
			// Normal quantization for darker colors
			color = floor(color * color_depth) / color_depth;
		}
	}
	
	// Dithering (skip for very bright pixels to keep particles sharp)
	if (enable_dithering && original_brightness < brightness_preservation * 1.5) {
		float dither = bayer8x8(FRAGCOORD.xy) - 0.5;
		color += dither * dither_strength / color_depth;
		
		if (enable_color_reduction) {
			if (is_bright) {
				float reduced_depth = color_depth * 1.5;
				color = floor(color * reduced_depth) / reduced_depth;
			} else {
				color = floor(color * color_depth) / color_depth;
			}
		}
	}
	
	// Scanlines (reduce intensity on bright areas)
	if (enable_scanlines) {
		float scanline = sin(FRAGCOORD.y * 3.14159 * scanline_count / viewport_size.y) * 0.5 + 0.5;
		float scanline_effect = scanline_intensity * (is_bright ? 0.3 : 1.0);
		color *= 1.0 - (scanline * scanline_effect);
	}
	
	// Vignette (skip bright areas)
	if (enable_vignette && !is_bright) {
		vec2 center = SCREEN_UV - 0.5;
		float vignette = 1.0 - dot(center, center) * vignette_strength;
		color *= vignette;
	}
	
	// Ensure bright colors stay bright (counteract darkening)
	if (is_bright) {
		color = max(color, vec3(original_brightness * 0.8));
	}
	
	ALBEDO = color;
}   