#version 120

varying vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;

uniform vec3 sunPosition;
uniform mat4 gbufferProjection;
uniform mat4 gbufferModelViewInverse;

#define BLOOM_ENABLED // [true false] Multi-stage cinematic glow around sun, torches, and stars
#define BLOOM_STRENGTH 0.32 // [0.0 0.16 0.32 0.48]
#define GODRAYS // [true false] Volumetric sun shafts (Crepuscular Rays)
#define SATURATION 1.15 // [0.9 1.0 1.15 1.25 1.4]

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;

    #ifdef GODRAYS
    vec3 worldSun = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    if (worldSun.y > -0.15) {
        vec4 sunClip = gbufferProjection * vec4(sunPosition, 1.0);
        if (sunClip.w > 0.0) {
            vec2 sunScreen = (sunClip.xy / sunClip.w) * 0.5 + 0.5;
            vec2 deltaUV = (texcoord - sunScreen) * 0.045;
            vec2 sampleUV = texcoord;
            float rayAccum = 0.0;

            for (int i = 0; i < 8; i++) {
                sampleUV -= deltaUV;
                if (sampleUV.x >= 0.0 && sampleUV.x <= 1.0 && sampleUV.y >= 0.0 && sampleUV.y <= 1.0) {
                    float d = texture2D(depthtex0, sampleUV).r;
                    if (d > 0.999) {
                        rayAccum += 1.0;
                    }
                }
            }
            rayAccum /= 8.0;
            float distFade = clamp(1.0 - length(texcoord - sunScreen) * 1.1, 0.0, 1.0);
            vec3 rayColor = mix(vec3(1.0, 0.55, 0.22), vec3(1.0, 0.92, 0.72), clamp(worldSun.y * 3.0, 0.0, 1.0));
            color += rayColor * rayAccum * distFade * 0.24;
        }
    }
    #endif

    #ifdef BLOOM_ENABLED
    vec2 o1 = vec2(0.0025, 0.0040);
    vec2 o2 = vec2(0.0065, 0.0105);
    vec3 blur1 = (
        texture2D(colortex0, texcoord + vec2( o1.x,  o1.y)).rgb +
        texture2D(colortex0, texcoord + vec2(-o1.x,  o1.y)).rgb +
        texture2D(colortex0, texcoord + vec2( o1.x, -o1.y)).rgb +
        texture2D(colortex0, texcoord + vec2(-o1.x, -o1.y)).rgb
    ) * 0.25;
    vec3 blur2 = (
        texture2D(colortex0, texcoord + vec2( o2.x,  o2.y)).rgb +
        texture2D(colortex0, texcoord + vec2(-o2.x,  o2.y)).rgb +
        texture2D(colortex0, texcoord + vec2( o2.x, -o2.y)).rgb +
        texture2D(colortex0, texcoord + vec2(-o2.x, -o2.y)).rgb
    ) * 0.25;

    vec3 brightPass = max((blur1 * 0.6 + blur2 * 0.4) - vec3(0.68), vec3(0.0));
    color += brightPass * BLOOM_STRENGTH * 2.4;
    #endif

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, SATURATION);
    color = clamp((color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14), 0.0, 1.0);

    gl_FragData[0] = vec4(color, 1.0);
}
