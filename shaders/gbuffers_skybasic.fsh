#version 120

varying vec4 starData;
varying vec3 worldDir;

uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform vec3 upPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 skyColor;
uniform vec3 fogColor;

#define SATURNAL_SKY // [true false] Show Saturn with rings and twinkling stars in the night sky

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec3 dir = normalize(worldDir);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float sunHeight = sunDir.y;
    float dayFactor = clamp(sunHeight * 2.5 + 0.35, 0.0, 1.0);
    float nightFactor = 1.0 - dayFactor;
    float sunsetFactor = clamp(1.0 - abs(sunHeight) * 4.5, 0.0, 1.0);

    vec3 zenithDay = vec3(0.16, 0.44, 0.88);
    vec3 horizonDay = vec3(0.58, 0.78, 0.96);
    vec3 zenithNight = vec3(0.015, 0.02, 0.055);
    vec3 horizonNight = vec3(0.04, 0.06, 0.14);
    vec3 sunsetGlow = vec3(1.0, 0.45, 0.16);

    float upDot = clamp(dir.y, 0.0, 1.0);
    vec3 daySky = mix(horizonDay, zenithDay, pow(upDot, 0.55));
    vec3 nightSky = mix(horizonNight, zenithNight, pow(upDot, 0.65));
    vec3 col = mix(nightSky, daySky, dayFactor);

    float sunDot = max(dot(dir, sunDir), 0.0);
    col += sunsetGlow * pow(sunDot, 4.0) * sunsetFactor * 0.65;
    col += vec3(1.0, 0.92, 0.75) * pow(sunDot, 64.0) * dayFactor * 0.4;

    #ifdef SATURNAL_SKY
    if (nightFactor > 0.05 && dir.y > 0.02) {
        vec2 starUV = floor(dir.xz / (dir.y + 0.35) * 140.0);
        float sVal = hash(starUV);
        if (sVal > 0.992) {
            float twinkle = 0.65 + 0.35 * sin(frameTimeCounter * 3.0 + sVal * 100.0);
            col += vec3(0.85, 0.92, 1.0) * twinkle * nightFactor * smoothstep(0.02, 0.25, dir.y);
        }

        vec3 saturnCenter = normalize(vec3(0.45, 0.52, -0.72));
        vec3 rightAxis = normalize(cross(saturnCenter, vec3(0.0, 1.0, 0.0)));
        vec3 upAxis = cross(rightAxis, saturnCenter);

        vec3 diff = dir - saturnCenter;
        float px = dot(diff, rightAxis);
        float py = dot(diff, upAxis);

        float tilt = 0.45;
        float rx = px * cos(tilt) - py * sin(tilt);
        float ry = px * sin(tilt) + py * cos(tilt);

        float planetDist = length(vec2(px, py));
        float ringDist = length(vec2(rx * 0.42, ry * 1.65));

        if (planetDist < 0.026) {
            float shade = clamp(0.65 + (px * 18.0), 0.25, 1.15);
            float bands = 0.92 + 0.08 * sin(ry * 380.0);
            vec3 saturnCol = vec3(0.95, 0.82, 0.56) * shade * bands;
            col = mix(col, saturnCol, nightFactor * 0.95);
        } else if (ringDist > 0.016 && ringDist < 0.032) {
            float ringGap = smoothstep(0.0235, 0.0242, ringDist) * (1.0 - smoothstep(0.0248, 0.0255, ringDist));
            float ringAlpha = (1.0 - ringGap * 0.7) * 0.75 * nightFactor;
            vec3 ringCol = vec3(0.88, 0.78, 0.62);
            col = mix(col, ringCol, ringAlpha);
        }
    }
    #endif

    if (starData.a > 0.5) {
        col += starData.rgb * nightFactor * 0.5;
    }

    gl_FragData[0] = vec4(col, 1.0);
}
