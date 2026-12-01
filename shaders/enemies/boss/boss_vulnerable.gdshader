shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 vulnerable_color : source_color = vec4(0.3, 0.8, 1.0, 0.6);
uniform vec4 crack_color : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform vec4 energy_color : source_color = vec4(0.5, 0.9, 1.0, 0.8);
uniform float glow_intensity : hint_range(0.0, 20.0) = 10.0;
uniform float vulnerable_progress : hint_range(0.0, 1.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 4.0;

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

float shieldCracks(vec2 uv, float time) {
    float cracks = 0.0;
    float dist = length(uv);
    float angle = atan(uv.y, uv.x);
    
    // Radial cracks
    for(float i = 0.0; i < 8.0; i++) {
        float crack_angle = i / 8.0 * 6.28318 + hash(vec2(i, 0.0)) * 0.3;
        float angle_diff = abs(mod(angle - crack_angle + 3.14159, 6.28318) - 3.14159);
        
        // Jagged crack path
        float jag = noise(vec2(dist * 5.0 + i * 10.0, time)) * 0.1;
        float crack = exp(-(angle_diff + jag) * (angle_diff + jag) * 200.0);
        
        // Crack length varies
        float length_var = 0.3 + hash(vec2(i, 1.0)) * 0.5;
        crack *= smoothstep(length_var, 0.1, dist);
        
        cracks += crack;
    }
    
    return cracks * 0.7;
}

float weakPointGlow(vec2 uv, float time) {
    float dist = length(uv);
    
    // Central weak point
    float core = exp(-dist * 6.0);
    
    // Pulsing
    float pulse = sin(time * pulse_speed) * 0.4 + 0.6;
    core *= pulse;
    
    // Swirling energy being drained
    float angle = atan(uv.y, uv.x);
    float swirl = sin(angle * 4.0 + time * 3.0 - dist * 8.0) * 0.5 + 0.5;
    swirl *= smoothstep(0.5, 0.1, dist);
    
    return core + swirl * 0.3;
}

float unstableRings(vec2 uv, float time) {
    float dist = length(uv);
    float rings = 0.0;
    
    // Flickering unstable rings
    for(float i = 0.0; i < 3.0; i++) {
        float ring_radius = 0.3 + i * 0.25;
        float ring_width = 0.03;
        
        // Unstable flicker
        float flicker = hash(vec2(time * 10.0 + i, 0.0));
        float visible = step(0.3, flicker);
        
        float ring = smoothstep(ring_width, 0.0, abs(dist - ring_radius));
        ring *= visible;
        
        // Broken segments
        float angle = atan(uv.y, uv.x);
        float breaks = step(0.6, noise(vec2(angle * 3.0 + i, time * 0.5)));
        ring *= breaks;
        
        rings += ring;
    }
    
    return rings * 0.5;
}

float escapingEnergy(vec2 uv, float time) {
    float energy = 0.0;
    
    // Particles escaping outward
    for(float i = 0.0; i < 10.0; i++) {
        float angle = hash(vec2(i, 0.0)) * 6.28318;
        float speed = 0.3 + hash(vec2(i, 1.0)) * 0.3;
        float offset = hash(vec2(i, 2.0));
        
        float t = fract(time * speed * 0.5 + offset);
        float dist = t * 0.8;
        
        vec2 pos = vec2(cos(angle), sin(angle)) * dist;
        float particle = exp(-length(uv - pos) * 30.0);
        
        // Trail
        vec2 trail_pos = vec2(cos(angle), sin(angle)) * dist * 0.5;
        float trail = exp(-length(uv - trail_pos) * 20.0) * 0.3;
        
        particle *= (1.0 - t); // Fade as moves out
        
        energy += particle + trail;
    }
    
    return energy * 0.4;
}

float warningFlash(float time) {
    // Periodic warning flash
    float flash = sin(time * pulse_speed * 2.0);
    flash = flash * 0.5 + 0.5;
    flash = pow(flash, 4.0);
    
    return flash * 0.3;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.2) {
        discard;
    }
    
    float time = TIME;
    float progress = vulnerable_progress;
    
    // Build vulnerable state effect
    float cracks = shieldCracks(uv, time);
    float weak = weakPointGlow(uv, time);
    float rings = unstableRings(uv, time);
    float escaping = escapingEnergy(uv, time);
    float flash = warningFlash(time);
    
    // Combine
    float total = cracks + weak * 1.2 + rings + escaping + flash;
    total *= progress;
    
    // Edge fade
    float edge = smoothstep(1.1, 0.8, dist);
    total *= edge;
    
    // Color mixing
    vec3 final_color = vulnerable_color.rgb;
    final_color = mix(final_color, crack_color.rgb, cracks);
    final_color = mix(final_color, energy_color.rgb, weak * 0.5 + escaping);
    
    // PS2 banding
    final_color = floor(final_color * 10.0) / 10.0;
    
    ALBEDO = final_color;
    ALPHA = clamp(total, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * total;
}