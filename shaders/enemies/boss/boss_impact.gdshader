shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 impact_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 edge_color : source_color = vec4(0.8, 0.2, 0.0, 0.6);

uniform float impact_progress : hint_range(0.0, 1.0) = 0.0;
uniform float glow_intensity : hint_range(0.0, 30.0) = 15.0;
uniform float crack_intensity : hint_range(0.0, 1.0) = 0.5;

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

// Crack pattern radiating from center
float cracks(vec2 uv, float time) {
    float crack = 0.0;
    vec2 center = uv - 0.5;
    float dist = length(center);
    float angle = atan(center.y, center.x);

    // Radial cracks
    for (float i = 0.0; i < 8.0; i++) {
        float crack_angle = i * 0.785 + 0.2; // PI/4 spacing
        float angle_diff = abs(mod(angle - crack_angle + PI, TAU) - PI);
        float crack_width = 0.08 + noise(vec2(i, dist * 5.0)) * 0.05;

        float crack_line = smoothstep(crack_width, 0.0, angle_diff);
        crack_line *= smoothstep(0.5, 0.1, dist); // Fade toward edges
        crack_line *= step(0.05, dist); // Not at very center

        crack += crack_line;
    }

    return crack * crack_intensity;
}

void fragment() {
    vec2 uv = UV;
    vec2 center = uv - 0.5;
    float dist = length(center) * 2.0;

    // Core brightness
    float core = 1.0 - dist;
    core = max(0.0, core);
    core = pow(core, 1.5);

    // PS2 banding
    core = floor(core * 6.0) / 6.0;

    // Edge glow
    float edge = smoothstep(1.0, 0.6, dist) * smoothstep(0.3, 0.6, dist);

    // Cracks
    float crack = cracks(uv, TIME);

    // Combine
    float intensity = core + edge * 0.5 + crack * 0.8;

    // Fade based on progress
    intensity *= 1.0 - impact_progress;

    // Color mix
    vec3 final_color = mix(impact_color.rgb, core_color.rgb, core);
    final_color = mix(final_color, edge_color.rgb, edge * 0.5);
    final_color += core_color.rgb * crack * 0.5;

    // PS2 color banding
    final_color = floor(final_color * 8.0) / 8.0;

    ALBEDO = final_color;
    ALPHA = clamp(intensity, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * intensity;
}