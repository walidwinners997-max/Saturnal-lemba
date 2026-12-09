#version 120

varying vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;

uniform int worldId;
uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;

#define TONE_MAPPER 0 // [0 1 2]
#define BLOOM_ENABLED // [true false]
#define BLOOM_STRENGTH 0.28 // [0.15 0.28 0.45]
#define GODRAYS // [true false]
#define AUTO_EXPOSURE // [true false]
#define TAA_SHARPEN // [true false]
// #define DOF_ENABLED // [true false]
// #define MOTION_BLUR // [true false]
#define END_BLACK_HOLE // [true false]
#define SATURATION 1.15 // [0.9 1.0 1.15 1.25 1.4]

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture2D(colortex0, uv).rgb;
    float pixelDepth = texture2D(depthtex0, uv).r;

    // Gargantua Supermassive Black Hole in The End (worldId == 1, no green screen!)
    #ifdef END_BLACK_HOLE
    • if (dot(sunPosition, sunPosition) < 0.01 && pixelDepth >= 0.9999) {

        vec4 clipPos = vec4(uv * 2.0 - 1.0, 1.0, 1.0);
        vec4 viewPos = gbufferProjectionInverse * clipPos;
        vec3 worldDir = normalize(mat3(gbufferModelViewInverse) * viewPos.xyz);

        vec3 skyCol = vec3(0.015, 0.008, 0.03);
        vec2 starUV = floor(worldDir.xz / (abs(worldDir.y) + 0.35) * 150.0);
        if (hash21(starUV) > 0.992) {
            skyCol += vec3(0.85, 0.75, 1.0) * 0.85;
        }

        vec3 bhCenter = normalize(vec3(0.0, 0.58, -0.81));
        vec3 rightAxis = normalize(cross(bhCenter, vec3(0.0, 1.0, 0.0)));
        vec3 upAxis = cross(rightAxis, bhCenter);

        vec3 diff = worldDir - bhCenter;
        float px = dot(diff, rightAxis);
        float py = dot(diff, upAxis);

        float tilt = 0.25;
        float rx = px * cos(tilt) - py * sin(tilt);
        float ry = px * sin(tilt) + py * cos(tilt);

        float coreDist = length(vec2(px, py));
        float diskDist = length(vec2(rx * 0.26, ry * 2.5));
        float haloDist = length(vec2(rx * 0.85, ry * 0.92));

        float diskGlow = exp(-abs(diskDist - 0.062) * 46.0) * smoothstep(0.038, 0.048, coreDist);
        float swirl = 0.75 + 0.25 * sin(atan(ry, rx) * 4.0 - frameTimeCounter * 2.5 + diskDist * 85.0);
        float lensHalo = exp(-abs(haloDist - 0.052) * 56.0) * 1.05;

        vec3 accretionColor = mix(vec3(0.75, 0.25, 1.0), vec3(1.0, 0.82, 0.45), clamp(diskGlow * 1.5, 0.0, 1.0));
        skyCol += accretionColor * (diskGlow * swirl * 1.9 + lensHalo);

        if (coreDist < 0.046) {
            float photonRing = smoothstep(0.041, 0.046, coreDist);
            skyCol = mix(vec3(0.0), vec3(1.0, 0.88, 0.58) * 1.8, photonRing);
        }
        color = skyCol;
    }
    #endif

    // Subtle Camera Motion Blur (only when enabled, excludes hand)
    #ifdef MOTION_BLUR
    vec3 camDelta = cameraPosition - previousCameraPosition;
    float speed = clamp(length(camDelta) * 0.015, 0.0, 0.005);
    if (speed > 0.0005 && pixelDepth > 0.56 && pixelDepth < 0.999) {
        vec2 blurDir = normalize(uv - vec2(0.5)) * speed;
        color = (color * 2.0 + texture2D(colortex0, clamp(uv - blurDir, 0.001, 0.999)).rgb) / 3.0;
    }
    #endif

    // Subtle Depth of Field (only when enabled, excludes hand)
    #ifdef DOF_ENABLED
    float centerDepth = texture2D(depthtex0, vec2(0.5, 0.5)).r;
    if (pixelDepth > 0.56) {
        float coc = clamp(abs(pixelDepth - centerDepth) * 6.0, 0.0, 0.0025);
        if (coc > 0.0003) {
            vec3 dofBlur = (
                texture2D(colortex0, uv + vec2( coc,  coc)).rgb +
                texture2D(colortex0, uv + vec2(-coc,  coc)).rgb +
                texture2D(colortex0, uv + vec2( coc, -coc)).rgb +
                texture2D(colortex0, uv + vec2(-coc, -coc)).rgb
            ) * 0.25;
            color = mix(color, dofBlur, 0.55);
        }
    }
    #endif

    // TAA Contrast-Adaptive Sharpening
    #ifdef TAA_SHARPEN
    vec2 px = vec2(0.0007, 0.0012);
    vec3 neighbors = (
        texture2D(colortex0, uv + vec2( px.x, 0.0)).rgb +
        texture2D(colortex0, uv + vec2(-px.x, 0.0)).rgb +
        texture2D(colortex0, uv + vec2(0.0,  px.y)).rgb +
        texture2D(colortex0, uv + vec2(0.0, -px.y)).rgb
    ) * 0.25;
    color += (color - neighbors) * 0.30;
    #endif

    // Volumetric Godrays (Overworld only)
    #ifdef GODRAYS
    if (dot(sunPosition, sunPosition) > 0.01) {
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
    vec3 brightPass = max((blur1 * 0.6 + blur2 * 0.4) - vec3(0.72), vec3(0.0));
    color += brightPass * BLOOM_STRENGTH * 2.1;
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
    float sceneLuma = max(dot(avgScene, vec3(0.2126, 0.7152, 0.0722)), 0.22);
    float exposure = clamp(0.48 / sceneLuma, 0.80, 1.35);
    color *= exposure;
    #endif

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, SATURATION);

    #if TONE_MAPPER == 1
    color = pow(clamp(color * 1.12, 0.0, 1.0), vec3(0.92));
    #elif TONE_MAPPER == 2
    color = clamp((color - 0.02) * 1.18, 0.0, 1.0);
    #else
    color = clamp((color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14), 0.0, 1.0);
    #endif

    gl_FragData[0] = vec4(color, 1.0);
}
