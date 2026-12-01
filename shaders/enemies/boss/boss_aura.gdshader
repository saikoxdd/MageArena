shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 aura_color_1 : source_color = vec4(0.6, 0.0, 0.1, 0.8);
uniform vec4 aura_color_2 : source_color = vec4(1.0, 0.2, 0.3, 0.6);
uniform vec4 aura_color_3 : source_color = vec4(0.3, 0.0, 0.05, 0.4);
uniform float glow_intensity : hint_range(0.0, 20.0) = 8.0;
uniform float flow_speed : hint_range(0.0, 5.0) = 2.0;
uniform float distortion : hint_range(0.0, 0.3) = 0.1;
uniform int boss_phase : hint_range(1, 3) = 1;
uniform float phase_transition : hint_range(0.0, 1.0) = 0.0;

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

float fbm(vec2 p, int octaves) {
    float value = 0.0;
    float amplitude = 0.5;
    for(int i = 0; i < octaves; i++) {
        value += amplitude * noise(p);
        p *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

float auraFlow(vec2 uv, float time, int phase) {
    // Rising flame-like aura
    vec2 flow_uv = uv;
    flow_uv.y += time * flow_speed;
    
    // More turbulent at higher phases
    int octaves = 3 + phase;
    float flow = fbm(flow_uv * (2.0 + float(phase) * 0.5), octaves);
    
    // Add horizontal distortion
    float distort = noise(vec2(uv.y * 3.0, time)) * distortion;
    flow += fbm(flow_uv + vec2(distort, 0.0), octaves) * 0.5;
    
    return flow;
}

float darkTendrils(vec2 uv, float time, int phase) {
    float tendrils = 0.0;
    
    int tendril_count = 3 + phase * 2;
    for(int i = 0; i < tendril_count; i++) {
        float angle = float(i) / float(tendril_count) * 6.28318 + time * 0.5;
        vec2 tendril_dir = vec2(cos(angle), sin(angle));
        
        // Wavy tendril path
        float wave = sin(uv.y * 5.0 + time * 2.0 + float(i)) * 0.1;
        vec2 tendril_uv = uv - tendril_dir * wave;
        
        float dist_to_line = abs(dot(tendril_uv, vec2(-tendril_dir.y, tendril_dir.x)));
        float along_line = dot(tendril_uv, tendril_dir);
        
        // Tendril shape
        float tendril = exp(-dist_to_line * 15.0);
        tendril *= smoothstep(0.0, 0.2, along_line) * smoothstep(1.0, 0.5, along_line);
        
        tendrils += tendril * 0.3;
    }
    
    return tendrils;
}

float phaseRunes(vec2 uv, float time, int phase) {
    float runes = 0.0;
    
    // Orbiting runes increase with phase
    int rune_count = phase * 3;
    float orbit_radius = 0.6 + float(phase) * 0.1;
    
    for(int i = 0; i < rune_count; i++) {
        float angle = float(i) / float(rune_count) * 6.28318 + time;
        vec2 rune_pos = vec2(cos(angle), sin(angle)) * orbit_radius;
        
        float dist = length(uv - rune_pos);
        float rune = exp(-dist * 20.0);
        
        // Simple symbol
        vec2 local = (uv - rune_pos) * 15.0;
        float symbol = step(abs(local.x), 0.1) * step(abs(local.y), 0.15);
        symbol += step(abs(local.y), 0.05) * step(abs(local.x), 0.1);
        
        runes += (rune + symbol * 0.3) * 0.5;
    }
    
    return runes;
}

float coreEnergy(vec2 uv, float time, int phase) {
    float dist = length(uv);
    
    // Core intensity increases with phase
    float core_size = 0.2 + float(phase) * 0.1;
    float core = smoothstep(core_size, 0.0, dist);
    
    // Pulsing (faster at higher phases)
    float pulse_speed = 3.0 + float(phase) * 2.0;
    float pulse = sin(time * pulse_speed) * 0.3 + 0.7;
    
    return core * pulse;
}

float transitionEffect(vec2 uv, float time, float transition) {
    if(transition <= 0.01) return 0.0;
    
    // Shockwave during transition
    float dist = length(uv);
    float wave_radius = transition * 1.5;
    float wave = exp(-abs(dist - wave_radius) * 10.0);
    wave *= (1.0 - transition);
    
    // Bright flash
    float flash = exp(-dist * 3.0) * (1.0 - transition) * transition * 4.0;
    
    return wave + flash;
}

void vertex() {
    // Vertex displacement for organic feel
    float displacement = noise(vec2(VERTEX.x + TIME, VERTEX.y + TIME * 0.5)) * distortion;
    VERTEX.xyz += NORMAL * displacement * float(boss_phase);
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.3) {
        discard;
    }
    
    float time = TIME;
    int phase = boss_phase;
    
    // Build aura layers
    float flow = auraFlow(uv, time, phase);
    float tendrils = darkTendrils(uv, time, phase);
    float runes = phaseRunes(uv, time, phase);
    float core = coreEnergy(uv, time, phase);
    float transition = transitionEffect(uv, time, phase_transition);
    
    // Combine
    float total = flow * 0.5 + tendrils + runes * 0.6 + core * 1.5 + transition;
    
    // Edge fade
    float edge = smoothstep(1.2, 0.7, dist);
    total *= edge;
    
    // Phase-based color mixing
    vec3 base_color;
    if(phase == 1) {
        base_color = aura_color_3.rgb;
    } else if(phase == 2) {
        base_color = mix(aura_color_3.rgb, aura_color_1.rgb, 0.5);
    } else {
        base_color = aura_color_1.rgb;
    }
    
    vec3 final_color = mix(base_color, aura_color_2.rgb, core + flow * 0.3);
    
    // Transition flash
    final_color = mix(final_color, vec3(1.0), transition * 0.5);
    
    // PS2 banding
    final_color = floor(final_color * 8.0) / 8.0;
    
    // Intensity scales with phase
    float intensity = glow_intensity * (0.6 + float(phase) * 0.3);
    
    ALBEDO = final_color;
    ALPHA = clamp(total * (0.4 + float(phase) * 0.2), 0.0, 1.0);
    EMISSION = final_color * intensity * total;
}