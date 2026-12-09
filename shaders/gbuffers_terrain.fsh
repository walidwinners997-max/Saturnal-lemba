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

#define WARM_SUNLIGHT // [true false] Golden warm sunlight & directional shading
#define SUN_STRENGTH 1.15 // [0.8 1.0 1.15 1.3 1.5]
#define FOG_DENSITY 0.004 // [0.0 0.002 0.004 0.008]

void main() {
    vec4 color = texture2D(texture, texcoord) * glcolor;
    if (color.a < 0.1) discard;

    vec3 light = texture2D(lightmap, lmcoord).rgb;

    #ifdef WARM_SUNLIGHT
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.5 + 0.35, 0.0, 1.0);
    float ndotl = max(dot(worldNormal, sunDir), 0.0);

    float shade = mix(0.68, 1.15 * SUN_STRENGTH, ndotl) * mix(0.85, 1.0, dayFactor);
    vec3 warmTint = mix(vec3(0.85, 0.90, 1.05), vec3(1.06, 0.98, 0.88), dayFactor);

    float torchLight = clamp(lmcoord.x * 1.1 - 0.1, 0.0, 1.0);
    vec3 torchColor = vec3(1.0, 0.68, 0.35) * torchLight * torchLight * 0.45;

    color.rgb *= light * shade * warmTint + torchColor;
    #else
    color.rgb *= light;
    #endif

    float fogFactor = 1.0 - exp(-blockDist * FOG_DENSITY);
    color.rgb = mix(color.rgb, fogColor, clamp(fogFactor, 0.0, 0.85));

    gl_FragData[0] = color;
}
