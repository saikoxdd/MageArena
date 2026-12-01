shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Dark undead green theme
uniform vec4 core_color : source_color = vec4(0.4, 0.9, 0.3, 1.0);
uniform vec4 inner_color : source_color = vec4(0.1, 0.5, 0.15, 1.0);
uniform vec4 outer_color : source_color = vec4(0.0, 0.25, 0.05, 0.7);
uniform vec4 soul_color : source_color = vec4(0.6, 1.0, 0.5, 1.0);

uniform float glow_intensity : hint_range(0.0, 25.0) = 12.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;
uniform float flow_speed : hint_range(0.0, 15.0) = 6.0;
uniform float sweep_progress : hint_range(0.0, 1.0) = 0.0;
uniform float distortion_amount : hint_range(0.0, 0.1) = 0.03;

float hash(float n) {
    return fract(sin(n) * 43758.5453123);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);

    float n = i.x + i.y * 57.0;
    float a = hash(n);
    float b = hash(n + 1.0);
    float c = hash(n + 57.0);
    float d = hash(n + 58.0);

    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Souls flowing through the beam
float souls(vec2 uv, float time) {
    float soul_pattern = 0.0;

    for (float i = 0.0; i < 5.0; i++) {
        float soul_x = fract(time * flow_speed * 0.15 + i * 0.2);
        float soul_y = sin(soul_x * 6.28 + i * 1.5) * 0.15;
        soul_y += (hash(i * 17.3) - 0.5) * 0.2;

        vec2 soul_pos = vec2(soul_x, 0.5 + soul_y);
        float dist = length((uv - soul_pos) * vec2(8.0, 3.0));

        // Ghostly wisp shape
        float soul = exp(-dist * dist * 4.0);
        soul *= smoothstep(0.0, 0.3, soul_x) * smoothstep(1.0, 0.7, soul_x);

        soul_pattern += soul * 0.4;
    }

    return soul_pattern;
}

// Necromantic runes flickering
float runes(vec2 uv, float time) {
    float rune_pattern = 0.0;

    // Rune segments along the beam
    float segment = floor(uv.x * 6.0);
    float local_x = fract(uv.x * 6.0);

    // Each segment has a rune that flickers
    float flicker = step(0.7, hash(segment + floor(time * 4.0)));
    float rune_shape = step(0.4, local_x) * step(local_x, 0.6);
    rune_shape *= step(0.3, uv.y) * step(uv.y, 0.7);

    // Cross pattern
    float cross_h = step(0.45, uv.y) * step(uv.y, 0.55) * step(0.2, local_x) * step(local_x, 0.8);
    float cross_v = step(0.35, local_x) * step(local_x, 0.65) * step(0.25, uv.y) * step(uv.y, 0.75);

    rune_pattern = (cross_h + cross_v) * flicker * 0.3;

    return rune_pattern;
}

// Core beam intensity
float beam_core(vec2 uv) {
    float center_dist = abs(uv.y - 0.5) * 2.0;

    // Sharp PS2-style core
    float core = 1.0 - center_dist;
    core = floor(core * 4.0) / 4.0; // PS2 banding

    float bright_core = smoothstep(0.8, 0.0, center_dist);

    return core * 0.6 + bright_core * 0.5;
}

// Dark energy crackling
float dark_energy(vec2 uv, float time) {
    float energy = 0.0;

    vec2 flow_uv = uv;
    flow_uv.x += time * flow_speed * 0.1;

    // Multiple noise layers
    energy += noise(flow_uv * vec2(8.0, 4.0)) * 0.5;
    energy += noise(flow_uv * vec2(16.0, 8.0) + 100.0) * 0.25;
    energy += noise(flow_uv * vec2(32.0, 12.0) + 200.0) * 0.125;

    // Concentrate in center
    float center_mask = 1.0 - abs(uv.y - 0.5) * 2.0;
    energy *= center_mask;

    return energy;
}

// Edge decay - beam frays at edges
float edge_decay(vec2 uv, float time) {
    float edge_dist = abs(uv.y - 0.5) * 2.0;

    // Jagged edges
    float edge_noise = noise(vec2(uv.x * 20.0 + time * 2.0, edge_dist * 5.0));
    float decay = smoothstep(0.4 + edge_noise * 0.2, 0.9, edge_dist);

    return 1.0 - decay;
}

// Pulsing intensity
float pulse(float time) {
    float p = sin(time * pulse_speed) * 0.5 + 0.5;
    p = floor(p * 3.0) / 3.0; // PS2 stepped pulse
    return 0.7 + p * 0.3;
}

void vertex() {
    // Slight vertex distortion for menacing feel
    float wave = sin(VERTEX.x * 3.0 + TIME * 4.0) * distortion_amount;
    wave *= smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
    VERTEX.y += wave;
    VERTEX.z += wave * 0.5;
}

void fragment() {
    vec2 uv = UV;
    float time = TIME;

    // Build layers
    float core = beam_core(uv);
    float energy = dark_energy(uv, time);
    float soul_layer = souls(uv, time);
    float rune_layer = runes(uv, time);
    float edges = edge_decay(uv, time);
    float pulse_mod = pulse(time);

    // Combine
    float beam = core + energy * 0.4 + soul_layer + rune_layer;
    beam *= edges;
    beam *= pulse_mod;

    // Speed up effect based on progress (boss spinning faster)
    float speed_intensity = 1.0 + sweep_progress * 0.5;
    beam *= speed_intensity;

    // End fade
    float end_fade = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x);
    beam *= end_fade;

    // Color mixing - darker greens
    vec3 final_color = mix(outer_color.rgb, inner_color.rgb, core);
    final_color = mix(final_color, core_color.rgb, core * core);
    final_color += soul_color.rgb * soul_layer * 0.6;
    final_color += core_color.rgb * rune_layer;

    // PS2 color banding
    final_color = floor(final_color * 8.0) / 8.0;

    // Darken overall for undead feel
    final_color *= 0.85;

    ALBEDO = final_color;
    ALPHA = clamp(beam * edges, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * beam * pulse_mod;
}