shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 warning_color : source_color = vec4(1.0, 0.3, 0.0, 1.0);
uniform vec4 danger_color : source_color = vec4(1.0, 0.0, 0.1, 1.0);
uniform vec4 rune_color : source_color = vec4(0.8, 0.1, 0.2, 1.0);
uniform float glow_intensity : hint_range(0.0, 25.0) = 10.0;
uniform float warning_progress : hint_range(0.0, 1.0) = 0.0;
uniform float rotation_speed : hint_range(0.0, 5.0) = 2.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 4.0;
uniform float rune_count : hint_range(4.0, 12.0) = 8.0;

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
    return smoothstep(thickness * 1.5, thickness * 0.3, length(pa - ba * h));
}

float magicRune(vec2 uv, int variant) {
    float result = 0.0;
    float t = 0.05;
    
    if(variant == 0) {
        // Vertical with branches
        result += sdLine(uv, vec2(0.0, 0.25), vec2(0.0, -0.25), t);
        result += sdLine(uv, vec2(0.0, 0.15), vec2(0.15, 0.0), t);
        result += sdLine(uv, vec2(0.0, -0.05), vec2(-0.12, -0.15), t);
    } else if(variant == 1) {
        // Arrow shape
        result += sdLine(uv, vec2(0.0, 0.2), vec2(0.0, -0.2), t);
        result += sdLine(uv, vec2(-0.12, 0.1), vec2(0.0, 0.2), t);
        result += sdLine(uv, vec2(0.12, 0.1), vec2(0.0, 0.2), t);
    } else if(variant == 2) {
        // Diamond
        result += sdLine(uv, vec2(0.0, 0.2), vec2(0.15, 0.0), t);
        result += sdLine(uv, vec2(0.15, 0.0), vec2(0.0, -0.2), t);
        result += sdLine(uv, vec2(0.0, -0.2), vec2(-0.15, 0.0), t);
        result += sdLine(uv, vec2(-0.15, 0.0), vec2(0.0, 0.2), t);
    } else if(variant == 3) {
        // Cross with dots
        result += sdLine(uv, vec2(-0.15, 0.0), vec2(0.15, 0.0), t);
        result += sdLine(uv, vec2(0.0, -0.15), vec2(0.0, 0.15), t);
        result += step(length(uv - vec2(0.1, 0.1)), 0.03);
        result += step(length(uv - vec2(-0.1, -0.1)), 0.03);
    } else {
        // Zigzag
        result += sdLine(uv, vec2(-0.1, 0.15), vec2(0.05, 0.05), t);
        result += sdLine(uv, vec2(0.05, 0.05), vec2(-0.05, -0.05), t);
        result += sdLine(uv, vec2(-0.05, -0.05), vec2(0.1, -0.15), t);
    }
    
    return clamp(result, 0.0, 1.0);
}

float warningRings(vec2 uv, float time, float progress) {
    float dist = length(uv);
    float rings = 0.0;
    
    // Expanding warning rings
    for(float i = 0.0; i < 3.0; i++) {
        float ring_time = fract(time * 0.5 + i / 3.0);
        float ring_radius = ring_time * progress;
        float ring_width = 0.03 * (1.0 - ring_time);
        
        float ring = smoothstep(ring_width, 0.0, abs(dist - ring_radius));
        ring *= 1.0 - ring_time; // Fade as it expands
        
        rings += ring;
    }
    
    return rings;
}

float innerCircle(vec2 uv, float time, float progress) {
    float dist = length(uv);
    
    // Main circle border
    float border_radius = 0.85 * progress;
    float border = smoothstep(0.04, 0.0, abs(dist - border_radius));
    
    // Inner fill (danger zone visualization)
    float fill = smoothstep(border_radius, border_radius - 0.1, dist);
    fill *= progress * 0.3;
    
    // Pulsing effect intensifies with progress
    float pulse = sin(time * pulse_speed * (1.0 + progress * 2.0)) * 0.5 + 0.5;
    fill *= 0.5 + pulse * 0.5;
    
    return border + fill;
}

float runeRing(vec2 uv, float time, float progress) {
    float runes = 0.0;
    float ring_radius = 0.6 * progress;
    
    for(float i = 0.0; i < rune_count; i++) {
        float angle = i / rune_count * 6.28318 + time;
        vec2 rune_pos = vec2(cos(angle), sin(angle)) * ring_radius;
        
        // Local coordinate system for rune
        vec2 local_uv = (uv - rune_pos) * rotate2D(-angle - 1.5708);
        local_uv *= 6.0;
        
        int variant = int(mod(i, 5.0));
        float rune = magicRune(local_uv, variant);
        
        // Fade in runes as progress increases
        rune *= smoothstep(i / rune_count * 0.8, i / rune_count * 0.8 + 0.2, progress);
        
        runes += rune;
    }
    
    return runes;
}

float pentagram(vec2 uv, float time, float progress) {
    float result = 0.0;
    float t = 0.02;
    
    // Five-pointed star
    for(int i = 0; i < 5; i++) {
        float angle1 = float(i) / 5.0 * 6.28318 - 1.5708 + time * 0.3;
        float angle2 = float((i + 2) % 5) / 5.0 * 6.28318 - 1.5708 + time * 0.3;
        
        float radius = 0.4 * progress;
        vec2 p1 = vec2(cos(angle1), sin(angle1)) * radius;
        vec2 p2 = vec2(cos(angle2), sin(angle2)) * radius;
        
        result += sdLine(uv, p1, p2, t);
    }
    
    // Outer circle
    float dist = length(uv);
    result += smoothstep(0.02, 0.0, abs(dist - 0.45 * progress));
    
    return clamp(result, 0.0, 1.0) * progress;
}

float dangerFlash(float time, float progress) {
    // Intensifying flash as progress nears completion
    float flash_intensity = pow(progress, 3.0);
    float flash = sin(time * pulse_speed * 2.0) * 0.5 + 0.5;
    flash = pow(flash, 2.0 - progress);
    
    return flash * flash_intensity;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.1) {
        discard;
    }
    
    float time = TIME * rotation_speed;
    float progress = warning_progress;
    
    // Build the spell circle
    float rings = warningRings(uv, time, progress);
    float circle = innerCircle(uv, time, progress);
    float runes = runeRing(uv, time, progress);
    float star = pentagram(uv, time, progress);
    float flash = dangerFlash(TIME, progress);
    
    // Combine all elements
    float total = rings * 0.6 + circle + runes * 0.8 + star * 0.7;
    total += flash * 0.5;
    
    // Edge fade
    float edge = smoothstep(1.1, 0.9, dist);
    total *= edge;
    
    // Color transitions from warning to danger
    vec3 base_color = mix(warning_color.rgb, danger_color.rgb, progress);
    vec3 final_color = mix(base_color, rune_color.rgb, runes * 0.5);
    
    // Add white flash at high danger
    final_color = mix(final_color, vec3(1.0), flash * progress * 0.3);
    
    // PS2 color banding
    final_color = floor(final_color * 10.0) / 10.0;
    
    // Intensity ramps up with progress
    float intensity = glow_intensity * (0.6 + progress * 0.6);
    
    ALBEDO = final_color;
    ALPHA = clamp(total, 0.0, 1.0);
    EMISSION = final_color * intensity * total;
}