shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec4 energy_color : source_color = vec4(1.0, 0.1, 0.2, 1.0);
uniform vec4 rune_color : source_color = vec4(0.9, 0.05, 0.15, 1.0);
uniform float glow_intensity : hint_range(0.0, 30.0) = 18.0;
uniform float rotation_speed : hint_range(0.0, 5.0) = 1.2;

mat2 rotate2D(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(vec2(c, -s), vec2(s, c));
}

float sdLine(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdCircle(vec2 p, float r) {
    return length(p) - r;
}

float drawLine(vec2 uv, vec2 a, vec2 b, float thickness) {
    float dist = sdLine(uv, a, b);
    return smoothstep(thickness * 1.5, thickness * 0.3, dist);
}

float drawCircle(vec2 uv, float radius, float thickness) {
    float dist = abs(sdCircle(uv, radius));
    return smoothstep(thickness * 1.5, thickness * 0.3, dist);
}

float pentagram(vec2 uv, float size) {
    float result = 0.0;
    float thickness = 0.025;
    
    vec2 points[5];
    for(int i = 0; i < 5; i++) {
        float angle = float(i) * 6.28318 / 5.0 - 1.57079;
        points[i] = vec2(cos(angle), sin(angle)) * size;
    }
    
    result += drawLine(uv, points[0], points[2], thickness);
    result += drawLine(uv, points[2], points[4], thickness);
    result += drawLine(uv, points[4], points[1], thickness);
    result += drawLine(uv, points[1], points[3], thickness);
    result += drawLine(uv, points[3], points[0], thickness);
    
    return clamp(result, 0.0, 1.0);
}

float triangle(vec2 uv, float size, float rotation) {
    vec2 rotated = uv * rotate2D(rotation);
    float result = 0.0;
    float thickness = 0.03;
    
    vec2 p1 = vec2(0.0, size);
    vec2 p2 = vec2(size * 0.866, -size * 0.5);
    vec2 p3 = vec2(-size * 0.866, -size * 0.5);
    
    result += drawLine(rotated, p1, p2, thickness);
    result += drawLine(rotated, p2, p3, thickness);
    result += drawLine(rotated, p3, p1, thickness);
    
    return clamp(result, 0.0, 1.0);
}

float hexagram(vec2 uv, float size) {
    float tri1 = triangle(uv, size, 0.0);
    float tri2 = triangle(uv, size, 3.14159);
    return clamp(tri1 + tri2, 0.0, 1.0);
}

float runeSymbols(vec2 uv, float time) {
    float result = 0.0;
    float thickness = 0.012;
    
    int rune_count = 8;
    for(int i = 0; i < rune_count; i++) {
        float angle = float(i) * 6.28318 / float(rune_count) + time * 0.5;
        float radius = 0.5;
        vec2 pos = vec2(cos(angle), sin(angle)) * radius;
        
        vec2 local_uv = uv - pos;
        local_uv *= rotate2D(-angle);
        
        result += drawLine(local_uv, vec2(0.0, 0.05), vec2(0.0, -0.05), thickness);
        result += drawLine(local_uv, vec2(0.0, 0.05), vec2(0.03, 0.0), thickness);
        result += drawLine(local_uv, vec2(0.0, 0.05), vec2(-0.03, 0.0), thickness);
        result += drawLine(local_uv, vec2(0.0, -0.03), vec2(0.02, -0.05), thickness);
    }
    
    return clamp(result, 0.0, 1.0);
}

float arcaneCircles(vec2 uv, float time) {
    float result = 0.0;
    float thickness = 0.025;
    
    result += drawCircle(uv, 0.7, thickness);
    result += drawCircle(uv, 0.65, thickness * 0.7);
    result += drawCircle(uv, 0.4, thickness);
    result += drawCircle(uv, 0.35, thickness * 0.7);
    
    float angle = atan(uv.y, uv.x);
    float radial_segments = sin(angle * 12.0 + time * 2.0);
    radial_segments = smoothstep(0.3, 0.7, radial_segments);
    
    float ring_mask = smoothstep(0.68, 0.7, length(uv)) * smoothstep(0.35, 0.33, length(uv));
    result += radial_segments * ring_mask * 0.6;
    
    return clamp(result, 0.0, 1.0);
}

float innerRunes(vec2 uv, float time) {
    float result = 0.0;
    float thickness = 0.025;
    
    vec2 rotated1 = uv * rotate2D(time * 0.8);
    vec2 rotated2 = uv * rotate2D(-time * 1.2);
    
    result += drawLine(rotated1, vec2(0.0, 0.25), vec2(0.0, -0.25), thickness);
    result += drawLine(rotated1, vec2(0.25, 0.0), vec2(-0.25, 0.0), thickness);
    
    result += drawLine(rotated2, vec2(0.18, 0.18), vec2(-0.18, -0.18), thickness);
    result += drawLine(rotated2, vec2(-0.18, 0.18), vec2(0.18, -0.18), thickness);
    
    return clamp(result, 0.0, 1.0);
}

float crystalShards(vec2 uv, float time) {
    float result = 0.0;
    float thickness = 0.02;
    
    for(int i = 0; i < 6; i++) {
        float angle = float(i) * 1.0472 + time;
        vec2 dir = vec2(cos(angle), sin(angle));
        result += drawLine(uv, vec2(0.0), dir * 0.15, thickness);
        result += drawLine(uv, dir * 0.15, dir * 0.3, thickness * 0.5);
    }
    
    return clamp(result, 0.0, 1.0);
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.0) {
        discard;
    }
    
    float time = TIME * rotation_speed;
    
    vec2 rotated_slow = uv * rotate2D(time * 0.3);
    vec2 rotated_fast = uv * rotate2D(-time * 0.7);
    
    float circles = arcaneCircles(rotated_slow, time);
    float penta = pentagram(rotated_fast, 0.55);
    float hexa = hexagram(rotated_slow * 0.8, 0.25);
    float runes = runeSymbols(rotated_fast, time);
    float inner = innerRunes(uv, time);
    float shards = crystalShards(uv, time);
    
    float sigil_pattern = circles + penta * 1.2 + hexa * 0.8 + runes * 1.5 + inner * 0.9 + shards * 0.7;
    sigil_pattern = clamp(sigil_pattern, 0.0, 1.0);
    
    float angle = atan(uv.y, uv.x);
    float normalized_angle = (angle + 3.14159) / 6.28318;
    float progress_mask = smoothstep(normalized_angle - 0.05, normalized_angle, progress);
    
    float energy_pulse = 0.0;
    for(int i = 0; i < 16; i++) {
        float particle_time = time * 2.0 + float(i) * 0.4;
        float particle_angle = float(i) * 0.3927 + particle_time;
        float particle_radius = 0.6 + sin(particle_time * 3.0) * 0.15;
        vec2 particle_pos = vec2(cos(particle_angle), sin(particle_angle)) * particle_radius;
        float particle = exp(-length(uv - particle_pos) * 25.0);
        energy_pulse += particle * 0.4;
    }
    
    float glow_rings = 0.0;
    glow_rings += exp(-abs(dist - 0.7) * 20.0) * 0.8;
    glow_rings += exp(-abs(dist - 0.55) * 25.0) * 0.6;
    glow_rings += exp(-abs(dist - 0.4) * 20.0) * 0.8;
    
    float total_pattern = (sigil_pattern + glow_rings + energy_pulse) * progress_mask;
    total_pattern = clamp(total_pattern, 0.0, 1.0);
    
    float pulse = sin(TIME * 4.0) * 0.25 + 0.75;
    float progress_intensity = sin(progress * 3.14159) * 0.5 + 0.5;
    
    vec3 final_color = mix(rune_color.rgb, energy_color.rgb, energy_pulse * 0.8);
    final_color += energy_color.rgb * sigil_pattern * 0.3;
    
    float fade = smoothstep(1.0, 0.75, dist);
    total_pattern *= fade * fade_alpha;
    
    ALBEDO = final_color;
    ALPHA = total_pattern;
    EMISSION = final_color * glow_intensity * pulse * progress_intensity;
}