shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// This is a TARGETING SIGHT - thin laser that shows where boss is aiming
// NOT the actual damaging attack

uniform vec4 sight_color : source_color = vec4(1.0, 0.3, 0.0, 0.6);
uniform vec4 lock_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec4 dot_color : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform float glow_intensity : hint_range(0.0, 15.0) = 5.0;
uniform float tracking_intensity : hint_range(0.0, 1.0) = 0.5;
uniform float lock_flash : hint_range(0.0, 1.0) = 0.0;
uniform float beam_thickness : hint_range(0.01, 0.2) = 0.03;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float dottedLine(vec2 uv, float time, float thickness) {
    float center_x = abs(uv.x - 0.5) * 2.0;
    
    // Thin line
    float line = smoothstep(thickness * 2.0, thickness * 0.5, center_x);
    
    // Dotted pattern - moves along beam
    float dot_spacing = 0.05;
    float dot_pos = mod(uv.y + time * 2.0, dot_spacing);
    float dots = smoothstep(dot_spacing * 0.3, dot_spacing * 0.1, dot_pos);
    
    // Combine - dotted when tracking, solid when locking
    float pattern = mix(line * dots, line, lock_flash);
    
    return pattern;
}

float targetReticle(vec2 uv, float time, float lock) {
    // Only show at the end of the beam (target position)
    if (uv.y < 0.9) return 0.0;
    
    float local_y = (uv.y - 0.9) / 0.1;
    vec2 local_uv = vec2((uv.x - 0.5) * 10.0, (local_y - 0.5) * 10.0);
    float dist = length(local_uv);
    
    float reticle = 0.0;
    
    // Pulsing circle
    float pulse = sin(time * 6.0) * 0.2 + 0.8;
    float ring_radius = 2.0 * pulse;
    reticle += smoothstep(0.3, 0.0, abs(dist - ring_radius)) * 0.5;
    
    // Cross hairs
    float cross = step(abs(local_uv.x), 0.15) * step(abs(local_uv.y), 1.5);
    cross += step(abs(local_uv.y), 0.15) * step(abs(local_uv.x), 1.5);
    // Gap in center
    cross *= step(0.5, dist);
    reticle += cross * 0.4;
    
    // When locking, add converging brackets
    if (lock > 0.1) {
        float bracket_dist = 3.0 * (1.0 - lock) + 0.8;
        
        // Four brackets converging
        for (int i = 0; i < 4; i++) {
            float angle = float(i) * 1.5708 + 0.785; // 45 degree offset
            vec2 bracket_pos = vec2(cos(angle), sin(angle)) * bracket_dist;
            float d = length(local_uv - bracket_pos);
            reticle += smoothstep(0.5, 0.1, d) * lock;
        }
    }
    
    return reticle;
}

float warningFlicker(float time, float tracking) {
    // Flicker effect that speeds up as tracking increases
    float freq = 4.0 + tracking * 12.0;
    float flicker = sin(time * freq) * 0.3 + 0.7;
    return flicker;
}

float dangerPulse(float time, float lock) {
    if (lock < 0.5) return 1.0;
    
    // Rapid pulse when about to fire
    float pulse = sin(time * 20.0) * 0.5 + 0.5;
    return 0.5 + pulse * 0.5;
}

void fragment() {
    vec2 uv = UV;
    float center_x = uv.x - 0.5;
    float time = TIME;
    
    // Thin targeting line
    float line = dottedLine(uv, time, beam_thickness);
    
    // Target reticle at end
    float reticle = targetReticle(uv, time, lock_flash);
    
    // Flicker and pulse
    float flicker = warningFlicker(time, tracking_intensity);
    float pulse = dangerPulse(time, lock_flash);
    
    // Combine
    float total = (line + reticle) * flicker * pulse;
    
    // End fades
    float end_fade = smoothstep(0.0, 0.02, uv.y);
    total *= end_fade;
    
    // Color - orange when tracking, red when locked
    vec3 final_color = mix(sight_color.rgb, lock_color.rgb, lock_flash);
    final_color = mix(final_color, dot_color.rgb, reticle * 0.5);
    
    // Flash white when fully locked
    if (lock_flash > 0.9) {
        float flash = sin(time * 30.0) * 0.5 + 0.5;
        final_color = mix(final_color, vec3(1.0), flash * 0.5);
    }
    
    // PS2 banding
    final_color = floor(final_color * 12.0) / 12.0;
    
    float intensity = glow_intensity * (0.5 + tracking_intensity * 0.5 + lock_flash * 1.0);
    
    ALBEDO = final_color;
    ALPHA = clamp(total * (0.4 + tracking_intensity * 0.3 + lock_flash * 0.3), 0.0, 1.0);
    EMISSION = final_color * intensity * total;
}