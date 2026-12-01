shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 0.9, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform vec4 edge_color : source_color = vec4(0.8, 0.0, 0.1, 1.0);
uniform vec4 outer_glow : source_color = vec4(1.0, 0.2, 0.3, 0.5);
uniform float glow_intensity : hint_range(0.0, 50.0) = 25.0;
uniform float scroll_speed : hint_range(0.0, 10.0) = 6.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 8.0;
uniform float core_sharpness : hint_range(1.0, 30.0) = 15.0;
uniform float lifetime : hint_range(0.0, 1.0) = 1.0;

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

float solidCore(float x, float sharpness) {
    // Very solid bright core
    float core = exp(-abs(x) * sharpness);
    // Add extra solid center
    float center = smoothstep(0.15, 0.0, abs(x));
    return core + center * 2.0;
}

float energyLayers(vec2 uv, float time) {
    float energy = 0.0;
    
    // Multiple scrolling energy layers
    for (int i = 0; i < 4; i++) {
        vec2 scroll_uv = uv;
        scroll_uv.y += time * scroll_speed * (0.8 + float(i) * 0.3);
        scroll_uv.x += sin(scroll_uv.y * 3.0 + float(i)) * 0.05;
        
        float layer = noise(scroll_uv * vec2(3.0, 12.0) + vec2(float(i) * 50.0, 0.0));
        layer = pow(layer, 1.5);
        energy += layer * (0.4 - float(i) * 0.08);
    }
    
    return energy;
}

float electricDischarge(vec2 uv, float time) {
    float arcs = 0.0;
    
    // Random electric arcs
    for (int i = 0; i < 5; i++) {
        float offset = float(i) * 0.2;
        vec2 arc_uv = uv;
        arc_uv.y += time * scroll_speed * (1.0 + offset);
        
        float arc_noise = noise(arc_uv * vec2(2.0, 15.0) + vec2(float(i) * 100.0, 0.0));
        float arc_x = (arc_noise - 0.5) * 0.4;
        
        float arc = exp(-abs(uv.x - 0.5 - arc_x) * 25.0);
        arc *= noise(vec2(time * 20.0 + float(i), uv.y * 5.0));
        arcs += arc * 0.25;
    }
    
    return arcs;
}

float outerFlare(float x) {
    // Soft outer glow
    float flare = exp(-abs(x) * 3.0);
    return flare * 0.4;
}

float beamPulse(float time) {
    float pulse = sin(time * pulse_speed) * 0.15 + 0.85;
    float rapid = sin(time * pulse_speed * 3.0) * 0.05 + 0.95;
    return pulse * rapid;
}

void vertex() {
    // Subtle vertex displacement
    float wobble = sin(TIME * 15.0 + VERTEX.y * 8.0) * 0.01 * lifetime;
    VERTEX.x += wobble;
}

void fragment() {
    vec2 uv = UV;
    float center_x = (uv.x - 0.5) * 2.0;
    float time = TIME;
    
    // Core beam - very solid
    float core = solidCore(center_x, core_sharpness);
    
    // Energy patterns
    float energy = energyLayers(uv, time);
    
    // Electric arcs
    float arcs = electricDischarge(uv, time);
    
    // Outer glow
    float flare = outerFlare(center_x);
    
    // Pulse
    float pulse = beamPulse(time);
    
    // Combine all layers
    float beam = core * 1.5 + energy * core * 0.8 + arcs + flare;
    beam *= pulse;
    
    // Edge fade at beam ends
    float end_fade = smoothstep(0.0, 0.08, uv.y) * smoothstep(1.0, 0.92, uv.y);
    beam *= end_fade;
    
    // Lifetime fade
    beam *= lifetime;
    
    // Color gradient from core to edge
    float core_mask = smoothstep(0.3, 0.0, abs(center_x));
    float mid_mask = smoothstep(0.5, 0.2, abs(center_x)) * (1.0 - core_mask);
    
    vec3 final_color = edge_color.rgb;
    final_color = mix(final_color, mid_color.rgb, mid_mask + core_mask);
    final_color = mix(final_color, core_color.rgb, core_mask * 0.8);
    
    // Add white hot center
    float white_hot = smoothstep(0.1, 0.0, abs(center_x));
    final_color = mix(final_color, vec3(1.0, 1.0, 0.95), white_hot * 0.7);
    
    // Electric arc color
    final_color = mix(final_color, vec3(1.0, 0.9, 0.8), arcs);
    
    // Outer glow color
    final_color += outer_glow.rgb * flare;
    
    // PS2-style color banding (less for main beam to keep intensity)
    final_color = floor(final_color * 12.0) / 12.0;
    
    ALBEDO = final_color;
    ALPHA = clamp(beam, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * beam;
}