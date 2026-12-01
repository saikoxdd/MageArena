shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 inner_color : source_color = vec4(1.0, 0.9, 0.95, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.3, 0.4, 1.0);
uniform vec4 outer_color : source_color = vec4(0.6, 0.0, 0.2, 0.5);
uniform float glow_intensity : hint_range(0.0, 40.0) = 15.0;
uniform float charge_progress : hint_range(0.0, 1.0) = 0.0;
uniform float rotation_speed : hint_range(0.0, 10.0) = 4.0;
uniform float particle_count : hint_range(4.0, 20.0) = 12.0;

mat2 rotate2D(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(vec2(c, -s), vec2(s, c));
}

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

float convergingParticles(vec2 uv, float time, float progress) {
    float particles = 0.0;
    
    for (float i = 0.0; i < particle_count; i++) {
        float angle = i / particle_count * 6.28318 + time * (0.5 + hash(vec2(i, 0.0)) * 0.5);
        
        // Particles converge as charge increases
        float dist = mix(0.8, 0.0, progress * progress) + hash(vec2(i, 1.0)) * 0.1 * (1.0 - progress);
        
        vec2 particle_pos = vec2(cos(angle), sin(angle)) * dist;
        float particle = exp(-length(uv - particle_pos) * (15.0 + progress * 20.0));
        
        // Trail effect pointing toward center
        vec2 trail_dir = -normalize(particle_pos);
        float trail_length = 0.3 * (1.0 - progress);
        for (float t = 0.0; t < 5.0; t++) {
            vec2 trail_pos = particle_pos + trail_dir * t * trail_length / 5.0;
            float trail = exp(-length(uv - trail_pos) * 20.0) * (1.0 - t / 5.0);
            particles += trail * 0.15;
        }
        
        particles += particle;
    }
    
    return particles;
}

float chargingCore(vec2 uv, float time, float progress) {
    float dist = length(uv);
    
    // Core grows with charge
    float core_size = 0.05 + progress * 0.25;
    float core = smoothstep(core_size, core_size * 0.3, dist);
    
    // Intense pulsing that speeds up
    float pulse_speed = 6.0 + progress * 12.0;
    float pulse = sin(time * pulse_speed) * 0.3 + 0.7;
    core *= pulse;
    
    // Swirling energy in core
    float angle = atan(uv.y, uv.x);
    float swirl = sin(angle * 4.0 - time * 8.0 + dist * 15.0) * 0.5 + 0.5;
    swirl *= smoothstep(core_size, 0.0, dist);
    
    return core + swirl * progress * 0.5;
}

float energyRings(vec2 uv, float time, float progress) {
    float dist = length(uv);
    float rings = 0.0;
    
    // Converging rings
    for (float i = 0.0; i < 4.0; i++) {
        float ring_base = (i + 1.0) / 4.0 * 0.6;
        float ring_radius = ring_base * (1.0 - progress * 0.7);
        float ring_width = 0.02 + progress * 0.02;
        
        float ring = smoothstep(ring_width, 0.0, abs(dist - ring_radius));
        
        // Rotating segments
        float angle = atan(uv.y, uv.x);
        float rot = time * rotation_speed * (1.0 + i * 0.3);
        float segments = sin(angle * (6.0 + i * 2.0) + rot) * 0.5 + 0.5;
        segments = pow(segments, 1.0 - progress * 0.5);
        ring *= segments;
        
        rings += ring * (0.5 + progress * 0.5);
    }
    
    return rings;
}

float warningBeam(vec2 uv, float progress) {
    // Show where the laser will fire
    float center_x = abs(uv.x - 0.5) * 2.0;
    
    // Beam becomes more visible as charge completes
    float beam_width = 0.1 + progress * 0.2;
    float beam = smoothstep(beam_width, beam_width * 0.3, center_x);
    
    // Only show after 50% charge
    beam *= smoothstep(0.5, 0.7, progress);
    
    // Pulsing
    float pulse = sin(TIME * 15.0) * 0.3 + 0.7;
    beam *= pulse;
    
    return beam * 0.4;
}

float dangerFlash(float time, float progress) {
    if (progress < 0.8) return 0.0;
    
    // Rapid flashing when almost ready
    float flash_progress = (progress - 0.8) / 0.2;
    float flash = sin(time * 25.0) * 0.5 + 0.5;
    flash = pow(flash, 2.0);
    
    return flash * flash_progress * 0.6;
}

void vertex() {
    float displacement = sin(TIME * 12.0 + VERTEX.x * 5.0 + VERTEX.z * 5.0) * 0.02 * charge_progress;
    VERTEX.y += displacement;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if (dist > 1.3) {
        discard;
    }
    
    float time = TIME * rotation_speed;
    float progress = charge_progress;
    
    // Build charging effect
    float particles = convergingParticles(uv, time, progress);
    float core = chargingCore(uv, time, progress);
    float rings = energyRings(uv, time, progress);
    float beam = warningBeam(UV, progress);
    float flash = dangerFlash(TIME, progress);
    
    // Combine
    float total = particles * 0.7 + core * 1.5 + rings * 0.6 + beam + flash;
    
    // Outer glow increases with charge
    float outer = exp(-dist * 2.5) * progress;
    total += outer * 0.4;
    
    // Edge fade
    float edge = smoothstep(1.2, 0.7, dist);
    total *= edge;
    
    // Color based on intensity and progress
    vec3 final_color = outer_color.rgb;
    final_color = mix(final_color, mid_color.rgb, total * 0.5 + progress * 0.3);
    final_color = mix(final_color, inner_color.rgb, core + flash);
    
    // Warning flash adds white
    final_color = mix(final_color, vec3(1.0), flash * 0.5);
    
    // PS2 color banding
    final_color = floor(final_color * 10.0) / 10.0;
    
    // Intensity increases dramatically with charge
    float intensity = glow_intensity * (0.4 + progress * 1.2);
    
    ALBEDO = final_color;
    ALPHA = clamp(total * (0.4 + progress * 0.6), 0.0, 1.0);
    EMISSION = final_color * intensity * total;
}