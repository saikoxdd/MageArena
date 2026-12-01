shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 start_color : source_color = vec4(0.5, 0.2, 0.8, 1.0);
uniform vec4 end_color : source_color = vec4(0.2, 0.05, 0.3, 0.0);
uniform float glow_intensity : hint_range(0.0, 20.0) = 10.0;
uniform float scale_curve : hint_range(0.0, 1.0) = 0.3;
uniform float wisp_scale : hint_range(1.0, 5.0) = 3.0;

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
    float life = COLOR.a;
    float scale_factor = mix(1.0, scale_curve, 1.0 - life);
    VERTEX *= scale_factor;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    float particle_id = hash(COLOR.rg);
    
    vec2 wisp_uv = uv * wisp_scale;
    wisp_uv.y += TIME * 2.0 + particle_id * 10.0;
    float wisp = noise(wisp_uv);
    wisp = pow(wisp, 2.0);
    
    float intensity = 1.0 - smoothstep(0.0, 1.0, dist);
    intensity = pow(intensity, 2.5);
    intensity = mix(intensity, wisp, 0.4);
    
    float life = COLOR.a;
    vec4 color = mix(end_color, start_color, life);
    
    float edge_fade = 1.0 - smoothstep(0.7, 1.0, dist);
    intensity *= edge_fade;
    
    float flicker = sin(TIME * 8.0 + particle_id * 20.0) * 0.2 + 0.8;
    
    ALBEDO = color.rgb;
    ALPHA = intensity * color.a * life;
    EMISSION = color.rgb * glow_intensity * intensity * flicker;
}