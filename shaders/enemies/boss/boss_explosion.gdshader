shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 0.9, 1.0);
uniform vec4 fire_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.6, 0.1, 0.0, 0.8);
uniform float glow_intensity : hint_range(0.0, 40.0) = 25.0;
uniform float explosion_progress : hint_range(0.0, 1.0) = 0.0;
uniform float shockwave_speed : hint_range(0.5, 3.0) = 1.5;
uniform float debris_count : hint_range(4.0, 16.0) = 10.0;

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

float fbm(vec2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    for(int i = 0; i < 4; i++) {
        value += amplitude * noise(p);
        p *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

float centralFlash(vec2 uv, float progress) {
    float dist = length(uv);
    
    // Initial bright flash that fades quickly
    float flash_fade = 1.0 - smoothstep(0.0, 0.3, progress);
    float flash = exp(-dist * 5.0) * flash_fade;
    
    return flash;
}

float shockwave(vec2 uv, float progress) {
    float dist = length(uv);
    
    // Expanding ring
    float wave_radius = progress * shockwave_speed;
    float wave_width = 0.1 * (1.0 - progress * 0.5);
    
    float wave = smoothstep(wave_width, 0.0, abs(dist - wave_radius));
    wave *= 1.0 - progress; // Fade as it expands
    
    return wave;
}

float fireballCore(vec2 uv, float progress) {
    float dist = length(uv);
    float angle = atan(uv.y, uv.x);
    
    // Expanding, then contracting fireball
    float size = sin(progress * 3.14159) * 0.6;
    
    // Add noise to edge
    float edge_noise = fbm(uv * 3.0 + vec2(progress * 2.0, 0.0)) * 0.3;
    float edge = size + edge_noise;
    
    float fire = smoothstep(edge, edge - 0.2, dist);
    
    // Inner bright core
    float core = smoothstep(edge * 0.5, 0.0, dist);
    
    return fire + core * 0.5;
}

float flyingDebris(vec2 uv, float progress) {
    float debris = 0.0;
    
    for(float i = 0.0; i < debris_count; i++) {
        float angle = hash(vec2(i, 0.0)) * 6.28318;
        float speed = 0.5 + hash(vec2(i, 1.0)) * 1.0;
        float size = 0.02 + hash(vec2(i, 2.0)) * 0.03;
        
        // Debris position
        float dist = progress * speed;
        vec2 debris_pos = vec2(cos(angle), sin(angle)) * dist;
        
        // Debris with trail
        float d = length(uv - debris_pos);
        float particle = smoothstep(size, 0.0, d);
        
        // Trail
        vec2 trail_start = debris_pos * 0.3;
        vec2 trail_dir = normalize(debris_pos);
        float trail_dist = dot(uv - trail_start, trail_dir);
        float trail_perp = length(uv - trail_start - trail_dir * clamp(trail_dist, 0.0, length(debris_pos - trail_start)));
        float trail = smoothstep(0.02, 0.0, trail_perp) * step(0.0, trail_dist) * step(trail_dist, length(debris_pos - trail_start));
        
        // Fade debris over time
        float fade = 1.0 - smoothstep(0.5, 1.0, progress);
        debris += (particle + trail * 0.3) * fade;
    }
    
    return debris;
}

float smokeCloud(vec2 uv, float progress) {
    // Delayed smoke that rises
    float smoke_start = 0.3;
    float smoke_progress = max(0.0, (progress - smoke_start) / (1.0 - smoke_start));
    
    if(smoke_progress <= 0.0) return 0.0;
    
    vec2 smoke_uv = uv;
    smoke_uv.y -= smoke_progress * 0.3; // Rise up
    
    float smoke = fbm(smoke_uv * 2.0 + vec2(0.0, -progress));
    smoke *= smoothstep(0.6, 0.2, length(smoke_uv));
    smoke *= smoke_progress * (1.0 - smoke_progress * 0.5);
    
    return smoke * 0.5;
}

float groundScorch(vec2 uv, float progress) {
    float dist = length(uv);
    
    // Permanent scorch mark that appears
    float scorch_appear = smoothstep(0.2, 0.5, progress);
    float scorch = smoothstep(0.7, 0.3, dist) * scorch_appear;
    
    // Add noise to edge
    float edge_noise = fbm(uv * 5.0) * 0.2;
    scorch *= smoothstep(0.5 + edge_noise, 0.3 + edge_noise, dist);
    
    return scorch * 0.3;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.5) {
        discard;
    }
    
    float progress = explosion_progress;
    
    // Build explosion layers
    float flash = centralFlash(uv, progress);
    float wave = shockwave(uv, progress);
    float fire = fireballCore(uv, progress);
    float debris = flyingDebris(uv, progress);
    float smoke = smokeCloud(uv, progress);
    float scorch = groundScorch(uv, progress);
    
    // Combine with priority
    float total = flash * 2.0 + wave * 0.8 + fire + debris * 0.6 + smoke + scorch;
    
    // Color mixing
    vec3 final_color = flash_color.rgb * flash;
    final_color = mix(final_color, fire_color.rgb, fire);
    final_color = mix(final_color, smoke_color.rgb, smoke * 0.5);
    final_color += flash_color.rgb * wave * 0.5;
    final_color += fire_color.rgb * debris * 0.8;
    
    // PS2 color banding (less for explosions to keep intensity)
    final_color = floor(final_color * 8.0) / 8.0;
    
    // Intensity peaks at start
    float intensity = glow_intensity * (1.5 - progress * 0.8);
    
    ALBEDO = final_color;
    ALPHA = clamp(total, 0.0, 1.0);
    EMISSION = final_color * intensity * clamp(total, 0.0, 1.0);
}