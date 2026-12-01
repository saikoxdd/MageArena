shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(0.3, 0.1, 0.15, 1.0);
uniform vec4 damage_color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform vec4 phase_color_1 : source_color = vec4(0.4, 0.1, 0.1, 1.0);
uniform vec4 phase_color_2 : source_color = vec4(0.6, 0.15, 0.1, 1.0);
uniform vec4 phase_color_3 : source_color = vec4(0.8, 0.2, 0.15, 1.0);
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform int boss_phase : hint_range(1, 3) = 1;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float emission_strength : hint_range(0.0, 5.0) = 1.0;

uniform sampler2D noise_texture : hint_default_white;

float fresnel(vec3 normal, vec3 view, float power) {
    return pow(1.0 - max(dot(normal, view), 0.0), power);
}

void vertex() {
    // Subtle vertex displacement on damage
    if(damage_flash > 0.1) {
        float pulse = sin(TIME * 30.0) * damage_flash * 0.02;
        VERTEX += NORMAL * pulse;
    }
}

void fragment() {
    // Get phase-based color
    vec4 current_phase_color;
    if(boss_phase == 1) {
        current_phase_color = phase_color_1;
    } else if(boss_phase == 2) {
        current_phase_color = phase_color_2;
    } else {
        current_phase_color = phase_color_3;
    }
    
    // Mix base with phase color
    vec3 surface_color = mix(base_color.rgb, current_phase_color.rgb, 0.5);
    
    // Damage flash overlay
    float flash = damage_flash;
    flash *= sin(TIME * 40.0) * 0.3 + 0.7; // Rapid flicker
    surface_color = mix(surface_color, damage_color.rgb, flash);
    
    // Rim lighting (increases with phase)
    float rim = fresnel(NORMAL, VIEW, rim_power);
    rim *= float(boss_phase) * 0.3;
    
    vec3 rim_color = current_phase_color.rgb * 2.0;
    surface_color += rim_color * rim;
    
    // PS2-style color quantization
    surface_color = floor(surface_color * 16.0) / 16.0;
    
    // Emission for glow effect
    vec3 emission = current_phase_color.rgb * emission_strength * float(boss_phase) * 0.5;
    emission += damage_color.rgb * damage_flash * 3.0;
    emission += rim_color * rim * 0.5;
    
    ALBEDO = surface_color;
    EMISSION = emission;
    ROUGHNESS = 0.8;
    METALLIC = 0.1;
}