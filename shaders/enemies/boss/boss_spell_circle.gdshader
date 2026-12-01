shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 outer_color : source_color = vec4(0.1, 0.8, 0.3, 1.0);
uniform vec4 inner_color : source_color = vec4(0.4, 1.0, 0.6, 1.0);
uniform vec4 rune_color : source_color = vec4(0.8, 1.0, 0.9, 1.0);
uniform float glow_intensity : hint_range(0.0, 25.0) = 15.0;
uniform float rotation_speed : hint_range(0.0, 5.0) = 1.5;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;
uniform float activation : hint_range(0.0, 1.0) = 1.0;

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

float concentricRings(vec2 uv, float time) {
    float dist = length(uv);
    float rings = 0.0;
    
    // Multiple rotating rings
    for(float i = 0.0; i < 4.0; i++) {
        float ring_radius = 0.2 + i * 0.2;
        float ring_width = 0.015;
        
        // Ring with gaps
        float angle = atan(uv.y, uv.x);
        float rotation = time * rotation_speed * (1.0 - i * 0.2) * (mod(i, 2.0) == 0.0 ? 1.0 : -1.0);
        float gaps = sin((angle + rotation) * (4.0 + i * 2.0)) * 0.5 + 0.5;
        gaps = step(0.3, gaps);
        
        float ring = smoothstep(ring_width, 0.0, abs(dist - ring_radius));
        ring *= gaps;
        
        rings += ring;
    }
    
    return rings;
}

float arcaneSymbols(vec2 uv, float time) {
    float symbols = 0.0;
    float t = 0.025;
    
    // Inner rotating symbol
    vec2 inner_uv = uv * rotate2D(time * rotation_speed * 2.0);
    inner_uv *= 5.0;
    
    // Hexagram
    for(int i = 0; i < 6; i++) {
        float angle = float(i) / 6.0 * 6.28318;
        vec2 p1 = vec2(cos(angle), sin(angle)) * 0.3;
        vec2 p2 = vec2(cos(angle + 2.094), sin(angle + 2.094)) * 0.3;
        symbols += sdLine(inner_uv, p1, p2, t);
    }
    
    // Outer rotating runes
    float outer_radius = 0.7;
    vec2 outer_uv = uv * rotate2D(-time * rotation_speed);
    
    for(float i = 0.0; i < 6.0; i++) {
        float angle = i / 6.0 * 6.28318;
        vec2 rune_pos = vec2(cos(angle), sin(angle)) * outer_radius;
        vec2 local = (outer_uv - rune_pos) * 12.0;
        
        // Simple rune shapes
        int rune_type = int(mod(i, 3.0));
        if(rune_type == 0) {
            symbols += sdLine(local, vec2(0.0, 0.2), vec2(0.0, -0.2), t);
            symbols += sdLine(local, vec2(-0.1, 0.1), vec2(0.1, 0.1), t);
        } else if(rune_type == 1) {
            symbols += sdLine(local, vec2(-0.1, 0.15), vec2(0.0, -0.15), t);
            symbols += sdLine(local, vec2(0.1, 0.15), vec2(0.0, -0.15), t);
        } else {
            float diamond = abs(local.x) + abs(local.y);
            symbols += smoothstep(0.03, 0.0, abs(diamond - 0.15));
        }
    }
    
    return clamp(symbols, 0.0, 1.0);
}

float energyCore(vec2 uv, float time) {
    float dist = length(uv);
    
    // Pulsing central core
    float pulse = sin(time * pulse_speed) * 0.3 + 0.7;
    float core = exp(-dist * 8.0) * pulse;
    
    // Swirling energy
    float angle = atan(uv.y, uv.x);
    float swirl = sin(angle * 3.0 - time * 5.0 + dist * 10.0) * 0.5 + 0.5;
    swirl *= smoothstep(0.3, 0.0, dist);
    
    return core + swirl * 0.3;
}

float connectingLines(vec2 uv, float time) {
    float lines = 0.0;
    
    // Lines radiating outward (for beam connections)
    float angle = atan(uv.y, uv.x);
    float dist = length(uv);
    
    // 4 main connection points
    for(float i = 0.0; i < 4.0; i++) {
        float line_angle = i / 4.0 * 6.28318 + time * 0.2;
        float angle_diff = abs(mod(angle - line_angle + 3.14159, 6.28318) - 3.14159);
        
        float line = exp(-angle_diff * 30.0);
        line *= smoothstep(0.2, 0.3, dist) * smoothstep(1.0, 0.8, dist);
        
        // Energy pulse along line
        float pulse_pos = fract(time * 2.0 + i * 0.25);
        float pulse = exp(-abs(dist - pulse_pos * 0.7 - 0.2) * 20.0);
        line += pulse * 0.5;
        
        lines += line;
    }
    
    return lines * 0.5;
}

float outerGlow(vec2 uv) {
    float dist = length(uv);
    return exp(-dist * 3.0) * 0.3;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.2) {
        discard;
    }
    
    float time = TIME;
    
    // Build spell circle
    float rings = concentricRings(uv, time);
    float symbols = arcaneSymbols(uv, time);
    float core = energyCore(uv, time);
    float lines = connectingLines(uv, time);
    float glow = outerGlow(uv);
    
    // Combine
    float total = rings * 0.8 + symbols * 0.7 + core * 1.2 + lines + glow;
    total *= activation;
    
    // Edge fade
    float edge = smoothstep(1.1, 0.9, dist);
    total *= edge;
    
    // Color mixing
    vec3 final_color = mix(outer_color.rgb, inner_color.rgb, core);
    final_color = mix(final_color, rune_color.rgb, symbols * 0.6);
    
    // PS2 banding
    final_color = floor(final_color * 12.0) / 12.0;
    
    ALBEDO = final_color;
    ALPHA = clamp(total, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * total;
}