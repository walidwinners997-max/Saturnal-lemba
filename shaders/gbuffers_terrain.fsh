#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;
varying vec3 worldPos;
varying vec3 viewVector;
varying float blockDist;
varying float isFoliage;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform sampler2D shadowtex0;

uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 fogColor;

#define MOBILE_FAST_MODE // [true false]
#define SHADOW_QUALITY 0 // [0 1 2]
#define GI_BOUNCE // [true false]
#define SSAO_ENABLED // [true false]
#define SUN_STRENGTH 1.25 // [0.9 1.1 1.25 1.4 1.6]

#define PBR_SPECULAR // [true false]
#define ROUGHNESS_SCALE 1.0 // [0.5 0.8 1.0 1.3 1.6]
#define POM_ENABLED // [true false]
#define POM_DEPTH 0.035 // [0.015 0.025 0.035 0.055]
#define SUBSURFACE_SCATTER // [true false]
#define FOG_DENSITY 0.0028 // [0.0 0.0015 0.0028 0.005]

float getHeightFromAlbedo(vec2 uv) {
    vec3 c = texture2D(texture, uv).rgb;
    return dot(c, vec3(0.299, 0.587, 0.114));
}

float computeShadows(vec3 wPos, float ndotl) {
    float directional = smoothstep(-0.08, 0.25, ndotl);
    #if SHADOW_QUALITY == 0
    return directional;
    #else
    if (blockDist > 54.0 || ndotl <= 0.02) return directional * 0.35;

    // Normal-offset bias eliminates MobileGLUES Shadow Acne stripes completely!
    float normalBias = 0.14 * (1.0 - ndotl) + 0.06;
    #ifdef MOBILE_FAST_MODE
    normalBias *= 1.35;
    #endif

    vec4 shadowPos = shadowProjection * (shadowModelView * vec4(wPos + worldNormal * normalBias, 1.0));
    float dist = length(shadowPos.xy);
    float distort = 0.85 * dist + 0.15;
    shadowPos.xy /= distort;
    shadowPos.z *= 0.5;
    shadowPos.xyz = shadowPos.xyz * 0.5 + 0.5;

    if (shadowPos.x < 0.01 || shadowPos.x > 0.99 || shadowPos.y < 0.01 || shadowPos.y > 0.99) {
        return directional;
    }

    float depthBias = 0.0025 * (1.0 - ndotl) + 0.0012;
    float shadow = 0.0;
    float spread = (SHADOW_QUALITY == 2) ? (2.2 / 512.0) : (1.1 / 512.0);

    vec2 taps[4];
    taps[0] = vec2(-0.7, -0.7) * spread;
    taps[1] = vec2( 0.7, -0.7) * spread;
    taps[2] = vec2(-0.7,  0.7) * spread;
    taps[3] = vec2( 0.7,  0.7) * spread;

    for (int i = 0; i < 4; i++) {
        float d = texture2D(shadowtex0, shadowPos.xy + taps[i]).r;
        shadow += (shadowPos.z - depthBias > d) ? 0.0 : 1.0;
    }
    shadow *= 0.25;

    float fade = 1.0 - smoothstep(42.0, 54.0, blockDist);
    return mix(directional, shadow * directional, fade);
    #endif
}

void main() {
    vec2 uv = texcoord;
    vec3 bumpNormal = worldNormal;
    float surfaceHeight = getHeightFromAlbedo(uv);

    #ifdef POM_ENABLED
    if (blockDist < 26.0) {
        float stepUV = 0.00045;
        float hR = getHeightFromAlbedo(uv + vec2(stepUV, 0.0));
        float hU = getHeightFromAlbedo(uv + vec2(0.0, stepUV));
        float distFade = 1.0 - blockDist / 26.0;

        uv -= viewVector.xz * ((1.0 - surfaceHeight) * POM_DEPTH * 0.012) * distFade;
        vec3 perturb = vec3((surfaceHeight - hR) * 2.2, 0.0, (surfaceHeight - hU) * 2.2);
        bumpNormal = normalize(worldNormal + perturb * distFade);
    }
    #endif

    vec4 color = texture2D(texture, uv) * glcolor;
    if (color.a < 0.1) discard;

    vec3 light = texture2D(lightmap, lmcoord).rgb;
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.6 + 0.32, 0.0, 1.0);

    float ndotl = dot(bumpNormal, lightDir);
    float skyMask = clamp(lmcoord.y * 1.35 - 0.25, 0.0, 1.0);
    float shadowVal = computeShadows(worldPos, ndotl) * skyMask;

    // SSAO Corner & Crevice Darkening
    float ao = 1.0;
    #ifdef SSAO_ENABLED
    ao = mix(0.76, 1.0, clamp(lmcoord.y * 1.25, 0.0, 1.0)) * (0.88 + 0.12 * surfaceHeight);
    #endif

    // Global Illumination / Sky & Ground Bounce
    vec3 giColor = vec3(0.0);
    #ifdef GI_BOUNCE
    float skyUp = max(bumpNormal.y, 0.0);
    float groundBounce = max(-bumpNormal.y, 0.0);
    giColor = mix(vec3(0.04, 0.06, 0.12), vec3(0.14, 0.22, 0.36), dayFactor) * skyUp * skyMask * 0.45;
    giColor += vec3(0.12, 0.16, 0.09) * groundBounce * dayFactor * 0.35;
    #endif

    // Subsurface Scattering (SSS) for Leaves & Grass
    vec3 sssGlow = vec3(0.0);
    #ifdef SUBSURFACE_SCATTER
    if (isFoliage > 0.5) {
        float backLight = pow(max(dot(viewVector, lightDir), 0.0), 3.0);
        sssGlow = color.rgb * vec3(1.1, 1.25, 0.55) * backLight * dayFactor * skyMask * 0.65;
    }
    #endif

    float shade = mix(0.48, 1.24 * SUN_STRENGTH, shadowVal) * mix(0.86, 1.0, dayFactor) * ao;
    vec3 warmTint = mix(vec3(0.80, 0.88, 1.10), vec3(1.08, 0.98, 0.86), shadowVal * dayFactor);

    // PBR Specular & Roughness Reflection
    vec3 specLight = vec3(0.0);
    #ifdef PBR_SPECULAR
    float smoothness = clamp(surfaceHeight * ROUGHNESS_SCALE, 0.1, 0.95);
    float shininess = mix(12.0, 96.0, smoothness * smoothness);
    vec3 halfVec = normalize(lightDir - viewVector);
    float spec = pow(max(dot(bumpNormal, halfVec), 0.0), shininess) * shadowVal * dayFactor * smoothness * 0.28;
    specLight = vec3(1.0, 0.95, 0.85) * spec;
    #endif

    float torchLight = clamp(lmcoord.x * 1.15 - 0.12, 0.0, 1.0);
    vec3 torchColor = vec3(1.0, 0.64, 0.28) * torchLight * torchLight * 0.56;

    color.rgb = color.rgb * (light * shade * warmTint + giColor + torchColor) + sssGlow + specLight;

    float fogFactor = 1.0 - exp(-blockDist * FOG_DENSITY);
    color.rgb = mix(color.rgb, fogColor, clamp(fogFactor, 0.0, 0.85));

    gl_FragData[0] = color;
}
