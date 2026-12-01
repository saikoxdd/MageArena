shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 start_color : source_color = vec4(1.0, 0.2, 0.3, 1.0);
uniform vec4 end_color : source_color = vec4(0.5, 0.05, 0.15, 0.0);
uniform float glow_intensity : hint_range(0.0, 20.0) = 12.0;
uniform float rune_scale : hint_range(0.5, 3.0) = 1.5;
uniform float rotation_speed : hint_range(0.0, 5.0) = 2.0;

mat2 rotate2D(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(vec2(c, -s), vec2(s, c));
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float sdLine(vec2 p, vec2 a, vec2 b, float thickness) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    float dist = length(pa - ba * h);
    return smoothstep(thickness * 1.5, thickness * 0.5, dist);
}

float runeSymbol(vec2 uv, float variant) {
    float result = 0.0;
    float thickness = 0.08;
    
    // Use variant to pick different rune designs
    int rune_type = int(variant * 4.0);
    
    if (rune_type == 0) {
        // Rune style 1: Angular pattern
        result += sdLine(uv, vec2(0.0, 0.3), vec2(0.0, -0.3), thickness);
        result += sdLine(uv, vec2(0.0, 0.3), vec2(0.2, 0.1), thickness);
        result += sdLine(uv, vec2(0.0, 0.3), vec2(-0.2, 0.1), thickness);
        result += sdLine(uv, vec2(0.0, 0.0), vec2(0.25, 0.0), thickness);
    }
    else if (rune_type == 1) {
        // Rune style 2: Cross with branches
        result += sdLine(uv, vec2(0.0, 0.3), vec2(0.0, -0.3), thickness);
        result += sdLine(uv, vec2(-0.2, 0.15), vec2(0.2, 0.15), thickness);
        result += sdLine(uv, vec2(-0.15, -0.1), vec2(0.15, -0.1), thickness);
    }
    else if (rune_type == 2) {
        // Rune style 3: Lightning bolt
        result += sdLine(uv, vec2(-0.1, 0.3), vec2(0.1, 0.1), thickness);
        result += sdLine(uv, vec2(0.1, 0.1), vec2(-0.05, 0.0), thickness);
        result += sdLine(uv, vec2(-0.05, 0.0), vec2(0.15, -0.2), thickness);
        result += sdLine(uv, vec2(0.15, -0.2), vec2(-0.1, -0.3), thickness);
    }
    else {
        // Rune style 4: Diamond with extensions
        result += sdLine(uv, vec2(0.0, 0.3), vec2(0.2, 0.0), thickness);
        result += sdLine(uv, vec2(0.2, 0.0), vec2(0.0, -0.3), thickness);
        result += sdLine(uv, vec2(0.0, -0.3), vec2(-0.2, 0.0), thickness);
        result += sdLine(uv, vec2(-0.2, 0.0), vec2(0.0, 0.3), thickness);
        result += sdLine(uv, vec2(0.0, 0.0), vec2(0.0, -0.15), thickness);
    }
    
    return clamp(result, 0.0, 1.0);
}

float energyGlow(vec2 uv) {
    float dist = length(uv);
    return exp(-dist * 3.0);
}

void vertex() {
    // Particle lifetime comes from COLOR.a (set by particle system)
    float life = COLOR.a;
    float scale_factor = mix(1.0, 0.3, 1.0 - life);
    VERTEX *= scale_factor;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    
    // Get particle-specific random value using COLOR
    // COLOR.rgb contains unique values per particle from ParticleProcessMaterial
    float particle_id = hash(COLOR.rg);
    float rune_variant = fract(particle_id * 43758.5453);
    
    // Rotate rune based on time and particle
    float rotation_angle = TIME * rotation_speed + particle_id * 6.28;
    vec2 rotated_uv = uv * rotate2D(rotation_angle);
    
    // Scale the rune
    rotated_uv /= rune_scale;
    
    // Draw the rune
    float rune = runeSymbol(rotated_uv, rune_variant);
    
    // Add soft glow around rune
    float glow = energyGlow(uv);
    
    // Combine rune and glow
    float total_pattern = rune + glow * 0.3;
    
    // Fade based on particle lifetime (from COLOR.a)
    float life = COLOR.a;
    vec4 color = mix(end_color, start_color, life);
    
    // Edge fade
    float edge_fade = 1.0 - smoothstep(0.8, 1.2, length(uv));
    total_pattern *= edge_fade;
    
    // Pulse effect
    float pulse = sin(TIME * 6.0 + particle_id * 10.0) * 0.3 + 0.7;
    
    ALBEDO = color.rgb;
    ALPHA = total_pattern * color.a * life;
    EMISSION = color.rgb * glow_intensity * pulse * life;
}