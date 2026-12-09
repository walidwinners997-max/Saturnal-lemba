#version 120

varying vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;

uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform mat4 gbufferProjection;
uniform mat4 gbufferModelViewInverse;

#define TONE_MAPPER 0 // [0 1 2]
#define BLOOM_ENABLED // [true false]
#define BLOOM_STRENGTH 0.32 // [0.15 0.32 0.50]
#define GODRAYS // [true false]
#define AUTO_EXPOSURE // [true false]
#define TAA_SHARPEN // [true false]
#define DOF_ENABLED // [true false]
#define MOTION_BLUR // [true false]
#define SATURATION 1.15 // [0.9 1.0 1.15 1.25 1.4]

void main() {
    vec2 uv = texcoord;
    vec3 color = texture2D(colortex0, uv).rgb;
    float centerDepth = texture2D(depthtex0, vec2(0.5, 0.5)).r;
    float pixelDepth = texture2D(depthtex0, uv).r;

    // Camera Motion Blur
    #ifdef MOTION_BLUR
    vec3 camDelta = cameraPosition - previousCameraPosition;
    float speed = clamp(length(camDelta) * 0.035, 0.0, 0.015);
    if (speed > 0.0005 && pixelDepth < 0.999) {
        vec2 blurDir = normalize(uv - vec2(0.5)) * speed;
        color = (
            color +
            texture2D(colortex0, clamp(uv - blurDir, 0.001, 0.999)).rgb +
            texture2D(colortex0, clamp(uv - blurDir * 2.0, 0.001, 0.999)).rgb
        ) / 3.0;
    }
    #endif

    // Depth of Field (DOF)
    #ifdef DOF_ENABLED
    float coc = clamp(abs(pixelDepth - centerDepth) * 18.0, 0.0, 0.0065);
    if (coc > 0.0004) {
        vec3 dofBlur = (
            texture2D(colortex0, uv + vec2( coc,  coc)).rgb +
            texture2D(colortex0, uv + vec2(-coc,  coc)).rgb +
            texture2D(colortex0, uv + vec2( coc, -coc)).rgb +
            texture2D(colortex0, uv + vec2(-coc, -coc)).rgb
        ) * 0.25;
        color = mix(color, dofBlur, 0.75);
    }
    #endif

    // TAA Contrast-Adaptive Sharpening
    #ifdef TAA_SHARPEN
    vec2 px = vec2(0.0008, 0.0014);
    vec3 neighbors = (
        texture2D(colortex0, uv + vec2( px.x, 0.0)).rgb +
        texture2D(colortex0, uv + vec2(-px.x, 0.0)).rgb +
        texture2D(colortex0, uv + vec2(0.0,  px.y)).rgb +
        texture2D(colortex0, uv + vec2(0.0, -px.y)).rgb
    ) * 0.25;
    color += (color - neighbors) * 0.35;
    #endif

    // Volumetric Godrays
    #ifdef GODRAYS
    vec3 worldSun = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    if (worldSun.y > -0.15) {
        vec4 sunClip = gbufferProjection * vec4(sunPosition, 1.0);
        if (sunClip.w > 0.0) {
            vec2 sunScreen = (sunClip.xy / sunClip.w) * 0.5 + 0.5;
            vec2 deltaUV = (uv - sunScreen) * 0.045;
            vec2 sampleUV = uv;
            float rayAccum = 0.0;
            for (int i = 0; i < 6; i++) {
                sampleUV -= deltaUV;
                if (sampleUV.x >= 0.0 && sampleUV.x <= 1.0 && sampleUV.y >= 0.0 && sampleUV.y <= 1.0) {
                    if (texture2D(depthtex0, sampleUV).r > 0.999) rayAccum += 1.0;
                }
            }
            rayAccum /= 6.0;
            float distFade = clamp(1.0 - length(uv - sunScreen) * 1.1, 0.0, 1.0);
            vec3 rayColor = mix(vec3(1.0, 0.55, 0.22), vec3(1.0, 0.92, 0.72), clamp(worldSun.y * 3.0, 0.0, 1.0));
            color += rayColor * rayAccum * distFade * 0.22;
        }
    }
    #endif

    // Multi-Stage Bloom
    #ifdef BLOOM_ENABLED
    vec2 o1 = vec2(0.0025, 0.0040);
    vec2 o2 = vec2(0.0065, 0.0105);
    vec3 blur1 = (
        texture2D(colortex0, uv + vec2( o1.x,  o1.y)).rgb +
        texture2D(colortex0, uv + vec2(-o1.x,  o1.y)).rgb +
        texture2D(colortex0, uv + vec2( o1.x, -o1.y)).rgb +
        texture2D(colortex0, uv + vec2(-o1.x, -o1.y)).rgb
    ) * 0.25;
    vec3 blur2 = (
        texture2D(colortex0, uv + vec2( o2.x,  o2.y)).rgb +
        texture2D(colortex0, uv + vec2(-o2.x,  o2.y)).rgb +
        texture2D(colortex0, uv + vec2( o2.x, -o2.y)).rgb +
        texture2D(colortex0, uv + vec2(-o2.x, -o2.y)).rgb
    ) * 0.25;
    vec3 brightPass = max((blur1 * 0.6 + blur2 * 0.4) - vec3(0.68), vec3(0.0));
    color += brightPass * BLOOM_STRENGTH * 2.4;
    #endif

    // Eye Auto Exposure
    #ifdef AUTO_EXPOSURE
    vec3 avgScene = (
        texture2D(colortex0, vec2(0.25, 0.25)).rgb +
        texture2D(colortex0, vec2(0.75, 0.25)).rgb +
        texture2D(colortex0, vec2(0.25, 0.75)).rgb +
        texture2D(colortex0, vec2(0.75, 0.75)).rgb +
        texture2D(colortex0, vec2(0.50, 0.50)).rgb
    ) * 0.2;
    float sceneLuma = max(dot(avgScene, vec3(0.2126, 0.7152, 0.0722)), 0.18);
    float exposure = clamp(0.48 / sceneLuma, 0.75, 1.45);
    color *= exposure;
    #endif

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, SATURATION);

    // Selectable Tone Mapper (0 = ACES, 1 = AgX Punchy, 2 = Iteration Crisp)
    #if TONE_MAPPER == 1
    color = pow(clamp(color * 1.12, 0.0, 1.0), vec3(0.92));
    #elif TONE_MAPPER == 2
    color = clamp((color - 0.02) * 1.18, 0.0, 1.0);
    #else
    color = clamp((color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14), 0.0, 1.0);
    #endif

    gl_FragData[0] = vec4(color, 1.0);
}
