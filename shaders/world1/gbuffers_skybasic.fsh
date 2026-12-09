#version 120

varying vec3 worldDir;
uniform float frameTimeCounter;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec3 dir = normalize(worldDir);
    vec3 col = vec3(0.015, 0.008, 0.03);

    // Deep cosmic stars in The End
    if (dir.y > -0.2) {
        vec2 starUV = floor(dir.xz / (abs(dir.y) + 0.35) * 150.0);
        float sVal = hash(starUV);
        if (sVal > 0.992) {
            col += vec3(0.85, 0.75, 1.0) * 0.75;
        }
    }

    // Gargantua Supermassive Black Hole above The End Island!
    vec3 bhCenter = normalize(vec3(0.0, 0.65, -0.75));
    vec3 rightAxis = normalize(cross(bhCenter, vec3(0.0, 1.0, 0.0)));
    vec3 upAxis = cross(rightAxis, bhCenter);

    vec3 diff = dir - bhCenter;
    float px = dot(diff, rightAxis);
    float py = dot(diff, upAxis);

    float tilt = 0.28;
    float rx = px * cos(tilt) - py * sin(tilt);
    float ry = px * sin(tilt) + py * cos(tilt);

    float coreDist = length(vec2(px, py));
    float diskDist = length(vec2(rx * 0.32, ry * 2.4));
    float haloDist = length(vec2(rx * 0.85, ry * 0.95));

    // Glowing Accretion Disk & Gravitational Lensing Halo
    float diskGlow = exp(-abs(diskDist - 0.048) * 65.0) * smoothstep(0.028, 0.034, coreDist);
    float swirl = 0.75 + 0.25 * sin(atan(ry, rx) * 4.0 - frameTimeCounter * 2.5 + diskDist * 90.0);
    float lensHalo = exp(-abs(haloDist - 0.036) * 75.0) * 0.85;

    vec3 accretionColor = mix(vec3(0.65, 0.22, 0.95), vec3(1.0, 0.78, 0.42), clamp(diskGlow * 1.4, 0.0, 1.0));
    col += accretionColor * (diskGlow * swirl * 1.6 + lensHalo);

    // Event Horizon (Pure Pitch-Black Core with Photon Ring)
    if (coreDist < 0.032) {
        float photonRing = smoothstep(0.028, 0.032, coreDist);
        col = mix(vec3(0.0), vec3(1.0, 0.85, 0.55) * 1.5, photonRing);
    }

    gl_FragData[0] = vec4(col, 1.0);
}
