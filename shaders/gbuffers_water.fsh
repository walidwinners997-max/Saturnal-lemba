#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldPos;
varying float waterDist;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 skyColor;

#define WATER_REFLECTION 0.82 // [0.4 0.6 0.82 0.95]

void main() {
    vec3 light = texture2D(lightmap, lmcoord).rgb;
    vec3 viewDir = normalize(-worldPos);

    // Multi-layered crisp water ripples
    float w1 = sin(frameTimeCounter * 2.8 + worldPos.x * 4.5 + worldPos.z * 3.2);
    float w2 = cos(frameTimeCounter * 2.3 - worldPos.x * 3.6 + worldPos.z * 4.8);
    float w3 = sin(frameTimeCounter * 3.7 + (worldPos.x - worldPos.z) * 7.5) * 0.4;
    vec3 rippleNormal = normalize(vec3((w1 + w3) * 0.065, 1.0, (w2 - w3) * 0.065));

    vec3 reflDir = reflect(-viewDir, rippleNormal);
    float fresnel = pow(1.0 - max(dot(viewDir, rippleNormal), 0.0), 2.6);

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.6 + 0.32, 0.0, 1.0);
    float nightFactor = 1.0 - dayFactor;

    // Sky & Saturn reflection in water
    vec3 dayRefl = mix(vec3(0.55, 0.78, 0.98), vec3(0.14, 0.42, 0.88), clamp(reflDir.y, 0.0, 1.0));
    vec3 nightRefl = vec3(0.02, 0.035, 0.09);

    if (nightFactor > 0.05) {
        vec3 saturnCenter = normalize(vec3(-sunDir.x * 0.85 + 0.25, max(0.15, -sunDir.y * 0.92), -sunDir.z * 0.85 - 0.35));
        float saturnReflDot = max(dot(normalize(reflDir), saturnCenter), 0.0);
        nightRefl += vec3(0.95, 0.82, 0.55) * pow(saturnReflDot, 120.0) * nightFactor * 1.4;
    }

    vec3 reflectedSky = mix(nightRefl, dayRefl, dayFactor);

    vec3 halfVec = normalize(sunDir + viewDir);
    float sunSpec = pow(max(dot(rippleNormal, halfVec), 0.0), 140.0) * dayFactor;

    vec3 waterTint = vec3(0.06, 0.28, 0.45) * light;
    vec3 finalWater = mix(waterTint, reflectedSky, clamp(fresnel * WATER_REFLECTION + 0.18, 0.18, 0.92));
    finalWater += vec3(1.0, 0.95, 0.82) * sunSpec * 1.8;

    gl_FragData[0] = vec4(finalWater, clamp(0.58 + fresnel * 0.32, 0.58, 0.90));
}
