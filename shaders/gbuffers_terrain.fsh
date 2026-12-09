#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;
varying float blockDist;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 fogColor;

#define CRISP_LIGHTING // [true false] Sharp Iteration-style directional lighting & high contrast
#define SUN_STRENGTH 1.25 // [0.9 1.1 1.25 1.4 1.6]
#define FOG_DENSITY 0.003 // [0.0 0.0015 0.003 0.006]

void main() {
    vec4 color = texture2D(texture, texcoord) * glcolor;
    if (color.a < 0.1) discard;

    vec3 light = texture2D(lightmap, lmcoord).rgb;

    #ifdef CRISP_LIGHTING
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.6 + 0.32, 0.0, 1.0);
    float ndotl = dot(worldNormal, sunDir);

    // Sharp Iteration-inspired sunlit vs shadow face contrast
    float litMask = smoothstep(-0.08, 0.25, ndotl) * clamp(lmcoord.y * 1.35 - 0.25, 0.0, 1.0);
    float shade = mix(0.54, 1.22 * SUN_STRENGTH, litMask) * mix(0.88, 1.0, dayFactor);
    vec3 warmTint = mix(vec3(0.82, 0.88, 1.08), vec3(1.08, 0.99, 0.88), litMask * dayFactor);

    float torchLight = clamp(lmcoord.x * 1.12 - 0.1, 0.0, 1.0);
    vec3 torchColor = vec3(1.0, 0.65, 0.30) * torchLight * torchLight * 0.52;

    color.rgb *= light * shade * warmTint + torchColor;
    #else
    color.rgb *= light;
    #endif

    float fogFactor = 1.0 - exp(-blockDist * FOG_DENSITY);
    color.rgb = mix(color.rgb, fogColor, clamp(fogFactor, 0.0, 0.85));

    gl_FragData[0] = color;
}
