shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 start_color : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 end_color : source_color = vec4(1.0, 0.2, 0.0, 0.0);
uniform float glow_intensity : hint_range(0.0, 20.0) = 10.0;
uniform float scale_curve : hint_range(0.0, 1.0) = 0.5;

void vertex() {
    float life = 1.0 - fract(TIME);
    VERTEX *= mix(1.0, scale_curve, life);
}

void fragment() {
    vec2 uv = UV * 2.0 - 1.0;
    float dist = length(uv);
    
    float intensity = 1.0 - smoothstep(0.0, 1.0, dist);
    intensity = pow(intensity, 3.0);
    
    float life = 1.0 - fract(TIME);
    vec4 color = mix(start_color, end_color, life);
    
    ALBEDO = color.rgb;
    ALPHA = intensity * color.a;
    EMISSION = color.rgb * glow_intensity * intensity;
}