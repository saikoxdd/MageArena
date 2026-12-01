shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 warning_color : source_color = vec4(1.0, 0.6, 0.0, 0.6);
uniform vec4 active_color : source_color = vec4(1.0, 0.1, 0.1, 1.0);
uniform vec4 energy_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float glow_intensity : hint_range(0.0, 30.0) = 15.0;
uniform float scroll_speed : hint_range(0.0, 10.0) = 8.0;
uniform float is_active : hint_range(0.0, 1.0) = 0.0;
uniform float warning_progress : hint_range(0.0, 1.0) = 0.0;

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

float warningStripes(vec2 uv, float time) {
    // Diagonal warning stripes
    float stripe = sin((uv.x + uv.y) * 20.0 + time * scroll_speed) * 0.5 + 0.5;
    stripe = step(0.5, stripe);
    
    return stripe;
}

float warningPulse(float time, float progress) {
    // Pulsing effect that speeds up as warning progresses
    float frequency = 2.0 + progress * 6.0;
    float pulse = sin(time * frequency) * 0.5 + 0.5;
    
    return pulse;
}

float dangerEdge(vec2 uv) {
    // Bright edges to indicate danger zone
    float edge_y = smoothstep(0.0, 0.1, uv.y) * smoothstep(1.0, 0.9, uv.y);
    float edge = 1.0 - edge_y;
    
    return edge * 0.5;
}

float activeEnergy(vec2 uv, float time) {
    float energy = 0.0;
    
    // Horizontal energy flow
    vec2 flow_uv = uv;
    flow_uv.x += time * scroll_speed;
    
    // Multiple noise layers
    energy += noise(flow_uv * vec2(10.0, 2.0)) * 0.5;
    energy += noise(flow_uv * vec2(20.0, 4.0) + vec2(100.0, 0.0)) * 0.3;
    energy += noise(flow_uv * vec2(5.0, 1.0) + vec2(0.0, 50.0)) * 0.2;
    
    return energy;
}

float electricArcs(vec2 uv, float time) {
    float arcs = 0.0;
    
    // Random arcs across the line
    for(float i = 0.0; i < 5.0; i++) {
        float arc_x = hash(vec2(i, floor(time * 10.0))) ;
        float arc_intensity = hash(vec2(i + 10.0, floor(time * 10.0)));
        
        if(arc_intensity > 0.7) {
            float arc_y = noise(vec2(uv.x * 10.0 + i * 50.0, time * 20.0));
            arc_y = arc_y * 0.8 + 0.1;
            
            float arc = exp(-abs(uv.y - arc_y) * 50.0);
            arc *= exp(-abs(uv.x - arc_x) * 5.0);
            
            arcs += arc;
        }
    }
    
    return arcs;
}

float coreBeam(vec2 uv) {
    // Central intense beam
    float center_y = abs(uv.y - 0.5) * 2.0;
    float beam = exp(-center_y * 5.0);
    
    return beam;
}

float runeSymbols(vec2 uv, float time) {
    float symbols = 0.0;
    
    // Scrolling rune symbols
    float scroll_x = fract(uv.x * 3.0 + time * 0.5);
    
    // Simple geometric symbols
    float symbol_center = abs(scroll_x - 0.5) * 2.0;
    float diamond = 1.0 - (symbol_center + abs(uv.y - 0.5) * 4.0);
    diamond = max(0.0, diamond) * step(abs(uv.y - 0.5), 0.2);
    
    symbols += diamond * 0.3;
    
    return symbols;
}

float impactWave(vec2 uv, float time) {
    // Periodic impact waves when active
    float wave_time = fract(time * 2.0);
    float wave_y = abs(uv.y - 0.5) * 2.0;
    
    float wave = exp(-abs(wave_y - wave_time * 0.5) * 20.0);
    wave *= 1.0 - wave_time;
    
    return wave * 0.5;
}

void vertex() {
    // Vertex jitter when active
    if(is_active > 0.5) {
        float jitter = sin(TIME * 30.0 + VERTEX.x * 10.0) * 0.03;
        VERTEX.y += jitter;
    }
}

void fragment() {
    vec2 uv = UV;
    float time = TIME;
    
    float total = 0.0;
    vec3 final_color;
    
    if(is_active < 0.5) {
        // WARNING STATE
        float stripes = warningStripes(uv, time);
        float pulse = warningPulse(time, warning_progress);
        float edge = dangerEdge(uv);
        
        total = stripes * 0.6 + pulse * 0.3 + edge;
        total *= warning_progress;
        
        // Pulsing intensity
        total *= 0.5 + pulse * 0.5;
        
        final_color = warning_color.rgb;
        final_color = mix(final_color, energy_color.rgb, pulse * 0.3);
    } else {
        // ACTIVE STATE - DEADLY
        float energy = activeEnergy(uv, time);
        float arcs = electricArcs(uv, time);
        float beam = coreBeam(uv);
        float runes = runeSymbols(uv, time);
        float wave = impactWave(uv, time);
        
        total = energy * 0.6 + arcs * 0.8 + beam * 1.2 + runes + wave;
        
        final_color = mix(active_color.rgb, energy_color.rgb, energy);
        final_color = mix(final_color, vec3(1.0), arcs * 0.5);
        final_color = mix(final_color, vec3(1.0, 0.9, 0.8), beam * 0.3);
    }
    
    // Edge fade on X axis
    float x_fade = smoothstep(0.0, 0.05, uv.x) * smoothstep(1.0, 0.95, uv.x);
    total *= x_fade;
    
    // PS2 color banding
    final_color = floor(final_color * 10.0) / 10.0;
    
    float intensity = glow_intensity * (is_active * 0.5 + 0.5);
    
    ALBEDO = final_color;
    ALPHA = clamp(total, 0.0, 1.0);
    EMISSION = final_color * intensity * total;
}