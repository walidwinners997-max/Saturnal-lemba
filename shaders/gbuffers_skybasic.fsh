#version 120

varying vec4 starData;
varying vec3 worldDir;

uniform float frameTimeCounter;
uniform int worldTime;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;

#define SATURNAL_SKY // [true false] Dynamic moving Saturn with orbiting moons
#define MILKY_WAY // [true false] High-detail Milky Way galactic band
#define SATURN_SIZE 1.0 // [0.7 1.0 1.3 1.6]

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
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = p * 2.05 + vec2(1.7, 9.2);
        a *= 0.5;
    }
    return v;
}

void main() {
    vec3 dir = normalize(worldDir);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float sunHeight = sunDir.y;
    float dayFactor = clamp(sunHeight * 2.6 + 0.32, 0.0, 1.0);
    float nightFactor = 1.0 - dayFactor;
    float sunsetFactor = clamp(1.0 - abs(sunHeight) * 4.2, 0.0, 1.0);

    // Crisp Iteration-style atmospheric sky gradient
    vec3 zenithDay = vec3(0.11, 0.36, 0.85);
    vec3 horizonDay = vec3(0.55, 0.78, 0.98);
    vec3 zenithNight = vec3(0.008, 0.012, 0.035);
    vec3 horizonNight = vec3(0.025, 0.04, 0.10);
    vec3 sunsetGlow = vec3(1.0, 0.42, 0.12);

    float upDot = clamp(dir.y, 0.0, 1.0);
    vec3 daySky = mix(horizonDay, zenithDay, pow(upDot, 0.52));
    vec3 nightSky = mix(horizonNight, zenithNight, pow(upDot, 0.62));
    vec3 col = mix(nightSky, daySky, dayFactor);

    float sunDot = max(dot(dir, sunDir), 0.0);
    col += sunsetGlow * pow(sunDot, 3.8) * sunsetFactor * 0.72;
    col += vec3(1.0, 0.94, 0.80) * pow(sunDot, 96.0) * dayFactor * 0.55;

    if (nightFactor > 0.05 && dir.y > 0.01) {
        float horizonFade = smoothstep(0.01, 0.22, dir.y);

        #ifdef MILKY_WAY
        // Tilted Milky Way Galactic Arm across the night sky
        vec3 galAxis = normalize(vec3(0.55, 0.48, 0.68));
        float galPlane = dot(dir, galAxis);
        float bandMask = exp(-galPlane * galPlane * 18.0);
        vec2 galUV = vec2(atan(dir.z, dir.x) * 3.0, galPlane * 8.0);
        float neb = fbm(galUV * 2.2);
        float dustLane = fbm(galUV * 4.5 + 3.1);

        vec3 galCoreCol = mix(vec3(0.18, 0.26, 0.55), vec3(0.65, 0.52, 0.78), neb);
        galCoreCol = mix(galCoreCol, vec3(0.95, 0.82, 0.62), pow(neb, 3.0) * 0.6);
        float rift = smoothstep(0.35, 0.68, dustLane);
        col += galCoreCol * bandMask * (0.45 + neb * 0.85) * (1.0 - rift * 0.65) * nightFactor * horizonFade * 0.75;
        #endif

        // Multi-layer twinkling stars
        vec2 starUV = floor(dir.xz / (dir.y + 0.35) * 165.0);
        float sVal = hash(starUV);
        if (sVal > 0.991) {
            float twinkle = 0.65 + 0.35 * sin(frameTimeCounter * 3.2 + sVal * 120.0);
            vec3 starTint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.90, 0.72), fract(sVal * 73.0));
            col += starTint * twinkle * nightFactor * horizonFade * 1.15;
        }

        #ifdef SATURNAL_SKY
        // Dynamic Saturn moving across the night sky opposite to the sun!
        vec3 saturnCenter = normalize(vec3(-sunDir.x * 0.85 + 0.25, max(0.15, -sunDir.y * 0.92), -sunDir.z * 0.85 - 0.35));
        vec3 rightAxis = normalize(cross(saturnCenter, vec3(0.0, 1.0, 0.0)));
        vec3 upAxis = cross(rightAxis, saturnCenter);

        vec3 diff = dir - saturnCenter;
        float px = dot(diff, rightAxis) / SATURN_SIZE;
        float py = dot(diff, upAxis) / SATURN_SIZE;

        float tilt = 0.44;
        float rx = px * cos(tilt) - py * sin(tilt);
        float ry = px * sin(tilt) + py * cos(tilt);

        float planetDist = length(vec2(px, py));
        float ringDist = length(vec2(rx * 0.40, ry * 1.65));

        if (planetDist < 0.025) {
            float shade = clamp(0.65 + (px * 20.0), 0.22, 1.2);
            float bands = 0.90 + 0.10 * sin(ry * 420.0);
            vec3 saturnCol = vec3(0.96, 0.83, 0.56) * shade * bands;
            col = mix(col, saturnCol, nightFactor * 0.96);
        } else if (ringDist > 0.0155 && ringDist < 0.032) {
            float cassiniGap = smoothstep(0.0235, 0.0242, ringDist) * (1.0 - smoothstep(0.0248, 0.0255, ringDist));
            float ringAlpha = (1.0 - cassiniGap * 0.75) * 0.82 * nightFactor;
            vec3 ringCol = vec3(0.90, 0.80, 0.64);
            col = mix(col, ringCol, ringAlpha);
        }

        // 4 Orbiting Moons around Saturn (Titan, Rhea, Enceladus, Dione)
        for (int m = 0; m < 4; m++) {
            float fm = float(m);
            float orbitRadius = 0.038 + fm * 0.011;
            float orbitSpeed = (0.35 - fm * 0.06) * frameTimeCounter + fm * 1.6;
            vec2 moonOffset = vec2(cos(orbitSpeed) * orbitRadius, sin(orbitSpeed) * orbitRadius * 0.38);
            // Rotate moon orbit to match Saturn's ring tilt
            vec2 rotMoon = vec2(
                moonOffset.x * cos(-tilt) - moonOffset.y * sin(-tilt),
                moonOffset.x * sin(-tilt) + moonOffset.y * cos(-tilt)
            );
            float mDist = length(vec2(px, py) - rotMoon);
            float mSize = (m == 0) ? 0.0032 : 0.0020; // Titan is larger
            if (mDist < mSize) {
                vec3 moonCol = (m == 0) ? vec3(1.0, 0.82, 0.50) : vec3(0.92, 0.95, 1.0);
                col = mix(col, moonCol, nightFactor * 0.95);
            }
        }
        #endif
    }

    gl_FragData[0] = vec4(col, 1.0);
}
