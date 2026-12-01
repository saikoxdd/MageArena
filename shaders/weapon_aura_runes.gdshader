shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 rune_color : source_color = vec4(1.0, 0.1, 0.2, 1.0);
uniform vec4 glow_color : source_color = vec4(0.8, 0.05, 0.15, 1.0);
uniform vec4 base_color : source_color = vec4(0.4, 0.02, 0.08, 1.0);
uniform float glow_intensity : hint_range(0.0, 20.0) = 15.0;
uniform float rotation_speed : hint_range(0.0, 5.0) = 1.5;

mat2 rotate2D(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(vec2(c, -s), vec2(s, c));
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float sdLine(vec2 p, vec2 a, vec2 b, float thickness) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    float dist = length(pa - ba * h);
    return smoothstep(thickness * 2.0, thickness * 0.3, dist);
}

float sdCircle(vec2 p, float r) {
    return length(p) - r;
}

float drawCircle(vec2 uv, float radius, float thickness) {
    float dist = abs(sdCircle(uv, radius));
    return smoothstep(thickness * 2.0, thickness * 0.3, dist);
}

// Sigils remain the same
float pentagram(vec2 uv) {
    float result = 0.0;
    float thickness = 0.045;
    float size = 0.65;
    
    vec2 points[5];
    for(int i = 0; i < 5; i++) {
        float angle = float(i) * 6.28318 / 5.0 - 1.57079;
        points[i] = vec2(cos(angle), sin(angle)) * size;
    }
    
    result += sdLine(uv, points[0], points[2], thickness);
    result += sdLine(uv, points[2], points[4], thickness);
    result += sdLine(uv, points[4], points[1], thickness);
    result += sdLine(uv, points[1], points[3], thickness);
    result += sdLine(uv, points[3], points[0], thickness);
    result += drawCircle(uv, size + 0.08, thickness * 0.8);
    
    return clamp(result, 0.0, 1.0);
}

float hexagram(vec2 uv) {
    float thickness = 0.045;
    float size = 0.55;
    float result = 0.0;
    
    vec2 p1 = vec2(0.0, size);
    vec2 p2 = vec2(size * 0.866, -size * 0.5);
    vec2 p3 = vec2(-size * 0.866, -size * 0.5);
    
    result += sdLine(uv, p1, p2, thickness);
    result += sdLine(uv, p2, p3, thickness);
    result += sdLine(uv, p3, p1, thickness);
    
    p1 = vec2(0.0, -size);
    p2 = vec2(-size * 0.866, size * 0.5);
    p3 = vec2(size * 0.866, size * 0.5);
    
    result += sdLine(uv, p1, p2, thickness);
    result += sdLine(uv, p2, p3, thickness);
    result += sdLine(uv, p3, p1, thickness);
    result += drawCircle(uv, size + 0.15, thickness * 0.8);
    
    return clamp(result, 0.0, 1.0);
}

float arcaneCircle(vec2 uv) {
    float result = 0.0;
    float thickness = 0.04;
    
    result += drawCircle(uv, 0.7, thickness);
    result += drawCircle(uv, 0.6, thickness * 0.7);
    result += drawCircle(uv, 0.4, thickness);
    result += drawCircle(uv, 0.3, thickness * 0.7);
    
    for(int i = 0; i < 8; i++) {
        float angle = float(i) * 6.28318 / 8.0;
        vec2 outer = vec2(cos(angle), sin(angle)) * 0.65;
        vec2 inner = vec2(cos(angle), sin(angle)) * 0.55;
        result += sdLine(uv, inner, outer, thickness);
    }
    
    return clamp(result, 0.0, 1.0);
}

float ornamentedCross(vec2 uv) {
    float result = 0.0;
    float thickness = 0.055;
    
    result += sdLine(uv, vec2(0.0, 0.65), vec2(0.0, -0.65), thickness);
    result += sdLine(uv, vec2(-0.65, 0.0), vec2(0.65, 0.0), thickness);
    result += drawCircle(uv, 0.12, thickness);
    result += drawCircle(vec2(uv.x, uv.y - 0.65), 0.1, thickness * 0.8);
    result += drawCircle(vec2(uv.x, uv.y + 0.65), 0.1, thickness * 0.8);
    result += drawCircle(vec2(uv.x - 0.65, uv.y), 0.1, thickness * 0.8);
    result += drawCircle(vec2(uv.x + 0.65, uv.y), 0.1, thickness * 0.8);
    
    return clamp(result, 0.0, 1.0);
}

