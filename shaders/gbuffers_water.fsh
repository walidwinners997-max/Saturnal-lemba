#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldPos;
varying float waterDist;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform sampler2D depthtex0;
uniform sampler2D gcolor;

uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;

#define WATER_SSR // [true false]
#define WATER_PLANAR // [true false]
#define WATER_CAUSTICS // [true false]
#define WATER_REFLECTION 0.85 // [0.4 0.65 0.85 0.98]

vec3 viewToScreen(vec3 viewPos) {
    vec4 clip = gbufferProjection * vec4(viewPos, 1.0);
    return (clip.xyz / clip.w) * 0.5 + 0.5;
}

void main() {
    vec3 light = texture2D(lightmap, lmcoord).rgb;
    vec3 viewDir = normalize(-worldPos);

    float w1 = sin(frameTimeCounter * 2.8 + worldPos.x * 4.5 + worldPos.z * 3.2);
    float w2 = cos(frameTimeCounter * 2.3 - worldPos.x * 3.6 + worldPos.z * 4.8);
    float w3 = sin(frameTimeCounter * 4.1 + (worldPos.x - worldPos.z) * 8.2) * 0.35;
    vec3 rippleNormal = normalize(vec3((w1 + w3) * 0.055, 1.0, (w2 - w3) * 0.055));

    vec3 reflDir = reflect(-viewDir, rippleNormal);
    float fresnel = pow(1.0 - max(dot(viewDir, rippleNormal), 0.0), 2.8);

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.6 + 0.32, 0.0, 1.0);
    float nightFactor = 1.0 - dayFactor;

    vec3 reflectedColor = vec3(0.05, 0.25, 0.45);
    #ifdef WATER_PLANAR
    vec3 dayRefl = mix(vec3(0.55, 0.78, 0.98), vec3(0.12, 0.38, 0.86), clamp(reflDir.y, 0.0, 1.0));
    vec3 nightRefl = vec3(0.015, 0.025, 0.065);
    if (nightFactor > 0.05) {
        vec3 saturnCenter = normalize(vec3(-sunDir.x * 0.85 + 0.25, max(0.16, -sunDir.y * 0.92), -sunDir.z * 0.85 - 0.35));
        float saturnReflDot = max(dot(normalize(reflDir), saturnCenter), 0.0);
        nightRefl += vec3(0.95, 0.82, 0.55) * pow(saturnReflDot, 140.0) * nightFactor * 1.5;
    }
    reflectedColor = mix(nightRefl, dayRefl, dayFactor);
    #endif

    #ifdef WATER_SSR
    if (waterDist < 68.0) {
        vec3 viewPos = (gbufferModelView * vec4(worldPos, 1.0)).xyz;
        vec3 viewRefl = normalize(mat3(gbufferModelView) * reflDir);
        vec3 rayPos = viewPos;
        float stepLen = 0.95;

        for (int i = 0; i < 8; i++) {
            rayPos += viewRefl * stepLen;
            stepLen *= 1.25;
            vec3 screenPos = viewToScreen(rayPos);
            if (screenPos.x < 0.01 || screenPos.x > 0.99 || screenPos.y < 0.01 || screenPos.y > 0.99) break;

            float sampleDepth = texture2D(depthtex0, screenPos.xy).r;
            if (sampleDepth < screenPos.z && sampleDepth < 0.999) {
                vec3 hitCol = texture2D(gcolor, screenPos.xy).rgb;
                float edgeFade = smoothstep(0.0, 0.1, screenPos.x) * smoothstep(1.0, 0.9, screenPos.x) *
                                 smoothstep(0.0, 0.1, screenPos.y) * smoothstep(1.0, 0.9, screenPos.y);
                reflectedColor = mix(reflectedColor, hitCol, edgeFade * 0.85);
                break;
            }
        }
    }
    #endif

    vec3 halfVec = normalize(sunDir + viewDir);
    float sunSpec = pow(max(dot(rippleNormal, halfVec), 0.0), 160.0) * dayFactor;

    vec3 causticGlow = vec3(0.0);
    #ifdef WATER_CAUSTICS
    float caustic = pow(0.5 + 0.5 * sin(worldPos.x * 5.0 + frameTimeCounter * 2.0) * cos(worldPos.z * 5.0 - frameTimeCounter * 1.7), 3.0);
    causticGlow = vec3(0.08, 0.28, 0.38) * caustic * dayFactor * 0.42;
    #endif

    vec3 waterTint = vec3(0.05, 0.26, 0.42) * light + causticGlow;
    vec3 finalWater = mix(waterTint, reflectedColor, clamp(fresnel * WATER_REFLECTION + 0.16, 0.16, 0.94));
    finalWater += vec3(1.0, 0.95, 0.82) * sunSpec * 2.0;

    gl_FragData[0] = vec4(finalWater, clamp(0.56 + fresnel * 0.36, 0.56, 0.92));
}
