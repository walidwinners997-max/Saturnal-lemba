 #version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;
varying vec3 worldPos;
varying vec3 viewVector;
varying float blockDist;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;

uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 fogColor;
uniform vec3 cameraPosition;

#define REAL_SHADOWS // [true false] Real-time soft shadows from buildings, trees, and player
#define POM_ENABLED // [true false] Parallax Occlusion Mapping & 3D surface bump relief
#define POM_DEPTH 0.035 // [0.015 0.025 0.035 0.055]
#define SUN_STRENGTH 1.25 // [0.9 1.1 1.25 1.4 1.6]

float getHeightFromAlbedo(vec2 uv) {
    vec3 c = texture2D(texture, uv).rgb;
    return dot(c, vec3(0.299, 0.587, 0.114));
}

float computeRealShadow(vec3 wPos, float ndotl) {
    #ifndef REAL_SHADOWS
    return smoothstep(-0.08, 0.25, ndotl);
    #else
    if (blockDist > 92.0 || ndotl <= 0.0) return 0.0;

    vec4 shadowPos = shadowProjection * (shadowModelView * vec4(wPos + worldNormal * 0.04, 1.0));
    float dist = length(shadowPos.xy);
    float distort = 0.85 * dist + 0.15;
    shadowPos.xy /= distort;
    shadowPos.z *= 0.5;
    shadowPos.xyz = shadowPos.xyz * 0.5 + 0.5;

    if (shadowPos.x < 0.01 || shadowPos.x > 0.99 || shadowPos.y < 0.01 || shadowPos.y > 0.99) {
        return smoothstep(-0.08, 0.25, ndotl);
    }

    float bias = max(0.0018 * (1.0 - ndotl), 0.0005);
    float shadow = 0.0;
    float texel = 1.0 / 1024.0;

    // Fast 4-tap rotated PCF soft shadow filter
    vec2 offsets[4];
    offsets[0] = vec2(-0.7, -0.7) * texel;
    offsets[1] = vec2( 0.7, -0.7) * texel;
    offsets[2] = vec2(-0.7,  0.7) * texel;
    offsets[3] = vec2( 0.7,  0.7) * texel;

    for (int i = 0; i < 4; i++) {
        float depth = texture2D(shadowtex0, shadowPos.xy + offsets[i]).r;
        shadow += (shadowPos.z - bias > depth) ? 0.0 : 1.0;
    }
    shadow *= 0.25;

    float fadeEdge = 1.0 - smoothstep(75.0, 92.0, blockDist);
    return mix(smoothstep(-0.08, 0.25, ndotl), shadow * smoothstep(0.0, 0.2, ndotl), fadeEdge);
    #endif
}

void main() {
    vec2 uv = texcoord;
    vec3 bumpNormal = worldNormal;

    // Auto-POM & Normal Relief (gives 3D depth to bricks, stone, wood, and sand)
    #ifdef POM_ENABLED
    if (blockDist < 28.0) {
        float hCenter = getHeightFromAlbedo(uv);
        float texStep = 0.00045;
        float hRight = getHeightFromAlbedo(uv + vec2(texStep, 0.0));
        float hUp    = getHeightFromAlbedo(uv + vec2(0.0, texStep));

        // Parallax UV shift based on view angle
        vec2 parallaxShift = viewVector.xz * ((1.0 - hCenter) * POM_DEPTH * 0.012) * (1.0 - blockDist / 28.0);
        uv -= parallaxShift;

        // Perturb surface normal for crisp 3D specular & shading relief
        vec3 tangentPerturb = vec3((hCenter - hRight) * 2.2, 0.0, (hCenter - hUp) * 2.2);
        bumpNormal = normalize(worldNormal + tangentPerturb * (1.0 - blockDist / 28.0));
    }
    #endif

    vec4 color = texture2D(texture, uv) * glcolor;
    if (color.a < 0.1) discard;

    vec3 light = texture2D(lightmap, lmcoord).rgb;
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dayFactor = clamp(sunDir.y * 2.6 + 0.32, 0.0, 1.0);

    float ndotl = dot(bumpNormal, lightDir);
    float skyExposure = clamp(lmcoord.y * 1.35 - 0.25, 0.0, 1.0);
    float shadowMask = computeRealShadow(worldPos, ndotl) * skyExposure;

    // Crisp Iteration/Photon-style contrast + 3D POM micro-shading
    float shade = mix(0.46, 1.24 * SUN_STRENGTH, shadowMask) * mix(0.86, 1.0, dayFactor);
    vec3 warmTint = mix(vec3(0.80, 0.88, 1.10), vec3(1.08, 0.98, 0.86), shadowMask * dayFactor);

    // Subtle specular sheen on sunlit stone/ores/wet surfaces
    vec3 halfVec = normalize(lightDir - viewVector);
    float spec = pow(max(dot(bumpNormal, halfVec), 0.0), 32.0) * shadowMask * dayFactor * 0.16;

    // Warm golden torchlight
    float torchLight = clamp(lmcoord.x * 1.15 - 0.12, 0.0, 1.0);
    vec3 torchColor = vec3(1.0, 0.64, 0.28) * torchLight * torchLight * 0.56;

    color.rgb = color.rgb * (light * shade * warmTint + torchColor) + vec3(1.0, 0.95, 0.85) * spec;

    // Smooth atmospheric distance fog
    float fogFactor = 1.0 - exp(-blockDist * 0.0028);
    color.rgb = mix(color.rgb, fogColor, clamp(fogFactor, 0.0, 0.85));

    gl_FragData[0] = color;
}
