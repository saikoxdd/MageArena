shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 edge_color : source_color = vec4(0.4, 0.0, 0.0, 1.0);
uniform float pulse_speed : hint_range(0.0, 20.0) = 15.0;
uniform float glow_intensity : hint_range(0.0, 20.0) = 10.0;
uniform float lightning_scale : hint_range(0.0, 5.0) = 2.0;
uniform float lightning_speed : hint_range(0.0, 20.0) = 10.0;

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

void vertex() {
    float pulse = sin(TIME * pulse_speed) * 0.15 + 1.0;
    VERTEX *= pulse;
}

void fragment() {
    vec2 uv = UV * 2.0 - 1.0;
    float dist = length(uv);
    
    float lightning = noise(uv * lightning_scale + TIME * lightning_speed);
    lightning = pow(lightning, 3.0);
    lightning *= (1.0 - dist);
    
    float intensity = 1.0 - smoothstep(0.0, 1.0, dist);
    intensity = pow(intensity, 1.5);
    intensity += lightning * 0.5;
    
    float pulse = sin(TIME * pulse_speed) * 0.3 + 0.7;
    
    vec4 color = mix(core_color, edge_color, dist);
    color.rgb += vec3(lightning * 0.3);
    
    ALBEDO = color.rgb;
    ALPHA = clamp(intensity, 0.0, 1.0);
    EMISSION = color.rgb * glow_intensity * pulse;
}