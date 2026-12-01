shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 0.1, 0.2, 1.0);
uniform vec4 edge_color : source_color = vec4(0.5, 0.05, 0.15, 1.0);
uniform vec4 energy_color : source_color = vec4(1.0, 0.3, 0.4, 1.0);
uniform float glow_intensity : hint_range(0.0, 30.0) = 18.0;
uniform float rotation_speed : hint_range(0.0, 10.0) = 3.0;
uniform float energy_flow_speed : hint_range(0.0, 5.0) = 2.0;
uniform float crystal_facets : hint_range(3.0, 8.0) = 6.0;

mat2 rotate2D(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(vec2(c, -s), vec2(s, c));
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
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

float crystalPattern(vec2 uv, float time) {
    float angle = atan(uv.y, uv.x);
    float radius = length(uv);
    
    // Create angular facets
    float facet_angle = 6.28318 / crystal_facets;
    float facet = mod(angle + time * 0.5, facet_angle) / facet_angle;
    facet = abs(facet - 0.5) * 2.0;
    
    // Sharp crystal edges
    float sharp_edge = smoothstep(0.85, 1.0, facet);
    sharp_edge *= smoothstep(1.0, 0.3, radius);
    
    return sharp_edge;
}

float runeCircle(vec2 uv, float time) {
    float angle = atan(uv.y, uv.x);
    float radius = length(uv);
    
    // Rotating runes around the crystal
    int rune_count = 6;
    float rune_pattern = 0.0;
    
    for(int i = 0; i < rune_count; i++) {
        float rune_angle = float(i) * 6.28318 / float(rune_count) + time;
        float angle_diff = abs(mod(angle - rune_angle + 3.14159, 6.28318) - 3.14159);
        float rune = exp(-angle_diff * 15.0) * smoothstep(0.6, 0.65, radius) * smoothstep(0.85, 0.8, radius);
        rune_pattern += rune;
    }
    
    return rune_pattern;
}

float energyVeins(vec2 uv, float time) {
    vec2 flow_uv = uv * 3.0;
    flow_uv.y += time * energy_flow_speed;
    
    float vein1 = noise(flow_uv);
    float vein2 = noise(flow_uv * 2.0 + vec2(100.0, 0.0));
    
    float veins = (vein1 + vein2) * 0.5;
    veins = pow(veins, 3.0);
    
    float radius = length(uv);
    veins *= smoothstep(1.0, 0.0, radius);
    
    return veins;
}

float centerCore(vec2 uv, float time) {
    float dist = length(uv);
    
    // Pulsing core
    float pulse = sin(time * 4.0) * 0.3 + 0.7;
    float core = exp(-dist * 8.0) * pulse;
    
    // Add rotating energy in center
    vec2 rotated = uv * rotate2D(time * 2.0);
    float cross_pattern = abs(rotated.x) + abs(rotated.y);
    cross_pattern = exp(-cross_pattern * 10.0);
    
    return core + cross_pattern * 0.5;
}

float innerRunes(vec2 uv, float time) {
    vec2 rotated = uv * rotate2D(-time * 1.5);
    float dist = length(rotated);
    
    // Create small rune symbols
    float symbols = 0.0;
    symbols += step(abs(rotated.x), 0.15) * step(abs(rotated.y), 0.02);
    symbols += step(abs(rotated.y), 0.15) * step(abs(rotated.x), 0.02);
    
    // Diagonal lines
    vec2 diag = rotated * rotate2D(0.785398);
    symbols += step(abs(diag.x), 0.1) * step(abs(diag.y), 0.015);
    symbols += step(abs(diag.y), 0.1) * step(abs(diag.x), 0.015);
    
    symbols *= smoothstep(0.3, 0.2, dist) * smoothstep(0.0, 0.05, dist);
    
    return symbols;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.0) {
        discard;
    }
    
    float time = TIME * rotation_speed;
    
    // Build up the crystal shard appearance
    float crystal = crystalPattern(uv, time);
    float runes = runeCircle(uv, time);
    float veins = energyVeins(uv, time);
    float core = centerCore(uv, time);
    float inner = innerRunes(uv, time);
    
    // Combine all patterns
    float total_pattern = crystal * 1.2 + runes * 0.8 + veins * 0.6 + core * 1.5 + inner * 0.7;
    total_pattern = clamp(total_pattern, 0.0, 1.0);
    
    // Color mixing based on pattern intensity
    vec3 final_color = mix(edge_color.rgb, core_color.rgb, core);
    final_color = mix(final_color, energy_color.rgb, veins * 0.7);
    final_color += runes * energy_color.rgb * 0.5;
    
    // Edge fade
    float edge_fade = smoothstep(1.0, 0.8, dist);
    total_pattern *= edge_fade;
    
    // Pulse effect
    float pulse = sin(TIME * 5.0) * 0.2 + 0.8;
    
    ALBEDO = final_color;
    ALPHA = total_pattern;
    EMISSION = final_color * glow_intensity * pulse;
}