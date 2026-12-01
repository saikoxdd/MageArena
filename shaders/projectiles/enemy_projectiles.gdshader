shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(0.2, 0.1, 0.6, 1.0);
uniform vec4 edge_color : source_color = vec4(0.5, 0.2, 0.8, 1.0);
uniform vec4 energy_color : source_color = vec4(0.7, 0.3, 1.0, 1.0);
uniform float glow_intensity : hint_range(0.0, 20.0) = 12.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 8.0;
uniform float energy_flow_speed : hint_range(0.0, 5.0) = 3.0;
uniform float distortion_strength : hint_range(0.0, 1.0) = 0.3;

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

float energyStreaks(vec2 uv, float time) {
    vec2 flow_uv = uv * 4.0;
    flow_uv.y += time * energy_flow_speed;
    
    float streak1 = noise(flow_uv);
    float streak2 = noise(flow_uv * 1.5 + vec2(50.0, 0.0));
    
    float streaks = (streak1 + streak2) * 0.5;
    streaks = pow(streaks, 2.5);
    
    float dist = length(uv);
    streaks *= smoothstep(1.0, 0.2, dist);
    
    return streaks;
}

float coreGlow(vec2 uv, float time) {
    float dist = length(uv);
    
    float pulse = sin(time * pulse_speed) * 0.4 + 0.6;
    float core = exp(-dist * 6.0) * pulse;
    
    float spiral_angle = atan(uv.y, uv.x) + time * 2.0;
    float spiral = sin(spiral_angle * 3.0 + dist * 10.0) * 0.5 + 0.5;
    spiral *= exp(-dist * 3.0);
    
    return core + spiral * 0.4;
}

void vertex() {
    float pulse = sin(TIME * pulse_speed) * 0.1 + 1.0;
    VERTEX *= pulse;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.0) {
        discard;
    }
    
    float time = TIME;
    
    float streaks = energyStreaks(uv, time);
    float core = coreGlow(uv, time);
    
    float total_pattern = core + streaks * 0.6;
    total_pattern = clamp(total_pattern, 0.0, 1.0);
    
    vec3 final_color = mix(edge_color.rgb, core_color.rgb, core);
    final_color = mix(final_color, energy_color.rgb, streaks * 0.5);
    
    float edge_fade = smoothstep(1.0, 0.7, dist);
    total_pattern *= edge_fade;
    
    float pulse = sin(TIME * pulse_speed * 0.5) * 0.3 + 0.7;
    
    ALBEDO = final_color;
    ALPHA = total_pattern;
    EMISSION = final_color * glow_intensity * pulse;
}