float crystalPattern(vec2 uv) {
    float result = 0.0;
    float thickness = 0.045;
    
    result += sdLine(uv, vec2(0.0, 0.4), vec2(0.3, 0.0), thickness);
    result += sdLine(uv, vec2(0.3, 0.0), vec2(0.0, -0.4), thickness);
    result += sdLine(uv, vec2(0.0, -0.4), vec2(-0.3, 0.0), thickness);
    result += sdLine(uv, vec2(-0.3, 0.0), vec2(0.0, 0.4), thickness);
    
    for(int i = 0; i < 6; i++) {
        float angle = float(i) * 1.0472;
        vec2 dir = vec2(cos(angle), sin(angle));
        vec2 inner = dir * 0.25;
        vec2 outer = dir * 0.65;
        result += sdLine(uv, inner, outer, thickness * 0.8);
    }
    
    return clamp(result, 0.0, 1.0);
}

void vertex() {
    float life = COLOR.a;
    float particle_id = hash(COLOR.rg);
    float movement_type = hash(COLOR.bg);
    
    // Base scale
    float scale_factor = mix(0.5, 1.0, life);
    
    // Breathing pulse with variation
    float pulse_speed = 2.0 + movement_type * 3.0;
    float pulse = sin(TIME * pulse_speed + particle_id * 10.0) * 0.12 + 1.0;
    scale_factor *= pulse;
    
    // Different movement types for variety
    vec3 movement = vec3(0.0);
    
    if (movement_type < 0.33) {
        // Type 1: Strong vertical floating
        movement.y = sin(TIME * 1.5 + particle_id * 6.28) * 0.08;
        movement.x = cos(TIME * 2.0 + particle_id * 3.14) * 0.03;
    }
    else if (movement_type < 0.66) {
        // Type 2: Circular orbiting
        float orbit_angle = TIME * 1.2 + particle_id * 6.28;
        movement.x = cos(orbit_angle) * 0.05;
        movement.y = sin(orbit_angle) * 0.05;
        movement.z = sin(orbit_angle * 2.0) * 0.02;
    }
    else {
        // Type 3: Figure-8 pattern
        float t = TIME * 1.8 + particle_id * 6.28;
        movement.x = sin(t) * 0.06;
        movement.y = sin(t * 2.0) * 0.04;
    }
    
    VERTEX *= scale_factor;
    VERTEX += movement;
}

void fragment() {
    vec2 uv = (UV - 0.5) * 2.0;
    float dist = length(uv);
    
    if(dist > 1.1) {
        discard;
    }
    
    float particle_id = hash(COLOR.rg);
    int sigil_type = int(floor(particle_id * 5.0));
    
    // Varied rotation
    float rotation_variance = hash(COLOR.gb) * 0.7 + 0.65;
    float rotation_angle = TIME * rotation_speed * rotation_variance + particle_id * 6.28;
    vec2 rotated_uv = uv * rotate2D(rotation_angle);
    
    // Draw sigil
    float sigil = 0.0;
    if (sigil_type == 0) {
        sigil = pentagram(rotated_uv);
    }
    else if (sigil_type == 1) {
        sigil = hexagram(rotated_uv);
    }
    else if (sigil_type == 2) {
        sigil = arcaneCircle(rotated_uv);
    }
    else if (sigil_type == 3) {
        sigil = ornamentedCross(rotated_uv);
    }
    else {
        sigil = crystalPattern(rotated_uv);
    }
    
    // LAYERED GLOW EFFECT for 3D depth
    
    // Layer 1: Outer soft glow (largest, darkest)
    float outer_glow = exp(-dist * 1.2);
    
    // Layer 2: Middle glow (medium)
    float middle_glow = exp(-dist * 2.0);
    
    // Layer 3: Inner bright glow (tight around sigil)
    float inner_glow = exp(-dist * 3.5);
    
    // Layer 4: Core glow (very tight, brightest)
    float core_glow = exp(-dist * 6.0);
    
    // Combine glows with different intensities
    float background_circle = outer_glow * 0.4 + middle_glow * 0.3;
    float bright_overlay = inner_glow * 0.5 + core_glow * 0.8;
    
    // Particle lifetime fade
    float life = COLOR.a;
    
    // Soft edge fade
    float edge_fade = 1.0 - smoothstep(0.85, 1.1, dist);
    
    // Pulsing effect
    float pulse = sin(TIME * 3.5 + particle_id * 10.0) * 0.15 + 0.85;
    
    // COLOR MIXING for depth effect
    // Dark base layer (background circle)
    vec3 base_layer = base_color.rgb * background_circle;
    
    // Medium glow layer
    vec3 glow_layer = glow_color.rgb * (middle_glow * 0.6 + sigil * 0.3);
    
    // Bright sigil layer (on top)
    vec3 sigil_layer = rune_color.rgb * (sigil * bright_overlay);
    
    // Combine layers: dark base -> medium glow -> bright sigil
    vec3 final_color = base_layer + glow_layer + sigil_layer;
    
    // Total pattern intensity
    float total_alpha = (background_circle + sigil * bright_overlay + middle_glow * 0.3) * edge_fade * life;
    
    ALBEDO = final_color;
    ALPHA = clamp(total_alpha, 0.0, 1.0);
    EMISSION = final_color * glow_intensity * pulse * life;
}